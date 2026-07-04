`include "defines.v"

// =============================================================================
// Module: reg_id_ex
//
// Function:
//   ID/EX pipeline register carrying data-path and trap/CSR metadata.
//
// Design idea:
//   Move all metadata with the instruction itself (pc/next_pc/exception/csr),
//   so WB can commit with precise architectural context.
//
// Responsibility:
//   - Latch decode results and operands into EX stage
//   - Preserve serializing/exception/MRET markers across stage boundary
// =============================================================================

module reg_id_ex (
    input  wire                clk,
    input  wire                rst,
    input  wire                flush,
    input  wire                allowin,
    input  wire                id_valid,
    input  wire [`InstAddrBus] id_pc,
    input  wire [31:0]         id_next_pc,
    input  wire [   `AluOpBus] id_aluop,
    input  wire [  `AluSelBus] id_alusel,
    input  wire [     `RegBus] id_opv1,
    input  wire [     `RegBus] id_opv2,
    input  wire [     `RegBus] id_fp_op1,
    input  wire [     `RegBus] id_fp_op2,
    input  wire [     `RegBus] id_fp_op3,
    input  wire                id_fp_valid,
    input  wire [5:0]          id_fp_opcode,
    input  wire [2:0]          id_fp_rnd_mode,
    input  wire                id_fp_we,
    input  wire [ `RegAddrBus] id_fp_waddr,
    input  wire [ `RegAddrBus] id_reg_waddr,
    input  wire                id_we,
    input  wire [`InstAddrBus] id_link_addr,
    input  wire [     `RegBus] id_mem_offset,
    input  wire                id_serializing,
    input  wire                id_exc_valid,
    input  wire [31:0]         id_exc_cause,
    input  wire [31:0]         id_exc_tval,
    input  wire                id_is_mret,
    input  wire                id_csr_en,
    input  wire                id_csr_we,
    input  wire [1:0]          id_csr_cmd,
    input  wire [11:0]         id_csr_addr,
    input  wire [31:0]         id_csr_wdata,

    output reg                 ex_valid,
    output reg  [`InstAddrBus] ex_pc,
    output reg  [31:0]         ex_next_pc,
    output reg  [   `AluOpBus] ex_aluop,
    output reg  [  `AluSelBus] ex_alusel,
    output reg  [     `RegBus] ex_opv1,
    output reg  [     `RegBus] ex_opv2,
    output reg  [     `RegBus] ex_fp_op1,
    output reg  [     `RegBus] ex_fp_op2,
    output reg  [     `RegBus] ex_fp_op3,
    output reg                 ex_fp_valid,
    output reg  [5:0]          ex_fp_opcode,
    output reg  [2:0]          ex_fp_rnd_mode,
    output reg                 ex_fp_we,
    output reg  [ `RegAddrBus] ex_fp_waddr,
    output reg  [ `RegAddrBus] ex_reg_waddr,
    output reg                 ex_we,
    output reg  [`InstAddrBus] ex_link_addr,
    output reg  [     `RegBus] ex_mem_offset,
    output reg                 ex_serializing,
    output reg                 ex_exc_valid,
    output reg  [31:0]         ex_exc_cause,
    output reg  [31:0]         ex_exc_tval,
    output reg                 ex_is_mret,
    output reg                 ex_csr_en,
    output reg                 ex_csr_we,
    output reg  [1:0]          ex_csr_cmd,
    output reg  [11:0]         ex_csr_addr,
    output reg  [31:0]         ex_csr_wdata
);

    // ID/EX register follows top-level allowin barrier semantics.
    // Bubble payload is fully neutralized to avoid stale decode controls.
    always @(posedge clk) begin
        if (rst || flush) begin
            ex_valid <= 1'b0;
            ex_pc <= 32'b0;
            ex_next_pc <= 32'b0;
            ex_aluop <= `EXE_NOP_OP;
            ex_alusel <= `EXE_RES_NOP;
            ex_opv1 <= 32'b0;
            ex_opv2 <= 32'b0;
            ex_fp_op1 <= 32'b0;
            ex_fp_op2 <= 32'b0;
            ex_fp_op3 <= 32'b0;
            ex_fp_valid <= 1'b0;
            ex_fp_opcode <= 6'b0;
            ex_fp_rnd_mode <= 3'b0;
            ex_fp_we <= 1'b0;
            ex_fp_waddr <= 5'b0;
            ex_reg_waddr <= 5'b0;
            ex_we <= 1'b0;
            ex_link_addr <= 32'b0;
            ex_mem_offset <= 32'b0;
            ex_serializing <= 1'b0;
            ex_exc_valid <= 1'b0;
            ex_exc_cause <= 32'b0;
            ex_exc_tval <= 32'b0;
            ex_is_mret <= 1'b0;
            ex_csr_en <= 1'b0;
            ex_csr_we <= 1'b0;
            ex_csr_cmd <= `CSR_CMD_NONE;
            ex_csr_addr <= 12'b0;
            ex_csr_wdata <= 32'b0;
        end else if (allowin) begin
            ex_valid <= id_valid;
            if (id_valid) begin
                ex_pc <= id_pc;
                ex_next_pc <= id_next_pc;
                ex_aluop <= id_aluop;
                ex_alusel <= id_alusel;
                ex_opv1 <= id_opv1;
                ex_opv2 <= id_opv2;
                ex_fp_op1 <= id_fp_op1;
                ex_fp_op2 <= id_fp_op2;
                ex_fp_op3 <= id_fp_op3;
                ex_fp_valid <= id_fp_valid;
                ex_fp_opcode <= id_fp_opcode;
                ex_fp_rnd_mode <= id_fp_rnd_mode;
                ex_fp_we <= id_fp_we;
                ex_fp_waddr <= id_fp_waddr;
                ex_reg_waddr <= id_reg_waddr;
                ex_we <= id_we;
                ex_link_addr <= id_link_addr;
                ex_mem_offset <= id_mem_offset;
                ex_serializing <= id_serializing;
                ex_exc_valid <= id_exc_valid;
                ex_exc_cause <= id_exc_cause;
                ex_exc_tval <= id_exc_tval;
                ex_is_mret <= id_is_mret;
                ex_csr_en <= id_csr_en;
                ex_csr_we <= id_csr_we;
                ex_csr_cmd <= id_csr_cmd;
                ex_csr_addr <= id_csr_addr;
                ex_csr_wdata <= id_csr_wdata;
            end else begin
                ex_pc <= 32'b0;
                ex_next_pc <= 32'b0;
                ex_aluop <= `EXE_NOP_OP;
                ex_alusel <= `EXE_RES_NOP;
                ex_opv1 <= 32'b0;
                ex_opv2 <= 32'b0;
                ex_fp_op1 <= 32'b0;
                ex_fp_op2 <= 32'b0;
                ex_fp_op3 <= 32'b0;
                ex_fp_valid <= 1'b0;
                ex_fp_opcode <= 6'b0;
                ex_fp_rnd_mode <= 3'b0;
                ex_fp_we <= 1'b0;
                ex_fp_waddr <= 5'b0;
                ex_reg_waddr <= 5'b0;
                ex_we <= 1'b0;
                ex_link_addr <= 32'b0;
                ex_mem_offset <= 32'b0;
                ex_serializing <= 1'b0;
                ex_exc_valid <= 1'b0;
                ex_exc_cause <= 32'b0;
                ex_exc_tval <= 32'b0;
                ex_is_mret <= 1'b0;
                ex_csr_en <= 1'b0;
                ex_csr_we <= 1'b0;
                ex_csr_cmd <= `CSR_CMD_NONE;
                ex_csr_addr <= 12'b0;
                ex_csr_wdata <= 32'b0;
            end
        end
    end

endmodule
