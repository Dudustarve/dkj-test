`include "defines.v"

// =============================================================================
// Module: reg_ex_mem
//
// Function:
//   EX/MEM pipeline register carrying ALU result, memory intent, and metadata.
//
// Design idea:
//   Keep exception and CSR metadata aligned with the same in-flight instruction
//   to preserve precise retirement behavior at WB.
//
// Responsibility:
//   - Transfer EX outputs to MEM stage under stall/flush control
//   - Maintain valid/pc/next_pc and trap-related fields
// =============================================================================

module reg_ex_mem (
    input  wire               clk,
    input  wire               rst,
    input  wire               flush,
    input  wire               allowin,
    input  wire               ex_valid,
    input  wire [`InstAddrBus] ex_pc,
    input  wire [31:0]        ex_next_pc,
    input  wire [`RegAddrBus] ex_reg_waddr,
    input  wire               ex_we,
    input  wire [    `RegBus] ex_reg_wdata,
    input  wire               ex_fp_we,
    input  wire [`RegAddrBus] ex_fp_waddr,
    input  wire [    `RegBus] ex_fp_wdata,
    input  wire [4:0]         ex_fp_fflags,
    input  wire               ex_fp_fflags_valid,
    input  wire [`MemAddrBus] ex_mem_addr,
    input  wire [  `AluOpBus] ex_aluop,
    input  wire [    `RegBus] ex_rt_data,
    input  wire               ex_serializing,
    input  wire               ex_exc_valid,
    input  wire [31:0]        ex_exc_cause,
    input  wire [31:0]        ex_exc_tval,
    input  wire               ex_is_mret,
    input  wire               ex_csr_en,
    input  wire               ex_csr_we,
    input  wire [1:0]         ex_csr_cmd,
    input  wire [11:0]        ex_csr_addr,
    input  wire [31:0]        ex_csr_wdata,

    output reg                mem_valid,
    output reg  [`InstAddrBus] mem_pc,
    output reg  [31:0]        mem_next_pc,
    output reg  [`RegAddrBus] mem_reg_waddr,
    output reg                mem_we,
    output reg  [    `RegBus] mem_reg_wdata,
    output reg  [`MemAddrBus] mem_mem_addr,
    output reg  [  `AluOpBus] mem_aluop,
    output reg  [    `RegBus] mem_rt_data,
    output reg                mem_fp_we,
    output reg  [`RegAddrBus] mem_fp_waddr,
    output reg  [    `RegBus] mem_fp_wdata,
    output reg  [4:0]         mem_fp_fflags,
    output reg                mem_fp_fflags_valid,
    output reg                mem_serializing,
    output reg                mem_exc_valid,
    output reg  [31:0]        mem_exc_cause,
    output reg  [31:0]        mem_exc_tval,
    output reg                mem_is_mret,
    output reg                mem_csr_en,
    output reg                mem_csr_we,
    output reg  [1:0]         mem_csr_cmd,
    output reg  [11:0]        mem_csr_addr,
    output reg  [31:0]        mem_csr_wdata
);

    // EX/MEM register follows top-level allowin barrier semantics.
    // Invalid transfer must clear payload to neutral bubble controls.
    always @(posedge clk) begin
        if (rst || flush) begin
            mem_valid <= 1'b0;
            mem_pc <= 32'b0;
            mem_next_pc <= 32'b0;
            mem_reg_waddr <= 5'b0;
            mem_we <= 1'b0;
            mem_reg_wdata <= 32'b0;
            mem_mem_addr <= 32'b0;
            mem_aluop <= `EXE_NOP_OP;
            mem_rt_data <= 32'b0;
            mem_fp_we <= 1'b0;
            mem_fp_waddr <= 5'b0;
            mem_fp_wdata <= 32'b0;
            mem_fp_fflags <= 5'b0;
            mem_fp_fflags_valid <= 1'b0;
            mem_serializing <= 1'b0;
            mem_exc_valid <= 1'b0;
            mem_exc_cause <= 32'b0;
            mem_exc_tval <= 32'b0;
            mem_is_mret <= 1'b0;
            mem_csr_en <= 1'b0;
            mem_csr_we <= 1'b0;
            mem_csr_cmd <= `CSR_CMD_NONE;
            mem_csr_addr <= 12'b0;
            mem_csr_wdata <= 32'b0;
        end else if (allowin) begin
            mem_valid <= ex_valid;
            if (ex_valid) begin
                mem_pc <= ex_pc;
                mem_next_pc <= ex_next_pc;
                mem_reg_waddr <= ex_reg_waddr;
                mem_we <= ex_we;
                mem_reg_wdata <= ex_reg_wdata;
                mem_mem_addr <= ex_mem_addr;
                mem_aluop <= ex_aluop;
                mem_rt_data <= ex_rt_data;
                mem_fp_we <= ex_fp_we;
                mem_fp_waddr <= ex_fp_waddr;
                mem_fp_wdata <= ex_fp_wdata;
                mem_fp_fflags <= ex_fp_fflags;
                mem_fp_fflags_valid <= ex_fp_fflags_valid;
                mem_serializing <= ex_serializing;
                mem_exc_valid <= ex_exc_valid;
                mem_exc_cause <= ex_exc_cause;
                mem_exc_tval <= ex_exc_tval;
                mem_is_mret <= ex_is_mret;
                mem_csr_en <= ex_csr_en;
                mem_csr_we <= ex_csr_we;
                mem_csr_cmd <= ex_csr_cmd;
                mem_csr_addr <= ex_csr_addr;
                mem_csr_wdata <= ex_csr_wdata;
            end else begin
                mem_pc <= 32'b0;
                mem_next_pc <= 32'b0;
                mem_reg_waddr <= 5'b0;
                mem_we <= 1'b0;
                mem_reg_wdata <= 32'b0;
                mem_mem_addr <= 32'b0;
                mem_aluop <= `EXE_NOP_OP;
                mem_rt_data <= 32'b0;
                mem_fp_we <= 1'b0;
                mem_fp_waddr <= 5'b0;
                mem_fp_wdata <= 32'b0;
                mem_fp_fflags <= 5'b0;
                mem_fp_fflags_valid <= 1'b0;
                mem_serializing <= 1'b0;
                mem_exc_valid <= 1'b0;
                mem_exc_cause <= 32'b0;
                mem_exc_tval <= 32'b0;
                mem_is_mret <= 1'b0;
                mem_csr_en <= 1'b0;
                mem_csr_we <= 1'b0;
                mem_csr_cmd <= `CSR_CMD_NONE;
                mem_csr_addr <= 12'b0;
                mem_csr_wdata <= 32'b0;
            end
        end
    end

endmodule
