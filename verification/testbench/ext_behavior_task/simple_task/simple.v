

task    TEST_PASS;
    reg [63:0] pmu_cycle;
    reg [63:0] pmu_instret;
    reg [63:0] pmu_if_pending_cycle;
    reg [63:0] pmu_ifq_empty_cycle;
    reg [63:0] pmu_front_end_hold_cycle;
    reg [63:0] pmu_stall_if;
    reg [63:0] pmu_stall_id;
    reg [63:0] pmu_stall_id_raw;
    reg [63:0] pmu_stall_id_serial;
    reg [63:0] pmu_stall_id_reg1_loaduse;
    reg [63:0] pmu_stall_id_reg2_loaduse;
    reg [63:0] pmu_stall_id_fpr_loaduse;
    reg [63:0] pmu_stall_id_csr_fflags;
    reg [63:0] pmu_stall_ex;
    reg [63:0] pmu_stall_mem;
    reg [63:0] pmu_stall_ex_div;
    reg [63:0] pmu_stall_ex_fpu;

    reg [63:0] pmu_ic_access;
    reg [63:0] pmu_ic_hit;
    reg [63:0] pmu_ic_miss;

    // MEM请求层：stage_mem发出的新访存请求（含local mmio和dcache路径）
    reg [63:0] pmu_mem_req_access;
    reg [63:0] pmu_mem_req_read;
    reg [63:0] pmu_mem_req_write;

    // cache请求层：过滤local mmio后，进入dcache路径的新请求
    reg [63:0] pmu_dc_req_access;
    reg [63:0] pmu_dc_req_read;
    reg [63:0] pmu_dc_req_write;

    // SB层：store buffer状态与行为
    reg [63:0] pmu_sb_alloc_ok;
    reg [63:0] pmu_sb_alloc_block_full;
    reg [63:0] pmu_sb_commit_mark;
    reg [63:0] pmu_sb_flush_drop;
    reg [63:0] pmu_sb_full_cycle;
    reg [63:0] pmu_sb_nonempty_cycle;
    reg [63:0] pmu_sb_has_committed_cycle;

    // glue层：前递行为与后台drain
    reg [63:0] pmu_glue_load_full_forward;
    reg [63:0] pmu_glue_load_partial_forward;
    reg [63:0] pmu_glue_load_no_forward;
    reg [63:0] pmu_glue_drain_launch;
    reg [63:0] pmu_glue_drain_done;
    reg [63:0] pmu_glue_drain_inflight_cycle;
    reg [63:0] pmu_glue_busy_cycle;

    // dcache core层：纯cache-array/miss-engine统计
    reg [63:0] pmu_dc_core_access;
    reg [63:0] pmu_dc_core_hit;
    reg [63:0] pmu_dc_core_miss;
    reg [63:0] pmu_dc_core_read_access;
    reg [63:0] pmu_dc_core_write_access;
    reg [63:0] pmu_dc_core_read_hit;
    reg [63:0] pmu_dc_core_read_miss;
    reg [63:0] pmu_dc_core_write_hit;
    reg [63:0] pmu_dc_core_write_miss;
    reg [63:0] pmu_dc_core_busy_cycle;
    reg [63:0] pmu_dc_core_refill;
    reg [63:0] pmu_dc_core_read_refill;
    reg [63:0] pmu_dc_core_write_refill;
    reg [63:0] pmu_dc_core_writeback;

    // 下行流量层：dcache对memory实际发起的beat请求
    reg [63:0] pmu_dc_mem_read_req;
    reg [63:0] pmu_dc_mem_write_req;

    // local MMIO层：便于和mem_req/dcache_req做差异分析
    reg [63:0] pmu_local_mmio_access;
    reg [63:0] pmu_local_mmio_read;
    reg [63:0] pmu_local_mmio_write;
    reg [63:0] pmu_local_clint_access;
    reg [63:0] pmu_local_plic_access;

    reg [63:0] pmu_bp_right;
    reg [63:0] pmu_bp_error;
    reg [63:0] pmu_bp_target_error;
    reg [63:0] pmu_bp_add_entry;
    reg [63:0] pmu_bp_misp_total;
    reg [63:0] pmu_bp_total;
    reg [63:0] pmu_sync_exception;
    reg [63:0] pmu_trap_total;
    reg [63:0] pmu_interrupt_total;
    reg [63:0] pmu_interrupt_mei;
    reg [63:0] pmu_interrupt_msi;
    reg [63:0] pmu_interrupt_mti;

    reg [63:0] chk_bp_misp_lhs;
    reg [63:0] chk_ic_lhs;
    reg [63:0] chk_mem_req_rw_lhs;
    reg [63:0] chk_dc_req_rw_lhs;
    reg [63:0] chk_dc_core_hitmiss_lhs;
    reg [63:0] chk_dc_core_rw_lhs;
    reg [63:0] chk_dc_core_read_lhs;
    reg [63:0] chk_dc_core_write_lhs;
    reg [63:0] chk_dc_refill_split_lhs;
    reg [63:0] chk_irq_lhs;
    reg [63:0] chk_trap_lhs;

    reg chk_bp_misp_ok;
    reg chk_ic_ok;
    reg chk_mem_req_rw_ok;
    reg chk_dc_req_rw_ok;
    reg chk_dc_core_hitmiss_ok;
    reg chk_dc_core_rw_ok;
    reg chk_dc_core_read_ok;
    reg chk_dc_core_write_ok;
    reg chk_dc_refill_split_ok;
    reg chk_glue_drain_order_ok;
    reg chk_sb_commit_le_alloc_ok;
    reg chk_irq_ok;
    reg chk_trap_ok;

    real pmu_ipc;
    real pmu_ic_miss_rate;
    real pmu_dc_core_miss_rate;
    real pmu_ic_mpki;
    real pmu_dc_core_mpki;
    real pmu_mem_req_mpki;
    real pmu_dc_req_mpki;
    real pmu_sb_full_ratio;
    real pmu_sb_nonempty_ratio;
    real pmu_glue_busy_ratio;
    real pmu_glue_drain_inflight_ratio;
    real pmu_glue_load_full_forward_ratio;
    real pmu_dc_mem_read_beats_per_miss;
    real pmu_dc_mem_write_beats_per_miss;
    real pmu_dc_mem_total_beats_per_miss;
    real pmu_bp_accuracy;
    real pmu_bp_misp_mpki;
