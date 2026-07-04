`include "defines.v"

// =============================================================================
// Module: fetch_queue
//
// Function:
//   Front-end fetch buffer between IF and IF/ID register.
//
// Design idea:
//   Single-clock FIFO with optional FWFT/bypass behavior when queue is empty,
//   so adding this queue does not introduce an extra bubble on empty flow.
// =============================================================================

module fetch_queue #(
    parameter integer DEPTH = 2
) (
    input  wire                clk,
    input  wire                rst,
    input  wire                flush_i,

    input  wire                push_valid,
    output wire                push_ready,
    input  wire [`InstAddrBus] push_pc,
    input  wire [    `InstBus] push_inst,
    input  wire                push_is_compressed,
    input  wire                push_pred_en,
    input  wire                push_pred_taken,
    input  wire [`PredTargetBus] push_pred_target,
    input  wire                push_ret_site_hit,
    input  wire [`PredIndexBus] push_pred_index,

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
    wire full_w = (cnt_r == DEPTH[CNT_W-1:0]);

    // Allow push when queue is not full, or when a real queued entry pops
    // this cycle (full -> full replacement in one cycle).
    assign push_ready = !full_w || (pop_ready && !empty_w);

    // FWFT/bypass: when queue is empty, push data is visible directly at pop.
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

    wire push_fire = push_valid && push_ready;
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
        end else begin
            case ({push_fire, pop_fire})
                2'b10: begin
                    // Push only.
                    q_pc[wr_ptr_r] <= push_pc;
                    q_inst[wr_ptr_r] <= push_inst;
                    q_is_compressed[wr_ptr_r] <= push_is_compressed;
                    q_pred_en[wr_ptr_r] <= push_pred_en;
                    q_pred_taken[wr_ptr_r] <= push_pred_taken;
                    q_pred_target[wr_ptr_r] <= push_pred_target;
                    q_ret_site_hit[wr_ptr_r] <= push_ret_site_hit;
                    q_pred_index[wr_ptr_r] <= push_pred_index;
                    wr_ptr_r <= ptr_inc(wr_ptr_r);
                    cnt_r <= cnt_r + {{(CNT_W-1){1'b0}}, 1'b1};
                end
                2'b01: begin
                    // Pop only.
                    if (!empty_w) begin
                        rd_ptr_r <= ptr_inc(rd_ptr_r);
                        cnt_r <= cnt_r - {{(CNT_W-1){1'b0}}, 1'b1};
                    end
                end
                2'b11: begin
                    if (empty_w) begin
                        // Bypass transfer: no queue occupancy change.
                    end else begin
                        // Pop and push in same cycle: overwrite tail slot.
                        q_pc[wr_ptr_r] <= push_pc;
                        q_inst[wr_ptr_r] <= push_inst;
                        q_is_compressed[wr_ptr_r] <= push_is_compressed;
                        q_pred_en[wr_ptr_r] <= push_pred_en;
                        q_pred_taken[wr_ptr_r] <= push_pred_taken;
                        q_pred_target[wr_ptr_r] <= push_pred_target;
                        q_ret_site_hit[wr_ptr_r] <= push_ret_site_hit;
                        q_pred_index[wr_ptr_r] <= push_pred_index;
                        wr_ptr_r <= ptr_inc(wr_ptr_r);
                        rd_ptr_r <= ptr_inc(rd_ptr_r);
                    end
                end
                default: begin
                end
            endcase
        end
    end

endmodule
