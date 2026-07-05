
`timescale 1ns/1ps

`include "defines.v"

// =============================================================================
// Module: riscv_cpu
//
// Function:
//   5-stage in-order RV32I core with minimal M-mode trap/interrupt support.
//
// Design idea:
//   - Keep branch redirect in ID for normal control flow latency
//   - Unify trap/MRET/interrupt effect at WB commit for precision
//   - Propagate valid/pc/next_pc + metadata across pipeline registers
//
// Responsibility:
//   - Orchestrate IF/ID/EX/MEM/WB stages
//   - Handle redirect/flush/stall arbitration
//   - Commit GPR/CSR writes and trap state transitions
// =============================================================================

module riscv_cpu (
    input  wire                       clk,
    input  wire                       rst,
    input  wire                       msip_i,
    input  wire                       mtip_i,
    input  wire                       meip_i,
    output wire                       local_re_o,
    output wire                       local_we_o,
    output wire [31:0]                local_addr_o,
    output wire [3:0]                 local_wstrb_o,
    output wire [31:0]                local_wdata_o,
    input  wire [31:0]                local_rdata_i,
    input  wire                       local_busy_i,
    input  wire                       local_done_i,
    input  wire                       local_error_i,
    output wire                       mmio_re_o,
    output wire                       mmio_we_o,
    output wire [31:0]                mmio_addr_o,
    output wire [3:0]                 mmio_wstrb_o,
    output wire [31:0]                mmio_wdata_o,
    input  wire [31:0]                mmio_rdata_i,
    input  wire                       mmio_busy_i,
    input  wire                       mmio_done_i,
    input  wire                       mmio_error_i,
    input  wire [2*`MemDataWidth-1:0] mem_data_i,
    input  wire [                1:0] mem_busy_i,
    input  wire [                1:0] mem_done_i,
    output wire [                3:0] mem_rwe_o,
    output wire [2*`MemAddrWidth-1:0] mem_addr_o,
    output wire [                7:0] mem_sel_o,
    output wire [2*`MemDataWidth-1:0] mem_data_o
);

    // Two memory channels are kept independent:
    //   - upper half bus: instruction path
    //   - lower half bus: data path
    // This preserves the original wrapper interface while allowing
    // precise retirement control inside this module.

    wire [1:0] icache_rwe;
    wire [`MemAddrBus] icache_addr;
    wire [`MemDataBus] icache_r_data;
    `ifdef PMU_EN
        // ICache PMU 观测信号：全部为 observe-only，不反向控制 cache。
        wire ic_pmu_access;
        wire ic_pmu_read_access;
        wire ic_pmu_write_access;
        wire ic_pmu_read_hit;
        wire ic_pmu_read_miss;
        wire ic_pmu_write_hit;
        wire ic_pmu_write_miss;
        wire ic_pmu_refill_start;
        wire ic_pmu_mem_read_req;
        wire ic_pmu_mem_write_req;
        wire ic_pmu_busy;
    `endif
    wire [`MemDataBus] icache_w_data;
    wire [3:0] icache_sel;
    wire icache_busy;
    wire icache_done;
    `ifdef PMU_EN
        // DCache core PMU 观测信号：纯 cache-array/miss-engine 语义。
        wire dc_core_pmu_access;
        wire dc_core_pmu_read_access;
        wire dc_core_pmu_write_access;
        wire dc_core_pmu_read_hit;
        wire dc_core_pmu_read_miss;
        wire dc_core_pmu_write_hit;
        wire dc_core_pmu_write_miss;
        wire dc_core_pmu_refill_start;
        wire dc_core_pmu_read_refill_start;
        wire dc_core_pmu_write_refill_start;
        wire dc_core_pmu_writeback_start;
        wire dc_core_pmu_mem_read_req;
        wire dc_core_pmu_mem_write_req;
        wire dc_core_pmu_busy;

        // StoreBuffer/Glue PMU 观测信号：前台调度 + 后台drain + SB状态。
        wire sb_pmu_alloc_ok;
        wire sb_pmu_alloc_block_full;
        wire sb_pmu_commit_mark;
        wire sb_pmu_flush_drop;
        wire sb_pmu_full_level;
        wire sb_pmu_nonempty_level;
        wire sb_pmu_has_committed_level;
        wire glue_pmu_load_full_forward;
        wire glue_pmu_load_partial_forward;
        wire glue_pmu_load_no_forward;
        wire glue_pmu_drain_launch;
        wire glue_pmu_drain_done;
        wire glue_pmu_drain_inflight;
        wire glue_pmu_busy;
    `endif

    assign icache_w_data = 32'b0;
    assign icache_sel = 4'b0000;
    assign icache_rwe[1] = 1'b0;

    cache #(.INDEX_BIT(4), .NASSOC(4)) icache0 (
        .clk           (clk),
        .rst           (rst),
        .rw_flag_      (icache_rwe),
        .addr_         (icache_addr),
        .read_data     (icache_r_data),
        .write_data_   (icache_w_data),
        .write_mask_   (icache_sel),
        .busy          (icache_busy),
        .done          (icache_done),
        .flush_flag    (1'b0),
        .flush_addr    (32'b0),
        .mem_rw_flag   (mem_rwe_o[3:2]),
        .mem_addr      (mem_addr_o[63:32]),
        .mem_read_data (mem_data_i[63:32]),
        .mem_write_data(mem_data_o[63:32]),
        .mem_write_mask(mem_sel_o[7:4]),
        .mem_busy      (mem_busy_i[1]),
        .mem_done      (mem_done_i[1])
        `ifdef PMU_EN
            ,
            .pmu_access_pulse_o(ic_pmu_access),
            .pmu_read_access_pulse_o(ic_pmu_read_access),
            .pmu_write_access_pulse_o(ic_pmu_write_access),
            .pmu_read_hit_pulse_o(ic_pmu_read_hit),
            .pmu_read_miss_pulse_o(ic_pmu_read_miss),
            .pmu_write_hit_pulse_o(ic_pmu_write_hit),
            .pmu_write_miss_pulse_o(ic_pmu_write_miss),
            .pmu_refill_start_pulse_o(ic_pmu_refill_start),
            .pmu_mem_read_req_pulse_o(ic_pmu_mem_read_req),
            .pmu_mem_write_req_pulse_o(ic_pmu_mem_write_req),
            .pmu_busy_level_o(ic_pmu_busy)
        `endif
    );

    wire [1:0] dcache_rwe;
    wire [`MemDataBus] dcache_r_data;
    wire dcache_busy;
    wire dcache_done;
    wire [1:0] dcache_core_rwe;
    wire [`MemAddrBus] dcache_core_addr;
    wire [`MemDataBus] dcache_core_r_data;
    wire [`MemDataBus] dcache_core_w_data;
    wire [3:0] dcache_core_w_mask;
    wire dcache_core_busy;
    wire dcache_core_done;
    wire dcache_storebuf_empty;
    wire dc_commit_store;
    wire dc_flush_uncommitted;

    wire [1:0] mem_req_rwe;
    wire [`MemAddrBus] mem_req_addr;
    wire [`MemDataBus] mem_req_wdata;
    wire [3:0] mem_req_sel;

    wire is_local_clint = (mem_req_addr >= `CLINT_BASE) && (mem_req_addr < (`CLINT_BASE + `CLINT_SIZE));
    wire is_local_plic  = (mem_req_addr >= `PLIC_BASE)  && (mem_req_addr < (`PLIC_BASE + `PLIC_SIZE));
    wire is_local_mmio  = is_local_clint || is_local_plic;
    wire is_ext_mmio = (!is_local_mmio) && (mem_req_addr > `AXIL_S1_DRAM_ADDR_END);

    wire [31:0] mem_rsp_data = is_local_mmio ? local_rdata_i :
                              (is_ext_mmio ? mmio_rdata_i : dcache_r_data);
    wire mem_rsp_busy = is_local_mmio ? local_busy_i :
                        (is_ext_mmio ? mmio_busy_i : dcache_busy);
    wire mem_rsp_done = is_local_mmio ? local_done_i :
                        (is_ext_mmio ? mmio_done_i : dcache_done);
    wire mem_rsp_error = is_local_mmio ? local_error_i :
                         (is_ext_mmio ? mmio_error_i : 1'b0);

    // Data path is fully decoupled: glue handles SB/scheduling, dcache is pure cache core.
    store_buffer_glue u_store_buffer_glue (
        .clk           (clk),
        .rst           (rst),
        .rw_flag_      (dcache_rwe),
        .addr_         (mem_req_addr),
        .read_data     (dcache_r_data),
        .write_data_   (mem_req_wdata),
        .write_mask_   (mem_req_sel),
        .busy          (dcache_busy),
        .done          (dcache_done),
        .commit_store_i(dc_commit_store),
        .flush_uncommitted_i(dc_flush_uncommitted),
        .storebuf_empty_o(dcache_storebuf_empty),
        .dc_rw_flag_o  (dcache_core_rwe),
        .dc_addr_o     (dcache_core_addr),
        .dc_read_data_i(dcache_core_r_data),
        .dc_write_data_o(dcache_core_w_data),
        .dc_write_mask_o(dcache_core_w_mask),
        .dc_busy_i     (dcache_core_busy),
        .dc_done_i     (dcache_core_done)
        `ifdef PMU_EN
            ,
            .pmu_sb_alloc_ok_pulse_o(sb_pmu_alloc_ok),
            .pmu_sb_alloc_block_full_pulse_o(sb_pmu_alloc_block_full),
            .pmu_sb_commit_mark_pulse_o(sb_pmu_commit_mark),
            .pmu_sb_flush_drop_pulse_o(sb_pmu_flush_drop),
            .pmu_sb_full_level_o(sb_pmu_full_level),
            .pmu_sb_nonempty_level_o(sb_pmu_nonempty_level),
            .pmu_sb_has_committed_level_o(sb_pmu_has_committed_level),
            .pmu_glue_load_full_forward_pulse_o(glue_pmu_load_full_forward),
            .pmu_glue_load_partial_forward_pulse_o(glue_pmu_load_partial_forward),
            .pmu_glue_load_no_forward_pulse_o(glue_pmu_load_no_forward),
            .pmu_glue_drain_launch_pulse_o(glue_pmu_drain_launch),
            .pmu_glue_drain_done_pulse_o(glue_pmu_drain_done),
            .pmu_glue_drain_inflight_level_o(glue_pmu_drain_inflight),
            .pmu_glue_busy_level_o(glue_pmu_busy)
        `endif
    );

    dcache dcache0 (
        .clk           (clk),
        .rst           (rst),
        .rw_flag_      (dcache_core_rwe),
        .addr_         (dcache_core_addr),
        .read_data     (dcache_core_r_data),
        .write_data_   (dcache_core_w_data),
        .write_mask_   (dcache_core_w_mask),
        .busy          (dcache_core_busy),
        .done          (dcache_core_done),
        .flush_flag    (1'b0),
        .flush_addr    (32'b0),
        .mem_rw_flag   (mem_rwe_o[1:0]),
        .mem_addr      (mem_addr_o[31:0]),
        .mem_read_data (mem_data_i[31:0]),
        .mem_write_data(mem_data_o[31:0]),
        .mem_write_mask(mem_sel_o[3:0]),
        .mem_busy      (mem_busy_i[0]),
        .mem_done      (mem_done_i[0])
        `ifdef PMU_EN
            ,
            .pmu_access_pulse_o(dc_core_pmu_access),
            .pmu_read_access_pulse_o(dc_core_pmu_read_access),
            .pmu_write_access_pulse_o(dc_core_pmu_write_access),
            .pmu_read_hit_pulse_o(dc_core_pmu_read_hit),
            .pmu_read_miss_pulse_o(dc_core_pmu_read_miss),
            .pmu_write_hit_pulse_o(dc_core_pmu_write_hit),
            .pmu_write_miss_pulse_o(dc_core_pmu_write_miss),
            .pmu_refill_start_pulse_o(dc_core_pmu_refill_start),
            .pmu_read_refill_start_pulse_o(dc_core_pmu_read_refill_start),
            .pmu_write_refill_start_pulse_o(dc_core_pmu_write_refill_start),
            .pmu_writeback_start_pulse_o(dc_core_pmu_writeback_start),
            .pmu_mem_read_req_pulse_o(dc_core_pmu_mem_read_req),
            .pmu_mem_write_req_pulse_o(dc_core_pmu_mem_write_req),
            .pmu_busy_level_o(dc_core_pmu_busy)
        `endif
    );

    assign dcache_rwe[0] = (!is_local_mmio) && (!is_ext_mmio) && mem_req_rwe[0];
    assign dcache_rwe[1] = (!is_local_mmio) && (!is_ext_mmio) && mem_req_rwe[1];

    assign local_re_o = is_local_mmio && mem_req_rwe[0];
    assign local_we_o = is_local_mmio && mem_req_rwe[1];
    assign local_addr_o = mem_req_addr;
    assign local_wstrb_o = mem_req_sel;
    assign local_wdata_o = mem_req_wdata;

    assign mmio_re_o = is_ext_mmio && mem_req_rwe[0];
    assign mmio_we_o = is_ext_mmio && mem_req_rwe[1];
    assign mmio_addr_o = mem_req_addr;
    assign mmio_wstrb_o = mem_req_sel;
    assign mmio_wdata_o = mem_req_wdata;

    localparam integer FETCH_QUEUE_DEPTH = `CFG_FETCH_QUEUE_DEPTH;

    wire stallreq_if;
    wire stallreq_id_raw;
    wire stallreq_id;
    wire stallreq_ex;
    wire stallreq_mem;

    wire id_ready_go;
    wire ex_ready_go;
    wire mem_ready_go;
    wire wb_ready_go;
    wire id_allowin;
    wire ex_allowin;
    wire mem_allowin;
    wire id_fire;
    wire ex_fire;
    wire mem_fire;
    wire id_block;
    wire ex_block;
    wire mem_block;

    wire [`InstAddrBus] pc;

    wire if_pending_valid;
    wire [`InstAddrBus] if_pending_pc;

    wire ifq_push_valid;
    wire ifq_push_ready;
    wire [`InstAddrBus] ifq_push_pc;
    wire [`InstBus] ifq_push_inst;
    wire ifq_push_is_compressed;
    wire ifq_push_two_ready;
    wire ifq_push1_valid;
    wire [`InstAddrBus] ifq_push1_pc;
    wire [`InstBus] ifq_push1_inst;
    wire ifq_push1_is_compressed;
    wire ifq_push1_pred_en;
    wire ifq_push1_pred_taken;
    wire [`PredTargetBus] ifq_push1_pred_target;
    wire ifq_push1_ret_site_hit;
    wire [`PredIndexBus] ifq_push1_pred_index;
    wire ifq_push_pred_en;
    wire ifq_push_pred_taken;
    wire [`PredTargetBus] ifq_push_pred_target;
    wire ifq_push_ret_site_hit;
    wire [`PredIndexBus] ifq_push_pred_index;

    wire ifq_pop_valid;
    wire ifq_pop_ready;
    wire [`InstAddrBus] ifq_pop_pc;
    wire [`InstBus] ifq_pop_inst;
    wire ifq_pop_is_compressed;
    wire ifq_pop_pred_en;
    wire ifq_pop_pred_taken;
    wire [`PredTargetBus] ifq_pop_pred_target;
    wire ifq_pop_ret_site_hit;
    wire [`PredIndexBus] ifq_pop_pred_index;

    wire ifq_empty;
    wire ifq_nonempty;
    wire [`InstAddrBus] ifq_head_pc;

    wire ifq_push_fire;
    wire ifq_pop_fire;
    wire if_accept_valid;
    wire [`InstAddrBus] if_accept_next_pc;

    // Issue-side outputs from new pipelined stage_if (drive reg_pc advance)
    wire if_issue_fire;
    wire [`InstAddrBus] if_issue_next_pc;
    wire [`InstAddrBus] frontend_next_inst_pc;

    wire bp_fetch_en;
    wire [`InstAddrBus] bp_fetch_pc;
    wire bp_ret_en;
    wire bp_taken;
    wire [`InstAddrBus] bp_ret_pc;
    wire bp_ret_site_hit;
    wire [`PredIndexBus] bp_ret_index;

    wire [`InstAddrBus] id_pc;
    wire [`InstBus] id_raw_inst;
    wire id_is_compressed;
    wire [31:0] id_inst_decomp;
    wire [`InstBus] id_inst_decode;
    wire id_illegal_c;
    wire id_valid;
    wire id_pred_en;
    wire id_pred_taken;
    wire [`PredTargetBus] id_pred_target;
    wire id_ret_site_hit;
    wire [`PredIndexBus] id_pred_index;

    wire id_re1;
    wire id_re2;
    wire [`RegBus] id_reg_data1;
    wire [`RegBus] id_reg_data2;
    wire [`RegBus] id_fpr_data1;
    wire [`RegBus] id_fpr_data2;
    wire [`RegBus] id_fpr_data3;
    wire [`RegAddrBus] id_reg_addr1;
    wire [`RegAddrBus] id_reg_addr2;
    wire [`RegAddrBus] id_fpr_addr1;
    wire [`RegAddrBus] id_fpr_addr2;
    wire [`RegAddrBus] id_fpr_addr3;
    wire id_fpr_re1;
    wire id_fpr_re2;
    wire id_fpr_re3;

    wire id_redirect_valid;
    wire [`InstAddrBus] id_redirect_pc;
    wire id_redirect_valid_raw;
    wire [31:0] id_redirect_pc_raw;

    wire [`AluOpBus] id_aluop;
    wire [`AluSelBus] id_alusel;
    wire [`RegBus] id_opv1;
    wire [`RegBus] id_opv2;
    wire [`RegBus] id_fp_op1;
    wire [`RegBus] id_fp_op2;
    wire [`RegBus] id_fp_op3;
    wire id_fp_valid;
    wire [5:0] id_fp_opcode;
    wire [2:0] id_fp_rnd_mode;
    wire id_fp_we;
    wire [`RegAddrBus] id_fp_waddr;
    wire id_we;
    wire [`RegAddrBus] id_reg_waddr;
    wire [`InstAddrBus] id_link_addr;
    wire [`RegBus] id_mem_offset;
    wire bp_operate_en;
    wire [31:0] bp_operate_pc;
    wire [4:0] bp_operate_index;
    wire bp_add_entry;
    wire bp_pre_error;
    wire bp_pre_right;
    wire bp_target_error;
    wire bp_right_orien;
    wire [31:0] bp_right_target;
    wire bp_push_ras;
    wire bp_pop_ras;
    wire id_serializing;
    `ifdef PMU_EN
        // 来自 stage_id 的 PMU-only stall 原因分解信号。
        wire id_pmu_stall_reg1_load;
        wire id_pmu_stall_reg2_load;
        wire id_pmu_stall_fpr_load;
        wire id_pmu_stall_csr_fflags;
    `endif
    wire id_exc_valid;
    wire [31:0] id_exc_cause;
    wire [31:0] id_exc_tval;
    wire id_is_mret;
    wire [31:0] id_next_pc;
    wire id_csr_en;
    wire id_csr_we;
    wire [1:0] id_csr_cmd;
    wire [11:0] id_csr_addr;
    wire [31:0] id_csr_wdata;

    wire ex_valid;
    wire [`InstAddrBus] ex_pc;
    wire [31:0] ex_next_pc;
    wire [`AluOpBus] ex_aluop;
    wire [`AluSelBus] ex_alusel;
    wire [`RegBus] ex_opv1;
    wire [`RegBus] ex_opv2;
    wire [`RegBus] ex_fp_op1;
    wire [`RegBus] ex_fp_op2;
    wire [`RegBus] ex_fp_op3;
    wire ex_fp_valid;
    wire [5:0] ex_fp_opcode;
    wire [2:0] ex_fp_rnd_mode;
    wire ex_fp_we;
    wire [`RegAddrBus] ex_fp_waddr;
    wire [`RegAddrBus] ex_reg_waddr_i;
    wire ex_we_i;
    wire [`InstAddrBus] ex_link_addr;
    wire [`RegBus] ex_mem_offset;
    wire ex_serializing;
    wire ex_exc_valid;
    wire [31:0] ex_exc_cause;
    wire [31:0] ex_exc_tval;
    wire ex_is_mret;
    wire ex_csr_en;
    wire ex_csr_we;
    wire [1:0] ex_csr_cmd;
    wire [11:0] ex_csr_addr;
    wire [31:0] ex_csr_wdata;

    wire [`RegAddrBus] ex_reg_waddr_o;
    wire ex_we_o;
    wire [`RegBus] ex_reg_wdata;
    wire [`MemAddrBus] ex_mem_addr;
    wire [`AluOpBus] ex_aluop_o;
    wire [`RegBus] ex_rt_data;
    wire ex_fp_we_o;
    wire [`RegAddrBus] ex_fp_waddr_o;
    wire [`RegBus] ex_fp_wdata;
    wire [4:0] ex_fp_fflags;
    wire ex_fp_fflags_valid;

    wire mem_valid;
    wire [`InstAddrBus] mem_pc;
    wire [31:0] mem_next_pc;
    wire [`RegAddrBus] mem_reg_waddr_i;
    wire mem_we_i;
    wire [`RegBus] mem_reg_wdata_i;
    wire [`MemAddrBus] mem_mem_addr;
    wire [`AluOpBus] mem_aluop;
    wire [`RegBus] mem_rt_data;
    wire mem_fp_we;
    wire [`RegAddrBus] mem_fp_waddr;
    wire [`RegBus] mem_fp_wdata;
    wire [4:0] mem_fp_fflags;
    wire mem_fp_fflags_valid;
    wire mem_serializing;
    wire mem_exc_valid;
    wire [31:0] mem_exc_cause;
    wire [31:0] mem_exc_tval;
    wire mem_is_mret;
    wire mem_csr_en;
    wire mem_csr_we;
    wire [1:0] mem_csr_cmd;
    wire [11:0] mem_csr_addr;
    wire [31:0] mem_csr_wdata;

    wire mem_out_valid;
    wire [`InstAddrBus] mem_out_pc;
    wire [31:0] mem_out_next_pc;
    wire [`RegAddrBus] mem_reg_waddr_o;
    wire mem_we_o;
    wire [`RegBus] mem_reg_wdata_o;
    wire mem_out_serializing;
    wire mem_out_exc_valid;
    wire [31:0] mem_out_exc_cause;
    wire [31:0] mem_out_exc_tval;
    wire mem_out_is_mret;
    wire mem_out_fp_we;
    wire [`RegAddrBus] mem_out_fp_waddr;
    wire [`RegBus] mem_out_fp_wdata;
    wire [4:0] mem_out_fp_fflags;
    wire mem_out_fp_fflags_valid;
    wire mem_out_csr_en;
    wire mem_out_csr_we;
    wire [1:0] mem_out_csr_cmd;
    wire [11:0] mem_out_csr_addr;
    wire [31:0] mem_out_csr_wdata;
    wire mem_new_exc_flush;
    wire mem_interrupt_block;
    
    // =========================================================================
    // WB stage redirect signals for trap/interrupt/MRET
    // =========================================================================
    // wb_redirect_valid: asserted when WB stage needs to redirect PC due to:
    //   - Synchronous exception (trap)
    //   - MRET instruction commit
    //   - Post-retire interrupt after MRET
    // wb_redirect_pc: target PC for the redirect (from mtvec/mepc)
    // These must be declared before wb_kill_mem which depends on them.
    wire wb_redirect_valid;
    wire [31:0] wb_redirect_pc;
    
    // wb_kill_mem: when WB generates a redirect (trap/interrupt/MRET),
    // the current MEM instruction is younger and must be killed without
    // any architecturally visible side effect (especially for stores).
    // In MEM-alloc store-buffer architecture, this suppresses younger
    // MEM store-allocation request before it can enter dcache SB.
    wire wb_kill_mem = wb_redirect_valid;

    wire wb_valid;
    wire [`InstAddrBus] wb_pc;
    wire [31:0] wb_next_pc;
    wire [`RegAddrBus] wb_reg_waddr;
    wire wb_we;
    wire [`RegBus] wb_reg_wdata;
    wire wb_serializing;
    wire wb_exc_valid;
    wire [31:0] wb_exc_cause;
    wire [31:0] wb_exc_tval;
    wire wb_is_mret;
    wire wb_csr_en;
    wire wb_csr_we;
    wire [1:0] wb_csr_cmd;
    wire [11:0] wb_csr_addr;
    wire [31:0] wb_csr_wdata;
    // wb_is_store: indicates WB instruction is a store-class op.
    wire wb_is_store;
    // wb_store_*: store metadata carried to WB for commit classification.
    wire [`MemAddrBus] wb_mem_addr;
    wire [  `AluOpBus] wb_aluop;
    wire [    `RegBus] wb_rt_data;
    wire wb_fp_we;
    wire [`RegAddrBus] wb_fp_waddr;
    wire [    `RegBus] wb_fp_wdata;
    wire [4:0] wb_fp_fflags;
    wire wb_fp_fflags_valid;

    // Unified helper for store-op classification used by EX/WB/PMU paths.
    function is_store_op;
        input [`AluOpBus] op;
        begin
            case (op)
                `EXE_SB_OP,
                `EXE_SH_OP,
                `EXE_SW_OP,
                `EXE_FSW_OP: is_store_op = 1'b1;
                default: is_store_op = 1'b0;
            endcase
        end
    endfunction

    assign wb_is_store = is_store_op(wb_aluop);
    wire wb_is_local_clint = (wb_mem_addr >= `CLINT_BASE) && (wb_mem_addr < (`CLINT_BASE + `CLINT_SIZE));
    wire wb_is_local_plic  = (wb_mem_addr >= `PLIC_BASE)  && (wb_mem_addr < (`PLIC_BASE + `PLIC_SIZE));
    wire wb_is_local_mmio  = wb_is_local_clint || wb_is_local_plic;
    wire wb_is_ext_mmio = (!wb_is_local_mmio) && (wb_mem_addr > `AXIL_S1_DRAM_ADDR_END);
    wire wb_is_mmio = wb_is_local_mmio || wb_is_ext_mmio;

    wire [31:0] csr_rdata;
    wire csr_legal;
    wire [31:0] csr_mtvec;
    wire [31:0] csr_mepc;
    wire csr_mstatus_mie;
    wire csr_mstatus_mpie;
    wire csr_mie_msie;
    wire csr_mie_mtie;
    wire csr_mie_meie;
    wire csr_mip_msip;
    wire csr_mip_mtip;
    wire csr_mip_meip;

    wire [31:0] csr_fp_rdata;
    wire csr_fp_legal;
    wire [2:0] csr_fp_frm;
    wire [4:0] csr_fp_fflags;

    wire flush_if_id;
    wire flush_id_ex;
    wire flush_ex_mem;
    wire flush_mem_wb;
    wire ex_kill;

    wire if_redirect_valid;
    wire [31:0] if_redirect_pc;

    wire front_end_hold;
    wire older_serializing_active;
    wire id_serializing_drain_stall;

    reg  commit_we;
    reg  [`RegAddrBus] commit_waddr;
    reg  [31:0] commit_wdata;
    reg  commit_fp_we;
    reg  [`RegAddrBus] commit_fp_waddr;
    reg  [31:0] commit_fp_wdata;
    reg  commit_csr_we;
    reg  [11:0] commit_csr_addr;
    reg  [31:0] commit_csr_wdata;
    reg  commit_fflags_we;
    reg  [4:0] commit_fflags_set;
    reg  commit_trap_enter;
    reg  [31:0] commit_trap_mepc;
    reg  [31:0] commit_trap_mcause;
    reg  [31:0] commit_trap_mtval;
    reg  commit_mret;
    reg  wb_redirect_valid_r;
    reg  [31:0] wb_redirect_pc_r;

    wire wb_can_retire = wb_valid && !wb_exc_valid;
    reg post_mie;
    reg post_msie;
    reg post_mtie;
    reg post_meie;
    reg [31:0] post_mtvec;
    reg [31:0] post_retire_pc;

    // EX stage store detection: if EX has a store instruction, it will
    // issue a memory request in the next cycle (if not stalled). This must
    // block interrupt sampling to prevent interrupt from overtaking the store.
    wire ex_is_store = ex_valid && !ex_exc_valid && !ex_is_mret &&
                       is_store_op(ex_aluop);

    // Keep redirect outputs as pure wires so downstream logic sees
    // a single canonical WB redirect source.
    assign wb_redirect_valid = wb_redirect_valid_r;
    assign wb_redirect_pc = wb_redirect_pc_r;

    // ID redirect must bind to the cycle instruction truly leaves ID.
    assign id_redirect_valid = id_fire && (!id_exc_valid) && (!id_is_mret) && id_redirect_valid_raw;
    assign id_redirect_pc = id_redirect_pc_raw;

    // Redirect arbitration for IF follows architectural age order:
    // WB trap/mret/interrupt redirect has higher priority than ID branch.
    assign if_redirect_valid = wb_redirect_valid ? 1'b1 : id_redirect_valid;
    assign if_redirect_pc = wb_redirect_valid ? wb_redirect_pc : id_redirect_pc;

    // Flush policy:
    // 1) WB redirect flushes all younger pipeline stages.
    // 2) ID branch redirect only flushes IF/ID (normal control hazard).
    // 3) New MEM exception flushes younger stages immediately so the
    //    faulting instruction can advance alone to WB.
    assign flush_if_id = wb_redirect_valid || id_redirect_valid || mem_new_exc_flush;
    assign flush_id_ex = wb_redirect_valid || mem_new_exc_flush;
    assign flush_ex_mem = wb_redirect_valid || mem_new_exc_flush;
    // CRITICAL: WB redirect is generated by the oldest retirement candidate, so the
    // current MEM->WB transfer is necessarily younger and must be killed.
    //
    // IMPORTANT: Do NOT include mem_new_exc_flush in flush_mem_wb.
    // When MEM itself raises a new exception (e.g., load/store misaligned),
    // that faulting instruction MUST still advance into WB for precise trap commit.
    // Flushing MEM/WB would lose the faulting instruction and break precise exception.
    assign flush_mem_wb = wb_redirect_valid;
    // EX kill only comes from older-stage redirect/new MEM exception.
    // Do not use ID redirect here because it is younger than current EX.
    assign ex_kill = rst || wb_redirect_valid || mem_new_exc_flush;

    // dcache controls for store-buffer architecture:
    // - commit_store_i comes from WB architectural retire boundary
    // - flush_uncommitted_i removes only unretired SB entries on redirect/flush
    assign dc_commit_store = wb_can_retire && !wb_is_mret && wb_is_store && !wb_is_mmio;
    assign dc_flush_uncommitted = rst || wb_redirect_valid || mem_new_exc_flush;

`ifndef SYNTHESIS
    always @(posedge clk) begin
        if (!rst && dc_commit_store && wb_is_mmio) begin
            $display("ASSERT FAIL(riscv_cpu): MMIO store must not trigger dcache commit_store_i");
            $stop;
        end
    end
`endif

    // front_end_hold blocks new fetch while a serializing/system op or
    // pending exception/MRET is moving to WB.
    // Reason: avoid injecting younger instructions that would be killed,
    // and avoid CSR timing hazards without adding CSR bypass complexity.
    //
    // CRITICAL: mem_exc_valid must keep front_end_hold asserted even after
    // the faulting instruction leaves MEM and enters WB. Otherwise, there
    // would be a window where front_end_hold=0 before wb_redirect is generated,
    // allowing IF to issue wrong-path instructions.
    //
    // Design: front_end_hold is asserted when:
    // 1) Any pipeline stage has serializing/exception/MRET instruction, OR
    // 2) MEM just generated a new exception (mem_new_exc_flush) and WB hasn't
    //    yet generated redirect (wb_redirect_valid).
    assign older_serializing_active = (ex_valid && (ex_serializing || ex_exc_valid || ex_is_mret)) ||
                                      (mem_valid && (mem_serializing || mem_exc_valid || mem_is_mret)) ||
                                      (wb_valid && (wb_serializing || wb_exc_valid || wb_is_mret));
    
    // mem_new_exc_pending: MEM generated exception but WB redirect not yet asserted.
    // This covers the window between MEM exception detection and WB commit.
    wire mem_new_exc_pending = mem_new_exc_flush && !wb_redirect_valid;
    
    assign front_end_hold = (id_valid && (id_serializing || id_exc_valid || id_is_mret)) ||
                            older_serializing_active ||
                            mem_new_exc_pending;

    // fetch_block alone only stops IF issue; it does not stop an already
    // decoded younger instruction from marching into EX. When an older
    // serializing/trap/mret instruction is already ahead in EX/MEM/WB,
    // hold ID until that older instruction retires or flushes.
    assign id_serializing_drain_stall = id_valid && older_serializing_active;
    assign stallreq_id = stallreq_id_raw || id_serializing_drain_stall;

    // Conservative barrier-style handshake (non fully-elastic backend).
    assign id_ready_go = !stallreq_id;
    assign ex_ready_go = !stallreq_ex;
    assign mem_ready_go = !stallreq_mem;
    assign wb_ready_go = 1'b1;

    assign mem_block = mem_valid && !mem_ready_go;
    assign ex_block = ex_valid && !ex_ready_go;
    assign id_block = id_valid && !id_ready_go;

    assign mem_allowin = !mem_valid || mem_ready_go;
    assign ex_allowin = !mem_block && (!ex_valid || ex_ready_go);
    assign id_allowin = !mem_block && !ex_block && (!id_valid || id_ready_go);

    assign mem_fire = mem_valid && mem_ready_go;
    assign ex_fire = ex_valid && ex_ready_go && mem_allowin;
    assign id_fire = id_valid && id_ready_go && ex_allowin;

    assign ifq_push_fire = ifq_push_valid && ifq_push_ready;
    assign ifq_pop_ready = id_allowin;
    assign ifq_pop_fire = ifq_pop_valid && ifq_pop_ready;

    // PC advances on the ISSUE side (when icache accepts a new request),
    // not on the response/push side.  This is critical for sustaining
    // 1 inst/cycle with synchronous-SRAM icache.
    assign if_accept_valid = if_issue_fire;
    assign if_accept_next_pc = if_issue_next_pc;

    // PC update point with redirect priority encoded in reg_pc.
    reg_pc reg_pc0 (
        .clk(clk),
        .rst(rst),
        .wb_redirect_valid(wb_redirect_valid),
        .wb_redirect_pc(wb_redirect_pc),
        .id_redirect_valid(id_redirect_valid),
        .id_redirect_pc(id_redirect_pc),
        .if_accept_valid(if_accept_valid),
        .if_accept_next_pc(if_accept_next_pc),
        .pc_o(pc)
    );

    // IF stage consumes the already arbitrated redirect signal.
    // Reason: keep redirect ordering logic in one place.
    stage_if stage_if0 (
        .clk(clk),
        .rst(rst),
        .pc_i(pc),
        .mem_data_i(icache_r_data),
        .mem_busy(icache_busy),
        .mem_done(icache_done),
        .bp_ret_en(bp_ret_en),
        .bp_taken(bp_taken),
        .bp_ret_pc(bp_ret_pc),
        .bp_ret_site_hit(bp_ret_site_hit),
        .bp_ret_index(bp_ret_index),
        .redirect_valid(if_redirect_valid),
        .redirect_pc(if_redirect_pc),
        .fetch_block(front_end_hold), 
        .fq_push_ready(ifq_push_ready),
        .fq_push_two_ready(ifq_push_two_ready),
        .mem_new_exc_flush(mem_new_exc_flush),
        .mem_re(icache_rwe[0]),
        .mem_addr_o(icache_addr),
        .fq_push_valid(ifq_push_valid),
        .fq_push_pc(ifq_push_pc),
        .fq_push_inst(ifq_push_inst),
        .fq_push_is_compressed(ifq_push_is_compressed),
        .fq_push_pred_en(ifq_push_pred_en),
        .fq_push_pred_taken(ifq_push_pred_taken),
        .fq_push_pred_target(ifq_push_pred_target),
        .fq_push_ret_site_hit(ifq_push_ret_site_hit),
        .fq_push_pred_index(ifq_push_pred_index),
        .fq_push1_valid(ifq_push1_valid),
        .fq_push1_pc(ifq_push1_pc),
        .fq_push1_inst(ifq_push1_inst),
        .fq_push1_is_compressed(ifq_push1_is_compressed),
        .fq_push1_pred_en(ifq_push1_pred_en),
        .fq_push1_pred_taken(ifq_push1_pred_taken),
        .fq_push1_pred_target(ifq_push1_pred_target),
        .fq_push1_ret_site_hit(ifq_push1_ret_site_hit),
        .fq_push1_pred_index(ifq_push1_pred_index),
        .bp_fetch_en(bp_fetch_en),
        .bp_fetch_pc(bp_fetch_pc),
        .if_pending_valid_o(if_pending_valid),
        .if_pending_pc_o(if_pending_pc),
        .frontend_next_inst_pc_o(frontend_next_inst_pc),
        .if_issue_fire_o(if_issue_fire),
        .if_issue_next_pc_o(if_issue_next_pc),
        .stallreq(stallreq_if)
    );

    fetch_queue #(
        .DEPTH(FETCH_QUEUE_DEPTH)
    ) fetch_queue0 (
        .clk(clk),
        .rst(rst),
        .flush_i(flush_if_id),
        .push_valid(ifq_push_valid),
        .push_ready(ifq_push_ready),
        .push_two_ready(ifq_push_two_ready),
        .push_pc(ifq_push_pc),
        .push_inst(ifq_push_inst),
        .push_is_compressed(ifq_push_is_compressed),
        .push_pred_en(ifq_push_pred_en),
        .push_pred_taken(ifq_push_pred_taken),
        .push_pred_target(ifq_push_pred_target),
        .push_ret_site_hit(ifq_push_ret_site_hit),
        .push_pred_index(ifq_push_pred_index),
        .push1_valid(ifq_push1_valid),
        .push1_pc(ifq_push1_pc),
        .push1_inst(ifq_push1_inst),
        .push1_is_compressed(ifq_push1_is_compressed),
        .push1_pred_en(ifq_push1_pred_en),
        .push1_pred_taken(ifq_push1_pred_taken),
        .push1_pred_target(ifq_push1_pred_target),
        .push1_ret_site_hit(ifq_push1_ret_site_hit),
        .push1_pred_index(ifq_push1_pred_index),
        .pop_valid(ifq_pop_valid),
        .pop_ready(ifq_pop_ready),
        .pop_pc(ifq_pop_pc),
        .pop_inst(ifq_pop_inst),
        .pop_is_compressed(ifq_pop_is_compressed),
        .pop_pred_en(ifq_pop_pred_en),
        .pop_pred_taken(ifq_pop_pred_taken),
        .pop_pred_target(ifq_pop_pred_target),
        .pop_ret_site_hit(ifq_pop_ret_site_hit),
        .pop_pred_index(ifq_pop_pred_index),
        .empty_o(ifq_empty),
        .nonempty_o(ifq_nonempty),
        .head_pc_o(ifq_head_pc)
    );

    btb btb0 (
        .clk(clk),
        .reset(rst),
        .fetch_pc(bp_fetch_pc),
        .fetch_en(bp_fetch_en),
        .ret_pc(bp_ret_pc),
        .taken(bp_taken),
        .ret_en(bp_ret_en),
        .ret_site_hit(bp_ret_site_hit),
        .ret_index(bp_ret_index),
        .operate_en(bp_operate_en),
        .operate_pc(bp_operate_pc),
        .operate_link_addr(id_link_addr),
        .operate_index(bp_operate_index),
        .pop_ras(bp_pop_ras),
        .push_ras(bp_push_ras),
        .add_entry(bp_add_entry),
        .delete_entry(1'b0),
        .pre_error(bp_pre_error),
        .pre_right(bp_pre_right),
        .target_error(bp_target_error),
        .right_orien(bp_right_orien),
        .right_target(bp_right_target)
    );

    reg_if_id reg_if_id0 (
        .clk(clk),
        .rst(rst),
        .flush(flush_if_id),
        .allowin(id_allowin),
        .if_pc(ifq_pop_pc),
        .if_inst(ifq_pop_inst),
        .if_is_compressed(ifq_pop_is_compressed),
        .if_pred_en(ifq_pop_pred_en),
        .if_pred_taken(ifq_pop_pred_taken),
        .if_pred_target(ifq_pop_pred_target),
        .if_ret_site_hit(ifq_pop_ret_site_hit),
        .if_pred_index(ifq_pop_pred_index),
        .if_valid(ifq_pop_valid),
        .id_pc(id_pc),
        .id_inst(id_raw_inst),
        .id_is_compressed(id_is_compressed),
        .id_valid(id_valid),
        .id_pred_en(id_pred_en),
        .id_pred_taken(id_pred_taken),
        .id_pred_target(id_pred_target),
        .id_ret_site_hit(id_ret_site_hit),
        .id_pred_index(id_pred_index)
    );

    rvc_decompress u_rvc_decompress (
        .instr_c   (id_raw_inst[15:0]),
        .instr_32  (id_inst_decomp),
        .illegal_c (id_illegal_c)
    );

    assign id_inst_decode =
        id_is_compressed ? id_inst_decomp : id_raw_inst;

    // CSR state machine is externalized to keep WB commit logic readable.
    wire [11:0] csr_read_addr = id_inst_decode[31:20];
    wire csr_is_fp = (csr_read_addr == 12'h001) || (csr_read_addr == 12'h002) || (csr_read_addr == 12'h003);
    wire commit_csr_is_fp = (commit_csr_addr == 12'h001) || (commit_csr_addr == 12'h002) || (commit_csr_addr == 12'h003);

    csr_file csr_file0 (
        .clk(clk),
        .rst(rst),
        .msip_i(msip_i),
        .mtip_i(mtip_i),
        .meip_i(meip_i),
        .raddr_i(csr_read_addr),
        .rdata_o(csr_rdata),
        .raddr_legal_o(csr_legal),
        .wb_csr_we_i(commit_csr_we && !commit_csr_is_fp),
        .wb_csr_addr_i(commit_csr_addr),
        .wb_csr_wdata_i(commit_csr_wdata),
        .trap_enter_i(commit_trap_enter),
        .trap_mepc_i(commit_trap_mepc),
        .trap_mcause_i(commit_trap_mcause),
        .trap_mtval_i(commit_trap_mtval),
        .mret_i(commit_mret),
        .mtvec_o(csr_mtvec),
        .mepc_o(csr_mepc),
        .mstatus_mie_o(csr_mstatus_mie),
        .mstatus_mpie_o(csr_mstatus_mpie),
        .mie_msie_o(csr_mie_msie),
        .mie_mtie_o(csr_mie_mtie),
        .mie_meie_o(csr_mie_meie),
        .mip_msip_o(csr_mip_msip),
        .mip_mtip_o(csr_mip_mtip),
        .mip_meip_o(csr_mip_meip)
    );

    csr_fp csr_fp0 (
        .clk(clk),
        .rst(rst),
        .raddr_i(csr_read_addr),
        .rdata_o(csr_fp_rdata),
        .raddr_legal_o(csr_fp_legal),
        .wb_csr_we_i(commit_csr_we && commit_csr_is_fp),
        .wb_csr_addr_i(commit_csr_addr),
        .wb_csr_wdata_i(commit_csr_wdata),
        .fflags_we_i(commit_fflags_we),
        .fflags_set_i(commit_fflags_set),
        .frm_o(csr_fp_frm),
        .fflags_o(csr_fp_fflags)
    );

    wire [4:0] fflags_fwd = csr_fp_fflags | ((wb_valid && wb_fp_fflags_valid && !wb_exc_valid) ? wb_fp_fflags : 5'b0);
    wire [31:0] csr_fp_rdata_fwd = (csr_read_addr == 12'h001) ? {27'b0, fflags_fwd} :
                                  (csr_read_addr == 12'h002) ? {29'b0, csr_fp_frm} :
                                  (csr_read_addr == 12'h003) ? {24'b0, csr_fp_frm, fflags_fwd} :
                                  csr_fp_rdata;
    wire [31:0] csr_rdata_mux = csr_is_fp ? csr_fp_rdata_fwd : csr_rdata;
    wire csr_legal_mux = csr_is_fp ? csr_fp_legal : csr_legal;

    // FP exception flags are only committed at WB. Track any in-flight FP op
    // that can still produce fflags so ID can block fflags/fcsr access safely.
    wire fp_fflags_pending = (ex_valid && ex_fp_valid) || mem_out_fp_fflags_valid;

    // ID produces both data-path controls and architectural metadata
    // (exception/mret/serializing/next_pc).
    stage_id stage_id0 (
        .rst(rst),
        .id_valid_i(id_valid),
        .id_fire_i(id_fire),
        .pc(id_pc),
        .inst(id_inst_decode),
        .raw_inst_i(id_raw_inst),
        .id_is_compressed_i(id_is_compressed),
        .illegal_c_i(id_is_compressed && id_illegal_c),
        .pred_en(id_pred_en),
        .pred_taken(id_pred_taken),
        .pred_target(id_pred_target),
        .ret_site_hit(id_ret_site_hit),
        .pred_index(id_pred_index),
        .reg_data1(id_reg_data1),
        .reg_data2(id_reg_data2),
        .fpr_data1(id_fpr_data1),
        .fpr_data2(id_fpr_data2),
        .fpr_data3(id_fpr_data3),
        .ex_aluop(ex_aluop_o),
        .ex_we(ex_we_o),
        .ex_reg_wdata(ex_reg_wdata),
        .ex_reg_waddr(ex_reg_waddr_o),
        .ex_fp_we(ex_fp_we_o),
        .ex_fp_waddr(ex_fp_waddr_o),
        .ex_fp_wdata(ex_fp_wdata),
        .mem_we(mem_we_o),
        .mem_reg_wdata(mem_reg_wdata_o),
        .mem_reg_waddr(mem_reg_waddr_o),
        .mem_valid_i(mem_valid),
        .mem_aluop_i(mem_aluop),
        .mem_fp_we(mem_out_fp_we),
        .mem_fp_waddr(mem_out_fp_waddr),
        .mem_fp_wdata(mem_out_fp_wdata),
        .csr_rdata_i(csr_rdata_mux),
        .csr_legal_i(csr_legal_mux),
        .frm_i(csr_fp_frm),
        .fp_fflags_pending_i(fp_fflags_pending),
        .re1(id_re1),
        .re2(id_re2),
        .reg_addr1(id_reg_addr1),
        .reg_addr2(id_reg_addr2),
        .fpr_re1(id_fpr_re1),
        .fpr_re2(id_fpr_re2),
        .fpr_re3(id_fpr_re3),
        .fpr_addr1(id_fpr_addr1),
        .fpr_addr2(id_fpr_addr2),
        .fpr_addr3(id_fpr_addr3),
        .aluop(id_aluop),
        .alusel(id_alusel),
        .opv1(id_opv1),
        .opv2(id_opv2),
        .fp_op1_o(id_fp_op1),
        .fp_op2_o(id_fp_op2),
        .fp_op3_o(id_fp_op3),
        .fp_valid_o(id_fp_valid),
        .fp_opcode_o(id_fp_opcode),
        .fp_rnd_mode_o(id_fp_rnd_mode),
        .fp_we_o(id_fp_we),
        .fp_waddr_o(id_fp_waddr),
        .reg_waddr(id_reg_waddr),
        .we(id_we),
        .stallreq(stallreq_id_raw),
        .br(id_redirect_valid_raw),
        .br_addr(id_redirect_pc_raw),
        .link_addr(id_link_addr),
        .mem_offset(id_mem_offset),
        .serializing_o(id_serializing),
        .exc_valid_o(id_exc_valid),
        .exc_cause_o(id_exc_cause),
        .exc_tval_o(id_exc_tval),
        .is_mret_o(id_is_mret),
        .next_pc_o(id_next_pc),
        .csr_en_o(id_csr_en),
        .csr_we_o(id_csr_we),
        .csr_cmd_o(id_csr_cmd),
        .csr_addr_o(id_csr_addr),
        .csr_wdata_o(id_csr_wdata),
        .bp_operate_en(bp_operate_en),
        .bp_operate_pc(bp_operate_pc),
        .bp_operate_index(bp_operate_index),
        .bp_add_entry(bp_add_entry),
        .bp_pre_error(bp_pre_error),
        .bp_pre_right(bp_pre_right),
        .bp_target_error(bp_target_error),
        .bp_right_orien(bp_right_orien),
        .bp_right_target(bp_right_target),
        .bp_push_ras(bp_push_ras),
        .bp_pop_ras(bp_pop_ras)
    `ifdef PMU_EN
        ,
        .pmu_stall_reg1_load_o(id_pmu_stall_reg1_load),
        .pmu_stall_reg2_load_o(id_pmu_stall_reg2_load),
        .pmu_stall_fpr_load_o(id_pmu_stall_fpr_load),
        .pmu_stall_csr_fflags_o(id_pmu_stall_csr_fflags)
    `endif
    );

    // Only commit_* signals can modify architectural GPR state.
    // This prevents speculative side effects from younger stages.
    regfile regfile0 (
        .clk(clk),
        .rst(rst),
        .we(commit_we),
        .waddr(commit_waddr),
        .wdata(commit_wdata),
        .re1(id_re1),
        .re2(id_re2),
        .raddr1(id_reg_addr1),
        .raddr2(id_reg_addr2),
        .rdata1(id_reg_data1),
        .rdata2(id_reg_data2)
    );

    fpr fpr0 (
        .clk(clk),
        .rst(rst),
        .we(commit_fp_we),
        .waddr(commit_fp_waddr),
        .wdata(commit_fp_wdata),
        .re1(id_fpr_re1),
        .raddr1(id_fpr_addr1),
        .rdata1(id_fpr_data1),
        .re2(id_fpr_re2),
        .raddr2(id_fpr_addr2),
        .rdata2(id_fpr_data2),
        .re3(id_fpr_re3),
        .raddr3(id_fpr_addr3),
        .rdata3(id_fpr_data3)
    );

    // ID->EX carries metadata together with instruction payload,
    // so later stages can decide commit/trap using aligned context.
    reg_id_ex reg_id_ex0 (
        .clk(clk),
        .rst(rst),
        .flush(flush_id_ex),
        .allowin(ex_allowin),
        .id_valid(id_fire),
        .id_pc(id_pc),
        .id_next_pc(id_next_pc),
        .id_aluop(id_aluop),
        .id_alusel(id_alusel),
        .id_opv1(id_opv1),
        .id_opv2(id_opv2),
        .id_fp_op1(id_fp_op1),
        .id_fp_op2(id_fp_op2),
        .id_fp_op3(id_fp_op3),
        .id_fp_valid(id_fp_valid),
        .id_fp_opcode(id_fp_opcode),
        .id_fp_rnd_mode(id_fp_rnd_mode),
        .id_fp_we(id_fp_we),
        .id_fp_waddr(id_fp_waddr),
        .id_reg_waddr(id_reg_waddr),
        .id_we(id_we),
        .id_link_addr(id_link_addr),
        .id_mem_offset(id_mem_offset),
        .id_serializing(id_serializing),
        .id_exc_valid(id_exc_valid),
        .id_exc_cause(id_exc_cause),
        .id_exc_tval(id_exc_tval),
        .id_is_mret(id_is_mret),
        .id_csr_en(id_csr_en),
        .id_csr_we(id_csr_we),
        .id_csr_cmd(id_csr_cmd),
        .id_csr_addr(id_csr_addr),
        .id_csr_wdata(id_csr_wdata),
        .ex_valid(ex_valid),
        .ex_pc(ex_pc),
        .ex_next_pc(ex_next_pc),
        .ex_aluop(ex_aluop),
        .ex_alusel(ex_alusel),
        .ex_opv1(ex_opv1),
        .ex_opv2(ex_opv2),
        .ex_fp_op1(ex_fp_op1),
        .ex_fp_op2(ex_fp_op2),
        .ex_fp_op3(ex_fp_op3),
        .ex_fp_valid(ex_fp_valid),
        .ex_fp_opcode(ex_fp_opcode),
        .ex_fp_rnd_mode(ex_fp_rnd_mode),
        .ex_fp_we(ex_fp_we),
        .ex_fp_waddr(ex_fp_waddr),
        .ex_reg_waddr(ex_reg_waddr_i),
        .ex_we(ex_we_i),
        .ex_link_addr(ex_link_addr),
        .ex_mem_offset(ex_mem_offset),
        .ex_serializing(ex_serializing),
        .ex_exc_valid(ex_exc_valid),
        .ex_exc_cause(ex_exc_cause),
        .ex_exc_tval(ex_exc_tval),
        .ex_is_mret(ex_is_mret),
        .ex_csr_en(ex_csr_en),
        .ex_csr_we(ex_csr_we),
        .ex_csr_cmd(ex_csr_cmd),
        .ex_csr_addr(ex_csr_addr),
        .ex_csr_wdata(ex_csr_wdata)
    );

    // EX stays data-centric; no architectural side effects here.
    stage_ex stage_ex0 (
        .clk(clk),
        .rst(rst),
        .valid_i(ex_valid),
        .ex_fire_i(ex_fire),
        .kill_i(ex_kill),
        .aluop(ex_aluop),
        .alusel(ex_alusel),
        .opv1(ex_opv1),
        .opv2(ex_opv2),
        .fp_op1(ex_fp_op1),
        .fp_op2(ex_fp_op2),
        .fp_op3(ex_fp_op3),
        .fp_valid(ex_fp_valid),
        .fp_opcode(ex_fp_opcode),
        .fp_rnd_mode(ex_fp_rnd_mode),
        .fp_we_i(ex_fp_we),
        .fp_waddr_i(ex_fp_waddr),
        .reg_waddr_i(ex_reg_waddr_i),
        .we_i(ex_we_i),
        .link_addr(ex_link_addr),
        .mem_offset(ex_mem_offset),
        .reg_waddr_o(ex_reg_waddr_o),
        .we_o(ex_we_o),
        .reg_wdata(ex_reg_wdata),
        .stallreq(stallreq_ex),
        .mem_addr(ex_mem_addr),
        .ex_aluop(ex_aluop_o),
        .rt_data(ex_rt_data),
        .fp_we_o(ex_fp_we_o),
        .fp_waddr_o(ex_fp_waddr_o),
        .fp_wdata_o(ex_fp_wdata),
        .fp_fflags_o(ex_fp_fflags),
        .fp_fflags_valid_o(ex_fp_fflags_valid)
    );

    // EX->MEM preserves exception and CSR intent fields.
    reg_ex_mem reg_ex_mem0 (
        .clk(clk),
        .rst(rst),
        .flush(flush_ex_mem),
        .allowin(mem_allowin),
        .ex_valid(ex_fire),
        .ex_pc(ex_pc),
        .ex_next_pc(ex_next_pc),
        .ex_reg_waddr(ex_reg_waddr_o),
        .ex_we(ex_we_o),
        .ex_reg_wdata(ex_reg_wdata),
        .ex_mem_addr(ex_mem_addr),
        .ex_aluop(ex_aluop_o),
        .ex_rt_data(ex_rt_data),
        .ex_fp_we(ex_fp_we_o),
        .ex_fp_waddr(ex_fp_waddr_o),
        .ex_fp_wdata(ex_fp_wdata),
        .ex_fp_fflags(ex_fp_fflags),
        .ex_fp_fflags_valid(ex_fp_fflags_valid),
        .ex_serializing(ex_serializing),
        .ex_exc_valid(ex_exc_valid),
        .ex_exc_cause(ex_exc_cause),
        .ex_exc_tval(ex_exc_tval),
        .ex_is_mret(ex_is_mret),
        .ex_csr_en(ex_csr_en),
        .ex_csr_we(ex_csr_we),
        .ex_csr_cmd(ex_csr_cmd),
        .ex_csr_addr(ex_csr_addr),
        .ex_csr_wdata(ex_csr_wdata),
        .mem_valid(mem_valid),
        .mem_pc(mem_pc),
        .mem_next_pc(mem_next_pc),
        .mem_reg_waddr(mem_reg_waddr_i),
        .mem_we(mem_we_i),
        .mem_reg_wdata(mem_reg_wdata_i),
        .mem_mem_addr(mem_mem_addr),
        .mem_aluop(mem_aluop),
        .mem_rt_data(mem_rt_data),
        .mem_fp_we(mem_fp_we),
        .mem_fp_waddr(mem_fp_waddr),
        .mem_fp_wdata(mem_fp_wdata),
        .mem_fp_fflags(mem_fp_fflags),
        .mem_fp_fflags_valid(mem_fp_fflags_valid),
        .mem_serializing(mem_serializing),
        .mem_exc_valid(mem_exc_valid),
        .mem_exc_cause(mem_exc_cause),
        .mem_exc_tval(mem_exc_tval),
        .mem_is_mret(mem_is_mret),
        .mem_csr_en(mem_csr_en),
        .mem_csr_we(mem_csr_we),
        .mem_csr_cmd(mem_csr_cmd),
        .mem_csr_addr(mem_csr_addr),
        .mem_csr_wdata(mem_csr_wdata)
    );

    // MEM enforces precise load/store completion and alignment checks.
    stage_mem stage_mem0 (
        .clk(clk),
        .rst(rst),
        .valid_i(mem_valid),
        .pc_i(mem_pc),
        .next_pc_i(mem_next_pc),
        .reg_waddr_i(mem_reg_waddr_i),
        .we_i(mem_we_i),
        .reg_wdata_i(mem_reg_wdata_i),
        .mem_addr_i(mem_mem_addr),
        .aluop(mem_aluop),
        .rt_data(mem_rt_data),
        .fp_we_i(mem_fp_we),
        .fp_waddr_i(mem_fp_waddr),
        .fp_wdata_i(mem_fp_wdata),
        .fp_fflags_i(mem_fp_fflags),
        .fp_fflags_valid_i(mem_fp_fflags_valid),
        .mem_data_i(mem_rsp_data),
        .mem_busy(mem_rsp_busy),
        .mem_done(mem_rsp_done),
        .mem_error_i(mem_rsp_error),
        .serializing_i(mem_serializing),
        .exc_valid_i(mem_exc_valid),
        .exc_cause_i(mem_exc_cause),
        .exc_tval_i(mem_exc_tval),
        .is_mret_i(mem_is_mret),
        .csr_en_i(mem_csr_en),
        .csr_we_i(mem_csr_we),
        .csr_cmd_i(mem_csr_cmd),
        .csr_addr_i(mem_csr_addr),
        .csr_wdata_i(mem_csr_wdata),
        .kill_i(wb_kill_mem),
        .storebuf_empty_i(dcache_storebuf_empty),
        .valid_o(mem_out_valid),
        .pc_o(mem_out_pc),
        .next_pc_o(mem_out_next_pc),
        .reg_waddr_o(mem_reg_waddr_o),
        .we_o(mem_we_o),
        .reg_wdata_o(mem_reg_wdata_o),
        .serializing_o(mem_out_serializing),
        .exc_valid_o(mem_out_exc_valid),
        .exc_cause_o(mem_out_exc_cause),
        .exc_tval_o(mem_out_exc_tval),
        .is_mret_o(mem_out_is_mret),
        .fp_we_o(mem_out_fp_we),
        .fp_waddr_o(mem_out_fp_waddr),
        .fp_wdata_o(mem_out_fp_wdata),
        .fp_fflags_o(mem_out_fp_fflags),
        .fp_fflags_valid_o(mem_out_fp_fflags_valid),
        .csr_en_o(mem_out_csr_en),
        .csr_we_o(mem_out_csr_we),
        .csr_cmd_o(mem_out_csr_cmd),
        .csr_addr_o(mem_out_csr_addr),
        .csr_wdata_o(mem_out_csr_wdata),
        .new_exc_flush_o(mem_new_exc_flush),
        .interrupt_block_o(mem_interrupt_block),
        .mem_addr_o(mem_req_addr),
        .mem_re(mem_req_rwe[0]),
        .mem_we(mem_req_rwe[1]),
        .mem_sel(mem_req_sel),
        .mem_data_o(mem_req_wdata),
        .stallreq(stallreq_mem)
    );

    // MEM->WB creates the single retirement candidate each cycle.
    reg_mem_wb reg_mem_wb0 (
        .clk(clk),
        .rst(rst),
        .flush(flush_mem_wb),
        .allowin(wb_ready_go),
        .mem_valid(mem_fire),
        .mem_pc(mem_out_pc),
        .mem_next_pc(mem_out_next_pc),
        .mem_reg_waddr(mem_reg_waddr_o),
        .mem_we(mem_we_o),
        .mem_reg_wdata(mem_reg_wdata_o),
        .mem_mem_addr(mem_mem_addr),
        .mem_aluop(mem_aluop),
        .mem_rt_data(mem_rt_data),
        .mem_fp_we(mem_out_fp_we),
        .mem_fp_waddr(mem_out_fp_waddr),
        .mem_fp_wdata(mem_out_fp_wdata),
        .mem_fp_fflags(mem_out_fp_fflags),
        .mem_fp_fflags_valid(mem_out_fp_fflags_valid),
        .mem_serializing(mem_out_serializing),
        .mem_exc_valid(mem_out_exc_valid),
        .mem_exc_cause(mem_out_exc_cause),
        .mem_exc_tval(mem_out_exc_tval),
        .mem_is_mret(mem_out_is_mret),
        .mem_csr_en(mem_out_csr_en),
        .mem_csr_we(mem_out_csr_we),
        .mem_csr_cmd(mem_out_csr_cmd),
        .mem_csr_addr(mem_out_csr_addr),
        .mem_csr_wdata(mem_out_csr_wdata),
        .wb_valid(wb_valid),
        .wb_pc(wb_pc),
        .wb_next_pc(wb_next_pc),
        .wb_reg_waddr(wb_reg_waddr),
        .wb_we(wb_we),
        .wb_reg_wdata(wb_reg_wdata),
        .wb_serializing(wb_serializing),
        .wb_exc_valid(wb_exc_valid),
        .wb_exc_cause(wb_exc_cause),
        .wb_exc_tval(wb_exc_tval),
        .wb_is_mret(wb_is_mret),
        .wb_csr_en(wb_csr_en),
        .wb_csr_we(wb_csr_we),
        .wb_csr_cmd(wb_csr_cmd),
        .wb_csr_addr(wb_csr_addr),
        .wb_csr_wdata(wb_csr_wdata),
        .wb_mem_addr(wb_mem_addr),
        .wb_aluop(wb_aluop),
        .wb_rt_data(wb_rt_data),
        .wb_fp_we(wb_fp_we),
        .wb_fp_waddr(wb_fp_waddr),
        .wb_fp_wdata(wb_fp_wdata),
        .wb_fp_fflags(wb_fp_fflags),
        .wb_fp_fflags_valid(wb_fp_fflags_valid)
    );

    always @(*) begin
        post_mie = csr_mstatus_mie;
        post_msie = csr_mie_msie;
        post_mtie = csr_mie_mtie;
        post_meie = csr_mie_meie;
        post_mtvec = csr_mtvec;
        post_retire_pc = wb_next_pc;
        if (wb_can_retire) begin
            if (wb_is_mret) begin
                post_mie = csr_mstatus_mpie;
                // MRET retires to mepc, so an immediately re-taken interrupt
                // must report the restored resume PC, not MRET's pc+4.
                post_retire_pc = csr_mepc;
            end
            if (wb_csr_en && wb_csr_we) begin
                if (wb_csr_addr == 12'h300) post_mie = wb_csr_wdata[3];
                if (wb_csr_addr == 12'h304) begin
                    post_msie = wb_csr_wdata[`MIP_MSIP_BIT];
                    post_mtie = wb_csr_wdata[`MIP_MTIP_BIT];
                    post_meie = wb_csr_wdata[`MIP_MEIP_BIT];
                end
                if (wb_csr_addr == 12'h305) post_mtvec = {wb_csr_wdata[31:2], 2'b00};
            end
        end
    end

    // Interrupt sampling window:
    // Interrupt can be taken when:
    // 1) There is a normal instruction retiring from WB (wb_can_retire), OR
    // 2) The pipeline is empty/bubble and no older instructions are in-flight.
    //
    // Case 2 is important: after reset or after a trap flushes the pipeline,
    // the CPU should be able to take an interrupt even with wb_valid=0.
    // Otherwise, interrupt would be stuck until software executes an instruction.
    //
    // Block conditions remain:
    // - mem_interrupt_block: MEM is processing load/store (must complete first)
    // - ex_is_store: EX has a store (must complete first)
    // - mstatus.MIE=0, mie.MTIE=0, or mip.MTIP=0
    
    // backend_empty: no valid instructions from ID..WB.
    wire backend_empty = !wb_valid && !mem_valid && !ex_valid && !id_valid;
    wire frontend_pending = ifq_nonempty || if_pending_valid;
    wire [31:0] frontend_oldest_pc =
        ifq_nonempty     ? ifq_head_pc :
        if_pending_valid ? if_pending_pc :
                           frontend_next_inst_pc;
    
    wire pending_mei = post_mie && post_meie && meip_i;
    wire pending_msi = post_mie && post_msie && msip_i;
    wire pending_mti = post_mie && post_mtie && mtip_i;

    wire irq_pending = pending_mei || pending_msi || pending_mti;
    wire [31:0] irq_taken_cause = pending_mei ? `INT_MEIP_MCAUSE :
                                  (pending_msi ? `INT_MSIP_MCAUSE :
                                  (pending_mti ? `INT_MTIP_MCAUSE : 32'b0));
    
    // interrupt_block: memory operations that must complete before interrupt.
    wire interrupt_block = mem_interrupt_block || ex_is_store;
    
    // take_interrupt_after_retire: original path for normal retirement.
    wire take_interrupt_after_retire_normal = wb_can_retire && 
                                              !interrupt_block && 
                                              irq_pending;
    
    // take_interrupt_empty: empty backend interrupt path.
    // mepc should point to oldest unexecuted frontend PC.
    wire take_interrupt_empty = backend_empty && 
                                !interrupt_block && 
                                irq_pending;
    
    // Final interrupt request: either normal retire path or empty pipeline path.
    wire take_interrupt_after_retire;
    assign take_interrupt_after_retire = take_interrupt_after_retire_normal || 
                                         take_interrupt_empty;

    // Commit logic: generate WB side effects and redirect.
    // Priority tree (oldest instruction wins):
    //   1) wb_exc_valid (synchronous exception) - highest priority
    //   2) wb_is_mret with optional post-retire interrupt
    //   3) normal retire with optional post-retire interrupt
    // This guarantees precise exception/interrupt semantics.
    always @(*) begin

        // Default: no side effect if WB has no valid retirement.
        commit_we = 1'b0;
        commit_waddr = 5'b0;
        commit_wdata = 32'b0;
        commit_fp_we = 1'b0;
        commit_fp_waddr = 5'b0;
        commit_fp_wdata = 32'b0;
        commit_csr_we = 1'b0;
        commit_csr_addr = 12'b0;
        commit_csr_wdata = 32'b0;
        commit_fflags_we = 1'b0;
        commit_fflags_set = 5'b0;
        commit_trap_enter = 1'b0;
        commit_trap_mepc = 32'b0;
        commit_trap_mcause = 32'b0;
        commit_trap_mtval = 32'b0;
        commit_mret = 1'b0;
        wb_redirect_valid_r = 1'b0;
        wb_redirect_pc_r = 32'b0;

        // Branch 1: there is a retirement candidate in WB.
        if (wb_valid) begin
            // Priority 1: synchronous exception commit path (highest).
            if (wb_exc_valid) begin
                // For synchronous exception, mepc points to the faulting
                // instruction itself (wb_pc), not the next PC.
                commit_trap_enter = 1'b1;
                commit_trap_mepc = wb_pc;
                commit_trap_mcause = wb_exc_cause;
                commit_trap_mtval = wb_exc_tval;
                wb_redirect_valid_r = 1'b1;
                wb_redirect_pc_r = csr_mtvec;
            // Priority 2: MRET commit path with optional post-retire interrupt.
            end else if (wb_is_mret) begin
                // MRET restores mstatus.MPIE to MIE and redirects to mepc.
                // If MRET restores MIE=1 and MTIP is pending, we can take
                // an interrupt immediately at the MRET retirement boundary.
                // In this case, mepc should be the restored resume PC (csr_mepc),
                // not MRET's own pc+4.
                
                // Sub-branch 2a: post-retire interrupt after MRET.
                if (take_interrupt_after_retire) begin
                    // Interrupt overrides MRET redirect destination.
                    // Normal MRET side effect (commit_mret) still happens.
                    commit_mret = 1'b1;
                    commit_trap_enter = 1'b1;
                    commit_trap_mepc = post_retire_pc;  // = csr_mepc for MRET
                    commit_trap_mcause = irq_taken_cause;
                    commit_trap_mtval = 32'b0;
                    wb_redirect_valid_r = 1'b1;
                    wb_redirect_pc_r = post_mtvec;
                // Sub-branch 2b: normal MRET without interrupt.
                end else begin
                    commit_mret = 1'b1;
                    wb_redirect_valid_r = 1'b1;
                    wb_redirect_pc_r = csr_mepc;
                end
            // Priority 3: normal retire with optional post-retire interrupt.
            end else begin
                // Normal retire order: CSR side effects then GPR writeback.
                // CSR update is intentionally delayed to WB to keep CSR
                // behavior aligned with architectural commit.
                
                // Sub-branch 3a: CSR writeback side effect.
                if (wb_csr_en && wb_csr_we) begin
                    commit_csr_we = 1'b1;
                    commit_csr_addr = wb_csr_addr;
                    commit_csr_wdata = wb_csr_wdata;
                end
                // Sub-branch 3b: GPR writeback side effect.
                if (wb_we && (wb_reg_waddr != 5'b0)) begin
                    commit_we = 1'b1;
                    commit_waddr = wb_reg_waddr;
                    commit_wdata = wb_reg_wdata;
                end

                // Sub-branch 3c: FPR writeback side effect.
                if (wb_fp_we) begin
                    commit_fp_we = 1'b1;
                    commit_fp_waddr = wb_fp_waddr;
                    commit_fp_wdata = wb_fp_wdata;
                end

                // Sub-branch 3d: FP exception flags update (sticky OR).
                if (wb_fp_fflags_valid) begin
                    commit_fflags_we = 1'b1;
                    commit_fflags_set = wb_fp_fflags;
                end
                
                // Sub-branch 3e: post-retire interrupt after normal retire.
                // Interrupt is evaluated using post-retire virtual CSR state.
                // If taken, it generates a trap redirect but does not cancel
                // current instruction's normal retire side effects.
                if (take_interrupt_after_retire) begin
                    commit_trap_enter = 1'b1;
                    commit_trap_mepc = post_retire_pc;
                    commit_trap_mcause = irq_taken_cause;
                    commit_trap_mtval = 32'b0;
                    wb_redirect_valid_r = 1'b1;
                    wb_redirect_pc_r = post_mtvec;
                end
                
                // Store architectural commit is driven by dc_commit_store
                // (WB retire boundary), not by MEM direct issue.
            end
        // Branch 2: no WB candidate (pipeline empty or bubble).
        // Interrupt can still be taken if pipeline is empty and no memory ops pending.
        // This is important for boot-time interrupt handling.
        end else if (take_interrupt_empty) begin
            // Empty-backend interrupt: mepc uses oldest frontend pending PC.
            commit_trap_enter = 1'b1;
            commit_trap_mepc = frontend_oldest_pc;
            commit_trap_mcause = irq_taken_cause;
            commit_trap_mtval = 32'b0;
            wb_redirect_valid_r = 1'b1;
            wb_redirect_pc_r = csr_mtvec;
        end
    end

`ifdef SIM
    always @(posedge clk) begin
        if (!rst) begin
            if (ifq_push_valid && ifq_push_pc[0] != 1'b0) begin
                $display("ASSERTION FAIL [IF]: pushed instruction PC is not halfword aligned, pc=%h", ifq_push_pc);
            end
            if (ifq_push_valid && ifq_push_is_compressed && ifq_push_inst[31:16] != 16'b0) begin
                $display("ASSERTION FAIL [IF]: compressed raw_inst upper 16 bits not zero, inst=%h", ifq_push_inst);
            end
            if (ifq_push1_valid) begin
                if (!ifq_push_valid)
                    $display("ASSERTION FAIL [IF]: push1 asserted without push0, pc1=%h inst1=%h", ifq_push1_pc, ifq_push1_inst);
                if (!ifq_push1_is_compressed || ifq_push1_inst[31:16] != 16'b0)
                    $display("ASSERTION FAIL [IF]: push1 must be raw compressed packet, pc=%h inst=%h", ifq_push1_pc, ifq_push1_inst);
                if (ifq_push1_pc != ifq_push_pc + 32'd2)
                    $display("ASSERTION FAIL [IF]: push1 PC must follow push0 by 2, pc0=%h pc1=%h", ifq_push_pc, ifq_push1_pc);
            end
            if (wb_redirect_valid && id_redirect_valid && if_redirect_pc != wb_redirect_pc) begin
                $display("ASSERTION FAIL [IF]: WB redirect must have priority over ID redirect.");
            end
        end
    end
`endif

`ifdef PMU_EN
    // =====================================================================
    // PMU helper function：用于 retired/stall 分类统计。
    // 注意：这些 helper 只服务于 observe-only PMU，不参与功能控制。
    // =====================================================================
    function pmu_is_branch_op;
        input [`AluOpBus] op;
        begin
            case (op)
                `EXE_BEQ_OP,
                `EXE_BNE_OP,
                `EXE_BLT_OP,
                `EXE_BGE_OP,
                `EXE_BLTU_OP,
                `EXE_BGEU_OP: pmu_is_branch_op = 1'b1;
                default: pmu_is_branch_op = 1'b0;
            endcase
        end
    endfunction

    function pmu_is_load_op;
        input [`AluOpBus] op;
        begin
            case (op)
                `EXE_LB_OP,
                `EXE_LH_OP,
                `EXE_LW_OP,
                `EXE_LBU_OP,
                `EXE_LHU_OP,
                `EXE_FLW_OP: pmu_is_load_op = 1'b1;
                default: pmu_is_load_op = 1'b0;
            endcase
        end
    endfunction

    function pmu_is_mul_op;
        input [`AluOpBus] op;
        begin
            case (op)
                `EXE_MUL_OP,
                `EXE_MULH_OP,
                `EXE_MULHSU_OP,
                `EXE_MULHU_OP: pmu_is_mul_op = 1'b1;
                default: pmu_is_mul_op = 1'b0;
            endcase
        end
    endfunction

    function pmu_is_divrem_op;
        input [`AluOpBus] op;
        begin
            case (op)
                `EXE_DIV_OP,
                `EXE_DIVU_OP,
                `EXE_REM_OP,
                `EXE_REMU_OP: pmu_is_divrem_op = 1'b1;
                default: pmu_is_divrem_op = 1'b0;
            endcase
        end
    endfunction

    // pulse，来源：WB 提交判定；含义：本周期成功 retire 一条非异常指令。
    wire pmu_evt_instret = wb_valid && !wb_exc_valid;
    // level，来源：ID stage valid；含义：ID 级当前有有效指令。
    wire pmu_lvl_id_valid_cycle = id_valid;
    // level，来源：EX stage valid；含义：EX 级当前有有效指令。
    wire pmu_lvl_ex_valid_cycle = ex_valid;
    // level，来源：MEM stage valid；含义：MEM 级当前有有效指令。
    wire pmu_lvl_mem_valid_cycle = mem_valid;
    // level，来源：WB stage valid；含义：WB 当前有 retirement candidate。
    wire pmu_lvl_wb_valid_cycle = wb_valid;
    // pulse，来源：ID/MEM barrier 握手；含义：一条指令本周期从 ID 离开。
    wire pmu_evt_id_fire = id_fire;
    // pulse，来源：EX/MEM barrier 握手；含义：一条指令本周期从 EX 离开。
    wire pmu_evt_ex_fire = ex_fire;
    // pulse，来源：MEM/WB barrier 握手；含义：一条指令本周期从 MEM 离开。
    wire pmu_evt_mem_fire = mem_fire;

    // level，来源：IF stage；含义：IF 仍有 outstanding/pending 取指。
    wire pmu_lvl_if_pending_cycle = if_pending_valid;
    // level，来源：fetch_queue；含义：fetch_queue 当前为空。
    wire pmu_lvl_ifq_empty_cycle = ifq_empty;
    // level，来源：frontend hold 聚合；含义：前端被 older serializing/trap/mret 阻塞。
    wire pmu_lvl_front_end_hold_cycle = front_end_hold;
    // level，来源：stage_if；含义：IF stage 本周期请求 stall。
    wire pmu_lvl_stall_if_cycle = stallreq_if;
    // level，来源：ID 总 stall；含义：ID 本周期停顿（包含所有原因）。
    wire pmu_lvl_stall_id_cycle = stallreq_id;
    // level，来源：ID 原始 hazard stall；含义：不含 serial drain 的 ID stall。
    wire pmu_lvl_stall_id_raw_cycle = stallreq_id_raw;
    // level，来源：ID serializing drain；含义：ID 因 older serializing/exception/mret 停顿。
    wire pmu_lvl_stall_id_serial_cycle = id_serializing_drain_stall;
    // level，来源：stage_id PMU-only 输出；含义：rs1 load-use hazard 导致 ID stall。
    wire pmu_lvl_stall_id_reg1_loaduse_cycle = id_pmu_stall_reg1_load;
    // level，来源：stage_id PMU-only 输出；含义：rs2 load-use hazard 导致 ID stall。
    wire pmu_lvl_stall_id_reg2_loaduse_cycle = id_pmu_stall_reg2_load;
    // level，来源：stage_id PMU-only 输出；含义：FPR load-use hazard 导致 ID stall。
    wire pmu_lvl_stall_id_fpr_loaduse_cycle = id_pmu_stall_fpr_load;
    // level，来源：stage_id PMU-only 输出；含义：CSR/fflags hazard 导致 ID stall。
    wire pmu_lvl_stall_id_csr_fflags_cycle = id_pmu_stall_csr_fflags;
    // level，来源：stage_ex；含义：EX stage 本周期请求 stall。
    wire pmu_lvl_stall_ex_cycle = stallreq_ex;
    // level，来源：stage_ex + aluop 分类；含义：EX 因 DIV/REM 路径 stall。
    wire pmu_lvl_stall_ex_div_cycle = stallreq_ex && ex_valid && pmu_is_divrem_op(ex_aluop);
    // level，来源：stage_ex + alusel/fp_valid；含义：EX 因 FPU 路径 stall。
    wire pmu_lvl_stall_ex_fpu_cycle = stallreq_ex && ex_valid && (ex_alusel == `EXE_RES_FPU) && ex_fp_valid;
    // level，来源：stage_mem；含义：MEM stage 本周期请求 stall。
    wire pmu_lvl_stall_mem_cycle = stallreq_mem;
    // pulse，来源：stage_mem；含义：MEM 本周期新产生同步异常并触发 younger flush。
    wire pmu_evt_mem_new_exc_flush = mem_new_exc_flush;
    // pulse，来源：ID redirect；含义：ID 本周期发起一次真实 redirect。
    wire pmu_evt_redirect_id = id_redirect_valid;
    // pulse，来源：WB redirect；含义：WB 本周期发起一次 redirect（异常/中断/MRET）。
    wire pmu_evt_redirect_wb = wb_redirect_valid;

    // pulse，来源：BTB 更新反馈；含义：预测方向正确一次。
    wire pmu_evt_bp_pred_right = bp_pre_right;
    // pulse，来源：BTB 更新反馈；含义：预测方向错误一次。
    wire pmu_evt_bp_pred_error = bp_pre_error;
    // pulse，来源：BTB 更新反馈；含义：方向对但 target 错误一次。
    wire pmu_evt_bp_target_error = bp_target_error;
    // pulse，来源：BTB 更新反馈；含义：总 mispredict（方向错或 target 错）。
    wire pmu_evt_bp_mispredict_total = bp_pre_error || bp_target_error;
    // pulse，来源：BTB 更新反馈；含义：新增 BTB/RAS 条目一次。
    wire pmu_evt_bp_add_entry = bp_add_entry;
    // pulse，来源：BTB/RAS 更新反馈；含义：RAS push 一次。
    wire pmu_evt_ras_push = bp_push_ras;
    // pulse，来源：BTB/RAS 更新反馈；含义：RAS pop 一次。
    wire pmu_evt_ras_pop = bp_pop_ras;

    // pulse，来源：WB commit；含义：真正提交一次 GPR 写回。
    wire pmu_evt_commit_gpr_write = commit_we;
    // pulse，来源：WB commit；含义：真正提交一次 FPR 写回。
    wire pmu_evt_commit_fpr_write = commit_fp_we;
    // pulse，来源：WB commit；含义：真正提交一次 CSR 写。
    wire pmu_evt_commit_csr_write = commit_csr_we;
    // pulse，来源：WB commit；含义：真正提交一次 fflags 更新。
    wire pmu_evt_commit_fflags_write = commit_fflags_we;

    // pulse，来源：WB retire + aluop 分类；含义：retired 条件分支指令。
    wire pmu_evt_retired_branch = wb_can_retire && pmu_is_branch_op(wb_aluop);
    // pulse，来源：WB retire + aluop 分类；含义：retired JAL。
    wire pmu_evt_retired_jal = wb_can_retire && (wb_aluop == `EXE_JAL_OP);
    // pulse，来源：WB retire + aluop 分类；含义：retired JALR。
    wire pmu_evt_retired_jalr = wb_can_retire && (wb_aluop == `EXE_JALR_OP);
    // pulse，来源：WB retire + aluop 分类；含义：retired load（含 FLW）。
    wire pmu_evt_retired_load = wb_can_retire && pmu_is_load_op(wb_aluop);
    // pulse，来源：WB retire + aluop 分类；含义：retired store（含 FSW）。
    wire pmu_evt_retired_store = wb_can_retire && is_store_op(wb_aluop);
    // pulse，来源：WB retire + CSR 标记；含义：retired CSR 指令（含只读 CSR）。
    wire pmu_evt_retired_csr = wb_can_retire && wb_csr_en;
    // pulse，来源：WB retire + aluop 分类；含义：retired FENCE。
    wire pmu_evt_retired_fence = wb_can_retire && (wb_aluop == `EXE_FENCE_OP);
    // pulse，来源：WB retire + aluop 分类；含义：retired MUL 系列。
    wire pmu_evt_retired_mul = wb_can_retire && pmu_is_mul_op(wb_aluop);
    // pulse，来源：WB retire + aluop 分类；含义：retired DIV/REM 系列。
    wire pmu_evt_retired_divrem = wb_can_retire && pmu_is_divrem_op(wb_aluop);

    // pulse，来源：WB；含义：同步异常进入提交路径一次。
    wire pmu_evt_sync_exception = wb_valid && wb_exc_valid;
    // pulse，来源：WB 异常 cause 分类；含义：非法指令异常一次。
    wire pmu_evt_exc_illegal_inst = wb_valid && wb_exc_valid && (wb_exc_cause == `EXC_ILLEGAL_INST);
    // pulse，来源：WB 异常 cause 分类；含义：ECALL 异常一次。
    wire pmu_evt_exc_ecall = wb_valid && wb_exc_valid && (wb_exc_cause == `EXC_ECALL_MMODE);
    // pulse，来源：WB 异常 cause 分类；含义：BREAKPOINT 异常一次。
    wire pmu_evt_exc_breakpoint = wb_valid && wb_exc_valid && (wb_exc_cause == `EXC_BREAKPOINT);
    // pulse，来源：WB 异常 cause 分类；含义：load misaligned 异常一次。
    wire pmu_evt_exc_load_misaligned = wb_valid && wb_exc_valid && (wb_exc_cause == `EXC_LOAD_ADDR_MISALIGNED);
    // pulse，来源：WB 异常 cause 分类；含义：store misaligned 异常一次。
    wire pmu_evt_exc_store_misaligned = wb_valid && wb_exc_valid && (wb_exc_cause == `EXC_STORE_ADDR_MISALIGNED);
    // pulse，来源：WB 异常 cause 分类；含义：load access fault 一次。
    wire pmu_evt_exc_load_access_fault = wb_valid && wb_exc_valid && (wb_exc_cause == `EXC_LOAD_ACCESS_FAULT);
    // pulse，来源：WB 异常 cause 分类；含义：store access fault 一次。
    wire pmu_evt_exc_store_access_fault = wb_valid && wb_exc_valid && (wb_exc_cause == `EXC_STORE_ACCESS_FAULT);
    // pulse，来源：WB；含义：MRET 以非异常方式 retired 一次。
    wire pmu_evt_mret = wb_valid && wb_is_mret && !wb_exc_valid;
    // pulse，来源：commit trap 入口；含义：进入 trap 总次数。
    wire pmu_evt_trap_total = commit_trap_enter;
    // pulse，来源：commit trap mcause[31]；含义：异步中断被 take 一次。
    wire pmu_evt_interrupt_total = commit_trap_enter && commit_trap_mcause[31];
    // pulse，来源：commit trap mcause；含义：MEIP 中断被 take 一次。
    wire pmu_evt_interrupt_mei = commit_trap_enter && (commit_trap_mcause == `INT_MEIP_MCAUSE);
    // pulse，来源：commit trap mcause；含义：MSIP 中断被 take 一次。
    wire pmu_evt_interrupt_msi = commit_trap_enter && (commit_trap_mcause == `INT_MSIP_MCAUSE);
    // pulse，来源：commit trap mcause；含义：MTIP 中断被 take 一次。
    wire pmu_evt_interrupt_mti = commit_trap_enter && (commit_trap_mcause == `INT_MTIP_MCAUSE);
    // level，来源：中断聚合判定；含义：当前周期 irq_pending 为真。
    wire pmu_lvl_irq_pending_cycle = irq_pending;
    // level，来源：中断聚合判定；含义：irq pending 但被 memory/store 顺序约束阻塞。
    wire pmu_lvl_irq_blocked_pending_cycle = irq_pending && interrupt_block;

    // pulse，来源：local MMIO 发起；含义：本地 MMIO 总访问（读+写）。
    wire pmu_evt_local_mmio_access = local_re_o || local_we_o;
    // pulse，来源：local MMIO 发起；含义：本地 MMIO 读访问一次。
    wire pmu_evt_local_mmio_read = local_re_o;
    // pulse，来源：local MMIO 发起；含义：本地 MMIO 写访问一次。
    wire pmu_evt_local_mmio_write = local_we_o;
    // pulse，来源：地址命中 CLINT + local MMIO 发起；含义：访问 CLINT 一次。
    wire pmu_evt_local_clint_access = (local_re_o || local_we_o) && is_local_clint;
    // pulse，来源：地址命中 PLIC + local MMIO 发起；含义：访问 PLIC 一次。
    wire pmu_evt_local_plic_access = (local_re_o || local_we_o) && is_local_plic;

    // pulse，来源：ICache PMU 输出；含义：ICache 接收一次 CPU 侧访问。
    wire pmu_evt_icache_access = ic_pmu_access;
    // pulse，来源：ICache PMU 输出；含义：ICache 读访问命中一次。
    wire pmu_evt_icache_hit = ic_pmu_read_hit;
    // pulse，来源：ICache PMU 输出；含义：ICache 读访问 miss 一次。
    wire pmu_evt_icache_miss = ic_pmu_read_miss;
    // level，来源：ICache PMU 输出；含义：ICache 当前 busy。
    wire pmu_lvl_icache_busy_cycle = ic_pmu_busy;
    // pulse，来源：ICache PMU 输出；含义：ICache 启动一次 refill。
    wire pmu_evt_icache_refill = ic_pmu_refill_start;
    // pulse，来源：ICache PMU 输出；含义：ICache 向下层发起一次读请求 beat。
    wire pmu_evt_icache_mem_read_req = ic_pmu_mem_read_req;

    // 请求层采样：mem_req_rwe/dcache_rwe 可能跨多个周期保持为1，
    // PMU这里用上升沿变成“每次新请求一次pulse”，避免busy等待重复计数。
    reg [1:0] pmu_mem_req_rwe_d;
    reg [1:0] pmu_dcache_rwe_d;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pmu_mem_req_rwe_d <= 2'b00;
            pmu_dcache_rwe_d <= 2'b00;
        end else begin
            pmu_mem_req_rwe_d <= mem_req_rwe;
            pmu_dcache_rwe_d <= dcache_rwe;
        end
    end

    wire [1:0] pmu_mem_req_rwe_rise = mem_req_rwe & (~pmu_mem_req_rwe_d);
    wire [1:0] pmu_dcache_rwe_rise = dcache_rwe & (~pmu_dcache_rwe_d);

    // pulse，来源：MEM请求层；含义：stage_mem对memory子系统发起新访问（含local mmio与dcache路径）。
    wire pmu_evt_mem_req_access = |pmu_mem_req_rwe_rise;
    // pulse，来源：MEM请求层；含义：stage_mem发起新读请求。
    wire pmu_evt_mem_req_read = pmu_mem_req_rwe_rise[0];
    // pulse，来源：MEM请求层；含义：stage_mem发起新写请求。
    wire pmu_evt_mem_req_write = pmu_mem_req_rwe_rise[1];

    // pulse，来源：cache路径请求层；含义：去除local mmio后的dcache入口新请求。
    wire pmu_evt_dcache_req_access = |pmu_dcache_rwe_rise;
    // pulse，来源：cache路径请求层；含义：dcache入口新读请求。
    wire pmu_evt_dcache_req_read = pmu_dcache_rwe_rise[0];
    // pulse，来源：cache路径请求层；含义：dcache入口新写请求。
    wire pmu_evt_dcache_req_write = pmu_dcache_rwe_rise[1];

    // pulse，来源：SB层；含义：store entry成功分配。
    wire pmu_evt_sb_alloc_ok = sb_pmu_alloc_ok;
    // pulse，来源：SB层；含义：store首拍因SB满被阻塞。
    wire pmu_evt_sb_alloc_block_full = sb_pmu_alloc_block_full;
    // pulse，来源：SB层；含义：WB退休推进committed窗口。
    wire pmu_evt_sb_commit_mark = sb_pmu_commit_mark;
    // pulse，来源：SB层；含义：flush实际丢弃了未提交tail。
    wire pmu_evt_sb_flush_drop = sb_pmu_flush_drop;
    // level，来源：SB层；含义：SB满电平。
    wire pmu_lvl_sb_full_cycle = sb_pmu_full_level;
    // level，来源：SB层；含义：SB非空电平。
    wire pmu_lvl_sb_nonempty_cycle = sb_pmu_nonempty_level;
    // level，来源：SB层；含义：SB存在committed前缀，可后台drain。
    wire pmu_lvl_sb_has_committed_cycle = sb_pmu_has_committed_level;

    // pulse，来源：glue层；含义：load被SB全字前递，不访问dcache。
    wire pmu_evt_glue_load_full_forward = glue_pmu_load_full_forward;
    // pulse，来源：glue层；含义：load部分前递并访问dcache补基底字。
    wire pmu_evt_glue_load_partial_forward = glue_pmu_load_partial_forward;
    // pulse，来源：glue层；含义：load无前递，纯dcache路径。
    wire pmu_evt_glue_load_no_forward = glue_pmu_load_no_forward;
    // pulse，来源：glue层；含义：后台drain发起一次写事务。
    wire pmu_evt_glue_drain_launch = glue_pmu_drain_launch;
    // pulse，来源：glue层；含义：后台drain完成并弹出一个entry。
    wire pmu_evt_glue_drain_done = glue_pmu_drain_done;
    // level，来源：glue层；含义：后台drain事务在途。
    wire pmu_lvl_glue_drain_inflight_cycle = glue_pmu_drain_inflight;
    // level，来源：glue层；含义：前台请求在pending队列中。
    wire pmu_lvl_glue_busy_cycle = glue_pmu_busy;

    // pulse，来源：DCache core PMU 输出；含义：纯dcache core接收一次请求。
    wire pmu_evt_dcache_core_access = dc_core_pmu_access;
    // pulse，来源：DCache core PMU 输出；含义：纯dcache core总命中。
    wire pmu_evt_dcache_core_hit = dc_core_pmu_read_hit || dc_core_pmu_write_hit;
    // pulse，来源：DCache core PMU 输出；含义：纯dcache core总miss。
    wire pmu_evt_dcache_core_miss = dc_core_pmu_read_miss || dc_core_pmu_write_miss;
    // pulse，来源：DCache core PMU 输出；含义：纯dcache core读访问。
    wire pmu_evt_dcache_core_read_access = dc_core_pmu_read_access;
    // pulse，来源：DCache core PMU 输出；含义：纯dcache core写访问。
    wire pmu_evt_dcache_core_write_access = dc_core_pmu_write_access;
    // pulse，来源：DCache core PMU 输出；含义：纯dcache core读hit。
    wire pmu_evt_dcache_core_read_hit = dc_core_pmu_read_hit;
    // pulse，来源：DCache core PMU 输出；含义：纯dcache core读miss。
    wire pmu_evt_dcache_core_read_miss = dc_core_pmu_read_miss;
    // pulse，来源：DCache core PMU 输出；含义：纯dcache core写hit。
    wire pmu_evt_dcache_core_write_hit = dc_core_pmu_write_hit;
    // pulse，来源：DCache core PMU 输出；含义：纯dcache core写miss。
    wire pmu_evt_dcache_core_write_miss = dc_core_pmu_write_miss;
    // level，来源：DCache core PMU 输出；含义：纯dcache core busy。
    wire pmu_lvl_dcache_core_busy_cycle = dc_core_pmu_busy;
    // pulse，来源：DCache core PMU 输出；含义：miss触发refill流程（读miss+写miss）。
    wire pmu_evt_dcache_core_refill = dc_core_pmu_refill_start;
    // pulse，来源：DCache core PMU 输出；含义：读miss触发refill。
    wire pmu_evt_dcache_core_read_refill = dc_core_pmu_read_refill_start;
    // pulse，来源：DCache core PMU 输出；含义：写miss触发refill（write-allocate）。
    wire pmu_evt_dcache_core_write_refill = dc_core_pmu_write_refill_start;
    // pulse，来源：DCache core PMU 输出；含义：dirty victim miss 启动writeback流程。
    wire pmu_evt_dcache_core_writeback = dc_core_pmu_writeback_start;
    // pulse，来源：DCache core PMU 输出；含义：向下层发起读请求beat。
    wire pmu_evt_dcache_mem_read_req = dc_core_pmu_mem_read_req;
    // pulse，来源：DCache core PMU 输出；含义：向下层发起写请求beat。
    wire pmu_evt_dcache_mem_write_req = dc_core_pmu_mem_write_req;

    // Observe-only PMU 例化：仅计数，不参与任何控制/握手/时序反馈。
    pmu_debug u_pmu_debug (
        .clk(clk),
        .rst(rst),
        .evt_instret_i(pmu_evt_instret),
        .lvl_id_valid_cycle_i(pmu_lvl_id_valid_cycle),
        .lvl_ex_valid_cycle_i(pmu_lvl_ex_valid_cycle),
        .lvl_mem_valid_cycle_i(pmu_lvl_mem_valid_cycle),
        .lvl_wb_valid_cycle_i(pmu_lvl_wb_valid_cycle),
        .evt_id_fire_i(pmu_evt_id_fire),
        .evt_ex_fire_i(pmu_evt_ex_fire),
        .evt_mem_fire_i(pmu_evt_mem_fire),
        .lvl_if_pending_cycle_i(pmu_lvl_if_pending_cycle),
        .lvl_ifq_empty_cycle_i(pmu_lvl_ifq_empty_cycle),
        .lvl_front_end_hold_cycle_i(pmu_lvl_front_end_hold_cycle),
        .lvl_stall_if_cycle_i(pmu_lvl_stall_if_cycle),
        .lvl_stall_id_cycle_i(pmu_lvl_stall_id_cycle),
        .lvl_stall_id_raw_cycle_i(pmu_lvl_stall_id_raw_cycle),
        .lvl_stall_id_serial_cycle_i(pmu_lvl_stall_id_serial_cycle),
        .lvl_stall_id_reg1_loaduse_cycle_i(pmu_lvl_stall_id_reg1_loaduse_cycle),
        .lvl_stall_id_reg2_loaduse_cycle_i(pmu_lvl_stall_id_reg2_loaduse_cycle),
        .lvl_stall_id_fpr_loaduse_cycle_i(pmu_lvl_stall_id_fpr_loaduse_cycle),
        .lvl_stall_id_csr_fflags_cycle_i(pmu_lvl_stall_id_csr_fflags_cycle),
        .lvl_stall_ex_cycle_i(pmu_lvl_stall_ex_cycle),
        .lvl_stall_ex_div_cycle_i(pmu_lvl_stall_ex_div_cycle),
        .lvl_stall_ex_fpu_cycle_i(pmu_lvl_stall_ex_fpu_cycle),
        .lvl_stall_mem_cycle_i(pmu_lvl_stall_mem_cycle),
        .evt_mem_new_exc_flush_i(pmu_evt_mem_new_exc_flush),
        .evt_redirect_id_i(pmu_evt_redirect_id),
        .evt_redirect_wb_i(pmu_evt_redirect_wb),
        .evt_bp_pred_right_i(pmu_evt_bp_pred_right),
        .evt_bp_pred_error_i(pmu_evt_bp_pred_error),
        .evt_bp_target_error_i(pmu_evt_bp_target_error),
        .evt_bp_mispredict_total_i(pmu_evt_bp_mispredict_total),
        .evt_bp_add_entry_i(pmu_evt_bp_add_entry),
        .evt_ras_push_i(pmu_evt_ras_push),
        .evt_ras_pop_i(pmu_evt_ras_pop),
        .evt_commit_gpr_write_i(pmu_evt_commit_gpr_write),
        .evt_commit_fpr_write_i(pmu_evt_commit_fpr_write),
        .evt_commit_csr_write_i(pmu_evt_commit_csr_write),
        .evt_commit_fflags_write_i(pmu_evt_commit_fflags_write),
        .evt_retired_branch_i(pmu_evt_retired_branch),
        .evt_retired_jal_i(pmu_evt_retired_jal),
        .evt_retired_jalr_i(pmu_evt_retired_jalr),
        .evt_retired_load_i(pmu_evt_retired_load),
        .evt_retired_store_i(pmu_evt_retired_store),
        .evt_retired_csr_i(pmu_evt_retired_csr),
        .evt_retired_fence_i(pmu_evt_retired_fence),
        .evt_retired_mul_i(pmu_evt_retired_mul),
        .evt_retired_divrem_i(pmu_evt_retired_divrem),
        .evt_sync_exception_i(pmu_evt_sync_exception),
        .evt_exc_illegal_inst_i(pmu_evt_exc_illegal_inst),
        .evt_exc_ecall_i(pmu_evt_exc_ecall),
        .evt_exc_breakpoint_i(pmu_evt_exc_breakpoint),
        .evt_exc_load_misaligned_i(pmu_evt_exc_load_misaligned),
        .evt_exc_store_misaligned_i(pmu_evt_exc_store_misaligned),
        .evt_exc_load_access_fault_i(pmu_evt_exc_load_access_fault),
        .evt_exc_store_access_fault_i(pmu_evt_exc_store_access_fault),
        .evt_mret_i(pmu_evt_mret),
        .evt_trap_total_i(pmu_evt_trap_total),
        .evt_interrupt_total_i(pmu_evt_interrupt_total),
        .evt_interrupt_mei_i(pmu_evt_interrupt_mei),
        .evt_interrupt_msi_i(pmu_evt_interrupt_msi),
        .evt_interrupt_mti_i(pmu_evt_interrupt_mti),
        .lvl_irq_pending_cycle_i(pmu_lvl_irq_pending_cycle),
        .lvl_irq_blocked_pending_cycle_i(pmu_lvl_irq_blocked_pending_cycle),
        .evt_local_mmio_access_i(pmu_evt_local_mmio_access),
        .evt_local_mmio_read_i(pmu_evt_local_mmio_read),
        .evt_local_mmio_write_i(pmu_evt_local_mmio_write),
        .evt_local_clint_access_i(pmu_evt_local_clint_access),
        .evt_local_plic_access_i(pmu_evt_local_plic_access),
        .evt_icache_access_i(pmu_evt_icache_access),
        .evt_icache_hit_i(pmu_evt_icache_hit),
        .evt_icache_miss_i(pmu_evt_icache_miss),
        .lvl_icache_busy_cycle_i(pmu_lvl_icache_busy_cycle),
        .evt_icache_refill_i(pmu_evt_icache_refill),
        .evt_icache_mem_read_req_i(pmu_evt_icache_mem_read_req),

        .evt_mem_req_access_i(pmu_evt_mem_req_access),
        .evt_mem_req_read_i(pmu_evt_mem_req_read),
        .evt_mem_req_write_i(pmu_evt_mem_req_write),
        .evt_dcache_req_access_i(pmu_evt_dcache_req_access),
        .evt_dcache_req_read_i(pmu_evt_dcache_req_read),
        .evt_dcache_req_write_i(pmu_evt_dcache_req_write),

        .evt_sb_alloc_ok_i(pmu_evt_sb_alloc_ok),
        .evt_sb_alloc_block_full_i(pmu_evt_sb_alloc_block_full),
        .evt_sb_commit_mark_i(pmu_evt_sb_commit_mark),
        .evt_sb_flush_drop_i(pmu_evt_sb_flush_drop),
        .lvl_sb_full_cycle_i(pmu_lvl_sb_full_cycle),
        .lvl_sb_nonempty_cycle_i(pmu_lvl_sb_nonempty_cycle),
        .lvl_sb_has_committed_cycle_i(pmu_lvl_sb_has_committed_cycle),
        .evt_glue_load_full_forward_i(pmu_evt_glue_load_full_forward),
        .evt_glue_load_partial_forward_i(pmu_evt_glue_load_partial_forward),
        .evt_glue_load_no_forward_i(pmu_evt_glue_load_no_forward),
        .evt_glue_drain_launch_i(pmu_evt_glue_drain_launch),
        .evt_glue_drain_done_i(pmu_evt_glue_drain_done),
        .lvl_glue_drain_inflight_cycle_i(pmu_lvl_glue_drain_inflight_cycle),
        .lvl_glue_busy_cycle_i(pmu_lvl_glue_busy_cycle),

        .evt_dcache_core_access_i(pmu_evt_dcache_core_access),
        .evt_dcache_core_hit_i(pmu_evt_dcache_core_hit),
        .evt_dcache_core_miss_i(pmu_evt_dcache_core_miss),
        .evt_dcache_core_read_access_i(pmu_evt_dcache_core_read_access),
        .evt_dcache_core_write_access_i(pmu_evt_dcache_core_write_access),
        .evt_dcache_core_read_hit_i(pmu_evt_dcache_core_read_hit),
        .evt_dcache_core_read_miss_i(pmu_evt_dcache_core_read_miss),
        .evt_dcache_core_write_hit_i(pmu_evt_dcache_core_write_hit),
        .evt_dcache_core_write_miss_i(pmu_evt_dcache_core_write_miss),
        .lvl_dcache_core_busy_cycle_i(pmu_lvl_dcache_core_busy_cycle),
        .evt_dcache_core_refill_i(pmu_evt_dcache_core_refill),
        .evt_dcache_core_read_refill_i(pmu_evt_dcache_core_read_refill),
        .evt_dcache_core_write_refill_i(pmu_evt_dcache_core_write_refill),
        .evt_dcache_core_writeback_i(pmu_evt_dcache_core_writeback),
        .evt_dcache_mem_read_req_i(pmu_evt_dcache_mem_read_req),
        .evt_dcache_mem_write_req_i(pmu_evt_dcache_mem_write_req)
    );

    // PMU 结果一致性关系（建议在仿真后脚本检查）：
    // 1) icache_access = icache_hit + icache_miss
    // 2) dcache_req_access = dcache_req_read + dcache_req_write
    // 3) dcache_core_access = dcache_core_hit + dcache_core_miss
    // 4) dcache_core_access = dcache_core_read_access + dcache_core_write_access
    // 5) dcache_core_read_access = dcache_core_read_hit + dcache_core_read_miss
    // 6) dcache_core_write_access = dcache_core_write_hit + dcache_core_write_miss
    // 7) dcache_core_refill = dcache_core_read_refill + dcache_core_write_refill
    // 8) bp_mispredict_total = bp_pred_error + bp_target_error
    // 9) interrupt_total = interrupt_mei + interrupt_msi + interrupt_mti
    // 10) trap_total = sync_exception + interrupt_total
`endif


`ifdef SIM_PERF
    // =====================================================================
    // CPU-level performance counters for simulation.
    // CPU-level performance counters for simulation.  push0/push1 are
    // counted separately so conservative C+C dual-push efficiency can be seen.
    // =====================================================================
    reg [63:0] perf_cpu_cycle;
    reg [63:0] perf_wb_retire;
    reg [63:0] perf_id_fire;
    reg [63:0] perf_ifq_push0;
    reg [63:0] perf_ifq_push1;
    reg [63:0] perf_ifq_pop;
    reg [63:0] perf_ifq_push_c;
    reg [63:0] perf_ifq_empty_when_id_can_take;
    reg [63:0] perf_frontend_hold;
    reg [63:0] perf_id_redirect;
    reg [63:0] perf_wb_redirect;
    reg [63:0] perf_mem_exc_flush;

    wire ifq_push1_fire_perf = ifq_push_valid && ifq_push1_valid && ifq_push_two_ready;

    always @(posedge clk) begin
        if (rst) begin
            perf_cpu_cycle                  <= 64'd0;
            perf_wb_retire                  <= 64'd0;
            perf_id_fire                    <= 64'd0;
            perf_ifq_push0                  <= 64'd0;
            perf_ifq_push1                  <= 64'd0;
            perf_ifq_pop                    <= 64'd0;
            perf_ifq_push_c                 <= 64'd0;
            perf_ifq_empty_when_id_can_take <= 64'd0;
            perf_frontend_hold              <= 64'd0;
            perf_id_redirect                <= 64'd0;
            perf_wb_redirect                <= 64'd0;
            perf_mem_exc_flush              <= 64'd0;
        end else begin
            perf_cpu_cycle <= perf_cpu_cycle + 64'd1;

            if (wb_valid && !wb_exc_valid)
                perf_wb_retire <= perf_wb_retire + 64'd1;

            if (id_fire)
                perf_id_fire <= perf_id_fire + 64'd1;

            if (ifq_push_fire)
                perf_ifq_push0 <= perf_ifq_push0 + 64'd1;

            if (ifq_push1_fire_perf)
                perf_ifq_push1 <= perf_ifq_push1 + 64'd1;

            if (ifq_pop_fire)
                perf_ifq_pop <= perf_ifq_pop + 64'd1;

            if ((ifq_push_fire && ifq_push_is_compressed) ||
                (ifq_push1_fire_perf && ifq_push1_is_compressed)) begin
                perf_ifq_push_c <= perf_ifq_push_c +
                    ((ifq_push_fire && ifq_push_is_compressed) ? 64'd1 : 64'd0) +
                    ((ifq_push1_fire_perf && ifq_push1_is_compressed) ? 64'd1 : 64'd0);
            end

            if (!ifq_pop_valid && id_allowin && !front_end_hold)
                perf_ifq_empty_when_id_can_take <= perf_ifq_empty_when_id_can_take + 64'd1;

            if (front_end_hold)
                perf_frontend_hold <= perf_frontend_hold + 64'd1;

            if (id_redirect_valid)
                perf_id_redirect <= perf_id_redirect + 64'd1;

            if (wb_redirect_valid)
                perf_wb_redirect <= perf_wb_redirect + 64'd1;

            if (mem_new_exc_flush)
                perf_mem_exc_flush <= perf_mem_exc_flush + 64'd1;
        end
    end

    task perf_dump;
    begin
        $display("========== CPU PERF ==========");
        $display("cycle                    = %0d", perf_cpu_cycle);
        $display("wb_retire                = %0d", perf_wb_retire);
        $display("id_fire                  = %0d", perf_id_fire);
        $display("ifq_push                 = %0d", perf_ifq_push0 + perf_ifq_push1);
        $display("ifq_push0                = %0d", perf_ifq_push0);
        $display("ifq_push1                = %0d", perf_ifq_push1);
        $display("ifq_pop                  = %0d", perf_ifq_pop);
        $display("ifq_push_c               = %0d", perf_ifq_push_c);
        $display("ifq_empty_id_can_take    = %0d", perf_ifq_empty_when_id_can_take);
        $display("frontend_hold            = %0d", perf_frontend_hold);
        $display("id_redirect              = %0d", perf_id_redirect);
        $display("wb_redirect              = %0d", perf_wb_redirect);
        $display("mem_exc_flush            = %0d", perf_mem_exc_flush);
        $display("==============================");
    end
    endtask
`endif

endmodule
