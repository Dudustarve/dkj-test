`ifndef DEFINES_V
`define DEFINES_V

//==================  Debug/Config Switches ==================
// 取指队列深度配置（建议 >= 2）。
`define CFG_FETCH_QUEUE_DEPTH 4
// DCache store buffer 深度配置（建议 4 或 8）。
`define CFG_STORE_BUFFER_DEPTH 4
// PMU 开关配置：定义后开启 observe-only PMU。
//`define SYNTHESIS
`ifdef SYNTHESIS
    `undef PMU_EN
`else
    //`define PMU_EN
`endif

`define SIM_PERF
//==================  Instruction opcode in RISC-V ================== 
`define OP_LUI      7'b0110111
`define OP_AUIPC    7'b0010111
`define OP_JAL      7'b1101111
`define OP_JALR     7'b1100111
`define OP_BRANCH   7'b1100011
`define OP_LOAD     7'b0000011
`define OP_LOAD_FP  7'b0000111
`define OP_STORE    7'b0100011
`define OP_STORE_FP 7'b0100111
`define OP_OP_IMM   7'b0010011
`define OP_OP       7'b0110011
`define OP_MISC_MEM 7'b0001111
`define OP_SYSTEM   7'b1110011
`define OP_FP       7'b1010011
`define OP_FMADD    7'b1000011
`define OP_FMSUB    7'b1000111
`define OP_FNMSUB   7'b1001011
`define OP_FNMADD   7'b1001111

//================== Instruction funct3 in RISC-V ================== 
// JALR
`define FUNCT3_JALR 3'b000
// BRANCH
`define FUNCT3_BEQ  3'b000
`define FUNCT3_BNE  3'b001
`define FUNCT3_BLT  3'b100
`define FUNCT3_BGE  3'b101
`define FUNCT3_BLTU 3'b110
`define FUNCT3_BGEU 3'b111
// LOAD
`define FUNCT3_LB   3'b000
`define FUNCT3_LH   3'b001
`define FUNCT3_LW   3'b010
`define FUNCT3_LBU  3'b100
`define FUNCT3_LHU  3'b101
// STORE
`define FUNCT3_SB   3'b000
`define FUNCT3_SH   3'b001
`define FUNCT3_SW   3'b010
// OP-IMM
`define FUNCT3_ADDI      3'b000
`define FUNCT3_SLTI      3'b010
`define FUNCT3_SLTIU     3'b011
`define FUNCT3_XORI      3'b100
`define FUNCT3_ORI       3'b110
`define FUNCT3_ANDI      3'b111
`define FUNCT3_SLLI      3'b001
`define FUNCT3_SRLI_SRAI 3'b101
// OP
`define FUNCT3_ADD_SUB 3'b000
`define FUNCT3_SLL     3'b001
`define FUNCT3_SLT     3'b010
`define FUNCT3_SLTU    3'b011
`define FUNCT3_XOR     3'b100
`define FUNCT3_SRL_SRA 3'b101
`define FUNCT3_OR      3'b110
`define FUNCT3_AND     3'b111
// OP (RV32M)
`define FUNCT3_MUL    3'b000
`define FUNCT3_MULH   3'b001
`define FUNCT3_MULHSU 3'b010
`define FUNCT3_MULHU  3'b011
`define FUNCT3_DIV    3'b100
`define FUNCT3_DIVU   3'b101
`define FUNCT3_REM    3'b110
`define FUNCT3_REMU   3'b111
// MISC-MEM
`define FUNCT3_FENCE  3'b000
`define FUNCT3_FENCEI 3'b001
// SYSTEM
`define FUNCT3_SYS_PRIV 3'b000
`define FUNCT3_CSRRW    3'b001
`define FUNCT3_CSRRS    3'b010
`define FUNCT3_CSRRC    3'b011
`define FUNCT3_CSRRWI   3'b101
`define FUNCT3_CSRRSI   3'b110
`define FUNCT3_CSRRCI   3'b111

//================== Instruction funct7 in RV32F ==================
`define FUNCT7_FADD      7'b0000000
`define FUNCT7_FSUB      7'b0000100
`define FUNCT7_FMUL      7'b0001000
`define FUNCT7_FDIV      7'b0001100
`define FUNCT7_FSQRT     7'b0101100
`define FUNCT7_FSGNJ     7'b0010000
`define FUNCT7_FMINMAX   7'b0010100
`define FUNCT7_FCMP      7'b1010000
`define FUNCT7_FCVT_W_S  7'b1100000
`define FUNCT7_FCVT_S_W  7'b1101000
`define FUNCT7_FCLASS    7'b1110000
`define FUNCT7_FMV_X_W   7'b1110000
`define FUNCT7_FMV_W_X   7'b1111000

`define FPU_RM_DYN       3'b111

//================== Instruction funct7 in RISC-V ================== 
`define FUNCT7_SLLI 7'b0000000
// SRLI_SRAI
`define FUNCT7_SRLI 7'b0000000
`define FUNCT7_SRAI 7'b0100000
// ADD_SUB
`define FUNCT7_ADD  7'b0000000
`define FUNCT7_SUB  7'b0100000
`define FUNCT7_SLL  7'b0000000
`define FUNCT7_SLT  7'b0000000
`define FUNCT7_SLTU 7'b0000000
`define FUNCT7_XOR  7'b0000000
// SRL_SRA
`define FUNCT7_SRL 7'b0000000
`define FUNCT7_SRA 7'b0100000
`define FUNCT7_OR  7'b0000000
`define FUNCT7_AND 7'b0000000
// RV32M
`define FUNCT7_M   7'b0000001

