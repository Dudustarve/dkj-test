`include "defines.v"

// =============================================================================
// Module: reg_mem_wb
//
// Function:
//   MEM/WB pipeline register feeding the unified commit point.
//
// Design idea:
//   WB is the only retirement point, so this register must carry complete
//   architectural context for normal writeback, trap, MRET, and interrupt.
//
// Responsibility:
//   - Capture MEM outputs and metadata for WB arbitration
//   - Preserve pc/next_pc needed by mepc write rules
// =============================================================================

module reg_mem_wb (
    input  wire               clk,
    input  wire               rst,
    input  wire               flush,
    input  wire               allowin,
    input  wire               mem_valid,
    input  wire [`InstAddrBus] mem_pc,
    input  wire [31:0]        mem_next_pc,
    input  wire [`RegAddrBus] mem_reg_waddr,
    input  wire               mem_we,
    input  wire [    `RegBus] mem_reg_wdata,
    input  wire [`MemAddrBus] mem_mem_addr,
    input  wire [  `AluOpBus] mem_aluop,
    input  wire [    `RegBus] mem_rt_data,
    input  wire               mem_fp_we,
    input  wire [`RegAddrBus] mem_fp_waddr,
    input  wire [    `RegBus] mem_fp_wdata,
    input  wire [4:0]         mem_fp_fflags,
    input  wire               mem_fp_fflags_valid,
    input  wire               mem_serializing,
    input  wire               mem_exc_valid,
    input  wire [31:0]        mem_exc_cause,
    input  wire [31:0]        mem_exc_tval,
    input  wire               mem_is_mret,
    input  wire               mem_csr_en,
    input  wire               mem_csr_we,
    input  wire [1:0]         mem_csr_cmd,
    input  wire [11:0]        mem_csr_addr,
    input  wire [31:0]        mem_csr_wdata,

    output reg                wb_valid,
    output reg  [`InstAddrBus] wb_pc,
    output reg  [31:0]        wb_next_pc,
    output reg  [`RegAddrBus] wb_reg_waddr,
    output reg                wb_we,
    output reg  [    `RegBus] wb_reg_wdata,
    output reg                wb_serializing,
    output reg                wb_exc_valid,
    output reg  [31:0]        wb_exc_cause,
    output reg  [31:0]        wb_exc_tval,
    output reg                wb_is_mret,
    output reg                wb_csr_en,
    output reg                wb_csr_we,
    output reg  [1:0]         wb_csr_cmd,
    output reg  [11:0]        wb_csr_addr,
    output reg  [31:0]        wb_csr_wdata,
    output reg  [`MemAddrBus] wb_mem_addr,
    output reg  [  `AluOpBus] wb_aluop,
    output reg  [    `RegBus] wb_rt_data,
    output reg                wb_fp_we,
    output reg  [`RegAddrBus] wb_fp_waddr,
    output reg  [    `RegBus] wb_fp_wdata,
    output reg  [4:0]         wb_fp_fflags,
    output reg                wb_fp_fflags_valid
);

    // MEM/WB register uses allowin handshake (WB is always ready in top-level).
    // Invalid transfer is neutralized to avoid stale commit candidates.
    always @(posedge clk) begin
        if (rst || flush) begin
            wb_valid <= 1'b0;
            wb_pc <= 32'b0;
            wb_next_pc <= 32'b0;
            wb_reg_waddr <= 5'b0;
            wb_we <= 1'b0;
            wb_reg_wdata <= 32'b0;
            wb_serializing <= 1'b0;
            wb_exc_valid <= 1'b0;
            wb_exc_cause <= 32'b0;
            wb_exc_tval <= 32'b0;
            wb_is_mret <= 1'b0;
            wb_csr_en <= 1'b0;
            wb_csr_we <= 1'b0;
            wb_csr_cmd <= `CSR_CMD_NONE;
            wb_csr_addr <= 12'b0;
            wb_csr_wdata <= 32'b0;
            wb_mem_addr <= 32'b0;
            wb_aluop <= 8'b0;
            wb_rt_data <= 32'b0;
            wb_fp_we <= 1'b0;
            wb_fp_waddr <= 5'b0;
            wb_fp_wdata <= 32'b0;
            wb_fp_fflags <= 5'b0;
            wb_fp_fflags_valid <= 1'b0;
        end else if (allowin) begin
            wb_valid <= mem_valid;
            if (mem_valid) begin
                wb_pc <= mem_pc;
                wb_next_pc <= mem_next_pc;
                wb_reg_waddr <= mem_reg_waddr;
                wb_we <= mem_we;
                wb_reg_wdata <= mem_reg_wdata;
                wb_serializing <= mem_serializing;
                wb_exc_valid <= mem_exc_valid;
                wb_exc_cause <= mem_exc_cause;
                wb_exc_tval <= mem_exc_tval;
                wb_is_mret <= mem_is_mret;
                wb_csr_en <= mem_csr_en;
                wb_csr_we <= mem_csr_we;
                wb_csr_cmd <= mem_csr_cmd;
                wb_csr_addr <= mem_csr_addr;
                wb_csr_wdata <= mem_csr_wdata;
                wb_mem_addr <= mem_mem_addr;
                wb_aluop <= mem_aluop;
                wb_rt_data <= mem_rt_data;
                wb_fp_we <= mem_fp_we;
                wb_fp_waddr <= mem_fp_waddr;
                wb_fp_wdata <= mem_fp_wdata;
                wb_fp_fflags <= mem_fp_fflags;
                wb_fp_fflags_valid <= mem_fp_fflags_valid;
            end else begin
                wb_pc <= 32'b0;
                wb_next_pc <= 32'b0;
                wb_reg_waddr <= 5'b0;
                wb_we <= 1'b0;
                wb_reg_wdata <= 32'b0;
                wb_serializing <= 1'b0;
                wb_exc_valid <= 1'b0;
                wb_exc_cause <= 32'b0;
                wb_exc_tval <= 32'b0;
                wb_is_mret <= 1'b0;
                wb_csr_en <= 1'b0;
                wb_csr_we <= 1'b0;
                wb_csr_cmd <= `CSR_CMD_NONE;
                wb_csr_addr <= 12'b0;
                wb_csr_wdata <= 32'b0;
                wb_mem_addr <= 32'b0;
                wb_aluop <= `EXE_NOP_OP;
                wb_rt_data <= 32'b0;
                wb_fp_we <= 1'b0;
                wb_fp_waddr <= 5'b0;
                wb_fp_wdata <= 32'b0;
                wb_fp_fflags <= 5'b0;
                wb_fp_fflags_valid <= 1'b0;
            end
        end
    end

endmodule
