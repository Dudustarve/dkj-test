`include "defines.v"

// =============================================================================
// Module: stage_if  (Pipelined issue-driven IF stage)
//
// Function:
//   Issue icache read requests and buffer responses for fetch_queue delivery.
//
// Design idea:
//   Decouple request issue from response consumption with two small FIFOs:
//     1) req-meta FIFO   — tracks PC + branch-predictor metadata per issue
//     2) resp-buf FIFO   — absorbs cache responses that cannot be immediately
//                          pushed into fetch_queue
//   PC advances on the *issue* side (if_issue_fire_o / if_issue_next_pc_o),
//   not on the response/push side.  This lets the synchronous-SRAM icache
//   sustain 1 inst/cycle steady-state hit bandwidth.
//
//   On redirect / mem_new_exc_flush the current-path FIFOs are flushed and
//   any in-flight (accepted but not yet returned) requests are counted into
//   a stale_count.  Returning stale responses simply decrement the counter
//   and are never pushed into fetch_queue.
//
// Responsibility:
//   - Drive icache request port (mem_re / mem_addr_o)
//   - Drive branch-predictor fetch port (bp_fetch_en / bp_fetch_pc)
//   - Capture predictor metadata at issue time (never resample later)
//   - Output if_issue_fire_o / if_issue_next_pc_o for reg_pc advance
//   - Push completed fetch bundles to fetch_queue via fq_push_* interface
//   - Provide if_pending_valid_o / if_pending_pc_o for downstream stall info
//   - stallreq output for PMU compatibility
// =============================================================================

module stage_if #(
    parameter REQ_META_DEPTH = 4,   // request metadata FIFO depth
    parameter RESP_BUF_DEPTH = 2    // response buffer FIFO depth
) (
    input  wire               clk,
    input  wire               rst,
    // Current PC from reg_pc
    input  wire [`MemAddrBus] pc_i,
    // ICache response
    input  wire [    `RegBus] mem_data_i,
    input  wire               mem_busy,     // icache busy (cannot accept request)
    input  wire               mem_done,     // icache response valid pulse
    // Branch predictor results (available same cycle as bp_fetch_en)
    input  wire               bp_ret_en,
    input  wire               bp_taken,
    input  wire [`InstAddrBus] bp_ret_pc,
    input  wire               bp_ret_site_hit,
    input  wire [`PredIndexBus] bp_ret_index,
    // Redirect / flush control
    input  wire               redirect_valid,
    input  wire [`MemAddrBus] redirect_pc, // target PC is consumed by reg_pc; IF uses redirect_valid for flush only
    input  wire               fetch_block,      // front_end_hold
    input  wire               fq_push_ready,    // fetch_queue can accept
    input  wire               mem_new_exc_flush, // MEM-stage exception flush

    // ICache request outputs
    output reg                mem_re,
    output reg  [`MemAddrBus] mem_addr_o,
    // Fetch-queue push outputs
    output reg                fq_push_valid,
    output reg  [`InstAddrBus] fq_push_pc,
    output reg  [   `InstBus] fq_push_inst,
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
    // Issue-side outputs for reg_pc advance
    output wire               if_issue_fire_o,
    output wire [`InstAddrBus] if_issue_next_pc_o,
    // Legacy stallreq (for PMU)
    output reg                stallreq
);

    // =====================================================================
    //  FIFO pointer math helpers
    // =====================================================================
    localparam RM_PTR_W = (REQ_META_DEPTH <= 1) ? 1 : $clog2(REQ_META_DEPTH);
    localparam RM_CNT_W = RM_PTR_W + 1;
    localparam RB_PTR_W = (RESP_BUF_DEPTH <= 1) ? 1 : $clog2(RESP_BUF_DEPTH);
    localparam RB_CNT_W = RB_PTR_W + 1;

    // Increment pointer with wrap
    function [RM_PTR_W-1:0] rm_inc;
        input [RM_PTR_W-1:0] p;
        rm_inc = (p == REQ_META_DEPTH - 1) ? {RM_PTR_W{1'b0}} : (p + 1'b1);
    endfunction
    function [RB_PTR_W-1:0] rb_inc;
        input [RB_PTR_W-1:0] p;
        rb_inc = (p == RESP_BUF_DEPTH - 1) ? {RB_PTR_W{1'b0}} : (p + 1'b1);
    endfunction

    // =====================================================================
    //  Request-metadata FIFO storage
    //  Each entry: {pc, pred_en, pred_taken, pred_target, ret_site_hit, pred_index}
    // =====================================================================
    reg [`InstAddrBus]     rm_pc          [0:REQ_META_DEPTH-1];
    reg                    rm_pred_en     [0:REQ_META_DEPTH-1];
    reg                    rm_pred_taken  [0:REQ_META_DEPTH-1];
    reg [`PredTargetBus]   rm_pred_target [0:REQ_META_DEPTH-1];
    reg                    rm_ret_site_hit[0:REQ_META_DEPTH-1];
    reg [`PredIndexBus]    rm_pred_index  [0:REQ_META_DEPTH-1];
    reg [RM_PTR_W-1:0]    rm_wr_ptr;
    reg [RM_PTR_W-1:0]    rm_rd_ptr;
    reg [RM_CNT_W-1:0]    rm_cnt;

    wire rm_empty = (rm_cnt == {RM_CNT_W{1'b0}});
    wire rm_full  = (rm_cnt == REQ_META_DEPTH[RM_CNT_W-1:0]);

    // =====================================================================
    //  Response buffer FIFO storage
    //  Each entry: {pc, inst, pred_en, pred_taken, pred_target, ret_site_hit, pred_index}
    // =====================================================================
    reg [`InstAddrBus]     rb_pc          [0:RESP_BUF_DEPTH-1];
    reg [`InstBus]         rb_inst        [0:RESP_BUF_DEPTH-1];
    reg                    rb_pred_en     [0:RESP_BUF_DEPTH-1];
    reg                    rb_pred_taken  [0:RESP_BUF_DEPTH-1];
    reg [`PredTargetBus]   rb_pred_target [0:RESP_BUF_DEPTH-1];
    reg                    rb_ret_site_hit[0:RESP_BUF_DEPTH-1];
    reg [`PredIndexBus]    rb_pred_index  [0:RESP_BUF_DEPTH-1];
    reg [RB_PTR_W-1:0]    rb_wr_ptr;
    reg [RB_PTR_W-1:0]    rb_rd_ptr;
    reg [RB_CNT_W-1:0]    rb_cnt;

    wire rb_empty = (rb_cnt == {RB_CNT_W{1'b0}});
    wire rb_full  = (rb_cnt == RESP_BUF_DEPTH[RB_CNT_W-1:0]);

    // =====================================================================
    //  Stale response counter
    //  After redirect/flush, counts how many in-flight (issued but not yet
    //  returned) cache responses must be silently discarded.
    // =====================================================================
    localparam STALE_W = RM_CNT_W + 1; // worst case: rm_cnt + rb draining
    reg [STALE_W-1:0] stale_count;

    // =====================================================================
    //  Flush event
    // =====================================================================
    wire flush_event = redirect_valid || mem_new_exc_flush;

    // =====================================================================
    //  Issue logic (combinational outputs)
    // =====================================================================
    // issue_fire: we send a new icache read request this cycle.
    // Conditions (all must hold):
    //   !rst, !flush_event, !fetch_block
    //   icache can accept (!mem_busy)
    //   rm FIFO has space
    //   response metadata budget must hold: rm_cnt + rb_cnt < RESP_BUF_DEPTH
    //   This invariant guarantees that even if fq suddenly stops draining,
    //   all in-flight responses can still be buffered without rb overflow.
    wire [STALE_W-1:0] rm_cnt_budget = {{(STALE_W-RM_CNT_W){1'b0}}, rm_cnt};
    wire [STALE_W-1:0] rb_cnt_budget = {{(STALE_W-RB_CNT_W){1'b0}}, rb_cnt};
    wire [STALE_W-1:0] resp_depth_budget = RESP_BUF_DEPTH[STALE_W-1:0];
    wire issue_resp_budget_ok = (rm_cnt_budget + rb_cnt_budget) < resp_depth_budget;

    wire issue_ok = !rst && !flush_event && !fetch_block && !mem_busy
                    && !rm_full
                    && issue_resp_budget_ok
                    && (rb_cnt < RESP_BUF_DEPTH[RB_CNT_W-1:0]);

    wire issue_fire = issue_ok;

    // Next PC after this issue
    wire [`InstAddrBus] issue_next_pc = (bp_ret_en && bp_taken)
                                        ? bp_ret_pc
                                        : (pc_i + 32'd4);

    assign if_issue_fire_o    = issue_fire;
    assign if_issue_next_pc_o = issue_next_pc;

    // =====================================================================
    //  Response-side head entry (from resp buffer)
    // =====================================================================
    wire rb_head_valid = !rb_empty;

    // =====================================================================
    //  Response delivery to fetch_queue
    //  Priority:
    //    1) Drain resp buffer head
    //    2) Direct-push from cache done (if resp buffer is empty)
    // =====================================================================
    // Does cache deliver a good (non-stale) response this cycle?
    wire cache_resp_valid = mem_done && (stale_count == {STALE_W{1'b0}}) && !rm_empty;

    // Head entry of req-meta FIFO (available when rm_empty=0 and cache_resp is non-stale)
    wire [`InstAddrBus]    rm_head_pc          = rm_pc[rm_rd_ptr];
    wire                   rm_head_pred_en     = rm_pred_en[rm_rd_ptr];
    wire                   rm_head_pred_taken  = rm_pred_taken[rm_rd_ptr];
    wire [`PredTargetBus]  rm_head_pred_target = rm_pred_target[rm_rd_ptr];
    wire                   rm_head_ret_site    = rm_ret_site_hit[rm_rd_ptr];
    wire [`PredIndexBus]   rm_head_pred_idx    = rm_pred_index[rm_rd_ptr];

    // Pop from resp buffer
    wire rb_pop_fire = rb_head_valid && fq_push_ready && !flush_event;

    // Direct push from cache (bypass resp buffer when buffer is empty)
    wire direct_push_fire = cache_resp_valid && rb_empty && fq_push_ready && !flush_event;

    // If cache response comes but we cannot direct-push, buffer it
    wire cache_resp_to_buffer = cache_resp_valid && !direct_push_fire && !flush_event;

    // Flush stale counter update:
    //   stale_count_next = stale_count + rm_cnt - stale_drain_this_cycle
    wire [STALE_W-1:0] rm_cnt_ext = {{(STALE_W-RM_CNT_W){1'b0}}, rm_cnt};
    wire flush_stale_drain_this_cycle = mem_done
                                        && ((stale_count != {STALE_W{1'b0}})
                                            || (rm_cnt != {RM_CNT_W{1'b0}}));

    // =====================================================================
    //  Combinational outputs
    // =====================================================================
    always @(*) begin
        // --- Defaults ---
        mem_re     = 1'b0;
        mem_addr_o = 32'b0;
        fq_push_valid      = 1'b0;
        fq_push_pc         = 32'b0;
        fq_push_inst       = 32'b0;
        fq_push_pred_en    = 1'b0;
        fq_push_pred_taken = 1'b0;
        fq_push_pred_target= 32'b0;
        fq_push_ret_site_hit = 1'b0;
        fq_push_pred_index = 5'b0;
        bp_fetch_en = 1'b0;
        bp_fetch_pc = 32'b0;
        if_pending_valid_o = 1'b0;
        if_pending_pc_o    = 32'b0;
        stallreq = 1'b0;

        if (!rst) begin
            // --- Issue side ---
            if (issue_fire) begin
                mem_re     = 1'b1;
                mem_addr_o = pc_i;
                bp_fetch_en = 1'b1;
                bp_fetch_pc = pc_i;
            end

            // --- Response side: push to fetch_queue ---
            // Priority 1: drain resp buffer head
            if (rb_head_valid && !flush_event) begin
                if (fq_push_ready) begin
                    fq_push_valid       = 1'b1;
                    fq_push_pc          = rb_pc[rb_rd_ptr];
                    fq_push_inst        = rb_inst[rb_rd_ptr];
                    fq_push_pred_en     = rb_pred_en[rb_rd_ptr];
                    fq_push_pred_taken  = rb_pred_taken[rb_rd_ptr];
                    fq_push_pred_target = rb_pred_target[rb_rd_ptr];
                    fq_push_ret_site_hit= rb_ret_site_hit[rb_rd_ptr];
                    fq_push_pred_index  = rb_pred_index[rb_rd_ptr];
                end
            // Priority 2: direct push from cache done (buffer empty)
            end else if (direct_push_fire) begin
                fq_push_valid       = 1'b1;
                fq_push_pc          = rm_head_pc;
                fq_push_inst        = mem_data_i;
                fq_push_pred_en     = rm_head_pred_en;
                fq_push_pred_taken  = rm_head_pred_taken;
                fq_push_pred_target = rm_head_pred_target;
                fq_push_ret_site_hit= rm_head_ret_site;
                fq_push_pred_index  = rm_head_pred_idx;
            end

            // --- Pending info (correct-path oldest) ---
            // Priority: resp buffer head > req-meta head > empty
            if (!rb_empty) begin
                if_pending_valid_o = 1'b1;
                if_pending_pc_o    = rb_pc[rb_rd_ptr];
            end else if (!rm_empty) begin
                if_pending_valid_o = 1'b1;
                if_pending_pc_o    = rm_pc[rm_rd_ptr];
            end

            // --- stallreq: for PMU / legacy compatibility ---
            // Stall when we cannot issue AND there are outstanding requests
            if (!issue_fire && (!rm_empty || !rb_empty || stale_count != 0))
                stallreq = 1'b1;
        end
    end

    // =====================================================================
    //  Sequential logic
    // =====================================================================
    integer idx;
    always @(posedge clk) begin
        if (rst) begin
            rm_wr_ptr   <= {RM_PTR_W{1'b0}};
            rm_rd_ptr   <= {RM_PTR_W{1'b0}};
            rm_cnt      <= {RM_CNT_W{1'b0}};
            rb_wr_ptr   <= {RB_PTR_W{1'b0}};
            rb_rd_ptr   <= {RB_PTR_W{1'b0}};
            rb_cnt      <= {RB_CNT_W{1'b0}};
            stale_count <= {STALE_W{1'b0}};
        end else if (flush_event) begin
            // -----------------------------------------------------------
            //  Flush: move outstanding requests to stale_count and apply
            //  same-cycle stale drain (if mem_done also arrives)
            // -----------------------------------------------------------
            // All entries currently in rm FIFO are in-flight requests whose
            // responses have not arrived yet — add them to stale_count.
            // Also clear resp buffer (wrong-path data).
            if (flush_stale_drain_this_cycle)
                stale_count <= stale_count + rm_cnt_ext - 1'b1;
            else
                stale_count <= stale_count + rm_cnt_ext;
            rm_wr_ptr   <= {RM_PTR_W{1'b0}};
            rm_rd_ptr   <= {RM_PTR_W{1'b0}};
            rm_cnt      <= {RM_CNT_W{1'b0}};
            rb_wr_ptr   <= {RB_PTR_W{1'b0}};
            rb_rd_ptr   <= {RB_PTR_W{1'b0}};
            rb_cnt      <= {RB_CNT_W{1'b0}};
        end else begin
            // -----------------------------------------------------------
            //  Normal operation
            // -----------------------------------------------------------

            // --- Stale response drain ---
            if (mem_done && stale_count != {STALE_W{1'b0}}) begin
                stale_count <= stale_count - 1'b1;
            end

            // --- Issue: write req-meta FIFO ---
            // --- Cache response: read req-meta FIFO ---
            // Handle simultaneous push/pop of req-meta FIFO
            begin : rm_fifo_update
                reg rm_push, rm_pop;
                rm_push = issue_fire;
                rm_pop  = cache_resp_valid;  // consuming head for direct-push or buffering

                case ({rm_push, rm_pop})
                    2'b10: begin
                        rm_pc[rm_wr_ptr]           <= pc_i;
                        rm_pred_en[rm_wr_ptr]      <= bp_ret_en;
                        rm_pred_taken[rm_wr_ptr]    <= bp_taken;
                        rm_pred_target[rm_wr_ptr]   <= bp_ret_pc;
                        rm_ret_site_hit[rm_wr_ptr]  <= bp_ret_site_hit;
                        rm_pred_index[rm_wr_ptr]    <= bp_ret_index;
                        rm_wr_ptr <= rm_inc(rm_wr_ptr);
                        rm_cnt    <= rm_cnt + 1'b1;
                    end
                    2'b01: begin
                        rm_rd_ptr <= rm_inc(rm_rd_ptr);
                        rm_cnt    <= rm_cnt - 1'b1;
                    end
                    2'b11: begin
                        rm_pc[rm_wr_ptr]           <= pc_i;
                        rm_pred_en[rm_wr_ptr]      <= bp_ret_en;
                        rm_pred_taken[rm_wr_ptr]    <= bp_taken;
                        rm_pred_target[rm_wr_ptr]   <= bp_ret_pc;
                        rm_ret_site_hit[rm_wr_ptr]  <= bp_ret_site_hit;
                        rm_pred_index[rm_wr_ptr]    <= bp_ret_index;
                        rm_wr_ptr <= rm_inc(rm_wr_ptr);
                        rm_rd_ptr <= rm_inc(rm_rd_ptr);
                        // cnt unchanged
                    end
                    default: ;
                endcase
            end

            // --- Resp buffer FIFO update ---
            begin : rb_fifo_update
                reg rb_push, rb_pop;
                rb_push = cache_resp_to_buffer;
                rb_pop  = rb_pop_fire;

                case ({rb_push, rb_pop})
                    2'b10: begin
                        rb_pc[rb_wr_ptr]           <= rm_head_pc;
                        rb_inst[rb_wr_ptr]         <= mem_data_i;
                        rb_pred_en[rb_wr_ptr]      <= rm_head_pred_en;
                        rb_pred_taken[rb_wr_ptr]   <= rm_head_pred_taken;
                        rb_pred_target[rb_wr_ptr]  <= rm_head_pred_target;
                        rb_ret_site_hit[rb_wr_ptr] <= rm_head_ret_site;
                        rb_pred_index[rb_wr_ptr]   <= rm_head_pred_idx;
                        rb_wr_ptr <= rb_inc(rb_wr_ptr);
                        rb_cnt    <= rb_cnt + 1'b1;
                    end
                    2'b01: begin
                        rb_rd_ptr <= rb_inc(rb_rd_ptr);
                        rb_cnt    <= rb_cnt - 1'b1;
                    end
                    2'b11: begin
                        rb_pc[rb_wr_ptr]           <= rm_head_pc;
                        rb_inst[rb_wr_ptr]         <= mem_data_i;
                        rb_pred_en[rb_wr_ptr]      <= rm_head_pred_en;
                        rb_pred_taken[rb_wr_ptr]   <= rm_head_pred_taken;
                        rb_pred_target[rb_wr_ptr]  <= rm_head_pred_target;
                        rb_ret_site_hit[rb_wr_ptr] <= rm_head_ret_site;
                        rb_pred_index[rb_wr_ptr]   <= rm_head_pred_idx;
                        rb_wr_ptr <= rb_inc(rb_wr_ptr);
                        rb_rd_ptr <= rb_inc(rb_rd_ptr);
                        // cnt unchanged
                    end
                    default: ;
                endcase
            end
        end
    end

    // =====================================================================
    //  Assertions (simulation only)
    // =====================================================================
    // synopsys translate_off
    always @(posedge clk) begin
        if (!rst) begin
            // Stale count must never underflow.
            if (mem_done && stale_count == 0 && rm_empty && !flush_event)
                $display("ASSERTION FAIL [stage_if]: mem_done with no outstanding request and stale_count=0.");
            // rb overflow protection: response must never arrive when rb is full
            // and cannot pop in the same cycle.
            if (cache_resp_to_buffer && rb_full && !rb_pop_fire)
                $display("ASSERTION FAIL [stage_if]: resp buffer overflow risk (cache_resp_to_buffer while rb_full and no rb_pop_fire).");
            // Flush+mem_done is only legal when it can drain a stale source.
            if (flush_event && mem_done &&
                (stale_count == {STALE_W{1'b0}}) &&
                (rm_cnt == {RM_CNT_W{1'b0}}))
                $display("ASSERTION FAIL [stage_if]: flush_event+mem_done has no stale source to drain.");
        end
    end
    // synopsys translate_on

endmodule