//================== AluSel ================== 
`define EXE_RES_LOGIC       3'b001
`define EXE_RES_SHIFT       3'b010
`define EXE_RES_MOVE        3'b011
`define EXE_RES_NOP         3'b000
`define EXE_RES_ARITH       3'b100
`define EXE_RES_MUL         3'b101
`define EXE_RES_JUMP_BRANCH 3'b110
`define EXE_RES_LOAD_STORE  3'b111
`define EXE_RES_FPU         3'b011

//================== AluOp ==================

`define EXE_NOP_OP 0
`define EXE_AND_OP 1
`define EXE_OR_OP  2
`define EXE_XOR_OP 3

`define EXE_SLL_OP 5
`define EXE_SRL_OP 6
`define EXE_SRA_OP 7

`define EXE_ADD_OP  8
`define EXE_SLT_OP  9
`define EXE_SLTU_OP 10
`define EXE_SUB_OP  11

`define EXE_JAL_OP  12
`define EXE_JALR_OP 13
`define EXE_BEQ_OP  14
`define EXE_BNE_OP  15
`define EXE_BLT_OP  16
`define EXE_BGE_OP  17
`define EXE_BLTU_OP 18
`define EXE_BGEU_OP 19

`define EXE_LB_OP  20
`define EXE_LH_OP  21
`define EXE_LW_OP  22
`define EXE_LBU_OP 23
`define EXE_LHU_OP 24
`define EXE_SB_OP  25
`define EXE_SH_OP  26
`define EXE_SW_OP  27
`define EXE_FENCE_OP 28
`define EXE_MUL_OP    29
`define EXE_MULH_OP   30
`define EXE_MULHSU_OP 31
`define EXE_MULHU_OP  32
`define EXE_DIV_OP    33
`define EXE_DIVU_OP   34
`define EXE_REM_OP    35
`define EXE_REMU_OP   36
`define EXE_FLW_OP    37
`define EXE_FSW_OP    38

//================== SYSTEM/CSR ==================
`define CSR_CMD_NONE 2'b00
`define CSR_CMD_RW   2'b01
`define CSR_CMD_RS   2'b10
`define CSR_CMD_RC   2'b11

// Exception cause (synchronous)
`define EXC_INST_ADDR_MISALIGNED  32'd0
`define EXC_INST_ACCESS_FAULT      32'd1
`define EXC_ILLEGAL_INST           32'd2
`define EXC_BREAKPOINT             32'd3
`define EXC_LOAD_ADDR_MISALIGNED   32'd4
`define EXC_LOAD_ACCESS_FAULT      32'd5
`define EXC_STORE_ADDR_MISALIGNED  32'd6
`define EXC_STORE_ACCESS_FAULT     32'd7
`define EXC_ECALL_MMODE            32'd11

// Interrupt cause
`define INT_MSIP_MCAUSE            32'h8000_0003
`define INT_MTIP_MCAUSE            32'h8000_0007
`define INT_MEIP_MCAUSE            32'h8000_000B

// mip/mie interrupt bit index
`define MIP_MSIP_BIT               3
`define MIP_MTIP_BIT               7
`define MIP_MEIP_BIT               11

// Local uncached MMIO map
`define CLINT_BASE                 32'h0200_0000
`define CLINT_SIZE                 32'h0001_0000
`define PLIC_BASE                  32'h0C00_0000
`define PLIC_SIZE                  32'h0021_0000

// Minimal local PLIC configuration
`define PLIC_NUM_SRC               8
`define PLIC_PRIO_WIDTH            3

//==================  Hardware Properties ================== 

// Instruction Memory
`define InstAddrBus 31:0 
`define InstBus 31:0
`define InstMemNum 131072
`define InstMemNumLog2 17

// Register File
`define RegAddrBus 4:0
`define RegBus 31:0
`define RegNum 32
`define RegNumLog2 5
`define RA_REG 5'd1

// Branch predictor metadata
`define PredEn 0:0
`define PredTaken 0:0
`define PredTargetBus 31:0
`define PredIndexBus 4:0

// ALU
`define AluOpBus 7:0
`define AluSelBus 2:0

// Memory
`define MemAddrBus 31:0
`define MemAddrWidth 32
`define MemDataBus 31:0
`define MemDataWidth 32
`define ByteBus 7:0
`define DataMemNum 131072
`define DataMemNumLog2 17

//==================  SOC Modules ==================

// AXI Lite address map
`define AXIL_M0_PROG_ADDR_START 32'h0000_0000
`define AXIL_M0_PROG_ADDR_END 32'h0000_7FFF

`define AXIL_S1_DRAM_ADDR_START 32'h0000_8000
`define AXIL_S1_DRAM_ADDR_END 32'h0000_FFFF

`define AXIL_S2_TIMER_ADDR_START 32'h0001_0000
`define AXIL_S2_TIMER_ADDR_END 32'h0001_0FFF

`define AXIL_S3_UART_ADDR_START 32'h0001_1000
`define AXIL_S3_UART_ADDR_END 32'h0001_1FFF

`define AXIL_S4_RSV_ADDR_START 32'h0001_2000
`define AXIL_S4_RSV_ADDR_END 32'hFFFF_FFFF


// UART
`ifdef SYNTHESIS
    `define SYSTEM_CLK_FREQ 50000000
    `define UART_BAUD_RATE 115200
`else
    // 仿真
    `define SYSTEM_CLK_FREQ 25000000
    `define UART_BAUD_RATE 2500000
`endif // SYNTHESIS

`define UART_CLK_FREQ_HZ `SYSTEM_CLK_FREQ




`endif // DEFINES_V