begin
    $display("==================================================================");
    $display("==================================================================");
    $display("=========                                              ===========");
    $display("=========   PPPPPPPP       A        SSSSS    SSSSS     ===========");
    $display("=========    P      P     A A      S     S  S     S    ===========");
    $display("=========    P      P    A   A     S        S          ===========");
    $display("=========    PPPPPP     AAAAAAA     SSSSS    SSSSS     ===========");
    $display("=========    P         A       A         S        S    ===========");
    $display("=========    P        A         A        S        S    ===========");
    $display("=========    P       A           A  SSSSS    SSSSS     ===========");
    $display("==================================================================");
    $display("========= This case is pass !!! %d",$time);
    $display("==================================================================");

`ifdef PMU_EN
    pmu_cycle           = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_cycle;
    pmu_instret         = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_instret;
    pmu_if_pending_cycle = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_if_pending_cycle;
    pmu_ifq_empty_cycle = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_ifq_empty_cycle;
    pmu_front_end_hold_cycle = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_front_end_hold_cycle;
    pmu_stall_if        = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_stall_if_cycle;
    pmu_stall_id        = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_stall_id_cycle;
    pmu_stall_id_raw    = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_stall_id_raw_cycle;
    pmu_stall_id_serial = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_stall_id_serial_cycle;
    pmu_stall_id_reg1_loaduse = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_stall_id_reg1_loaduse_cycle;
    pmu_stall_id_reg2_loaduse = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_stall_id_reg2_loaduse_cycle;
    pmu_stall_id_fpr_loaduse = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_stall_id_fpr_loaduse_cycle;
    pmu_stall_id_csr_fflags = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_stall_id_csr_fflags_cycle;
    pmu_stall_ex        = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_stall_ex_cycle;
    pmu_stall_mem       = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_stall_mem_cycle;
    pmu_stall_ex_div    = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_stall_ex_div_cycle;
    pmu_stall_ex_fpu    = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_stall_ex_fpu_cycle;
    pmu_ic_access       = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_icache_access;
    pmu_ic_hit          = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_icache_hit;
    pmu_ic_miss         = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_icache_miss;

    pmu_mem_req_access  = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_mem_req_access;
    pmu_mem_req_read    = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_mem_req_read;
    pmu_mem_req_write   = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_mem_req_write;

    pmu_dc_req_access   = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_req_access;
    pmu_dc_req_read     = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_req_read;
    pmu_dc_req_write    = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_req_write;

    pmu_sb_alloc_ok     = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_sb_alloc_ok;
    pmu_sb_alloc_block_full = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_sb_alloc_block_full;
    pmu_sb_commit_mark  = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_sb_commit_mark;
    pmu_sb_flush_drop   = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_sb_flush_drop;
    pmu_sb_full_cycle   = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_sb_full_cycle;
    pmu_sb_nonempty_cycle = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_sb_nonempty_cycle;
    pmu_sb_has_committed_cycle = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_sb_has_committed_cycle;

    pmu_glue_load_full_forward = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_glue_load_full_forward;
    pmu_glue_load_partial_forward = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_glue_load_partial_forward;
    pmu_glue_load_no_forward = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_glue_load_no_forward;
    pmu_glue_drain_launch = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_glue_drain_launch;
    pmu_glue_drain_done = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_glue_drain_done;
    pmu_glue_drain_inflight_cycle = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_glue_drain_inflight_cycle;
    pmu_glue_busy_cycle = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_glue_busy_cycle;

    pmu_dc_core_access  = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_access;
    pmu_dc_core_hit     = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_hit;
    pmu_dc_core_miss    = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_miss;
    pmu_dc_core_read_access  = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_read_access;
    pmu_dc_core_write_access = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_write_access;
    pmu_dc_core_read_hit = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_read_hit;
    pmu_dc_core_read_miss = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_read_miss;
    pmu_dc_core_write_hit = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_write_hit;
    pmu_dc_core_write_miss = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_write_miss;
    pmu_dc_core_busy_cycle = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_busy_cycle;
    pmu_dc_core_refill = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_refill;
    pmu_dc_core_read_refill = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_read_refill;
    pmu_dc_core_write_refill = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_write_refill;
    pmu_dc_core_writeback = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_core_writeback;

    pmu_dc_mem_read_req = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_mem_read_req;
    pmu_dc_mem_write_req = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_dcache_mem_write_req;

    pmu_local_mmio_access = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_local_mmio_access;
    pmu_local_mmio_read = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_local_mmio_read;
    pmu_local_mmio_write = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_local_mmio_write;
    pmu_local_clint_access = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_local_clint_access;
    pmu_local_plic_access = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_local_plic_access;

    pmu_bp_right        = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_bp_pred_right;
    pmu_bp_error        = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_bp_pred_error;
    pmu_bp_target_error = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_bp_target_error;
    pmu_bp_add_entry    = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_bp_add_entry;
    pmu_bp_misp_total   = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_bp_mispredict_total;
    pmu_bp_total        = pmu_bp_right + pmu_bp_error + pmu_bp_target_error + pmu_bp_add_entry;
    pmu_sync_exception  = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_sync_exception;
    pmu_trap_total      = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_trap_total;
    pmu_interrupt_total = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_interrupt_total;
    pmu_interrupt_mei   = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_interrupt_mei;
    pmu_interrupt_msi   = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_interrupt_msi;
    pmu_interrupt_mti   = `TB.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.u_pmu_debug.pmu_cnt_interrupt_mti;

    pmu_ipc = (pmu_cycle == 64'd0) ? 0.0 : ((1.0 * pmu_instret) / (1.0 * pmu_cycle));
    pmu_ic_miss_rate = (pmu_ic_access == 64'd0) ? 0.0 : ((1.0 * pmu_ic_miss) / (1.0 * pmu_ic_access));
    // dcache miss率/MPKI用core层口径，避免和请求层混淆。
    pmu_dc_core_miss_rate = (pmu_dc_core_access == 64'd0) ? 0.0 : ((1.0 * pmu_dc_core_miss) / (1.0 * pmu_dc_core_access));
    pmu_ic_mpki = (pmu_instret == 64'd0) ? 0.0 : ((1000.0 * pmu_ic_miss) / (1.0 * pmu_instret));
    pmu_dc_core_mpki = (pmu_instret == 64'd0) ? 0.0 : ((1000.0 * pmu_dc_core_miss) / (1.0 * pmu_instret));
    pmu_mem_req_mpki = (pmu_instret == 64'd0) ? 0.0 : ((1000.0 * pmu_mem_req_access) / (1.0 * pmu_instret));
    pmu_dc_req_mpki = (pmu_instret == 64'd0) ? 0.0 : ((1000.0 * pmu_dc_req_access) / (1.0 * pmu_instret));
    pmu_sb_full_ratio = (pmu_cycle == 64'd0) ? 0.0 : ((1.0 * pmu_sb_full_cycle) / (1.0 * pmu_cycle));
    pmu_sb_nonempty_ratio = (pmu_cycle == 64'd0) ? 0.0 : ((1.0 * pmu_sb_nonempty_cycle) / (1.0 * pmu_cycle));
    pmu_glue_busy_ratio = (pmu_cycle == 64'd0) ? 0.0 : ((1.0 * pmu_glue_busy_cycle) / (1.0 * pmu_cycle));
    pmu_glue_drain_inflight_ratio = (pmu_cycle == 64'd0) ? 0.0 : ((1.0 * pmu_glue_drain_inflight_cycle) / (1.0 * pmu_cycle));
    pmu_glue_load_full_forward_ratio = ((pmu_glue_load_full_forward + pmu_glue_load_partial_forward + pmu_glue_load_no_forward) == 64'd0) ?
                                       0.0 :
                                       ((1.0 * pmu_glue_load_full_forward) / (1.0 * (pmu_glue_load_full_forward + pmu_glue_load_partial_forward + pmu_glue_load_no_forward)));
    pmu_dc_mem_read_beats_per_miss = (pmu_dc_core_miss == 64'd0) ? 0.0 : ((1.0 * pmu_dc_mem_read_req) / (1.0 * pmu_dc_core_miss));
    pmu_dc_mem_write_beats_per_miss = (pmu_dc_core_miss == 64'd0) ? 0.0 : ((1.0 * pmu_dc_mem_write_req) / (1.0 * pmu_dc_core_miss));
    pmu_dc_mem_total_beats_per_miss = (pmu_dc_core_miss == 64'd0) ? 0.0 : ((1.0 * (pmu_dc_mem_read_req + pmu_dc_mem_write_req)) / (1.0 * pmu_dc_core_miss));
    pmu_bp_accuracy = (pmu_bp_total == 64'd0) ? 0.0 : ((1.0 * pmu_bp_right) / (1.0 * pmu_bp_total));
    pmu_bp_misp_mpki = (pmu_instret == 64'd0) ? 0.0 : ((1000.0 * pmu_bp_misp_total) / (1.0 * pmu_instret));

    chk_bp_misp_lhs  = pmu_bp_error + pmu_bp_target_error + pmu_bp_add_entry;
    chk_ic_lhs       = pmu_ic_hit + pmu_ic_miss;
    chk_mem_req_rw_lhs = pmu_mem_req_read + pmu_mem_req_write;
    chk_dc_req_rw_lhs = pmu_dc_req_read + pmu_dc_req_write;
    chk_dc_core_hitmiss_lhs = pmu_dc_core_hit + pmu_dc_core_miss;
    chk_dc_core_rw_lhs = pmu_dc_core_read_access + pmu_dc_core_write_access;
    chk_dc_core_read_lhs = pmu_dc_core_read_hit + pmu_dc_core_read_miss;
    chk_dc_core_write_lhs = pmu_dc_core_write_hit + pmu_dc_core_write_miss;
    chk_dc_refill_split_lhs = pmu_dc_core_read_refill + pmu_dc_core_write_refill;
    chk_irq_lhs      = pmu_interrupt_mei + pmu_interrupt_msi + pmu_interrupt_mti;
    chk_trap_lhs     = pmu_sync_exception + pmu_interrupt_total;

    chk_bp_misp_ok   = (chk_bp_misp_lhs == pmu_bp_misp_total);
    chk_ic_ok        = (chk_ic_lhs == pmu_ic_access);
    chk_mem_req_rw_ok = (chk_mem_req_rw_lhs == pmu_mem_req_access);
    chk_dc_req_rw_ok = (chk_dc_req_rw_lhs == pmu_dc_req_access);
    chk_dc_core_hitmiss_ok = (chk_dc_core_hitmiss_lhs == pmu_dc_core_access);
    chk_dc_core_rw_ok = (chk_dc_core_rw_lhs == pmu_dc_core_access);
    chk_dc_core_read_ok = (chk_dc_core_read_lhs == pmu_dc_core_read_access);
    chk_dc_core_write_ok = (chk_dc_core_write_lhs == pmu_dc_core_write_access);
    chk_dc_refill_split_ok = (chk_dc_refill_split_lhs == pmu_dc_core_refill);
    chk_glue_drain_order_ok = (pmu_glue_drain_done <= pmu_glue_drain_launch);
    chk_sb_commit_le_alloc_ok = (pmu_sb_commit_mark <= pmu_sb_alloc_ok);
    chk_irq_ok       = (chk_irq_lhs == pmu_interrupt_total);
    chk_trap_ok      = (chk_trap_lhs == pmu_trap_total);

    $display("==================== PMU SUMMARY (DEC) ====================");
    $display("pmu_cnt_cycle                     = %0d (总周期数)", pmu_cycle);
    $display("pmu_cnt_instret                   = %0d (退休指令总数)", pmu_instret);
    $display("metric_ipc                        = %0.6f (平均每周期退休指令数IPC)", pmu_ipc);
    $display("==================== PMU STALL SUMMARY ====================");
    $display("pmu_cnt_if_pending_cycle          = %0d (IF未完成取指/待交付周期数)", pmu_if_pending_cycle);
    $display("pmu_cnt_ifq_empty_cycle           = %0d (IFQ为空周期数)", pmu_ifq_empty_cycle);
    $display("pmu_cnt_front_end_hold_cycle      = %0d (前端被serial/trap/mret阻塞周期)", pmu_front_end_hold_cycle);
    $display("pmu_cnt_stall_if_cycle            = %0d (IF级stall周期数)", pmu_stall_if);
    $display("pmu_cnt_stall_id_cycle            = %0d (ID级总stall周期数)", pmu_stall_id);
    $display("pmu_cnt_stall_id_raw_cycle        = %0d (ID原始hazard stall周期)", pmu_stall_id_raw);
    $display("pmu_cnt_stall_id_serial_cycle     = %0d (ID serializing drain stall周期)", pmu_stall_id_serial);
    $display("pmu_cnt_stall_id_reg1_loaduse     = %0d (ID rs1 load-use stall周期)", pmu_stall_id_reg1_loaduse);
    $display("pmu_cnt_stall_id_reg2_loaduse     = %0d (ID rs2 load-use stall周期)", pmu_stall_id_reg2_loaduse);
    $display("pmu_cnt_stall_id_fpr_loaduse      = %0d (ID FPR load-use stall周期)", pmu_stall_id_fpr_loaduse);
    $display("pmu_cnt_stall_id_csr_fflags       = %0d (ID CSR/fflags hazard stall周期)", pmu_stall_id_csr_fflags);
    $display("pmu_cnt_stall_ex_cycle            = %0d (EX级总stall周期数)", pmu_stall_ex);
    $display("pmu_cnt_stall_mem_cycle           = %0d (MEM级总stall周期数)", pmu_stall_mem);
    $display("pmu_cnt_stall_ex_div_cycle        = %0d (EX级DIV/REM导致stall周期数)", pmu_stall_ex_div);
    $display("pmu_cnt_stall_ex_fpu_cycle        = %0d (EX级FPU导致stall周期数)", pmu_stall_ex_fpu);
    $display("==================== PMU ICACHE SUMMARY ====================");
    $display("pmu_cnt_icache_access             = %0d (ICache访问总次数)", pmu_ic_access);
    $display("pmu_cnt_icache_miss               = %0d (ICache miss次数)", pmu_ic_miss);
    $display("metric_icache_miss_rate           = %0.6f (ICache miss率=miss/access)", pmu_ic_miss_rate);
    $display("metric_icache_mpki                = %0.6f (ICache MPKI=每千条指令miss数)", pmu_ic_mpki);

    $display("==================== PMU BRANCH SUMMARY ====================");
    $display("pmu_cnt_bp_pred_right             = %0d (分支预测方向正确次数)", pmu_bp_right);
    $display("pmu_cnt_bp_pred_error             = %0d (分支预测方向错误次数)", pmu_bp_error);
    $display("pmu_cnt_bp_target_error           = %0d (分支预测方向对但目标错次数)", pmu_bp_target_error);
    $display("pmu_cnt_bp_add_entry              = %0d (BTB/RAS冷启动新增入口次数)", pmu_bp_add_entry);
    $display("pmu_cnt_bp_mispredict_total       = %0d (分支总错误次数方向错+目标错+冷启动)", pmu_bp_misp_total);
    $display("metric_bp_accuracy                = %0.6f (分支预测正确率,分母含add_entry)", pmu_bp_accuracy);
    $display("metric_bp_misp_mpki               = %0.6f (分支mispredict MPKI)", pmu_bp_misp_mpki);

    $display("---------------- PMU MEMORY REQUEST LAYER ----------------");
    $display("pmu_cnt_mem_req_access            = %0d (MEM请求层总访问)", pmu_mem_req_access);
    $display("pmu_cnt_mem_req_read              = %0d (MEM请求层读请求)", pmu_mem_req_read);
    $display("pmu_cnt_mem_req_write             = %0d (MEM请求层写请求)", pmu_mem_req_write);
    $display("metric_mem_req_mpki               = %0.6f (MEM请求层MPKI)", pmu_mem_req_mpki);

    $display("pmu_cnt_dcache_req_access         = %0d (cache路径请求层总访问)", pmu_dc_req_access);
    $display("pmu_cnt_dcache_req_read           = %0d (cache路径请求层读请求)", pmu_dc_req_read);
    $display("pmu_cnt_dcache_req_write          = %0d (cache路径请求层写请求)", pmu_dc_req_write);
    $display("metric_dcache_req_mpki            = %0.6f (cache路径请求层MPKI)", pmu_dc_req_mpki);

//    $display("pmu_cnt_local_mmio_access         = %0d (local MMIO总访问)", pmu_local_mmio_access);
//    $display("pmu_cnt_local_mmio_read           = %0d (local MMIO读)", pmu_local_mmio_read);
//    $display("pmu_cnt_local_mmio_write          = %0d (local MMIO写)", pmu_local_mmio_write);
//    $display("pmu_cnt_local_clint_access        = %0d (CLINT访问)", pmu_local_clint_access);
//    $display("pmu_cnt_local_plic_access         = %0d (PLIC访问)", pmu_local_plic_access);

    $display("---------------- PMU STORE BUFFER / GLUE ----------------");
    $display("pmu_cnt_sb_alloc_ok               = %0d (SB成功分配store)", pmu_sb_alloc_ok);
    $display("pmu_cnt_sb_alloc_block_full       = %0d (SB满导致store阻塞)", pmu_sb_alloc_block_full);
    $display("pmu_cnt_sb_commit_mark            = %0d (SB committed推进)", pmu_sb_commit_mark);
    $display("pmu_cnt_sb_flush_drop             = %0d (flush丢弃未提交tail)", pmu_sb_flush_drop);
    $display("pmu_cnt_sb_full_cycle             = %0d (SB满周期数)", pmu_sb_full_cycle);
    $display("pmu_cnt_sb_nonempty_cycle         = %0d (SB非空周期数)", pmu_sb_nonempty_cycle);
    $display("pmu_cnt_sb_has_committed_cycle    = %0d (SB存在committed周期数)", pmu_sb_has_committed_cycle);
    $display("metric_sb_full_ratio              = %0.6f (SB满周期占比)", pmu_sb_full_ratio);
    $display("metric_sb_nonempty_ratio          = %0.6f (SB非空周期占比)", pmu_sb_nonempty_ratio);

    $display("pmu_cnt_glue_load_full_forward    = %0d (load全字前递)", pmu_glue_load_full_forward);
    $display("pmu_cnt_glue_load_partial_forward = %0d (load部分前递)", pmu_glue_load_partial_forward);
    $display("pmu_cnt_glue_load_no_forward      = %0d (load无前递)", pmu_glue_load_no_forward);
    $display("metric_glue_load_full_fwd_ratio   = %0.6f (load全字前递占比)", pmu_glue_load_full_forward_ratio);
    $display("pmu_cnt_glue_drain_launch         = %0d (drain发起)", pmu_glue_drain_launch);
    $display("pmu_cnt_glue_drain_done           = %0d (drain完成)", pmu_glue_drain_done);
    $display("pmu_cnt_glue_drain_inflight_cycle = %0d (drain在途周期)", pmu_glue_drain_inflight_cycle);
    $display("pmu_cnt_glue_busy_cycle           = %0d (glue前台busy周期)", pmu_glue_busy_cycle);
    $display("metric_glue_drain_inflight_ratio  = %0.6f (drain在途周期占比)", pmu_glue_drain_inflight_ratio);
    $display("metric_glue_busy_ratio            = %0.6f (glue busy周期占比)", pmu_glue_busy_ratio);

    $display("---------------- PMU DCACHE CORE ----------------");
    $display("pmu_cnt_dcache_core_access        = %0d (dcache core总访问)", pmu_dc_core_access);
    $display("pmu_cnt_dcache_core_hit           = %0d (dcache core总命中)", pmu_dc_core_hit);
    $display("pmu_cnt_dcache_core_miss          = %0d (dcache core总miss)", pmu_dc_core_miss);
//    $display("pmu_cnt_dcache_core_read_access   = %0d (dcache core读访问)", pmu_dc_core_read_access);
//    $display("pmu_cnt_dcache_core_write_access  = %0d (dcache core写访问)", pmu_dc_core_write_access);
//    $display("pmu_cnt_dcache_core_read_hit      = %0d (dcache core读hit)", pmu_dc_core_read_hit);
//    $display("pmu_cnt_dcache_core_read_miss     = %0d (dcache core读miss)", pmu_dc_core_read_miss);
//    $display("pmu_cnt_dcache_core_write_hit     = %0d (dcache core写hit)", pmu_dc_core_write_hit);
//    $display("pmu_cnt_dcache_core_write_miss    = %0d (dcache core写miss)", pmu_dc_core_write_miss);
//    $display("pmu_cnt_dcache_core_busy_cycle    = %0d (dcache core busy周期)", pmu_dc_core_busy_cycle);
    $display("pmu_cnt_dcache_core_refill        = %0d (dcache core refill总次数)", pmu_dc_core_refill);
    $display("pmu_cnt_dcache_core_read_refill   = %0d (dcache core读refill)", pmu_dc_core_read_refill);
    $display("pmu_cnt_dcache_core_write_refill  = %0d (dcache core写refill)", pmu_dc_core_write_refill);
    $display("pmu_cnt_dcache_core_writeback     = %0d (dcache core writeback启动)", pmu_dc_core_writeback);
    $display("metric_dcache_core_miss_rate      = %0.6f (dcache core miss率)", pmu_dc_core_miss_rate);
    $display("metric_dcache_core_mpki           = %0.6f (dcache core MPKI)", pmu_dc_core_mpki);

//    $display("---------------- PMU LOWER MEMORY TRAFFIC ----------------");
//    $display("pmu_cnt_dcache_mem_read_req       = %0d (dcache下行读beat)", pmu_dc_mem_read_req);
//    $display("pmu_cnt_dcache_mem_write_req      = %0d (dcache下行写beat)", pmu_dc_mem_write_req);
//    $display("metric_dc_mem_read_beats_per_miss = %0.6f (每次miss平均下行读beat)", pmu_dc_mem_read_beats_per_miss);
//    $display("metric_dc_mem_write_beats_per_miss= %0.6f (每次miss平均下行写beat)", pmu_dc_mem_write_beats_per_miss);
//    $display("metric_dc_mem_total_beats_per_miss= %0.6f (每次miss平均总beat)", pmu_dc_mem_total_beats_per_miss);


    $display("---------------- PMU CONSISTENCY CHECK ----------------");
    $display("chk_bp_misp_lhs                   = %0d (校验1左值=bp_error+bp_target_error+bp_add_entry)", chk_bp_misp_lhs);
    $display("chk_bp_misp_rhs                   = %0d (校验1右值=bp_mispredict_total)", pmu_bp_misp_total);
    $display("chk_bp_misp_ok                    = %0d (校验1是否通过,1表示通过)", chk_bp_misp_ok);

    $display("chk_ic_lhs                        = %0d (校验2左值=icache_hit+icache_miss)", chk_ic_lhs);
    $display("chk_ic_rhs                        = %0d (校验2右值=icache_access)", pmu_ic_access);
    $display("chk_ic_ok                         = %0d (校验2是否通过,1表示通过)", chk_ic_ok);

    $display("chk_mem_req_rw_lhs                = %0d (校验3左值=mem_req_read+mem_req_write)", chk_mem_req_rw_lhs);
    $display("chk_mem_req_rw_rhs                = %0d (校验3右值=mem_req_access)", pmu_mem_req_access);
    $display("chk_mem_req_rw_ok                 = %0d (校验3是否通过,1表示通过)", chk_mem_req_rw_ok);

    $display("chk_dc_req_rw_lhs                 = %0d (校验4左值=dcache_req_read+dcache_req_write)", chk_dc_req_rw_lhs);
    $display("chk_dc_req_rw_rhs                 = %0d (校验4右值=dcache_req_access)", pmu_dc_req_access);
    $display("chk_dc_req_rw_ok                  = %0d (校验4是否通过,1表示通过)", chk_dc_req_rw_ok);

    $display("chk_dc_core_hitmiss_lhs           = %0d (校验5左值=dcache_core_hit+dcache_core_miss)", chk_dc_core_hitmiss_lhs);
    $display("chk_dc_core_hitmiss_rhs           = %0d (校验5右值=dcache_core_access)", pmu_dc_core_access);
    $display("chk_dc_core_hitmiss_ok            = %0d (校验5是否通过,1表示通过)", chk_dc_core_hitmiss_ok);

    $display("chk_dc_core_rw_lhs                = %0d (校验6左值=dcache_core_read_access+dcache_core_write_access)", chk_dc_core_rw_lhs);
    $display("chk_dc_core_rw_rhs                = %0d (校验6右值=dcache_core_access)", pmu_dc_core_access);
    $display("chk_dc_core_rw_ok                 = %0d (校验6是否通过,1表示通过)", chk_dc_core_rw_ok);

    $display("chk_dc_core_read_lhs              = %0d (校验7左值=dcache_core_read_hit+dcache_core_read_miss)", chk_dc_core_read_lhs);
    $display("chk_dc_core_read_rhs              = %0d (校验7右值=dcache_core_read_access)", pmu_dc_core_read_access);
    $display("chk_dc_core_read_ok               = %0d (校验7是否通过,1表示通过)", chk_dc_core_read_ok);

    $display("chk_dc_core_write_lhs             = %0d (校验8左值=dcache_core_write_hit+dcache_core_write_miss)", chk_dc_core_write_lhs);
    $display("chk_dc_core_write_rhs             = %0d (校验8右值=dcache_core_write_access)", pmu_dc_core_write_access);
    $display("chk_dc_core_write_ok              = %0d (校验8是否通过,1表示通过)", chk_dc_core_write_ok);

    $display("chk_dc_refill_split_lhs           = %0d (校验9左值=dcache_core_read_refill+dcache_core_write_refill)", chk_dc_refill_split_lhs);
    $display("chk_dc_refill_split_rhs           = %0d (校验9右值=dcache_core_refill)", pmu_dc_core_refill);
    $display("chk_dc_refill_split_ok            = %0d (校验9是否通过,1表示通过)", chk_dc_refill_split_ok);

    $display("chk_glue_drain_order_ok           = %0d (校验10: drain_done<=drain_launch)", chk_glue_drain_order_ok);
    $display("chk_sb_commit_le_alloc_ok         = %0d (校验11: sb_commit_mark<=sb_alloc_ok)", chk_sb_commit_le_alloc_ok);

    $display("chk_irq_lhs                       = %0d (校验12左值=interrupt_mei+interrupt_msi+interrupt_mti)", chk_irq_lhs);
    $display("chk_irq_rhs                       = %0d (校验12右值=interrupt_total)", pmu_interrupt_total);
    $display("chk_irq_ok                        = %0d (校验12是否通过,1表示通过)", chk_irq_ok);

    $display("chk_trap_lhs                      = %0d (校验13左值=sync_exception+interrupt_total)", chk_trap_lhs);
    $display("chk_trap_rhs                      = %0d (校验13右值=trap_total)", pmu_trap_total);
    $display("chk_trap_ok                       = %0d (校验13是否通过,1表示通过)", chk_trap_ok);
    $display("============================================================");
`else
    $display("==================== PMU SUMMARY ====================");
    $display("PMU_EN is disabled, no PMU counters to print.");
    $display("=====================================================");
`endif

    $finish;
end
endtask


task    TEST_FAIL;

    $display("==================================================================");
    $display("==================================================================");
    $display("=========                                             ============");
    $display("=========     FFFFFFF       A         III   L         ============");
    $display("=========     F            A A         I    L         ============");
    $display("=========     F           A   A        I    L         ============");
    $display("=========     FFFFFFF    AAAAAAA       I    L         ============");
    $display("=========     F         A       A      I    L         ============");
    $display("=========     F        A         A     I    L         ============");
    $display("=========     F       A           A   III   LLLLLLL   ============");
    $display("==================================================================");
    $display("========= This case is failed !!! %d",$time);
    $display("==================================================================");
    
    $finish;
endtask
