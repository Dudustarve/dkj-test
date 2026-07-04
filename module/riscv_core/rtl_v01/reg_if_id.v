`include "defines.v"

// =============================================================================
// Module: reg_if_id
//
// Function:
//   IF/ID pipeline register with valid/stall/flush semantics.
//
// Design idea:
//   Keep control meanings explicit:
//   - stall: hold or bubble according to pipeline policy
//   - flush: kill wrong-path/younger instruction immediately
//   - valid: distinguish bubble from real instruction
//
// Responsibility:
//   - Latch fetched instruction and PC from IF to ID
//   - Provide allowin backpressure signal to IF
// =============================================================================

module reg_if_id (
    input  wire                clk,
    input  wire                rst,
    input  wire                flush,
    input  wire                allowin,
    input  wire [`InstAddrBus] if_pc,
    input  wire [    `InstBus] if_inst,
    input  wire                if_is_compressed,
    input  wire                if_pred_en,
    input  wire                if_pred_taken,
    input  wire [`PredTargetBus] if_pred_target,
    input  wire                if_ret_site_hit,
    input  wire [`PredIndexBus] if_pred_index,
    input  wire                if_valid,
    output reg  [`InstAddrBus] id_pc,
    output reg  [    `InstBus] id_inst,
    output reg                 id_is_compressed,
    output reg                 id_valid,
    output reg                 id_pred_en,
    output reg                 id_pred_taken,
    output reg  [`PredTargetBus] id_pred_target,
    output reg                 id_ret_site_hit,
    output reg  [`PredIndexBus] id_pred_index
);

    // IF/ID register follows barrier-style handshake from top-level allowin.
    // On invalid transfer, payload is neutralized to avoid stale metadata use.
    always @(posedge clk) begin
        if (rst || flush) begin
            id_pc <= 32'b0;
            id_inst <= 32'b0;
            id_is_compressed <= 1'b0;
            id_valid <= 1'b0;
            id_pred_en <= 1'b0;
            id_pred_taken <= 1'b0;
            id_pred_target <= 32'b0;
            id_ret_site_hit <= 1'b0;
            id_pred_index <= 5'b0;
        end else if (allowin) begin
            if (if_valid) begin
                id_pc <= if_pc;
                id_inst <= if_inst;
                id_is_compressed <= if_is_compressed;
                id_valid <= 1'b1;
                id_pred_en <= if_pred_en;
                id_pred_taken <= if_pred_taken;
                id_pred_target <= if_pred_target;
                id_ret_site_hit <= if_ret_site_hit;
                id_pred_index <= if_pred_index;
            end else begin
                id_pc <= 32'b0;
                id_inst <= 32'b0;
                id_is_compressed <= 1'b0;
                id_valid <= 1'b0;
                id_pred_en <= 1'b0;
                id_pred_taken <= 1'b0;
                id_pred_target <= 32'b0;
                id_ret_site_hit <= 1'b0;
                id_pred_index <= 5'b0;
            end
        end
    end

endmodule
