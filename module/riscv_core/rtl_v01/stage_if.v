`include "defines.v"

// =============================================================================
// Module: stage_if  (word fetch + halfword instruction aligner)
//
// Function:
//   Issue 32-bit word-aligned icache read requests, buffer returned fetch words,
//   and emit one instruction packet per fetch_queue entry.
//
// Design idea:
//   - reg_pc holds the next 32-bit aligned fetch word PC.
//   - stage_if keeps a two-word buffer so a 32-bit instruction starting at the
//     high halfword can be assembled with the next fetch word.
//   - half_sel_r selects the next halfword inside the current word:
//       0: low halfword, 1: high halfword.
//   - BTB/RAS lookup uses the instruction PC, not the fetch word PC.
//   - Redirects clear current-path buffered words and turn in-flight responses
//     into stale responses that are discarded when they return.
// =============================================================================

module stage_if #(
    parameter REQ_META_DEPTH = 4,
    parameter RESP_BUF_DEPTH = 2
) (
    input  wire               clk,
    input  wire               rst,
    // Next aligned fetch word PC from reg_pc
    input  wire [`MemAddrBus] pc_i,
    // ICache response
    input  wire [    `RegBus] mem_data_i,
    input  wire               mem_busy,
    input  wire               mem_done,
    // Branch predictor results for bp_fetch_pc
    input  wire               bp_ret_en,
    input  wire               bp_taken,
    input  wire [`InstAddrBus] bp_ret_pc,
    input  wire               bp_ret_site_hit,
    input  wire [`PredIndexBus] bp_ret_index,
    // Redirect / flush control
    input  wire               redirect_valid,
    input  wire [`MemAddrBus] redirect_pc,
    input  wire               fetch_block,
    input  wire               fq_push_ready,
    input  wire               mem_new_exc_flush,

    // ICache request outputs
    output reg                mem_re,
    output reg  [`MemAddrBus] mem_addr_o,
    // Fetch-queue push outputs
    output reg                fq_push_valid,
    output reg  [`InstAddrBus] fq_push_pc,
    output reg  [   `InstBus] fq_push_inst,
    output reg                fq_push_is_compressed,
    output reg                fq_push_pred_en,
    output reg                fq_push_pred_taken,
    output reg  [`PredTargetBus] fq_push_pred_target,
    output reg                fq_push_ret_site_hit,
    output reg  [`PredIndexBus] fq_push_pred_index,
    // Branch predictor fetch port
    output reg                bp_fetch_en,
    output reg  [`InstAddrBus] bp_fetch_pc,
    // Pending-fetch info for downstream
    output reg                if_pending_valid_o,
    output reg  [`InstAddrBus] if_pending_pc_o,
    output wire [`InstAddrBus] frontend_next_inst_pc_o,
    // Issue-side outputs for reg_pc advance / prediction redirect
    output wire               if_issue_fire_o,
    output wire [`InstAddrBus] if_issue_next_pc_o,
    // Legacy stallreq (for PMU)
    output reg                stallreq
);

    localparam RM_PTR_W = (REQ_META_DEPTH <= 1) ? 1 : $clog2(REQ_META_DEPTH);
    localparam RM_CNT_W = RM_PTR_W + 1;
    localparam STALE_W  = RM_CNT_W + 1;

    function [RM_PTR_W-1:0] rm_inc;
        input [RM_PTR_W-1:0] p;
        begin
            rm_inc = (p == REQ_META_DEPTH - 1) ? {RM_PTR_W{1'b0}} : (p + 1'b1);
        end
    endfunction

    // Request metadata FIFO: request word PC + epoch.
    reg [`InstAddrBus]  rm_pc    [0:REQ_META_DEPTH-1];
    reg [1:0]           rm_epoch [0:REQ_META_DEPTH-1];
    reg [RM_PTR_W-1:0]  rm_wr_ptr;
    reg [RM_PTR_W-1:0]  rm_rd_ptr;
    reg [RM_CNT_W-1:0]  rm_cnt;

    wire rm_empty = (rm_cnt == {RM_CNT_W{1'b0}});
    wire rm_full  = (rm_cnt == REQ_META_DEPTH[RM_CNT_W-1:0]);

    wire [`InstAddrBus] rm_head_pc    = rm_pc[rm_rd_ptr];
    wire [1:0]          rm_head_epoch = rm_epoch[rm_rd_ptr];

    // Two-entry fetch word buffer. Entry 0 is the current aligner word.
    reg                 word0_valid_r;
    reg                 word1_valid_r;
    reg [`InstAddrBus]  word0_pc_r;
    reg [`InstAddrBus]  word1_pc_r;
    reg [31:0]          word0_data_r;
    reg [31:0]          word1_data_r;

    reg                 half_sel_r;
    reg [1:0]           fetch_epoch_r;
    reg [STALE_W-1:0]   stale_count;
    reg [`InstAddrBus]  frontend_next_inst_pc_r;

    wire [1:0] word_valid_count = {1'b0, word0_valid_r} + {1'b0, word1_valid_r};

    wire [`InstAddrBus] inst_pc =
        word0_pc_r + (half_sel_r ? 32'd2 : 32'd0);
    wire [15:0] curr_half =
        half_sel_r ? word0_data_r[31:16] : word0_data_r[15:0];
    wire inst_is_compressed =
        (curr_half[1:0] != 2'b11);
    wire inst_need_next_word =
        word0_valid_r && half_sel_r && !inst_is_compressed;
    wire inst_packet_valid =
        word0_valid_r && (!inst_need_next_word || word1_valid_r);
    wire [31:0] inst_raw =
        inst_is_compressed ? {16'b0, curr_half} :
        (half_sel_r ? {word1_data_r[15:0], word0_data_r[31:16]} : word0_data_r);
    wire [`InstAddrBus] inst_next_pc =
        inst_pc + (inst_is_compressed ? 32'd2 : 32'd4);

    assign frontend_next_inst_pc_o =
        word0_valid_r ? inst_pc : frontend_next_inst_pc_r;

    wire external_flush_event = redirect_valid || mem_new_exc_flush;

    // Query predictor only for the instruction packet that can be pushed now.
    wire inst_push_fire = inst_packet_valid && fq_push_ready && !external_flush_event;
    wire pred_redirect_fire = inst_push_fire && bp_ret_en && bp_taken;
    wire flush_event = external_flush_event || pred_redirect_fire;

    wire [STALE_W-1:0] rm_cnt_ext = {{(STALE_W-RM_CNT_W){1'b0}}, rm_cnt};
    wire flush_stale_drain_this_cycle =
        mem_done && ((stale_count != {STALE_W{1'b0}}) ||
                     (rm_cnt != {RM_CNT_W{1'b0}}));

    wire cache_resp_valid =
        mem_done && (stale_count == {STALE_W{1'b0}}) && !rm_empty &&
        (rm_head_epoch == fetch_epoch_r) && !flush_event;

    wire [STALE_W-1:0] rm_cnt_budget = {{(STALE_W-RM_CNT_W){1'b0}}, rm_cnt};
    wire [STALE_W-1:0] word_cnt_budget = {{(STALE_W-2){1'b0}}, word_valid_count};
    wire issue_buffer_budget_ok = ((rm_cnt_budget + word_cnt_budget) < 2);

    wire issue_ok =
        !rst && !external_flush_event && !pred_redirect_fire && !fetch_block &&
        !mem_busy && !rm_full && issue_buffer_budget_ok;

    wire issue_fire = issue_ok;
    wire [`InstAddrBus] issue_word_pc = {pc_i[31:2], 2'b00};
    wire [`InstAddrBus] issue_next_pc = issue_word_pc + 32'd4;

    assign if_issue_fire_o =
        pred_redirect_fire || issue_fire;
    assign if_issue_next_pc_o =
        pred_redirect_fire ? {bp_ret_pc[31:2], 2'b00} : issue_next_pc;

    // Word-buffer next-state.
    reg                word0_valid_n;
    reg                word1_valid_n;
    reg [`InstAddrBus] word0_pc_n;
    reg [`InstAddrBus] word1_pc_n;
    reg [31:0]         word0_data_n;
    reg [31:0]         word1_data_n;
    reg                half_sel_n;
    reg [`InstAddrBus] frontend_next_inst_pc_n;

    always @(*) begin
        word0_valid_n = word0_valid_r;
        word1_valid_n = word1_valid_r;
        word0_pc_n = word0_pc_r;
        word1_pc_n = word1_pc_r;
        word0_data_n = word0_data_r;
        word1_data_n = word1_data_r;
        half_sel_n = half_sel_r;
        frontend_next_inst_pc_n = frontend_next_inst_pc_r;

        if (inst_push_fire) begin
            frontend_next_inst_pc_n = inst_next_pc;

            if (inst_is_compressed && !half_sel_r) begin
                // Low-half C: keep current word and consume only low half.
                half_sel_n = 1'b1;
            end else if (!inst_is_compressed && half_sel_r) begin
                // High-half 32-bit: next word becomes current, low half consumed.
                word0_valid_n = word1_valid_r;
                word0_pc_n = word1_pc_r;
                word0_data_n = word1_data_r;
                word1_valid_n = 1'b0;
                half_sel_n = 1'b1;
            end else begin
                // High-half C or low-half 32-bit: current word is fully consumed.
                word0_valid_n = word1_valid_r;
                word0_pc_n = word1_pc_r;
                word0_data_n = word1_data_r;
                word1_valid_n = 1'b0;
                half_sel_n = 1'b0;
            end
        end

        if (cache_resp_valid) begin
            if (!word0_valid_n) begin
                word0_valid_n = 1'b1;
                word0_pc_n = rm_head_pc;
                word0_data_n = mem_data_i;
            end else if (!word1_valid_n) begin
                word1_valid_n = 1'b1;
                word1_pc_n = rm_head_pc;
                word1_data_n = mem_data_i;
            end
        end
    end

    always @(*) begin
        mem_re = 1'b0;
        mem_addr_o = 32'b0;
        fq_push_valid = 1'b0;
        fq_push_pc = 32'b0;
        fq_push_inst = 32'b0;
        fq_push_is_compressed = 1'b0;
        fq_push_pred_en = 1'b0;
        fq_push_pred_taken = 1'b0;
        fq_push_pred_target = 32'b0;
        fq_push_ret_site_hit = 1'b0;
        fq_push_pred_index = 5'b0;
        bp_fetch_en = 1'b0;
        bp_fetch_pc = 32'b0;
        if_pending_valid_o = 1'b0;
        if_pending_pc_o = 32'b0;
        stallreq = 1'b0;

        if (!rst) begin
            if (issue_fire) begin
                mem_re = 1'b1;
                mem_addr_o = issue_word_pc;
            end

            if (inst_packet_valid && fq_push_ready && !external_flush_event) begin
                bp_fetch_en = 1'b1;
                bp_fetch_pc = inst_pc;

                fq_push_valid = 1'b1;
                fq_push_pc = inst_pc;
                fq_push_inst = inst_raw;
                fq_push_is_compressed = inst_is_compressed;
                fq_push_pred_en = bp_ret_en;
                fq_push_pred_taken = bp_taken;
                fq_push_pred_target = bp_ret_pc;
                fq_push_ret_site_hit = bp_ret_site_hit;
                fq_push_pred_index = bp_ret_index;
            end

            if (word0_valid_r || !rm_empty) begin
                if_pending_valid_o = 1'b1;
                if_pending_pc_o = word0_valid_r ? inst_pc : frontend_next_inst_pc_r;
            end

            if (!issue_fire && (!rm_empty || word0_valid_r || word1_valid_r ||
                                stale_count != {STALE_W{1'b0}}))
                stallreq = 1'b1;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            rm_wr_ptr <= {RM_PTR_W{1'b0}};
            rm_rd_ptr <= {RM_PTR_W{1'b0}};
            rm_cnt <= {RM_CNT_W{1'b0}};
            word0_valid_r <= 1'b0;
            word1_valid_r <= 1'b0;
            word0_pc_r <= 32'b0;
            word1_pc_r <= 32'b0;
            word0_data_r <= 32'b0;
            word1_data_r <= 32'b0;
            half_sel_r <= 1'b0;
            fetch_epoch_r <= 2'b00;
            stale_count <= {STALE_W{1'b0}};
            frontend_next_inst_pc_r <= 32'b0;
        end else if (flush_event) begin
            if (flush_stale_drain_this_cycle)
                stale_count <= stale_count + rm_cnt_ext - 1'b1;
            else
                stale_count <= stale_count + rm_cnt_ext;

            rm_wr_ptr <= {RM_PTR_W{1'b0}};
            rm_rd_ptr <= {RM_PTR_W{1'b0}};
            rm_cnt <= {RM_CNT_W{1'b0}};
            word0_valid_r <= 1'b0;
            word1_valid_r <= 1'b0;
            word0_pc_r <= 32'b0;
            word1_pc_r <= 32'b0;
            word0_data_r <= 32'b0;
            word1_data_r <= 32'b0;
            fetch_epoch_r <= fetch_epoch_r + 2'b01;

            if (redirect_valid) begin
                half_sel_r <= redirect_pc[1];
                frontend_next_inst_pc_r <= {redirect_pc[31:1], 1'b0};
            end else if (pred_redirect_fire) begin
                half_sel_r <= bp_ret_pc[1];
                frontend_next_inst_pc_r <= {bp_ret_pc[31:1], 1'b0};
            end else begin
                half_sel_r <= 1'b0;
                frontend_next_inst_pc_r <= {pc_i[31:1], 1'b0};
            end
        end else begin
            word0_valid_r <= word0_valid_n;
            word1_valid_r <= word1_valid_n;
            word0_pc_r <= word0_pc_n;
            word1_pc_r <= word1_pc_n;
            word0_data_r <= word0_data_n;
            word1_data_r <= word1_data_n;
            half_sel_r <= half_sel_n;
            frontend_next_inst_pc_r <= frontend_next_inst_pc_n;

            if (mem_done && stale_count != {STALE_W{1'b0}})
                stale_count <= stale_count - 1'b1;

            begin : rm_fifo_update
                reg rm_push;
                reg rm_pop;
                rm_push = issue_fire;
                rm_pop  = cache_resp_valid;

                case ({rm_push, rm_pop})
                    2'b10: begin
                        rm_pc[rm_wr_ptr] <= issue_word_pc;
                        rm_epoch[rm_wr_ptr] <= fetch_epoch_r;
                        rm_wr_ptr <= rm_inc(rm_wr_ptr);
                        rm_cnt <= rm_cnt + 1'b1;
                    end
                    2'b01: begin
                        rm_rd_ptr <= rm_inc(rm_rd_ptr);
                        rm_cnt <= rm_cnt - 1'b1;
                    end
                    2'b11: begin
                        rm_pc[rm_wr_ptr] <= issue_word_pc;
                        rm_epoch[rm_wr_ptr] <= fetch_epoch_r;
                        rm_wr_ptr <= rm_inc(rm_wr_ptr);
                        rm_rd_ptr <= rm_inc(rm_rd_ptr);
                    end
                    default: begin
                    end
                endcase
            end
        end
    end

    // synopsys translate_off
    always @(posedge clk) begin
        if (!rst) begin
            if (mem_re && (mem_addr_o[1:0] != 2'b00))
                $display("ASSERTION FAIL [stage_if]: icache request is not word aligned.");
            if (cache_resp_valid && word0_valid_n && word1_valid_n &&
                word0_valid_r && word1_valid_r && !inst_push_fire)
                $display("ASSERTION FAIL [stage_if]: fetch word buffer overflow risk.");
            if (mem_done && stale_count == 0 && rm_empty && !flush_event)
                $display("ASSERTION FAIL [stage_if]: mem_done with no matching request.");
        end
    end
    // synopsys translate_on

endmodule
