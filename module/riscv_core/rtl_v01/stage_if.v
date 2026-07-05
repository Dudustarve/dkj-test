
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
//
// Performance note:
//   - The normal aligner path consumes instruction packets from word0/word1.
//   - Fast paths are added for responses that arrive when word0 is empty and
//     half_sel=0:
//       * direct32_fire: low halfword marks a 32-bit instruction. The complete
//         word is pushed to fetch_queue immediately and is not written to word0.
//       * direct16lo_fire: low halfword is a C instruction. The low C packet is
//         pushed immediately, while the returned word is kept in word0 and
//         half_sel advances to the high halfword for the next packet.
//     These restore same-cycle response-to-fetch_queue behavior for both IM and
//     common IMC low-half C cases.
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
    input  wire               fq_push_two_ready,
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
    // Optional second push packet output.  It is used only for conservative
    // C+C dual-push cases where the first C instruction cannot redirect.
    output reg                fq_push1_valid,
    output reg  [`InstAddrBus] fq_push1_pc,
    output reg  [   `InstBus] fq_push1_inst,
    output reg                fq_push1_is_compressed,
    output reg                fq_push1_pred_en,
    output reg                fq_push1_pred_taken,
    output reg  [`PredTargetBus] fq_push1_pred_target,
    output reg                fq_push1_ret_site_hit,
    output reg  [`PredIndexBus] fq_push1_pred_index,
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

    // Conservative control-flow detector for 16-bit compressed instructions.
    // Used only to decide whether it is safe to push the following high-half C
    // instruction in the same cycle.  If the first C can redirect control flow,
    // we do NOT dual-push the fall-through packet.
    function is_c_control;
        input [15:0] cinst;
        begin
            is_c_control = 1'b0;

            case (cinst[1:0])
                2'b01: begin
                    case (cinst[15:13])
                        3'b001, // c.jal, RV32C
                        3'b101, // c.j
                        3'b110, // c.beqz
                        3'b111: // c.bnez
                            is_c_control = 1'b1;
                        default: begin
                        end
                    endcase
                end

                2'b10: begin
                    // c.jr/c.jalr/c.ebreak have quadrant=2, funct3=100, rs2=0.
                    // c.mv/c.add with rs2!=0 are not treated as control flow.
                    if ((cinst[15:13] == 3'b100) && (cinst[6:2] == 5'b00000))
                        is_c_control = 1'b1;
                end

                default: begin
                end
            endcase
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

    // Buffered C+C dual-push path.  This is deliberately conservative:
    // only push the high-half C together with the low-half C when the low-half
    // C cannot redirect control flow.  The second packet carries no prediction
    // metadata because there is only one BTB lookup port.
    wire word0_low_is_c = word0_valid_r && !half_sel_r && (word0_data_r[1:0] != 2'b11);
    wire word0_high_is_c = word0_valid_r && !half_sel_r && (word0_data_r[17:16] != 2'b11);
    wire word0_low_c_noncontrol = !is_c_control(word0_data_r[15:0]);
    wire word0_high_c_noncontrol = !is_c_control(word0_data_r[31:16]);

    // Step3 safety rule:
    // Do not dual-push when the HIGH-half C instruction is a control-flow
    // instruction either.  The second packet has no BTB metadata because this
    // IF stage has only one predictor lookup port.  If the high-half C is a
    // branch/jump/return/ebreak and we push it as packet1 with pred_en=0, it
    // will redirect in ID and flush the frontend, which was observed to erase
    // the benefit of dual push.
    wire dual_cc_fire =
        word0_low_is_c &&
        word0_high_is_c &&
        word0_low_c_noncontrol &&
        word0_high_c_noncontrol &&
        fq_push_two_ready &&
        !external_flush_event;

    // Normal buffered packet push path.  It is suppressed when the conservative
    // buffered C+C dual-push path consumes the whole word in this cycle.
    wire buf_push_fire = inst_packet_valid && fq_push_ready && !external_flush_event && !dual_cc_fire;

    // A response that matches the current request stream before considering
    // an IF-predicted redirect generated in this cycle.
    wire cache_resp_match_no_flush =
        mem_done && (stale_count == {STALE_W{1'b0}}) && !rm_empty &&
        (rm_head_epoch == fetch_epoch_r);

    wire cache_resp_base =
        cache_resp_match_no_flush && !external_flush_event;

    // Fast path for aligned 32-bit instructions. This is intentionally limited
    // to the safe low-half 32-bit case. C packets and high-half 32-bit packets
    // still use the normal word-buffer aligner path.
    wire direct32_fire =
        cache_resp_base &&
        !word0_valid_r &&
        !half_sel_r &&
        fq_push_ready &&
        (mem_data_i[1:0] == 2'b11);

    wire resp_low_is_c = (mem_data_i[1:0] != 2'b11);
    wire resp_high_is_c = (mem_data_i[17:16] != 2'b11);
    wire resp_low_c_noncontrol = !is_c_control(mem_data_i[15:0]);
    wire resp_high_c_noncontrol = !is_c_control(mem_data_i[31:16]);

    // Response C+C dual-push path.  If the returned word contains two C
    // instructions and neither C instruction is a control-flow instruction,
    // push both packets in the same cycle and consume the whole word.  If the
    // high-half C is control-flow, fall back to direct16lo so that it will be
    // pushed later through the normal predictor lookup path.
    wire direct16cc_fire =
        cache_resp_base &&
        !word0_valid_r &&
        !half_sel_r &&
        fq_push_two_ready &&
        resp_low_is_c &&
        resp_high_is_c &&
        resp_low_c_noncontrol &&
        resp_high_c_noncontrol;

    // Fast path for a low-half compressed instruction. Unlike direct32, this
    // still keeps the returned word in word0 because the high halfword has not
    // been consumed yet. The next packet will start at rm_head_pc + 2.  It is
    // suppressed when direct16cc_fire consumes both halves in the same cycle.
    wire direct16lo_fire =
        cache_resp_base &&
        !word0_valid_r &&
        !half_sel_r &&
        fq_push_ready &&
        resp_low_is_c &&
        !direct16cc_fire;

    // Fast path for a 32-bit instruction that starts at the high halfword of
    // word0. When the next word response arrives in this cycle, assemble the
    // instruction immediately instead of first writing word1 and waiting one
    // more cycle for the normal aligner path.
    wire direct32hi_fire =
        cache_resp_base &&
        word0_valid_r &&
        half_sel_r &&
        !inst_is_compressed &&
        !word1_valid_r &&
        fq_push_ready &&
        (rm_head_pc == (word0_pc_r + 32'd4));

    wire dual_push_fire = dual_cc_fire || direct16cc_fire;
    wire inst_push_fire = buf_push_fire || dual_cc_fire || direct32_fire || direct16lo_fire || direct16cc_fire || direct32hi_fire;
    // Conservative C+C dual-push is only allowed when the first C cannot
    // redirect, so it must not trigger a BTB predicted redirect.
    wire pred_redirect_fire = inst_push_fire && !dual_push_fire && bp_ret_en && bp_taken;
    wire flush_event = external_flush_event || pred_redirect_fire;

    wire [STALE_W-1:0] rm_cnt_ext = {{(STALE_W-RM_CNT_W){1'b0}}, rm_cnt};
    wire flush_stale_drain_this_cycle =
        mem_done && ((stale_count != {STALE_W{1'b0}}) ||
                     (rm_cnt != {RM_CNT_W{1'b0}}));

    // Valid response used by the normal non-flush update path. If this same
    // cycle generates a predicted redirect, the sequential flush branch will
    // clear metadata and account for the returned response as drained stale.
    wire cache_resp_valid = cache_resp_base && !pred_redirect_fire;

    // Direct fast paths either consume the response immediately or store it via
    // a special next-state path. None of them should also take the generic
    // response-to-buffer path.
    wire cache_resp_to_buffer =
        cache_resp_valid && !direct32_fire && !direct16lo_fire && !direct16cc_fire && !direct32hi_fire;

    wire [STALE_W-1:0] rm_cnt_budget = {{(STALE_W-RM_CNT_W){1'b0}}, rm_cnt};
    wire [STALE_W-1:0] word_cnt_budget = {{(STALE_W-2){1'b0}}, word_valid_count};

    wire buf_push_releases_word =
        buf_push_fire && !(inst_is_compressed && !half_sel_r);
    wire direct32_releases_budget = direct32_fire;
    // direct32hi pops one request metadata entry and keeps one live word0 entry,
    // so total buffered occupancy decreases by one.
    wire direct32hi_releases_budget = direct32hi_fire;
    wire direct16cc_releases_budget = direct16cc_fire;
    wire dual_cc_releases_budget = dual_cc_fire;
    // direct16lo is net-neutral for this budget: it pops one request metadata
    // entry but creates one live word0 entry, so it is intentionally not counted
    // as releasing capacity.

    wire [STALE_W-1:0] release_budget =
        {{(STALE_W-1){1'b0}}, buf_push_releases_word} +
        {{(STALE_W-1){1'b0}}, direct32_releases_budget} +
        {{(STALE_W-1){1'b0}}, direct32hi_releases_budget} +
        {{(STALE_W-1){1'b0}}, direct16cc_releases_budget} +
        {{(STALE_W-1){1'b0}}, dual_cc_releases_budget};

    wire [STALE_W-1:0] budget_after_consume =
        rm_cnt_budget + word_cnt_budget - release_budget;

    wire issue_buffer_budget_ok = (budget_after_consume < 2);

    wire issue_ok =
        !rst && !external_flush_event && !pred_redirect_fire && !fetch_block &&
        !mem_busy && !rm_full && issue_buffer_budget_ok;

    wire issue_fire = issue_ok;

`ifdef SIM_PERF
    reg [63:0] perf_cycle;
    reg [63:0] perf_issue_fire;
    reg [63:0] perf_inst_push;
    reg [63:0] perf_buf_push;
    reg [63:0] perf_direct32_fire;
    reg [63:0] perf_direct16lo_fire;
    reg [63:0] perf_direct16cc_fire;
    reg [63:0] perf_dual_cc_fire;
    reg [63:0] perf_direct32hi_fire;
    reg [63:0] perf_mem_done;
    reg [63:0] perf_cache_resp_valid;
    reg [63:0] perf_cache_resp_to_buffer;
    reg [63:0] perf_stale_resp;
    reg [63:0] perf_budget_block;
    reg [63:0] perf_mem_busy_block;
    reg [63:0] perf_rm_full_block;
    reg [63:0] perf_fq_full_block;
    reg [63:0] perf_cross_word_wait;
    reg [63:0] perf_wait_response;
    reg [63:0] perf_pred_redirect;
    reg [63:0] perf_external_flush;
    reg [63:0] perf_direct_32_opportunity;
    reg [63:0] perf_direct_16lo_opportunity;
    reg [63:0] perf_direct_16cc_opportunity;
    reg [63:0] perf_dual_cc_opportunity;
    reg [63:0] perf_direct_32hi_opportunity;
    reg [63:0] perf_resp_drop_pred_flush;
    reg [63:0] perf_resp_drop_ext_flush;

    wire sim_budget_block =
        !rst &&
        !external_flush_event &&
        !pred_redirect_fire &&
        !fetch_block &&
        !mem_busy &&
        !rm_full &&
        !issue_buffer_budget_ok;

    wire sim_mem_busy_block =
        !rst &&
        !external_flush_event &&
        !pred_redirect_fire &&
        !fetch_block &&
        mem_busy;

    wire sim_rm_full_block =
        !rst &&
        !external_flush_event &&
        !pred_redirect_fire &&
        !fetch_block &&
        !mem_busy &&
        rm_full;

    wire sim_fq_full_block =
        !rst &&
        !external_flush_event &&
        ((inst_packet_valid && !fq_push_ready) ||
         (cache_resp_base && !word0_valid_r && !half_sel_r && !fq_push_ready) ||
         (cache_resp_base && word0_valid_r && half_sel_r && !inst_is_compressed &&
          !word1_valid_r && !fq_push_ready));

    wire sim_cross_word_wait =
        !rst &&
        inst_need_next_word &&
        !word1_valid_r &&
        !external_flush_event;

    wire sim_wait_response =
        !rst &&
        !word0_valid_r &&
        !rm_empty &&
        !external_flush_event;

    wire sim_direct_32_opportunity =
        cache_resp_base &&
        !word0_valid_r &&
        !half_sel_r &&
        fq_push_ready &&
        (mem_data_i[1:0] == 2'b11);

    wire sim_direct_16cc_opportunity =
        cache_resp_base &&
        !word0_valid_r &&
        !half_sel_r &&
        fq_push_two_ready &&
        resp_low_is_c &&
        resp_high_is_c &&
        resp_low_c_noncontrol &&
        resp_high_c_noncontrol;

    wire sim_direct_16lo_opportunity =
        cache_resp_base &&
        !word0_valid_r &&
        !half_sel_r &&
        fq_push_ready &&
        resp_low_is_c &&
        !direct16cc_fire;

    wire sim_dual_cc_opportunity =
        word0_low_is_c &&
        word0_high_is_c &&
        word0_low_c_noncontrol &&
        word0_high_c_noncontrol &&
        fq_push_two_ready &&
        !external_flush_event;

    wire sim_direct_32hi_opportunity =
        cache_resp_base &&
        word0_valid_r &&
        half_sel_r &&
        !inst_is_compressed &&
        !word1_valid_r &&
        fq_push_ready &&
        (rm_head_pc == (word0_pc_r + 32'd4));

    // Response matched current epoch but is thrown away by a predicted redirect
    // generated by a buffered packet in the same cycle. Direct32 is not counted
    // as dropped because that response is actually pushed to fetch_queue.
    wire sim_direct16cc_high_ctrl_block =
        cache_resp_base &&
        !word0_valid_r &&
        !half_sel_r &&
        fq_push_two_ready &&
        resp_low_is_c &&
        resp_high_is_c &&
        resp_low_c_noncontrol &&
        !resp_high_c_noncontrol;

    wire sim_dual_cc_high_ctrl_block =
        word0_low_is_c &&
        word0_high_is_c &&
        word0_low_c_noncontrol &&
        !word0_high_c_noncontrol &&
        fq_push_two_ready &&
        !external_flush_event;

    wire sim_resp_drop_pred_flush =
        cache_resp_match_no_flush &&
        !external_flush_event &&
        pred_redirect_fire &&
        !direct32_fire &&
        !direct16lo_fire &&
        !direct16cc_fire &&
        !direct32hi_fire;

    wire sim_resp_drop_ext_flush =
        cache_resp_match_no_flush && external_flush_event;

    always @(posedge clk) begin
        if (rst) begin
            perf_cycle                <= 64'd0;
            perf_issue_fire           <= 64'd0;
            perf_inst_push            <= 64'd0;
            perf_buf_push             <= 64'd0;
            perf_direct32_fire        <= 64'd0;
            perf_direct16lo_fire      <= 64'd0;
            perf_direct16cc_fire      <= 64'd0;
            perf_dual_cc_fire         <= 64'd0;
            perf_direct32hi_fire      <= 64'd0;
            perf_mem_done             <= 64'd0;
            perf_cache_resp_valid     <= 64'd0;
            perf_cache_resp_to_buffer <= 64'd0;
            perf_stale_resp           <= 64'd0;
            perf_budget_block         <= 64'd0;
            perf_mem_busy_block       <= 64'd0;
            perf_rm_full_block        <= 64'd0;
            perf_fq_full_block        <= 64'd0;
            perf_cross_word_wait      <= 64'd0;
            perf_wait_response        <= 64'd0;
            perf_pred_redirect        <= 64'd0;
            perf_external_flush       <= 64'd0;
            perf_direct_32_opportunity <= 64'd0;
            perf_direct_16lo_opportunity <= 64'd0;
            perf_direct_16cc_opportunity <= 64'd0;
            perf_dual_cc_opportunity <= 64'd0;
            perf_direct_32hi_opportunity <= 64'd0;
            perf_resp_drop_pred_flush <= 64'd0;
            perf_resp_drop_ext_flush  <= 64'd0;
        end else begin
            perf_cycle <= perf_cycle + 64'd1;

            if (issue_fire)
                perf_issue_fire <= perf_issue_fire + 64'd1;

            if (inst_push_fire)
                perf_inst_push <= perf_inst_push + 64'd1;

            if (buf_push_fire)
                perf_buf_push <= perf_buf_push + 64'd1;

            if (direct32_fire)
                perf_direct32_fire <= perf_direct32_fire + 64'd1;

            if (direct16lo_fire)
                perf_direct16lo_fire <= perf_direct16lo_fire + 64'd1;

            if (direct16cc_fire)
                perf_direct16cc_fire <= perf_direct16cc_fire + 64'd1;

            if (dual_cc_fire)
                perf_dual_cc_fire <= perf_dual_cc_fire + 64'd1;

            if (direct32hi_fire)
                perf_direct32hi_fire <= perf_direct32hi_fire + 64'd1;

            if (mem_done)
                perf_mem_done <= perf_mem_done + 64'd1;

            if (cache_resp_valid)
                perf_cache_resp_valid <= perf_cache_resp_valid + 64'd1;

            if (cache_resp_to_buffer)
                perf_cache_resp_to_buffer <= perf_cache_resp_to_buffer + 64'd1;

            if (mem_done && stale_count != {STALE_W{1'b0}})
                perf_stale_resp <= perf_stale_resp + 64'd1;

            if (sim_budget_block)
                perf_budget_block <= perf_budget_block + 64'd1;

            if (sim_mem_busy_block)
                perf_mem_busy_block <= perf_mem_busy_block + 64'd1;

            if (sim_rm_full_block)
                perf_rm_full_block <= perf_rm_full_block + 64'd1;

            if (sim_fq_full_block)
                perf_fq_full_block <= perf_fq_full_block + 64'd1;

            if (sim_cross_word_wait)
                perf_cross_word_wait <= perf_cross_word_wait + 64'd1;

            if (sim_wait_response)
                perf_wait_response <= perf_wait_response + 64'd1;

            if (pred_redirect_fire)
                perf_pred_redirect <= perf_pred_redirect + 64'd1;

            if (external_flush_event)
                perf_external_flush <= perf_external_flush + 64'd1;

            if (sim_direct_32_opportunity)
                perf_direct_32_opportunity <= perf_direct_32_opportunity + 64'd1;

            if (sim_direct_16lo_opportunity)
                perf_direct_16lo_opportunity <= perf_direct_16lo_opportunity + 64'd1;

            if (sim_direct_16cc_opportunity)
                perf_direct_16cc_opportunity <= perf_direct_16cc_opportunity + 64'd1;

            if (sim_dual_cc_opportunity)
                perf_dual_cc_opportunity <= perf_dual_cc_opportunity + 64'd1;

            if (sim_direct_32hi_opportunity)
                perf_direct_32hi_opportunity <= perf_direct_32hi_opportunity + 64'd1;

            if (sim_resp_drop_pred_flush)
                perf_resp_drop_pred_flush <= perf_resp_drop_pred_flush + 64'd1;

            if (sim_resp_drop_ext_flush)
                perf_resp_drop_ext_flush <= perf_resp_drop_ext_flush + 64'd1;
        end
    end

    task perf_dump;
    begin
        $display("========== STAGE_IF PERF ==========");
        $display("cycle                  = %0d", perf_cycle);
        $display("issue_fire             = %0d", perf_issue_fire);
        $display("inst_push              = %0d", perf_inst_push);
        $display("buf_push               = %0d", perf_buf_push);
        $display("direct32_fire          = %0d", perf_direct32_fire);
        $display("direct16lo_fire        = %0d", perf_direct16lo_fire);
        $display("direct16cc_fire        = %0d", perf_direct16cc_fire);
        $display("dual_cc_fire           = %0d", perf_dual_cc_fire);
        $display("direct32hi_fire        = %0d", perf_direct32hi_fire);
        $display("mem_done               = %0d", perf_mem_done);
        $display("cache_resp_valid       = %0d", perf_cache_resp_valid);
        $display("cache_resp_to_buffer   = %0d", perf_cache_resp_to_buffer);
        $display("stale_resp             = %0d", perf_stale_resp);
        $display("budget_block           = %0d", perf_budget_block);
        $display("mem_busy_block         = %0d", perf_mem_busy_block);
        $display("rm_full_block          = %0d", perf_rm_full_block);
        $display("fq_full_block          = %0d", perf_fq_full_block);
        $display("cross_word_wait        = %0d", perf_cross_word_wait);
        $display("wait_response          = %0d", perf_wait_response);
        $display("pred_redirect          = %0d", perf_pred_redirect);
        $display("external_flush         = %0d", perf_external_flush);
        $display("direct_32_opportunity  = %0d", perf_direct_32_opportunity);
        $display("direct_16lo_opportunity= %0d", perf_direct_16lo_opportunity);
        $display("direct_16cc_opportunity= %0d", perf_direct_16cc_opportunity);
        $display("dual_cc_opportunity    = %0d", perf_dual_cc_opportunity);
        $display("direct_32hi_opportunity= %0d", perf_direct_32hi_opportunity);
        $display("resp_drop_pred_flush   = %0d", perf_resp_drop_pred_flush);
        $display("resp_drop_ext_flush    = %0d", perf_resp_drop_ext_flush);
        $display("===================================");
    end
    endtask
`endif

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

        if (buf_push_fire) begin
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

        if (dual_cc_fire) begin
            // Push both low-half C and high-half C from word0.  The whole
            // current word is consumed, so advance to word1 if present.
            word0_valid_n = word1_valid_r;
            word0_pc_n = word1_pc_r;
            word0_data_n = word1_data_r;
            word1_valid_n = 1'b0;
            half_sel_n = 1'b0;
            frontend_next_inst_pc_n = word0_pc_r + 32'd4;
        end

        if (direct32_fire) begin
            // The response is consumed directly and does not enter word0.
            frontend_next_inst_pc_n = rm_head_pc + 32'd4;
        end

        if (direct16cc_fire) begin
            // The response contains two safe fall-through C instructions.
            // Both are pushed now, and the whole returned word is consumed.
            frontend_next_inst_pc_n = rm_head_pc + 32'd4;
        end

        if (direct16lo_fire) begin
            // Push low-half C immediately, but keep the word because the high
            // halfword is still the next instruction halfword to be consumed.
            word0_valid_n = 1'b1;
            word0_pc_n = rm_head_pc;
            word0_data_n = mem_data_i;
            word1_valid_n = 1'b0;
            half_sel_n = 1'b1;
            frontend_next_inst_pc_n = rm_head_pc + 32'd2;
        end

        if (direct32hi_fire) begin
            // Push {new_word[15:0], old_word[31:16]} immediately. The new word
            // becomes current, with its low halfword already consumed.
            word0_valid_n = 1'b1;
            word0_pc_n = rm_head_pc;
            word0_data_n = mem_data_i;
            word1_valid_n = 1'b0;
            half_sel_n = 1'b1;
            frontend_next_inst_pc_n = rm_head_pc + 32'd2;
        end

        if (cache_resp_to_buffer) begin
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
        fq_push1_valid = 1'b0;
        fq_push1_pc = 32'b0;
        fq_push1_inst = 32'b0;
        fq_push1_is_compressed = 1'b0;
        fq_push1_pred_en = 1'b0;
        fq_push1_pred_taken = 1'b0;
        fq_push1_pred_target = 32'b0;
        fq_push1_ret_site_hit = 1'b0;
        fq_push1_pred_index = 5'b0;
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

            if (inst_push_fire) begin
                bp_fetch_en = dual_push_fire ? 1'b0 : 1'b1;
                bp_fetch_pc = direct32hi_fire ? inst_pc :
                              ((direct32_fire || direct16lo_fire || direct16cc_fire) ? rm_head_pc : inst_pc);

                fq_push_valid = 1'b1;
                fq_push_pc = direct32hi_fire ? inst_pc :
                             ((direct32_fire || direct16lo_fire || direct16cc_fire) ? rm_head_pc : inst_pc);
                fq_push_inst = direct32hi_fire ? {mem_data_i[15:0], word0_data_r[31:16]} :
                               (direct32_fire ? mem_data_i :
                               ((direct16lo_fire || direct16cc_fire) ? {16'b0, mem_data_i[15:0]} : inst_raw));
                fq_push_is_compressed = (direct16lo_fire || direct16cc_fire) ? 1'b1 :
                                        ((direct32_fire || direct32hi_fire) ? 1'b0 : inst_is_compressed);
                fq_push_pred_en = dual_push_fire ? 1'b0 : bp_ret_en;
                fq_push_pred_taken = dual_push_fire ? 1'b0 : bp_taken;
                fq_push_pred_target = dual_push_fire ? 32'b0 : bp_ret_pc;
                fq_push_ret_site_hit = dual_push_fire ? 1'b0 : bp_ret_site_hit;
                fq_push_pred_index = dual_push_fire ? 5'b0 : bp_ret_index;

                if (direct16cc_fire || dual_cc_fire) begin
                    fq_push1_valid = 1'b1;
                    fq_push1_pc = (direct16cc_fire ? rm_head_pc : word0_pc_r) + 32'd2;
                    fq_push1_inst = direct16cc_fire ? {16'b0, mem_data_i[31:16]}
                                                    : {16'b0, word0_data_r[31:16]};
                    fq_push1_is_compressed = 1'b1;
                    fq_push1_pred_en = 1'b0;
                    fq_push1_pred_taken = 1'b0;
                    fq_push1_pred_target = 32'b0;
                    fq_push1_ret_site_hit = 1'b0;
                    fq_push1_pred_index = 5'b0;
                end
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
            if (cache_resp_to_buffer && word0_valid_n && word1_valid_n &&
                word0_valid_r && word1_valid_r && !buf_push_fire)
                $display("ASSERTION FAIL [stage_if]: fetch word buffer overflow risk.");
            if (mem_done && stale_count == 0 && rm_empty && !flush_event)
                $display("ASSERTION FAIL [stage_if]: mem_done with no matching request.");
            if (fq_push1_valid) begin
                if (!fq_push_valid)
                    $display("ASSERTION FAIL [stage_if]: push1 without push0.");
                if (!fq_push_is_compressed || !fq_push1_is_compressed)
                    $display("ASSERTION FAIL [stage_if]: dual push must be C+C, pc0=%h pc1=%h inst0=%h inst1=%h",
                             fq_push_pc, fq_push1_pc, fq_push_inst, fq_push1_inst);
                if (fq_push1_pc != fq_push_pc + 32'd2)
                    $display("ASSERTION FAIL [stage_if]: dual push PC order error, pc0=%h pc1=%h",
                             fq_push_pc, fq_push1_pc);
                if (fq_push_inst[31:16] != 16'b0 || fq_push1_inst[31:16] != 16'b0)
                    $display("ASSERTION FAIL [stage_if]: dual pushed C raw high16 must be zero, inst0=%h inst1=%h",
                             fq_push_inst, fq_push1_inst);
            end
        end
    end
    // synopsys translate_on

endmodule
