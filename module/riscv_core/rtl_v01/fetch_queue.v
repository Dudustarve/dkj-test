
`include "defines.v"

// =============================================================================
// Module: fetch_queue
//
// Function:
//   Front-end fetch buffer between IF and IF/ID register.
//
// Design idea:
//   Single-clock FIFO with FWFT/bypass behavior when queue is empty.
//   This version supports an optional second push packet in the same cycle.
//   Pop width remains one instruction per cycle.
//
// Important equivalence rule:
//   When push1_valid is 0, behavior matches the original single-push FIFO:
//   - empty + push + pop bypass does not change queue occupancy
//   - full + pop + push is allowed
// =============================================================================

module fetch_queue #(
    parameter integer DEPTH = 2
) (
    input  wire                clk,
    input  wire                rst,
    input  wire                flush_i,

    input  wire                push_valid,
    output wire                push_ready,
    output wire                push_two_ready,
    input  wire [`InstAddrBus] push_pc,
    input  wire [    `InstBus] push_inst,
    input  wire                push_is_compressed,
    input  wire                push_pred_en,
    input  wire                push_pred_taken,
    input  wire [`PredTargetBus] push_pred_target,
    input  wire                push_ret_site_hit,
    input  wire [`PredIndexBus] push_pred_index,

    input  wire                push1_valid,
    input  wire [`InstAddrBus] push1_pc,
    input  wire [    `InstBus] push1_inst,
    input  wire                push1_is_compressed,
    input  wire                push1_pred_en,
    input  wire                push1_pred_taken,
    input  wire [`PredTargetBus] push1_pred_target,
    input  wire                push1_ret_site_hit,
    input  wire [`PredIndexBus] push1_pred_index,

    output wire                pop_valid,
    input  wire                pop_ready,
    output wire [`InstAddrBus] pop_pc,
    output wire [    `InstBus] pop_inst,
    output wire                pop_is_compressed,
    output wire                pop_pred_en,
    output wire                pop_pred_taken,
    output wire [`PredTargetBus] pop_pred_target,
    output wire                pop_ret_site_hit,
    output wire [`PredIndexBus] pop_pred_index,

    output wire                empty_o,
    output wire                nonempty_o,
    output wire [`InstAddrBus] head_pc_o
);

    localparam integer PTR_W = (DEPTH <= 1) ? 1 : $clog2(DEPTH);
    localparam integer CNT_W = PTR_W + 1;
    localparam [CNT_W:0] DEPTH_EXT = DEPTH;
    localparam [CNT_W:0] TWO_EXT = 2;

    reg [PTR_W-1:0] rd_ptr_r;
    reg [PTR_W-1:0] wr_ptr_r;
    reg [CNT_W-1:0] cnt_r;

    reg [`InstAddrBus] q_pc [0:DEPTH-1];
    reg [    `InstBus] q_inst [0:DEPTH-1];
    reg                q_is_compressed [0:DEPTH-1];
    reg                q_pred_en [0:DEPTH-1];
    reg                q_pred_taken [0:DEPTH-1];
    reg [`PredTargetBus] q_pred_target [0:DEPTH-1];
    reg                q_ret_site_hit [0:DEPTH-1];
    reg [`PredIndexBus] q_pred_index [0:DEPTH-1];

    wire empty_w = (cnt_r == {CNT_W{1'b0}});
    wire full_w  = (cnt_r == DEPTH[CNT_W-1:0]);

    // Single push is allowed when storage is not full, or when a queued entry
    // pops in the same cycle.  If the queue is empty, push0 can also bypass to
    // pop without consuming storage when pop_ready is high.
    assign push_ready = !full_w || (pop_ready && !empty_w);

    // Two-push availability.  push0 may bypass when the queue is empty and
    // pop_ready is high, so only push1 needs storage in that case.
    wire [CNT_W:0] cnt_ext = {1'b0, cnt_r};
    wire [CNT_W:0] free_after_queued_pop =
        DEPTH_EXT - cnt_ext + {{CNT_W{1'b0}}, (pop_ready && !empty_w)};

    assign push_two_ready = empty_w ?
                            (pop_ready ? (DEPTH >= 1) : (DEPTH >= 2)) :
                            (free_after_queued_pop >= TWO_EXT);

    // FWFT/bypass: when queue is empty, push0 is visible directly at pop.
    assign pop_valid = !empty_w || push_valid;
    assign pop_pc = empty_w ? push_pc : q_pc[rd_ptr_r];
    assign pop_inst = empty_w ? push_inst : q_inst[rd_ptr_r];
    assign pop_is_compressed = empty_w ? (push_valid ? push_is_compressed : 1'b0) : q_is_compressed[rd_ptr_r];
    assign pop_pred_en = empty_w ? push_pred_en : q_pred_en[rd_ptr_r];
    assign pop_pred_taken = empty_w ? push_pred_taken : q_pred_taken[rd_ptr_r];
    assign pop_pred_target = empty_w ? push_pred_target : q_pred_target[rd_ptr_r];
    assign pop_ret_site_hit = empty_w ? push_ret_site_hit : q_ret_site_hit[rd_ptr_r];
    assign pop_pred_index = empty_w ? push_pred_index : q_pred_index[rd_ptr_r];

    assign empty_o = empty_w;
    assign nonempty_o = !empty_w;
    assign head_pc_o = empty_w ? 32'b0 : q_pc[rd_ptr_r];

    wire push0_fire = push_valid && push_ready;
    wire push1_fire = push0_fire && push1_valid && push_two_ready;
    wire pop_fire = pop_valid && pop_ready;

    function [PTR_W-1:0] ptr_inc;
        input [PTR_W-1:0] ptr_i;
        begin
            if (ptr_i == (DEPTH - 1))
                ptr_inc = {PTR_W{1'b0}};
            else
                ptr_inc = ptr_i + {{(PTR_W-1){1'b0}}, 1'b1};
        end
    endfunction

    always @(posedge clk) begin
        if (rst || flush_i) begin
            rd_ptr_r <= {PTR_W{1'b0}};
            wr_ptr_r <= {PTR_W{1'b0}};
            cnt_r <= {CNT_W{1'b0}};
        end else begin : fifo_update
            reg pop_stored;
            reg store0;
            reg store1;
            reg [PTR_W-1:0] wr1_ptr;
            reg [CNT_W-1:0] cnt_next;

            pop_stored = pop_ready && !empty_w;

            // If queue is empty and pop_ready is high, push0 is consumed through
            // the FWFT bypass and must not also be stored.
            store0 = push0_fire && !(empty_w && pop_ready);
            store1 = push1_fire;
            wr1_ptr = store0 ? ptr_inc(wr_ptr_r) : wr_ptr_r;

            if (store0) begin
                q_pc[wr_ptr_r] <= push_pc;
                q_inst[wr_ptr_r] <= push_inst;
                q_is_compressed[wr_ptr_r] <= push_is_compressed;
                q_pred_en[wr_ptr_r] <= push_pred_en;
                q_pred_taken[wr_ptr_r] <= push_pred_taken;
                q_pred_target[wr_ptr_r] <= push_pred_target;
                q_ret_site_hit[wr_ptr_r] <= push_ret_site_hit;
                q_pred_index[wr_ptr_r] <= push_pred_index;
            end

            if (store1) begin
                q_pc[wr1_ptr] <= push1_pc;
                q_inst[wr1_ptr] <= push1_inst;
                q_is_compressed[wr1_ptr] <= push1_is_compressed;
                q_pred_en[wr1_ptr] <= push1_pred_en;
                q_pred_taken[wr1_ptr] <= push1_pred_taken;
                q_pred_target[wr1_ptr] <= push1_pred_target;
                q_ret_site_hit[wr1_ptr] <= push1_ret_site_hit;
                q_pred_index[wr1_ptr] <= push1_pred_index;
            end

            if (pop_stored)
                rd_ptr_r <= ptr_inc(rd_ptr_r);

            if (store0 && store1)
                wr_ptr_r <= ptr_inc(ptr_inc(wr_ptr_r));
            else if (store0 || store1)
                wr_ptr_r <= ptr_inc(wr_ptr_r);

            cnt_next = cnt_r;
            if (pop_stored)
                cnt_next = cnt_next - {{(CNT_W-1){1'b0}}, 1'b1};
            if (store0)
                cnt_next = cnt_next + {{(CNT_W-1){1'b0}}, 1'b1};
            if (store1)
                cnt_next = cnt_next + {{(CNT_W-1){1'b0}}, 1'b1};
            cnt_r <= cnt_next;
        end
    end

    // synopsys translate_off
    always @(posedge clk) begin
        if (!rst && !flush_i) begin
            if (push1_valid && !push_valid)
                $display("ASSERTION FAIL [fetch_queue]: push1 without push0.");
            if (push1_valid && !push_two_ready)
                $display("ASSERTION FAIL [fetch_queue]: push1 asserted when push_two_ready is low.");
            if (cnt_r > DEPTH[CNT_W-1:0])
                $display("ASSERTION FAIL [fetch_queue]: cnt overflow, cnt=%0d", cnt_r);
        end
    end
    // synopsys translate_on

endmodule
