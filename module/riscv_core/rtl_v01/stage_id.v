`include "defines.v"

// =============================================================================
// Module: stage_id
//
// Function:
//   Instruction decode stage with operand read/forwarding and early checks.
//
// Design idea:
//   ID may detect exceptions and control-flow conditions early, but does not
//   apply architectural trap side effects. Trap state updates are deferred to
//   WB commit to keep precise exception behavior.
//
// Responsibility:
//   - Decode RV32I + minimal SYSTEM/CSR instructions
//   - Generate branch redirect and next_pc_for_interrupt metadata
//   - Mark illegal/misaligned/system exceptions and MRET intent
// =============================================================================

module stage_id (
    input  wire                rst,
    input  wire                id_valid_i,
    input  wire                id_fire_i,
    input  wire [`InstAddrBus] pc,
    input  wire [    `InstBus] inst,
    input  wire [31:0]         raw_inst_i,
    input  wire                id_is_compressed_i,
    input  wire                illegal_c_i,
    input  wire                pred_en,
    input  wire                pred_taken,
    input  wire [`PredTargetBus] pred_target,
    input  wire                ret_site_hit,
    input  wire [`PredIndexBus] pred_index,
    input  wire [     `RegBus] reg_data1,
    input  wire [     `RegBus] reg_data2,
    input  wire [     `RegBus] fpr_data1,
    input  wire [     `RegBus] fpr_data2,
    input  wire [     `RegBus] fpr_data3,
    input  wire [   `AluOpBus] ex_aluop,
    input  wire                ex_we,
    input  wire [     `RegBus] ex_reg_wdata,
    input  wire [ `RegAddrBus] ex_reg_waddr,
    input  wire                ex_fp_we,
    input  wire [ `RegAddrBus] ex_fp_waddr,
    input  wire [     `RegBus] ex_fp_wdata,
    input  wire                mem_we,
    input  wire [     `RegBus] mem_reg_wdata,
    input  wire [ `RegAddrBus] mem_reg_waddr,
    input  wire                mem_valid_i,
    input  wire [   `AluOpBus] mem_aluop_i,
    input  wire                mem_fp_we,
    input  wire [ `RegAddrBus] mem_fp_waddr,
    input  wire [     `RegBus] mem_fp_wdata,
    input  wire [31:0]         csr_rdata_i,
    input  wire                csr_legal_i,
    input  wire [2:0]          frm_i,
    input  wire                fp_fflags_pending_i,

    output reg                 re1,
    output reg                 re2,
    output reg  [ `RegAddrBus] reg_addr1,
    output reg  [ `RegAddrBus] reg_addr2,
    output reg                 fpr_re1,
    output reg                 fpr_re2,
    output reg                 fpr_re3,
    output reg  [ `RegAddrBus] fpr_addr1,
    output reg  [ `RegAddrBus] fpr_addr2,
    output reg  [ `RegAddrBus] fpr_addr3,
    output reg  [   `AluOpBus] aluop,
    output reg  [  `AluSelBus] alusel,
    output reg  [     `RegBus] opv1,
    output reg  [     `RegBus] opv2,
    output reg  [     `RegBus] fp_op1_o,
    output reg  [     `RegBus] fp_op2_o,
    output reg  [     `RegBus] fp_op3_o,
    output reg                 fp_valid_o,
    output reg  [5:0]          fp_opcode_o,
    output reg  [2:0]          fp_rnd_mode_o,
    output reg                 fp_we_o,
    output reg  [ `RegAddrBus] fp_waddr_o,
    output reg  [ `RegAddrBus] reg_waddr,
    output reg                 we,
    output wire                stallreq,
    output reg                 br,
    output reg  [`InstAddrBus] br_addr,
    output reg  [`InstAddrBus] link_addr,
    output reg  [     `RegBus] mem_offset,

    output reg                 serializing_o,
    output reg                 exc_valid_o,
    output reg  [31:0]         exc_cause_o,
    output reg  [31:0]         exc_tval_o,
    output reg                 is_mret_o,
    output reg  [31:0]         next_pc_o,

    output reg                 csr_en_o,
    output reg                 csr_we_o,
    output reg  [1:0]          csr_cmd_o,
    output reg  [11:0]         csr_addr_o,
    output reg  [31:0]         csr_wdata_o,

    output reg                 bp_operate_en,
    output reg  [31:0]         bp_operate_pc,
    output reg  [ 4:0]         bp_operate_index,
    output reg                 bp_add_entry,
    output reg                 bp_pre_error,
    output reg                 bp_pre_right,
    output reg                 bp_target_error,
    output reg                 bp_right_orien,
    output reg  [31:0]         bp_right_target,
    output reg                 bp_push_ras,
    output reg                 bp_pop_ras
`ifdef PMU_EN
    ,
    // PMU level: 对应 rs1 触发的整数 load-use stall 原因。
    output wire                pmu_stall_reg1_load_o,
    // PMU level: 对应 rs2 触发的整数 load-use stall 原因。
    output wire                pmu_stall_reg2_load_o,
    // PMU level: 对应 FPR 相关 FLW-use stall 原因。
    output wire                pmu_stall_fpr_load_o,
    // PMU level: 对应 CSR/fflags 相关 hazard stall 原因。
    output wire                pmu_stall_csr_fflags_o
`endif
);

    // ID performs early detection only:
    //  - branch target alignment check
    //  - illegal/system decode check
    // But architectural trap state is not updated here.
    // Real trap side effects happen at WB commit for precision.

    wire [6:0] opcode = inst[6:0];
    wire [2:0] funct3 = inst[14:12];
    wire [6:0] funct7 = inst[31:25];
    wire [11:0] I_imm = inst[31:20];
    wire [19:0] U_imm = inst[31:12];
    wire [11:0] S_imm = {inst[31:25], inst[11:7]};
    wire [11:0] csr_imm12 = inst[31:20];

    wire [`RegAddrBus] rd = inst[11:7];
    wire [`RegAddrBus] rs = inst[19:15];
    wire [`RegAddrBus] rt = inst[24:20];
    wire [`RegAddrBus] rs3 = inst[31:27];
    wire [4:0] zimm = inst[19:15];

    wire is_branch = (opcode == `OP_BRANCH);
    wire is_jal = (opcode == `OP_JAL);
    wire is_jalr = (opcode == `OP_JALR) && (funct3 == `FUNCT3_JALR);
    wire is_ret = is_jalr && (rd == 5'd0) && (rs == `RA_REG) && (I_imm == 12'd0);
    wire is_jalr_call = is_jalr && (rd == `RA_REG) && !is_ret;
    wire bp_cover = is_branch || is_jal || is_ret;

    reg bp_branch_taken;
    reg bp_actual_taken;
    reg [`InstAddrBus] bp_actual_target;
    reg [`InstAddrBus] bp_actual_next_pc;
    reg [`InstAddrBus] bp_predicted_next_pc;
    wire bp_id_fire;
    assign bp_id_fire = id_fire_i && !exc_valid_o && !is_mret_o;

    // Rounding mode legality for FP ops that consume rm/frm.
    // Legal encodings: 000-100 and 111(dyn). Reserved: 101, 110.
    wire rm_reserved = (funct3 == 3'b101) || (funct3 == 3'b110);
    wire frm_reserved = (frm_i == 3'b101) || (frm_i == 3'b110);
    wire rm_legal = !rm_reserved && ((funct3 != `FPU_RM_DYN) || !frm_reserved);

    localparam logic [4:0] FP_OP_ADD      = 5'd0;
    localparam logic [4:0] FP_OP_SUB      = 5'd1;
    localparam logic [4:0] FP_OP_MUL      = 5'd2;
    localparam logic [4:0] FP_OP_DIV      = 5'd3;
    localparam logic [4:0] FP_OP_SQRT     = 5'd4;
    localparam logic [4:0] FP_OP_MIN      = 5'd5;
    localparam logic [4:0] FP_OP_MAX      = 5'd6;
    localparam logic [4:0] FP_OP_CMP_LE   = 5'd7;
    localparam logic [4:0] FP_OP_CMP_LT   = 5'd8;
    localparam logic [4:0] FP_OP_CMP_EQ   = 5'd9;
    localparam logic [4:0] FP_OP_F2I      = 5'd10;
    localparam logic [4:0] FP_OP_F2IU     = 5'd11;
    localparam logic [4:0] FP_OP_I2F      = 5'd12;
    localparam logic [4:0] FP_OP_I2FU     = 5'd13;
    localparam logic [4:0] FP_OP_FMADD    = 5'd14;
    localparam logic [4:0] FP_OP_FMSUB    = 5'd15;
    localparam logic [4:0] FP_OP_FNMADD   = 5'd16;
    localparam logic [4:0] FP_OP_FNMSUB   = 5'd17;
    localparam logic [4:0] FP_OP_SGNJ     = 5'd18;
    localparam logic [4:0] FP_OP_SGNJN    = 5'd19;
    localparam logic [4:0] FP_OP_SGNJX    = 5'd20;
    localparam logic [4:0] FP_OP_CLASSIFY= 5'd21;
    localparam logic [4:0] FP_OP_FMV_X_W  = 5'd22;
    localparam logic [4:0] FP_OP_FMV_W_X  = 5'd23;

    reg [31:0] imm1;
    reg [31:0] imm2;
    reg inst_valid;

    reg stallreq_for_reg1_load;
    reg stallreq_for_reg2_load;
    reg stallreq_for_fpr_load;
    // Keep original load-use interlock behavior.
    // This avoids using stale operands for branch/ALU decisions.
    reg stallreq_for_csr_fflags;
    assign stallreq = stallreq_for_reg1_load || stallreq_for_reg2_load || stallreq_for_fpr_load || stallreq_for_csr_fflags;

`ifdef PMU_EN
    // PMU-only stall 原因导出：仅供统计观察，不参与功能控制。
    assign pmu_stall_reg1_load_o = stallreq_for_reg1_load;
    assign pmu_stall_reg2_load_o = stallreq_for_reg2_load;
    assign pmu_stall_fpr_load_o = stallreq_for_fpr_load;
    assign pmu_stall_csr_fflags_o = stallreq_for_csr_fflags;
`endif

    wire prev_is_load;
    assign prev_is_load = (ex_aluop == `EXE_LB_OP)  ||
                          (ex_aluop == `EXE_LH_OP)  ||
                          (ex_aluop == `EXE_LW_OP)  ||
                          (ex_aluop == `EXE_LBU_OP) ||
                          (ex_aluop == `EXE_LHU_OP);

    wire prev_is_fpload;
    assign prev_is_fpload = (ex_aluop == `EXE_FLW_OP);

    wire [`InstAddrBus] jalr_target;
    wire [`InstAddrBus] pc_plus_J_imm;
    wire [`InstAddrBus] pc_plus_B_imm;
    wire [`InstAddrBus] pc_plus_inst_len;
    // jalr_target[0] is cleared per ISA; IALIGN=16 only requires bit0 to be zero.
    assign jalr_target = (opv1 + {{20{I_imm[11]}}, I_imm}) & 32'hffff_fffe;
    assign pc_plus_J_imm = pc + {{12{inst[31]}}, inst[19:12], inst[20], inst[30:21], 1'b0};
    assign pc_plus_B_imm = pc + {{20{inst[31]}}, inst[7], inst[30:25], inst[11:8], 1'b0};
    assign pc_plus_inst_len = pc + (id_is_compressed_i ? 32'd2 : 32'd4);

    wire reg1_reg2_eq;
    wire reg1_reg2_ne;
    wire reg1_reg2_lt;
    wire reg1_reg2_ltu;
    wire reg1_reg2_ge;
    wire reg1_reg2_geu;
    assign reg1_reg2_eq = (opv1 == opv2);
    assign reg1_reg2_ne = (opv1 != opv2);
    assign reg1_reg2_lt = ($signed(opv1) < $signed(opv2));
    assign reg1_reg2_ltu = (opv1 < opv2);
    assign reg1_reg2_ge = ($signed(opv1) >= $signed(opv2));
    assign reg1_reg2_geu = (opv1 >= opv2);

    reg csr_use_imm_d;
    reg [4:0] csr_zimm_d;
    reg [31:0] csr_src;
    reg [31:0] rs1_fwd_val;
    reg fp_use_gpr_rs1;
    reg fp_use_fpr_rs1;
    reg fp_use_fpr_rs2;
    reg fp_use_fpr_rs3;
    reg fp_store_use_rs2;
    reg [31:0] fp_rs1_fwd_val;
    reg [31:0] fp_rs2_fwd_val;
    reg [31:0] fp_rs3_fwd_val;

    // Main decode/early-check block.
    // Output defaults build a safe NOP-like baseline, then opcode cases
    // selectively enable controls.
    always @(*) begin
        re1 = 1'b0;
        re2 = 1'b0;
        reg_addr1 = rs;
        reg_addr2 = rt;
        fpr_re1 = 1'b0;
        fpr_re2 = 1'b0;
        fpr_re3 = 1'b0;
        fpr_addr1 = rs;
        fpr_addr2 = rt;
        fpr_addr3 = rs3;
        aluop = `EXE_NOP_OP;
        alusel = `EXE_RES_NOP;
        reg_waddr = rd;
        we = 1'b0;
        fp_op1_o = 32'b0;
        fp_op2_o = 32'b0;
        fp_op3_o = 32'b0;
        fp_valid_o = 1'b0;
        fp_opcode_o = 6'b0;
        fp_rnd_mode_o = 3'b0;
        fp_we_o = 1'b0;
        fp_waddr_o = rd;
        imm1 = 32'b0;
        imm2 = 32'b0;
        mem_offset = 32'b0;
        br = 1'b0;
        br_addr = 32'b0;
        link_addr = 32'b0;
        inst_valid = 1'b0;

        serializing_o = 1'b0;
        exc_valid_o = 1'b0;
        exc_cause_o = 32'b0;
        exc_tval_o = 32'b0;
        is_mret_o = 1'b0;
        next_pc_o = pc_plus_inst_len;

        csr_en_o = 1'b0;
        csr_we_o = 1'b0;
        csr_cmd_o = `CSR_CMD_NONE;
        csr_addr_o = csr_imm12;
        // NOTE: csr_wdata_o is driven exclusively by the dedicated CSR
        // write-data always block below.  Assigning it here as well would
        // create a multi-driver race condition (two always @(*) blocks
        // writing the same reg), which can cause the CSR commit value to
        // be silently zeroed depending on simulator evaluation order.
        csr_use_imm_d = 1'b0;
        csr_zimm_d = 5'b0;
        fp_use_gpr_rs1 = 1'b0;
        fp_use_fpr_rs1 = 1'b0;
        fp_use_fpr_rs2 = 1'b0;
        fp_use_fpr_rs3 = 1'b0;
        fp_store_use_rs2 = 1'b0;
        stallreq_for_csr_fflags = 1'b0;
        stallreq_for_fpr_load = 1'b0;

        if (!rst && id_valid_i && illegal_c_i) begin
            exc_valid_o = 1'b1;
            exc_cause_o = `EXC_ILLEGAL_INST;
            exc_tval_o = raw_inst_i;
            inst_valid = 1'b0;
        end else if (!rst && id_valid_i) begin
            case (opcode)
                // U-type immediate path.
                `OP_LUI: begin
                    aluop = `EXE_ADD_OP;
                    alusel = `EXE_RES_ARITH;
                    we = 1'b1;
                    imm1 = {U_imm, 12'b0};
                    inst_valid = 1'b1;
                end
                // AUIPC uses PC-relative add in EX datapath.
                `OP_AUIPC: begin
                    aluop = `EXE_ADD_OP;
                    alusel = `EXE_RES_ARITH;
                    we = 1'b1;
                    imm1 = {U_imm, 12'b0};
                    imm2 = pc;
                    inst_valid = 1'b1;
                end
                // JAL/JALR still redirect in ID for latency, but alignment
                // faults are converted to exception markers here.
                `OP_JAL: begin
                    aluop = `EXE_JAL_OP;
                    alusel = `EXE_RES_JUMP_BRANCH;
                    we = 1'b1;
                    br = 1'b1;
                    br_addr = pc_plus_J_imm;
                    link_addr = pc_plus_inst_len;
                    next_pc_o = pc_plus_J_imm;
                    inst_valid = 1'b1;
                    if (pc_plus_J_imm[0] != 1'b0) begin
                        // Do not redirect to bad target.
                        // Mark as instruction-address-misaligned exception.
                        br = 1'b0;
                        next_pc_o = pc_plus_inst_len;
                        exc_valid_o = 1'b1;
                        exc_cause_o = `EXC_INST_ADDR_MISALIGNED;
                        exc_tval_o = pc_plus_J_imm;
                    end
                end
                `OP_JALR: begin
                    // Per RISC-V spec, JALR requires funct3 == 3'b000.
                    // Any other funct3 encoding is illegal.
                    if (funct3 == 3'b000) begin
                        aluop = `EXE_JALR_OP;
                        alusel = `EXE_RES_JUMP_BRANCH;
                        re1 = 1'b1;
                        reg_addr1 = rs;
                        we = 1'b1;
                        br = 1'b1;
                        br_addr = jalr_target;
                        link_addr = pc_plus_inst_len;
                        next_pc_o = jalr_target;
                        inst_valid = 1'b1;
                        if (jalr_target[0] != 1'b0) begin
                            // Same policy as JAL: exception wins over redirect.
                            br = 1'b0;
                            next_pc_o = pc_plus_inst_len;
                            exc_valid_o = 1'b1;
                            exc_cause_o = `EXC_INST_ADDR_MISALIGNED;
                            exc_tval_o = jalr_target;
                        end
                    end else begin
                        // Invalid funct3 for JALR opcode -> illegal instruction.
                        inst_valid = 1'b0;
                    end
                end
                // Conditional branch resolution remains in ID.
                // This keeps the original low-latency branch behavior.
                `OP_BRANCH: begin
                    alusel = `EXE_RES_JUMP_BRANCH;
                    re1 = 1'b1;
                    re2 = 1'b1;
                    reg_addr1 = rs;
                    reg_addr2 = rt;
                    inst_valid = 1'b1;
                    case (funct3)
                        `FUNCT3_BEQ: begin
                            aluop = `EXE_BEQ_OP;
                            if (reg1_reg2_eq) begin
                                br = 1'b1;
                                br_addr = pc_plus_B_imm;
                                next_pc_o = pc_plus_B_imm;
                            end
                        end
                        `FUNCT3_BNE: begin
                            aluop = `EXE_BNE_OP;
                            if (reg1_reg2_ne) begin
                                br = 1'b1;
                                br_addr = pc_plus_B_imm;
                                next_pc_o = pc_plus_B_imm;
                            end
                        end
                        `FUNCT3_BLT: begin
                            aluop = `EXE_BLT_OP;
                            if (reg1_reg2_lt) begin
                                br = 1'b1;
                                br_addr = pc_plus_B_imm;
                                next_pc_o = pc_plus_B_imm;
                            end
                        end
                        `FUNCT3_BGE: begin
                            aluop = `EXE_BGE_OP;
                            if (reg1_reg2_ge) begin
                                br = 1'b1;
                                br_addr = pc_plus_B_imm;
                                next_pc_o = pc_plus_B_imm;
                            end
                        end
                        `FUNCT3_BLTU: begin
                            aluop = `EXE_BLTU_OP;
                            if (reg1_reg2_ltu) begin
                                br = 1'b1;
                                br_addr = pc_plus_B_imm;
                                next_pc_o = pc_plus_B_imm;
                            end
                        end
                        `FUNCT3_BGEU: begin
                            aluop = `EXE_BGEU_OP;
                            if (reg1_reg2_geu) begin
                                br = 1'b1;
                                br_addr = pc_plus_B_imm;
                                next_pc_o = pc_plus_B_imm;
                            end
                        end
                        default: inst_valid = 1'b0;
                    endcase
                    if (br && (pc_plus_B_imm[0] != 1'b0)) begin
                        // Taken branch with bad target becomes exception.
                        // Not-taken branch remains normal instruction-length fall-through.
                        br = 1'b0;
                        next_pc_o = pc_plus_inst_len;
                        exc_valid_o = 1'b1;
                        exc_cause_o = `EXC_INST_ADDR_MISALIGNED;
                        exc_tval_o = pc_plus_B_imm;
                    end
                end
                // Effective address is built later in EX, while width/type
                // is encoded by aluop here.
                `OP_LOAD: begin
                    alusel = `EXE_RES_LOAD_STORE;
                    re1 = 1'b1;
                    reg_addr1 = rs;
                    we = 1'b1;
                    mem_offset = {{20{I_imm[11]}}, I_imm};
                    inst_valid = 1'b1;
                    case (funct3)
                        `FUNCT3_LB : aluop = `EXE_LB_OP;
                        `FUNCT3_LH : aluop = `EXE_LH_OP;
                        `FUNCT3_LW : aluop = `EXE_LW_OP;
                        `FUNCT3_LBU: aluop = `EXE_LBU_OP;
                        `FUNCT3_LHU: aluop = `EXE_LHU_OP;
                        default: inst_valid = 1'b0;
                    endcase
                end
                // RV32F memory load instruction: FLW
                `OP_LOAD_FP: begin
                    alusel = `EXE_RES_LOAD_STORE;
                    re1 = 1'b1;
                    reg_addr1 = rs;
                    mem_offset = {{20{I_imm[11]}}, I_imm};
                    inst_valid = 1'b1;
                    case (funct3)
                        3'b010: begin
                            aluop = `EXE_FLW_OP;
                            fp_we_o = 1'b1;
                            fp_waddr_o = rd;
                        end
                        default: inst_valid = 1'b0;
                    endcase
                end
                // Store has no GPR writeback; retirement completion is handled
                // by MEM wait-for-done policy.
                `OP_STORE: begin
                    alusel = `EXE_RES_LOAD_STORE;
                    re1 = 1'b1;
                    re2 = 1'b1;
                    reg_addr1 = rs;
                    reg_addr2 = rt;
                    we = 1'b0;
                    mem_offset = {{20{S_imm[11]}}, S_imm};
                    inst_valid = 1'b1;
                    case (funct3)
                        `FUNCT3_SB: aluop = `EXE_SB_OP;
                        `FUNCT3_SH: aluop = `EXE_SH_OP;
                        `FUNCT3_SW: aluop = `EXE_SW_OP;
                        default: inst_valid = 1'b0;
                    endcase
                end
                // RV32F memory store instruction: FSW
                `OP_STORE_FP: begin
                    alusel = `EXE_RES_LOAD_STORE;
                    re1 = 1'b1;
                    reg_addr1 = rs;
                    we = 1'b0;
                    mem_offset = {{20{S_imm[11]}}, S_imm};
                    inst_valid = 1'b1;
                    case (funct3)
                        3'b010: begin
                            aluop = `EXE_FSW_OP;
                            fpr_re2 = 1'b1;
                            fpr_addr2 = rt;
                            fp_use_fpr_rs2 = 1'b1;
                            fp_store_use_rs2 = 1'b1;
                        end
                        default: inst_valid = 1'b0;
                    endcase
                end
                // I-type ALU operations.
                `OP_OP_IMM: begin
                    re1 = 1'b1;
                    reg_addr1 = rs;
                    we = 1'b1;
                    inst_valid = 1'b1;
                    case (funct3)
                        `FUNCT3_ADDI: begin aluop = `EXE_ADD_OP;  alusel = `EXE_RES_ARITH; imm2 = {{20{I_imm[11]}}, I_imm}; end
                        `FUNCT3_SLTI: begin aluop = `EXE_SLT_OP;  alusel = `EXE_RES_ARITH; imm2 = {{20{I_imm[11]}}, I_imm}; end
                        `FUNCT3_SLTIU:begin aluop = `EXE_SLTU_OP; alusel = `EXE_RES_ARITH; imm2 = {{20{I_imm[11]}}, I_imm}; end
                        `FUNCT3_XORI: begin aluop = `EXE_XOR_OP;  alusel = `EXE_RES_LOGIC; imm2 = {{20{I_imm[11]}}, I_imm}; end
                        `FUNCT3_ORI:  begin aluop = `EXE_OR_OP;   alusel = `EXE_RES_LOGIC; imm2 = {{20{I_imm[11]}}, I_imm}; end
                        `FUNCT3_ANDI: begin aluop = `EXE_AND_OP;  alusel = `EXE_RES_LOGIC; imm2 = {{20{I_imm[11]}}, I_imm}; end
                        `FUNCT3_SLLI: begin
                            alusel = `EXE_RES_SHIFT;
                            imm2 = {27'b0, rt};
                            if (funct7 == `FUNCT7_SLLI) aluop = `EXE_SLL_OP;
                            else inst_valid = 1'b0;
                        end
                        `FUNCT3_SRLI_SRAI: begin
                            alusel = `EXE_RES_SHIFT;
                            imm2 = {27'b0, rt};
                            if (funct7 == `FUNCT7_SRLI) aluop = `EXE_SRL_OP;
                            else if (funct7 == `FUNCT7_SRAI) aluop = `EXE_SRA_OP;
                            else inst_valid = 1'b0;
                        end
                        default: inst_valid = 1'b0;
                    endcase
                end
                // R-type ALU operations.
                `OP_OP: begin
                    re1 = 1'b1;
                    re2 = 1'b1;
                    reg_addr1 = rs;
                    reg_addr2 = rt;
                    we = 1'b1;
                    inst_valid = 1'b1;
                    case (funct3)
                        `FUNCT3_ADD_SUB: begin
                            if (funct7 == `FUNCT7_M) begin
                                // RV32M MUL uses funct3=000 under OP opcode.
                                alusel = `EXE_RES_MUL;
                                aluop = `EXE_MUL_OP;
                            end else begin
                                alusel = `EXE_RES_ARITH;
                                if (funct7 == `FUNCT7_ADD) aluop = `EXE_ADD_OP;
                                else if (funct7 == `FUNCT7_SUB) aluop = `EXE_SUB_OP;
                                else inst_valid = 1'b0;
                            end
                        end
                        `FUNCT3_SLL: begin
                            if (funct7 == `FUNCT7_M) begin
                                // MULH: signed(rs1) x signed(rs2), high 32 bits.
                                alusel = `EXE_RES_MUL;
                                aluop = `EXE_MULH_OP;
                            end else begin
                                alusel = `EXE_RES_SHIFT;
                                if (funct7 == `FUNCT7_SLL) aluop = `EXE_SLL_OP;
                                else inst_valid = 1'b0;
                            end
                        end
                        `FUNCT3_SLT: begin
                            if (funct7 == `FUNCT7_M) begin
                                // MULHSU: signed(rs1) x unsigned(rs2), high 32 bits.
                                alusel = `EXE_RES_MUL;
                                aluop = `EXE_MULHSU_OP;
                            end else begin
                                alusel = `EXE_RES_ARITH;
                                if (funct7 == `FUNCT7_SLT) aluop = `EXE_SLT_OP;
                                else inst_valid = 1'b0;
                            end
                        end
                        `FUNCT3_SLTU: begin
                            if (funct7 == `FUNCT7_M) begin
                                // MULHU: unsigned(rs1) x unsigned(rs2), high 32 bits.
                                alusel = `EXE_RES_MUL;
                                aluop = `EXE_MULHU_OP;
                            end else begin
                                alusel = `EXE_RES_ARITH;
                                if (funct7 == `FUNCT7_SLTU) aluop = `EXE_SLTU_OP;
                                else inst_valid = 1'b0;
                            end
                        end
                        `FUNCT3_XOR: begin
                            if (funct7 == `FUNCT7_M) begin
                                alusel = `EXE_RES_MUL;
                                aluop = `EXE_DIV_OP;
                            end else begin
                                alusel = `EXE_RES_LOGIC;
                                if (funct7 == `FUNCT7_XOR) aluop = `EXE_XOR_OP;
                                else inst_valid = 1'b0;
                            end
                        end
                        `FUNCT3_SRL_SRA: begin
                            if (funct7 == `FUNCT7_M) begin
                                alusel = `EXE_RES_MUL;
                                aluop = `EXE_DIVU_OP;
                            end else begin
                                alusel = `EXE_RES_SHIFT;
                                if (funct7 == `FUNCT7_SRL) aluop = `EXE_SRL_OP;
                                else if (funct7 == `FUNCT7_SRA) aluop = `EXE_SRA_OP;
                                else inst_valid = 1'b0;
                            end
                        end
                        `FUNCT3_OR: begin
                            if (funct7 == `FUNCT7_M) begin
                                alusel = `EXE_RES_MUL;
                                aluop = `EXE_REM_OP;
                            end else begin
                                alusel = `EXE_RES_LOGIC;
                                if (funct7 == `FUNCT7_OR) aluop = `EXE_OR_OP;
                                else inst_valid = 1'b0;
                            end
                        end
                        `FUNCT3_AND: begin
                            if (funct7 == `FUNCT7_M) begin
                                alusel = `EXE_RES_MUL;
                                aluop = `EXE_REMU_OP;
                            end else begin
                                alusel = `EXE_RES_LOGIC;
                                if (funct7 == `FUNCT7_AND) aluop = `EXE_AND_OP;
                                else inst_valid = 1'b0;
                            end
                        end
                        default: inst_valid = 1'b0;
                    endcase
                end
                // RV32F base instructions (single-precision only).
                `OP_FP: begin
                    alusel = `EXE_RES_FPU;
                    fp_valid_o = 1'b1;
                    fp_waddr_o = rd;
                    fp_rnd_mode_o = (funct3 == `FPU_RM_DYN) ? frm_i : funct3;
                    inst_valid = 1'b1;
                    case (funct7)
                        `FUNCT7_FADD: begin
                            if (!rm_legal) begin
                                inst_valid = 1'b0;
                            end else begin
                                fp_opcode_o = {1'b0, FP_OP_ADD};
                                fp_we_o = 1'b1;
                                fpr_re1 = 1'b1;
                                fpr_re2 = 1'b1;
                                fp_use_fpr_rs1 = 1'b1;
                                fp_use_fpr_rs2 = 1'b1;
                            end
                        end
                        `FUNCT7_FSUB: begin
                            if (!rm_legal) begin
                                inst_valid = 1'b0;
                            end else begin
                                fp_opcode_o = {1'b0, FP_OP_SUB};
                                fp_we_o = 1'b1;
                                fpr_re1 = 1'b1;
                                fpr_re2 = 1'b1;
                                fp_use_fpr_rs1 = 1'b1;
                                fp_use_fpr_rs2 = 1'b1;
                            end
                        end
                        `FUNCT7_FMUL: begin
                            if (!rm_legal) begin
                                inst_valid = 1'b0;
                            end else begin
                                fp_opcode_o = {1'b0, FP_OP_MUL};
                                fp_we_o = 1'b1;
                                fpr_re1 = 1'b1;
                                fpr_re2 = 1'b1;
                                fp_use_fpr_rs1 = 1'b1;
                                fp_use_fpr_rs2 = 1'b1;
                            end
                        end
                        `FUNCT7_FDIV: begin
                            if (!rm_legal) begin
                                inst_valid = 1'b0;
                            end else begin
                                fp_opcode_o = {1'b0, FP_OP_DIV};
                                fp_we_o = 1'b1;
                                fpr_re1 = 1'b1;
                                fpr_re2 = 1'b1;
                                fp_use_fpr_rs1 = 1'b1;
                                fp_use_fpr_rs2 = 1'b1;
                            end
                        end
                        `FUNCT7_FSQRT: begin
                            if (!rm_legal) begin
                                inst_valid = 1'b0;
                            end else if (rt == 5'b0) begin
                                fp_opcode_o = {1'b0, FP_OP_SQRT};
                                fp_we_o = 1'b1;
                                fpr_re1 = 1'b1;
                                fp_use_fpr_rs1 = 1'b1;
                            end else begin
                                inst_valid = 1'b0;
                            end
                        end
                        `FUNCT7_FMINMAX: begin
                            fp_we_o = 1'b1;
                            fpr_re1 = 1'b1;
                            fpr_re2 = 1'b1;
                            fp_use_fpr_rs1 = 1'b1;
                            fp_use_fpr_rs2 = 1'b1;
                            if (funct3 == 3'b000)
                                fp_opcode_o = {1'b0, FP_OP_MIN};
                            else if (funct3 == 3'b001)
                                fp_opcode_o = {1'b0, FP_OP_MAX};
                            else
                                inst_valid = 1'b0;
                        end
                        `FUNCT7_FCMP: begin
                            we = 1'b1;
                            fpr_re1 = 1'b1;
                            fpr_re2 = 1'b1;
                            fp_use_fpr_rs1 = 1'b1;
                            fp_use_fpr_rs2 = 1'b1;
                            if (funct3 == 3'b010)
                                fp_opcode_o = {1'b0, FP_OP_CMP_EQ};
                            else if (funct3 == 3'b001)
                                fp_opcode_o = {1'b0, FP_OP_CMP_LT};
                            else if (funct3 == 3'b000)
                                fp_opcode_o = {1'b0, FP_OP_CMP_LE};
                            else
                                inst_valid = 1'b0;
                        end
                        `FUNCT7_FCVT_W_S: begin
                            if (!rm_legal) begin
                                inst_valid = 1'b0;
                            end else begin
                                we = 1'b1;
                                fpr_re1 = 1'b1;
                                fp_use_fpr_rs1 = 1'b1;
                                if (rt == 5'b00000)
                                    fp_opcode_o = {1'b0, FP_OP_F2I};
                                else if (rt == 5'b00001)
                                    fp_opcode_o = {1'b0, FP_OP_F2IU};
                                else
                                    inst_valid = 1'b0;
                            end
                        end
                        `FUNCT7_FCVT_S_W: begin
                            if (!rm_legal) begin
                                inst_valid = 1'b0;
                            end else begin
                                fp_we_o = 1'b1;
                                re1 = 1'b1;
                                reg_addr1 = rs;
                                fp_use_gpr_rs1 = 1'b1;
                                if (rt == 5'b00000)
                                    fp_opcode_o = {1'b0, FP_OP_I2F};
                                else if (rt == 5'b00001)
                                    fp_opcode_o = {1'b0, FP_OP_I2FU};
                                else
                                    inst_valid = 1'b0;
                            end
                        end
                        `FUNCT7_FSGNJ: begin
                            fp_we_o = 1'b1;
                            fpr_re1 = 1'b1;
                            fpr_re2 = 1'b1;
                            fp_use_fpr_rs1 = 1'b1;
                            fp_use_fpr_rs2 = 1'b1;
                            if (funct3 == 3'b000)
                                fp_opcode_o = {1'b0, FP_OP_SGNJ};
                            else if (funct3 == 3'b001)
                                fp_opcode_o = {1'b0, FP_OP_SGNJN};
                            else if (funct3 == 3'b010)
                                fp_opcode_o = {1'b0, FP_OP_SGNJX};
                            else
                                inst_valid = 1'b0;
                        end
                        `FUNCT7_FCLASS: begin
                            if (rt == 5'b0 && funct3 == 3'b001) begin
                                we = 1'b1;
                                fpr_re1 = 1'b1;
                                fp_use_fpr_rs1 = 1'b1;
                                fp_opcode_o = {1'b0, FP_OP_CLASSIFY};
                            end else if (rt == 5'b0 && funct3 == 3'b000) begin
                                // FMV.X.W (user alias: FMV.W.S): raw bit move FPR->GPR.
                                we = 1'b1;
                                fp_valid_o = 1'b0;
                                fpr_re1 = 1'b1;
                                fp_use_fpr_rs1 = 1'b1;
                                fp_opcode_o = {1'b0, FP_OP_FMV_X_W};
                            end else begin
                                inst_valid = 1'b0;
                            end
                        end
                        `FUNCT7_FMV_W_X: begin
                            // FMV.W.X: raw bit move GPR->FPR.
                            if (rt == 5'b0 && funct3 == 3'b000) begin
                                fp_valid_o = 1'b0;
                                fp_we_o = 1'b1;
                                re1 = 1'b1;
                                reg_addr1 = rs;
                                fp_use_gpr_rs1 = 1'b1;
                                fp_opcode_o = {1'b0, FP_OP_FMV_W_X};
                            end else begin
                                inst_valid = 1'b0;
                            end
                        end
                        default: begin
                            inst_valid = 1'b0;
                        end
                    endcase
                end
                `OP_FMADD, `OP_FMSUB, `OP_FNMSUB, `OP_FNMADD: begin
                    alusel = `EXE_RES_FPU;
                    fp_valid_o = 1'b1;
                    fp_waddr_o = rd;
                    fp_we_o = 1'b1;
                    fp_rnd_mode_o = (funct3 == `FPU_RM_DYN) ? frm_i : funct3;
                    fpr_re1 = 1'b1;
                    fpr_re2 = 1'b1;
                    fpr_re3 = 1'b1;
                    fp_use_fpr_rs1 = 1'b1;
                    fp_use_fpr_rs2 = 1'b1;
                    fp_use_fpr_rs3 = 1'b1;
                    inst_valid = (inst[26:25] == 2'b00) && rm_legal;
                    if (opcode == `OP_FMADD)
                        fp_opcode_o = {1'b0, FP_OP_FMADD};
                    else if (opcode == `OP_FMSUB)
                        fp_opcode_o = {1'b0, FP_OP_FMSUB};
                    else if (opcode == `OP_FNMADD)
                        fp_opcode_o = {1'b0, FP_OP_FNMADD};
                    else
                        fp_opcode_o = {1'b0, FP_OP_FNMSUB};
                end
                // Minimal policy:
                // FENCE legal as NOP, FENCE.I illegal in this project scope.
                `OP_MISC_MEM: begin
                    inst_valid = 1'b1;
                    if (funct3 == `FUNCT3_FENCE) begin
                        aluop = `EXE_FENCE_OP;
                        alusel = `EXE_RES_NOP;
                        // FENCE is a serializing instruction: front-end must stop fetching
                        // until this instruction retires at WB.
                        serializing_o = 1'b1;
                    end else begin
                        // FENCE.I and other MISC_MEM encodings are illegal in this design.
                        inst_valid = 1'b0;
                    end
                end
                `OP_SYSTEM: begin
                    // All SYSTEM/CSR ops are serializing in this minimal design.
                    // This simplifies CSR hazards and keeps behavior deterministic.
                    serializing_o = 1'b1;
                    inst_valid = 1'b1;
                    case (funct3)
                        `FUNCT3_SYS_PRIV: begin
                            // Privileged SYSTEM sub-ops with funct3=000.
                            // Per RISC-V spec, ECALL/EBREAK/MRET have fixed encoding:
                            //   ECALL:  imm12=000, rs1=0, rd=0
                            //   EBREAK: imm12=001, rs1=0, rd=0
                            //   MRET:   imm12=302, rs1=0, rd=0
                            // Any deviation from these fixed encodings is illegal.
                            case (csr_imm12)
                                12'h000: begin
                                    // ECALL: environment call from M-mode.
                                    // Must have rs1=0 and rd=0 per fixed encoding.
                                    if (rs == 5'b0 && rd == 5'b0) begin
                                        exc_valid_o = 1'b1;
                                        exc_cause_o = `EXC_ECALL_MMODE;
                                        exc_tval_o = 32'b0;
                                    end else begin
                                        // Invalid rs1/rd -> illegal instruction.
                                        inst_valid = 1'b0;
                                    end
                                end
                                12'h001: begin
                                    // EBREAK: breakpoint exception.
                                    // Must have rs1=0 and rd=0 per fixed encoding.
                                    if (rs == 5'b0 && rd == 5'b0) begin
                                        exc_valid_o = 1'b1;
                                        exc_cause_o = `EXC_BREAKPOINT;
                                        exc_tval_o = 32'b0;
                                    end else begin
                                        // Invalid rs1/rd -> illegal instruction.
                                        inst_valid = 1'b0;
                                    end
                                end
                                12'h302: begin
                                    // MRET is decoded in ID but committed in WB.
                                    // Must have rs1=0 and rd=0 per fixed encoding.
                                    if (rs == 5'b0 && rd == 5'b0) begin
                                        is_mret_o = 1'b1;
                                    end else begin
                                        // Invalid rs1/rd -> illegal instruction.
                                        inst_valid = 1'b0;
                                    end
                                end
                                default: begin
                                    // Unimplemented SYSTEM opcode -> illegal instruction.
                                    inst_valid = 1'b0;
                                end
                            endcase
                        end
                        // Zicsr read/modify/write operations.
                        `FUNCT3_CSRRW,
                        `FUNCT3_CSRRS,
                        `FUNCT3_CSRRC,
                        `FUNCT3_CSRRWI,
                        `FUNCT3_CSRRSI,
                        `FUNCT3_CSRRCI: begin
                            csr_en_o = 1'b1;
                            csr_addr_o = csr_imm12;
                            aluop = `EXE_ADD_OP;
                            alusel = `EXE_RES_ARITH;
                            imm1 = csr_rdata_i;
                            imm2 = 32'b0;
                            we = (rd != 5'b0);
                            csr_cmd_o = `CSR_CMD_NONE;
                            if (funct3 == `FUNCT3_CSRRW || funct3 == `FUNCT3_CSRRWI) begin
                                csr_cmd_o = `CSR_CMD_RW;
                                csr_we_o = 1'b1;
                            end else if (funct3 == `FUNCT3_CSRRS || funct3 == `FUNCT3_CSRRSI) begin
                                csr_cmd_o = `CSR_CMD_RS;
                                csr_we_o = (funct3 == `FUNCT3_CSRRS) ? (rs != 5'b0) : (zimm != 5'b0);
                            end else begin
                                csr_cmd_o = `CSR_CMD_RC;
                                csr_we_o = (funct3 == `FUNCT3_CSRRC) ? (rs != 5'b0) : (zimm != 5'b0);
                            end

                            if (funct3 == `FUNCT3_CSRRW || funct3 == `FUNCT3_CSRRS || funct3 == `FUNCT3_CSRRC) begin
                                re1 = 1'b1;
                                reg_addr1 = rs;
                                csr_use_imm_d = 1'b0;
                            end else begin
                                re1 = 1'b0;
                                csr_use_imm_d = 1'b1;
                                csr_zimm_d = zimm;
                            end

                            if (!csr_legal_i) begin
                                inst_valid = 1'b0;
                            end else if (csr_we_o && ((csr_imm12 == 12'h344) ||
                                                       (csr_imm12 == 12'h301) ||
                                                       (csr_imm12 == 12'hF11) ||
                                                       (csr_imm12 == 12'hF12) ||
                                                       (csr_imm12 == 12'hF13) ||
                                                       (csr_imm12 == 12'hF14))) begin
                                // Read-only CSRs are not writable.
                                // - mip (0x344): updated by external interrupt controller only
                                // - misa (0x301): fixed value (RV32IM)
                                // - mvendorid/marchid/mimpid/mhartid (0xF11-0xF14): fixed 0
                                // Attempting to write these triggers illegal instruction.
                                inst_valid = 1'b0;
                            end
                        end
                        default: begin
                            inst_valid = 1'b0;
                        end
                    endcase
                end
                default: begin
                    inst_valid = 1'b0;
                end
            endcase

            if (!inst_valid) begin
                // Any unsupported or malformed encoding maps to illegal instruction.
                br = 1'b0;
                we = 1'b0;
                csr_en_o = 1'b0;
                csr_we_o = 1'b0;
                is_mret_o = 1'b0;
                fp_valid_o = 1'b0;
                fp_we_o = 1'b0;
                exc_valid_o = 1'b1;
                exc_cause_o = `EXC_ILLEGAL_INST;
                exc_tval_o = raw_inst_i;
            end

            // CSR read of fflags/fcsr must wait for pending FP exceptions to commit.
            if (csr_en_o && fp_fflags_pending_i) begin
                if ((csr_addr_o == 12'h001) || (csr_addr_o == 12'h003)) begin
                    stallreq_for_csr_fflags = 1'b1;
                end
            end

            if (stallreq_for_reg1_load || stallreq_for_reg2_load || !id_fire_i) begin
                // Never fire redirect while ID is blocked; otherwise branch
                // side effects and data movement can get out of sync.
                br = 1'b0;
                br_addr = 32'b0;
                next_pc_o = pc_plus_inst_len;
            end

            if (exc_valid_o || is_mret_o) begin
                // trap/mret control transfer is deferred to WB.
                br = 1'b0;
                br_addr = 32'b0;
            end

            // Predictor-aware redirect behavior.
            // Keep ID as the real control-flow decision point and only emit
            // redirect when prediction mismatches actual path, or for generic JALR.
            if (bp_id_fire) begin
                if (bp_cover) begin
                    if (bp_predicted_next_pc != bp_actual_next_pc) begin
                        br = 1'b1;
                        br_addr = bp_actual_next_pc;
                    end else begin
                        br = 1'b0;
                        br_addr = 32'b0;
                    end
                end else if (is_jalr) begin
                    br = 1'b1;
                    br_addr = jalr_target;
                end
            end

            // FP operand assembly: select between GPR rs1 and FPR operands.
            if (fp_use_gpr_rs1) begin
                fp_op1_o = rs1_fwd_val;
            end else if (fp_use_fpr_rs1) begin
                fp_op1_o = fp_rs1_fwd_val;
            end else begin
                fp_op1_o = 32'b0;
            end

            if (fp_use_fpr_rs2) begin
                fp_op2_o = fp_rs2_fwd_val;
            end else begin
                fp_op2_o = 32'b0;
            end

            if (fp_use_fpr_rs3) begin
                fp_op3_o = fp_rs3_fwd_val;
            end else begin
                fp_op3_o = 32'b0;
            end
        end
    end

    // Operand 1 with forwarding and load-use interlock.
    always @(*) begin
        stallreq_for_reg1_load = 1'b0;
        rs1_fwd_val = 32'b0;
        if (rst) begin
            rs1_fwd_val = 32'b0;
        end else if (re1 && prev_is_load && (ex_reg_waddr == reg_addr1) && (reg_addr1 != 5'b0)) begin
            stallreq_for_reg1_load = 1'b1;
            rs1_fwd_val = 32'b0;
        end else if (re1 && ex_we && (ex_reg_waddr == reg_addr1) && (reg_addr1 != 5'b0)) begin
            rs1_fwd_val = ex_reg_wdata;
        end else if (re1 && mem_we && (mem_reg_waddr == reg_addr1) && (reg_addr1 != 5'b0)) begin
            rs1_fwd_val = mem_reg_wdata;
        end else if (re1) begin
            rs1_fwd_val = reg_data1;
        end else begin
            rs1_fwd_val = imm1;
        end

        // CSR instruction writeback rd must read old CSR value,
        // while CSR write source still comes from forwarded rs1/zimm.
        if (csr_en_o)
            opv1 = imm1;
        else
            opv1 = rs1_fwd_val;
    end

    // Operand 2 with forwarding and load-use interlock.
    always @(*) begin
        stallreq_for_reg2_load = 1'b0;
        if (rst) begin
            opv2 = 32'b0;
        end else if (fp_store_use_rs2) begin
            opv2 = fp_rs2_fwd_val;
        end else if (re2 && prev_is_load && (ex_reg_waddr == reg_addr2) && (reg_addr2 != 5'b0)) begin
            stallreq_for_reg2_load = 1'b1;
            opv2 = 32'b0;
        end else if (re2 && ex_we && (ex_reg_waddr == reg_addr2) && (reg_addr2 != 5'b0)) begin
            opv2 = ex_reg_wdata;
        end else if (re2 && mem_we && (mem_reg_waddr == reg_addr2) && (reg_addr2 != 5'b0)) begin
            opv2 = mem_reg_wdata;
        end else if (re2) begin
            opv2 = reg_data2;
        end else begin
            opv2 = imm2;
        end
    end


    // FPR operand forwarding (no load-use interlock needed for FP ops).
    always @(*) begin
        if (rst || !fpr_re1) begin
            fp_rs1_fwd_val = 32'b0;
        end else if (prev_is_fpload && (ex_fp_waddr == fpr_addr1)) begin
            fp_rs1_fwd_val = 32'b0;
        end else if (ex_fp_we && (ex_fp_waddr == fpr_addr1)) begin
            fp_rs1_fwd_val = ex_fp_wdata;
        end else if (mem_fp_we && (mem_fp_waddr == fpr_addr1)) begin
            fp_rs1_fwd_val = mem_fp_wdata;
        end else begin
            fp_rs1_fwd_val = fpr_data1;
        end
    end

    always @(*) begin
        if (rst || !fpr_re2) begin
            fp_rs2_fwd_val = 32'b0;
        end else if (prev_is_fpload && (ex_fp_waddr == fpr_addr2)) begin
            fp_rs2_fwd_val = 32'b0;
        end else if (ex_fp_we && (ex_fp_waddr == fpr_addr2)) begin
            fp_rs2_fwd_val = ex_fp_wdata;
        end else if (mem_fp_we && (mem_fp_waddr == fpr_addr2)) begin
            fp_rs2_fwd_val = mem_fp_wdata;
        end else begin
            fp_rs2_fwd_val = fpr_data2;
        end
    end

    always @(*) begin
        if (rst || !fpr_re3) begin
            fp_rs3_fwd_val = 32'b0;
        end else if (prev_is_fpload && (ex_fp_waddr == fpr_addr3)) begin
            fp_rs3_fwd_val = 32'b0;
        end else if (ex_fp_we && (ex_fp_waddr == fpr_addr3)) begin
            fp_rs3_fwd_val = ex_fp_wdata;
        end else if (mem_fp_we && (mem_fp_waddr == fpr_addr3)) begin
            fp_rs3_fwd_val = mem_fp_wdata;
        end else begin
            fp_rs3_fwd_val = fpr_data3;
        end
    end

    // FLW is a memory-stage producer for FPRs, so dependent FP ops must wait.
    always @(*) begin
        stallreq_for_fpr_load = 1'b0;
        if (!rst) begin
            // EX-stage FLW hazard: destination FPR is not available yet.
            if (prev_is_fpload) begin
                if (fpr_re1 && (ex_fp_waddr == fpr_addr1))
                    stallreq_for_fpr_load = 1'b1;
                else if (fpr_re2 && (ex_fp_waddr == fpr_addr2))
                    stallreq_for_fpr_load = 1'b1;
                else if (fpr_re3 && (ex_fp_waddr == fpr_addr3))
                    stallreq_for_fpr_load = 1'b1;
            end

            // MEM-stage FLW hazard: keep stalling until mem_fp_we asserts,
            // then same-cycle forwarding via mem_fp_wdata can resolve it.
            if (!stallreq_for_fpr_load && mem_valid_i && (mem_aluop_i == `EXE_FLW_OP) && !mem_fp_we) begin
                if (fpr_re1 && (mem_fp_waddr == fpr_addr1))
                    stallreq_for_fpr_load = 1'b1;
                else if (fpr_re2 && (mem_fp_waddr == fpr_addr2))
                    stallreq_for_fpr_load = 1'b1;
                else if (fpr_re3 && (mem_fp_waddr == fpr_addr3))
                    stallreq_for_fpr_load = 1'b1;
            end
        end
    end



    // Final CSR write data composition.
    // Kept in a dedicated block for readability of CSR semantics.
    always @(*) begin
        csr_src = csr_use_imm_d ? {27'b0, csr_zimm_d} : rs1_fwd_val;
        case (csr_cmd_o)
            `CSR_CMD_RW: csr_wdata_o = csr_src;
            `CSR_CMD_RS: csr_wdata_o = csr_rdata_i | csr_src;
            `CSR_CMD_RC: csr_wdata_o = csr_rdata_i & (~csr_src);
            default: csr_wdata_o = 32'b0;
        endcase
    end

    always @(*) begin
        bp_branch_taken = 1'b0;
        if (is_branch) begin
            case (funct3)
                `FUNCT3_BEQ:  bp_branch_taken = reg1_reg2_eq;
                `FUNCT3_BNE:  bp_branch_taken = reg1_reg2_ne;
                `FUNCT3_BLT:  bp_branch_taken = reg1_reg2_lt;
                `FUNCT3_BGE:  bp_branch_taken = reg1_reg2_ge;
                `FUNCT3_BLTU: bp_branch_taken = reg1_reg2_ltu;
                `FUNCT3_BGEU: bp_branch_taken = reg1_reg2_geu;
                default: bp_branch_taken = 1'b0;
            endcase
        end
    end

    always @(*) begin
        bp_actual_taken = 1'b0;
        bp_actual_target = 32'b0;
        if (is_branch) begin
            bp_actual_taken = bp_branch_taken;
            bp_actual_target = pc_plus_B_imm;
        end else if (is_jal) begin
            bp_actual_taken = 1'b1;
            bp_actual_target = pc_plus_J_imm;
        end else if (is_jalr) begin
            bp_actual_taken = 1'b1;
            bp_actual_target = jalr_target;
        end

        bp_actual_next_pc = bp_actual_taken ? bp_actual_target : pc_plus_inst_len;
        bp_predicted_next_pc = (pred_en && pred_taken) ? pred_target : pc_plus_inst_len;

        bp_operate_en = 1'b0;
        bp_operate_pc = pc;
        bp_operate_index = pred_index;
        bp_add_entry = 1'b0;
        bp_pre_error = 1'b0;
        bp_pre_right = 1'b0;
        bp_target_error = 1'b0;
        bp_right_orien = 1'b0;
        bp_right_target = 32'b0;
        bp_push_ras = 1'b0;
        bp_pop_ras = 1'b0;

        if (bp_id_fire) begin
            if (bp_cover) begin
                bp_operate_pc = pc;
                bp_operate_index = pred_index;
                bp_pop_ras = is_ret;
                bp_push_ras = is_jal && (rd == `RA_REG);

                if (is_ret) begin
                    bp_operate_en = 1'b1;
                    bp_add_entry = !ret_site_hit;
                end else begin
                    if (bp_actual_taken && !pred_en) begin
                        bp_operate_en = 1'b1;
                        bp_add_entry = 1'b1;
                        bp_right_orien = 1'b1;
                        bp_right_target = bp_actual_target;
                    end else if (pred_en && bp_actual_taken && pred_taken && (pred_target == bp_actual_target)) begin
                        bp_operate_en = 1'b1;
                        bp_pre_right = 1'b1;
                        bp_right_orien = 1'b1;
                    end else if (pred_en && bp_actual_taken && pred_taken && (pred_target != bp_actual_target)) begin
                        bp_operate_en = 1'b1;
                        bp_target_error = 1'b1;
                        bp_right_orien = 1'b1;
                        bp_right_target = bp_actual_target;
                    end else if (pred_en && bp_actual_taken && !pred_taken) begin
                        bp_operate_en = 1'b1;
                        bp_pre_error = 1'b1;
                        bp_right_orien = 1'b1;
                        bp_right_target = bp_actual_target;
                    end else if (pred_en && !bp_actual_taken && pred_taken) begin
                        bp_operate_en = 1'b1;
                        bp_pre_error = 1'b1;
                        bp_right_orien = 1'b0;
                    end else if (pred_en && !bp_actual_taken && !pred_taken) begin
                        bp_operate_en = 1'b1;
                        bp_pre_right = 1'b1;
                        bp_right_orien = 1'b0;
                    end
                end
            end else if (is_jalr_call) begin
                bp_operate_en = 1'b1;
                bp_operate_pc = pc;
                bp_push_ras = 1'b1;
            end
        end
    end

endmodule
