`ifdef PMU_EN

// =============================================================================
// Module: pmu_debug
//
// 说明：
//   本模块为 observe-only PMU，不参与任何功能控制，只用于仿真与层次路径观测。
//   输入全部为来自核心的事件脉冲(event pulse)或状态电平(level)。
// =============================================================================

module pmu_debug (
    input  wire clk,
    input  wire rst,

    // A. 基础计数器 / 吞吐基础
    input  wire evt_instret_i,
    input  wire lvl_id_valid_cycle_i,
    input  wire lvl_ex_valid_cycle_i,
    input  wire lvl_mem_valid_cycle_i,
    input  wire lvl_wb_valid_cycle_i,
    input  wire evt_id_fire_i,
    input  wire evt_ex_fire_i,
    input  wire evt_mem_fire_i,

    // B. Frontend / Stall / 控制流行为
    input  wire lvl_if_pending_cycle_i,
    input  wire lvl_ifq_empty_cycle_i,
    input  wire lvl_front_end_hold_cycle_i,
    input  wire lvl_stall_if_cycle_i,
    input  wire lvl_stall_id_cycle_i,
    input  wire lvl_stall_id_raw_cycle_i,
    input  wire lvl_stall_id_serial_cycle_i,
    input  wire lvl_stall_id_reg1_loaduse_cycle_i,
    input  wire lvl_stall_id_reg2_loaduse_cycle_i,
    input  wire lvl_stall_id_fpr_loaduse_cycle_i,
    input  wire lvl_stall_id_csr_fflags_cycle_i,
    input  wire lvl_stall_ex_cycle_i,
    input  wire lvl_stall_ex_div_cycle_i,
    input  wire lvl_stall_ex_fpu_cycle_i,
    input  wire lvl_stall_mem_cycle_i,
    input  wire evt_mem_new_exc_flush_i,
    input  wire evt_redirect_id_i,
    input  wire evt_redirect_wb_i,

    // C. Branch predictor / RAS
    input  wire evt_bp_pred_right_i,
    input  wire evt_bp_pred_error_i,
    input  wire evt_bp_target_error_i,
    input  wire evt_bp_mispredict_total_i,
    input  wire evt_bp_add_entry_i,
    input  wire evt_ras_push_i,
    input  wire evt_ras_pop_i,

    // D. Commit / 写回行为
    input  wire evt_commit_gpr_write_i,
    input  wire evt_commit_fpr_write_i,
    input  wire evt_commit_csr_write_i,
    input  wire evt_commit_fflags_write_i,

    // E. 指令类别 retired 统计
    input  wire evt_retired_branch_i,
    input  wire evt_retired_jal_i,
    input  wire evt_retired_jalr_i,
    input  wire evt_retired_load_i,
    input  wire evt_retired_store_i,
    input  wire evt_retired_csr_i,
    input  wire evt_retired_fence_i,
    input  wire evt_retired_mul_i,
    input  wire evt_retired_divrem_i,

    // F. Trap / Exception / Interrupt
    input  wire evt_sync_exception_i,
    input  wire evt_exc_illegal_inst_i,
    input  wire evt_exc_ecall_i,
    input  wire evt_exc_breakpoint_i,
    input  wire evt_exc_load_misaligned_i,
    input  wire evt_exc_store_misaligned_i,
    input  wire evt_exc_load_access_fault_i,
    input  wire evt_exc_store_access_fault_i,
    input  wire evt_mret_i,
    input  wire evt_trap_total_i,
    input  wire evt_interrupt_total_i,
    input  wire evt_interrupt_mei_i,
    input  wire evt_interrupt_msi_i,
    input  wire evt_interrupt_mti_i,
    input  wire lvl_irq_pending_cycle_i,
    input  wire lvl_irq_blocked_pending_cycle_i,

    // G. 本地 MMIO / CLINT / PLIC
    input  wire evt_local_mmio_access_i,
    input  wire evt_local_mmio_read_i,
    input  wire evt_local_mmio_write_i,
    input  wire evt_local_clint_access_i,
    input  wire evt_local_plic_access_i,

    // H. Cache / Memory 统计
    input  wire evt_icache_access_i,
    input  wire evt_icache_hit_i,
    input  wire evt_icache_miss_i,
    input  wire lvl_icache_busy_cycle_i,
    input  wire evt_icache_refill_i,
    input  wire evt_icache_mem_read_req_i,

    // H1. MEM 请求层（stage_mem 输出）
    input  wire evt_mem_req_access_i,
    input  wire evt_mem_req_read_i,
    input  wire evt_mem_req_write_i,

    // H2. cache 路径请求层（过滤 local MMIO 后）
    input  wire evt_dcache_req_access_i,
    input  wire evt_dcache_req_read_i,
    input  wire evt_dcache_req_write_i,

    // H3. StoreBuffer / glue 层
    input  wire evt_sb_alloc_ok_i,
    input  wire evt_sb_alloc_block_full_i,
    input  wire evt_sb_commit_mark_i,
    input  wire evt_sb_flush_drop_i,
    input  wire lvl_sb_full_cycle_i,
    input  wire lvl_sb_nonempty_cycle_i,
    input  wire lvl_sb_has_committed_cycle_i,
    input  wire evt_glue_load_full_forward_i,
    input  wire evt_glue_load_partial_forward_i,
    input  wire evt_glue_load_no_forward_i,
    input  wire evt_glue_drain_launch_i,
    input  wire evt_glue_drain_done_i,
    input  wire lvl_glue_drain_inflight_cycle_i,
    input  wire lvl_glue_busy_cycle_i,

    // H4. DCache core 层（纯cache-array/miss-engine）
    input  wire evt_dcache_core_access_i,
    input  wire evt_dcache_core_hit_i,
    input  wire evt_dcache_core_miss_i,
    input  wire evt_dcache_core_read_access_i,
    input  wire evt_dcache_core_write_access_i,
    input  wire evt_dcache_core_read_hit_i,
    input  wire evt_dcache_core_read_miss_i,
    input  wire evt_dcache_core_write_hit_i,
    input  wire evt_dcache_core_write_miss_i,
    input  wire lvl_dcache_core_busy_cycle_i,
    input  wire evt_dcache_core_refill_i,
    input  wire evt_dcache_core_read_refill_i,
    input  wire evt_dcache_core_write_refill_i,
    input  wire evt_dcache_core_writeback_i,

    // H5. 下行流量层（dcache -> memory beat）
    input  wire evt_dcache_mem_read_req_i,
    input  wire evt_dcache_mem_write_req_i
);

    // 总周期数；每个非 reset 周期 +1。
    reg [63:0] pmu_cnt_cycle;
    // 真正 retired 的指令总数；统计 wb_valid && !wb_exc_valid。
    reg [63:0] pmu_cnt_instret;
    // ID stage 有有效指令的周期数。
    reg [63:0] pmu_cnt_id_valid_cycle;
    // EX stage 有有效指令的周期数。
    reg [63:0] pmu_cnt_ex_valid_cycle;
    // MEM stage 有有效指令的周期数。
    reg [63:0] pmu_cnt_mem_valid_cycle;
    // WB stage 有有效 retirement candidate 的周期数。
    reg [63:0] pmu_cnt_wb_valid_cycle;
    // 指令从 ID 真正离开的次数。
    reg [63:0] pmu_cnt_id_fire;
    // 指令从 EX 真正离开的次数。
    reg [63:0] pmu_cnt_ex_fire;
    // 指令从 MEM 真正离开的次数。
    reg [63:0] pmu_cnt_mem_fire;

    // IF 有未完成取指请求或待交付指令的周期数。
    reg [63:0] pmu_cnt_if_pending_cycle;
    // fetch queue 为空的周期数。
    reg [63:0] pmu_cnt_ifq_empty_cycle;
    // 前端被 older serializing/exception/mret 挡住的周期数。
    reg [63:0] pmu_cnt_front_end_hold_cycle;
    // IF stage stall 周期数。
    reg [63:0] pmu_cnt_stall_if_cycle;
    // ID stage 总 stall 周期数。
    reg [63:0] pmu_cnt_stall_id_cycle;
    // ID 原始 hazard stall 周期数（不含 serializing drain）。
    reg [63:0] pmu_cnt_stall_id_raw_cycle;
    // ID 因 serializing drain 停住的周期数。
    reg [63:0] pmu_cnt_stall_id_serial_cycle;
    // ID 因 rs1 load-use hazard 停住的周期数。
    reg [63:0] pmu_cnt_stall_id_reg1_loaduse_cycle;
    // ID 因 rs2 load-use hazard 停住的周期数。
    reg [63:0] pmu_cnt_stall_id_reg2_loaduse_cycle;
    // ID 因 FPR load-use hazard 停住的周期数。
    reg [63:0] pmu_cnt_stall_id_fpr_loaduse_cycle;
    // ID 因 CSR/fflags hazard 停住的周期数。
    reg [63:0] pmu_cnt_stall_id_csr_fflags_cycle;
    // EX stage 总 stall 周期数。
    reg [63:0] pmu_cnt_stall_ex_cycle;
    // EX 因 DIV/REM 路径停住的周期数。
    reg [63:0] pmu_cnt_stall_ex_div_cycle;
    // EX 因 FPU 路径停住的周期数。
    reg [63:0] pmu_cnt_stall_ex_fpu_cycle;
    // MEM stage stall 周期数。
    reg [63:0] pmu_cnt_stall_mem_cycle;
    // MEM 新产生同步异常并触发 younger flush 的次数。
    reg [63:0] pmu_cnt_mem_new_exc_flush;
    // ID 发起 redirect 的次数。
    reg [63:0] pmu_cnt_redirect_id;
    // WB 发起 redirect 的次数。
    reg [63:0] pmu_cnt_redirect_wb;

    // 分支预测方向正确次数。
    reg [63:0] pmu_cnt_bp_pred_right;
    // 分支预测方向错误次数。
    reg [63:0] pmu_cnt_bp_pred_error;
    // 分支方向预测对但 target 错误次数。
    reg [63:0] pmu_cnt_bp_target_error;
    // 分支总 mispredict 次数（方向错或 target 错）。
    reg [63:0] pmu_cnt_bp_mispredict_total;
    // BTB/RAS 新增入口次数。
    reg [63:0] pmu_cnt_bp_add_entry;
    // RAS push 次数。
    reg [63:0] pmu_cnt_ras_push;
    // RAS pop 次数。
    reg [63:0] pmu_cnt_ras_pop;

    // 真正提交到 GPR 的写回次数。
    reg [63:0] pmu_cnt_commit_gpr_write;
    // 真正提交到 FPR 的写回次数。
    reg [63:0] pmu_cnt_commit_fpr_write;
    // 真正提交到 CSR 的写次数。
    reg [63:0] pmu_cnt_commit_csr_write;
    // 真正提交到 fflags 的更新次数。
    reg [63:0] pmu_cnt_commit_fflags_write;

    // retired 条件分支指令数。
    reg [63:0] pmu_cnt_retired_branch;
    // retired JAL 数。
    reg [63:0] pmu_cnt_retired_jal;
    // retired JALR 数。
    reg [63:0] pmu_cnt_retired_jalr;
    // retired load 数（含 FLW）。
    reg [63:0] pmu_cnt_retired_load;
    // retired store 数（含 FSW）。
    reg [63:0] pmu_cnt_retired_store;
    // retired CSR 指令数（含只读 CSR）。
    reg [63:0] pmu_cnt_retired_csr;
    // retired FENCE 指令数。
    reg [63:0] pmu_cnt_retired_fence;
    // retired MUL/MULH/MULHSU/MULHU 数。
    reg [63:0] pmu_cnt_retired_mul;
    // retired DIV/DIVU/REM/REMU 数。
    reg [63:0] pmu_cnt_retired_divrem;

    // 同步异常总数。
    reg [63:0] pmu_cnt_sync_exception;
    // 非法指令异常次数。
    reg [63:0] pmu_cnt_exc_illegal_inst;
    // ECALL 异常次数。
    reg [63:0] pmu_cnt_exc_ecall;
    // BREAKPOINT 异常次数。
    reg [63:0] pmu_cnt_exc_breakpoint;
    // load address misaligned 异常次数。
    reg [63:0] pmu_cnt_exc_load_misaligned;
    // store address misaligned 异常次数。
    reg [63:0] pmu_cnt_exc_store_misaligned;
    // load access fault 次数。
    reg [63:0] pmu_cnt_exc_load_access_fault;
    // store access fault 次数。
    reg [63:0] pmu_cnt_exc_store_access_fault;
    // MRET retired 次数。
    reg [63:0] pmu_cnt_mret;
    // 进入 trap 的总次数。
    reg [63:0] pmu_cnt_trap_total;
    // 异步中断被真正 take 的总次数。
    reg [63:0] pmu_cnt_interrupt_total;
    // MEIP 中断被 take 的次数。
    reg [63:0] pmu_cnt_interrupt_mei;
    // MSIP 中断被 take 的次数。
    reg [63:0] pmu_cnt_interrupt_msi;
    // MTIP 中断被 take 的次数。
    reg [63:0] pmu_cnt_interrupt_mti;
    // 有效使能条件下 irq_pending 成立的周期数。
    reg [63:0] pmu_cnt_irq_pending_cycle;
    // irq pending 但被 memory/store 顺序约束阻塞的周期数。
    reg [63:0] pmu_cnt_irq_blocked_pending_cycle;

    // 本地 MMIO 访问总次数（CLINT + PLIC）。
    reg [63:0] pmu_cnt_local_mmio_access;
    // 本地 MMIO 读次数。
    reg [63:0] pmu_cnt_local_mmio_read;
    // 本地 MMIO 写次数。
    reg [63:0] pmu_cnt_local_mmio_write;
    // 访问 CLINT 的次数。
    reg [63:0] pmu_cnt_local_clint_access;
    // 访问 PLIC 的次数。
    reg [63:0] pmu_cnt_local_plic_access;

    // ICache 总访问次数。
    reg [63:0] pmu_cnt_icache_access;
    // ICache 命中次数。
    reg [63:0] pmu_cnt_icache_hit;
    // ICache miss 次数。
    reg [63:0] pmu_cnt_icache_miss;
    // ICache busy 周期数。
    reg [63:0] pmu_cnt_icache_busy_cycle;
    // ICache refill 启动次数。
    reg [63:0] pmu_cnt_icache_refill;
    // ICache 向下层 memory 发起读 beat 次数。
    reg [63:0] pmu_cnt_icache_mem_read_req;

    // MEM 请求层总访问次数（stage_mem 发起，含local mmio与cache路径）。
    reg [63:0] pmu_cnt_mem_req_access;
    // MEM 请求层读请求次数。
    reg [63:0] pmu_cnt_mem_req_read;
    // MEM 请求层写请求次数。
    reg [63:0] pmu_cnt_mem_req_write;

    // dcache 入口请求层总访问次数（过滤local mmio后）。
    reg [63:0] pmu_cnt_dcache_req_access;
    // dcache 入口读请求次数。
    reg [63:0] pmu_cnt_dcache_req_read;
    // dcache 入口写请求次数。
    reg [63:0] pmu_cnt_dcache_req_write;

    // SB 分配成功次数。
    reg [63:0] pmu_cnt_sb_alloc_ok;
    // SB 满导致新store首拍阻塞次数。
    reg [63:0] pmu_cnt_sb_alloc_block_full;
    // SB committed 标记推进次数。
    reg [63:0] pmu_cnt_sb_commit_mark;
    // flush 实际丢弃未提交tail次数。
    reg [63:0] pmu_cnt_sb_flush_drop;
    // SB 满周期数。
    reg [63:0] pmu_cnt_sb_full_cycle;
    // SB 非空周期数。
    reg [63:0] pmu_cnt_sb_nonempty_cycle;
    // SB 存在committed前缀周期数。
    reg [63:0] pmu_cnt_sb_has_committed_cycle;

    // glue 层 load 全字前递次数。
    reg [63:0] pmu_cnt_glue_load_full_forward;
    // glue 层 load 部分前递次数。
    reg [63:0] pmu_cnt_glue_load_partial_forward;
    // glue 层 load 无前递次数。
    reg [63:0] pmu_cnt_glue_load_no_forward;
    // glue 层后台drain发起次数。
    reg [63:0] pmu_cnt_glue_drain_launch;
    // glue 层后台drain完成次数。
    reg [63:0] pmu_cnt_glue_drain_done;
    // glue 层后台drain在途周期数。
    reg [63:0] pmu_cnt_glue_drain_inflight_cycle;
    // glue 层前台busy周期数。
    reg [63:0] pmu_cnt_glue_busy_cycle;

    // DCache core 总访问次数（纯cache-array/miss-engine）。
    reg [63:0] pmu_cnt_dcache_core_access;
    // DCache core 总命中次数。
    reg [63:0] pmu_cnt_dcache_core_hit;
    // DCache core 总 miss 次数。
    reg [63:0] pmu_cnt_dcache_core_miss;
    // DCache core 读访问次数。
    reg [63:0] pmu_cnt_dcache_core_read_access;
    // DCache core 写访问次数。
    reg [63:0] pmu_cnt_dcache_core_write_access;
    // DCache core 读 hit 次数。
    reg [63:0] pmu_cnt_dcache_core_read_hit;
    // DCache core 读 miss 次数。
    reg [63:0] pmu_cnt_dcache_core_read_miss;
    // DCache core 写 hit 次数。
    reg [63:0] pmu_cnt_dcache_core_write_hit;
    // DCache core 写 miss 次数。
    reg [63:0] pmu_cnt_dcache_core_write_miss;
    // DCache core busy 周期数。
    reg [63:0] pmu_cnt_dcache_core_busy_cycle;
    // DCache core refill 启动次数（读miss+写miss）。
    reg [63:0] pmu_cnt_dcache_core_refill;
    // DCache core 读 miss refill 启动次数。
    reg [63:0] pmu_cnt_dcache_core_read_refill;
    // DCache core 写 miss refill 启动次数。
    reg [63:0] pmu_cnt_dcache_core_write_refill;
    // DCache core writeback 启动次数（dirty victim miss）。
    reg [63:0] pmu_cnt_dcache_core_writeback;

    // DCache 向下层 memory 发起读 beat 次数。
    reg [63:0] pmu_cnt_dcache_mem_read_req;
    // DCache 向下层 memory 发起写 beat 次数。
    reg [63:0] pmu_cnt_dcache_mem_write_req;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pmu_cnt_cycle <= 64'b0;
            pmu_cnt_instret <= 64'b0;
            pmu_cnt_id_valid_cycle <= 64'b0;
            pmu_cnt_ex_valid_cycle <= 64'b0;
            pmu_cnt_mem_valid_cycle <= 64'b0;
            pmu_cnt_wb_valid_cycle <= 64'b0;
            pmu_cnt_id_fire <= 64'b0;
            pmu_cnt_ex_fire <= 64'b0;
            pmu_cnt_mem_fire <= 64'b0;

            pmu_cnt_if_pending_cycle <= 64'b0;
            pmu_cnt_ifq_empty_cycle <= 64'b0;
            pmu_cnt_front_end_hold_cycle <= 64'b0;
            pmu_cnt_stall_if_cycle <= 64'b0;
            pmu_cnt_stall_id_cycle <= 64'b0;
            pmu_cnt_stall_id_raw_cycle <= 64'b0;
            pmu_cnt_stall_id_serial_cycle <= 64'b0;
            pmu_cnt_stall_id_reg1_loaduse_cycle <= 64'b0;
            pmu_cnt_stall_id_reg2_loaduse_cycle <= 64'b0;
            pmu_cnt_stall_id_fpr_loaduse_cycle <= 64'b0;
            pmu_cnt_stall_id_csr_fflags_cycle <= 64'b0;
            pmu_cnt_stall_ex_cycle <= 64'b0;
            pmu_cnt_stall_ex_div_cycle <= 64'b0;
            pmu_cnt_stall_ex_fpu_cycle <= 64'b0;
            pmu_cnt_stall_mem_cycle <= 64'b0;
            pmu_cnt_mem_new_exc_flush <= 64'b0;
            pmu_cnt_redirect_id <= 64'b0;
            pmu_cnt_redirect_wb <= 64'b0;

            pmu_cnt_bp_pred_right <= 64'b0;
            pmu_cnt_bp_pred_error <= 64'b0;
            pmu_cnt_bp_target_error <= 64'b0;
            pmu_cnt_bp_mispredict_total <= 64'b0;
            pmu_cnt_bp_add_entry <= 64'b0;
            pmu_cnt_ras_push <= 64'b0;
            pmu_cnt_ras_pop <= 64'b0;

            pmu_cnt_commit_gpr_write <= 64'b0;
            pmu_cnt_commit_fpr_write <= 64'b0;
            pmu_cnt_commit_csr_write <= 64'b0;
            pmu_cnt_commit_fflags_write <= 64'b0;

            pmu_cnt_retired_branch <= 64'b0;
            pmu_cnt_retired_jal <= 64'b0;
            pmu_cnt_retired_jalr <= 64'b0;
            pmu_cnt_retired_load <= 64'b0;
            pmu_cnt_retired_store <= 64'b0;
            pmu_cnt_retired_csr <= 64'b0;
            pmu_cnt_retired_fence <= 64'b0;
            pmu_cnt_retired_mul <= 64'b0;
            pmu_cnt_retired_divrem <= 64'b0;

            pmu_cnt_sync_exception <= 64'b0;
            pmu_cnt_exc_illegal_inst <= 64'b0;
            pmu_cnt_exc_ecall <= 64'b0;
            pmu_cnt_exc_breakpoint <= 64'b0;
            pmu_cnt_exc_load_misaligned <= 64'b0;
            pmu_cnt_exc_store_misaligned <= 64'b0;
            pmu_cnt_exc_load_access_fault <= 64'b0;
            pmu_cnt_exc_store_access_fault <= 64'b0;
            pmu_cnt_mret <= 64'b0;
            pmu_cnt_trap_total <= 64'b0;
            pmu_cnt_interrupt_total <= 64'b0;
            pmu_cnt_interrupt_mei <= 64'b0;
            pmu_cnt_interrupt_msi <= 64'b0;
            pmu_cnt_interrupt_mti <= 64'b0;
            pmu_cnt_irq_pending_cycle <= 64'b0;
            pmu_cnt_irq_blocked_pending_cycle <= 64'b0;

            pmu_cnt_local_mmio_access <= 64'b0;
            pmu_cnt_local_mmio_read <= 64'b0;
            pmu_cnt_local_mmio_write <= 64'b0;
            pmu_cnt_local_clint_access <= 64'b0;
            pmu_cnt_local_plic_access <= 64'b0;

            pmu_cnt_icache_access <= 64'b0;
            pmu_cnt_icache_hit <= 64'b0;
            pmu_cnt_icache_miss <= 64'b0;
            pmu_cnt_icache_busy_cycle <= 64'b0;
            pmu_cnt_icache_refill <= 64'b0;
            pmu_cnt_icache_mem_read_req <= 64'b0;

            pmu_cnt_mem_req_access <= 64'b0;
            pmu_cnt_mem_req_read <= 64'b0;
            pmu_cnt_mem_req_write <= 64'b0;
            pmu_cnt_dcache_req_access <= 64'b0;
            pmu_cnt_dcache_req_read <= 64'b0;
            pmu_cnt_dcache_req_write <= 64'b0;

            pmu_cnt_sb_alloc_ok <= 64'b0;
            pmu_cnt_sb_alloc_block_full <= 64'b0;
            pmu_cnt_sb_commit_mark <= 64'b0;
            pmu_cnt_sb_flush_drop <= 64'b0;
            pmu_cnt_sb_full_cycle <= 64'b0;
            pmu_cnt_sb_nonempty_cycle <= 64'b0;
            pmu_cnt_sb_has_committed_cycle <= 64'b0;

            pmu_cnt_glue_load_full_forward <= 64'b0;
            pmu_cnt_glue_load_partial_forward <= 64'b0;
            pmu_cnt_glue_load_no_forward <= 64'b0;
            pmu_cnt_glue_drain_launch <= 64'b0;
            pmu_cnt_glue_drain_done <= 64'b0;
            pmu_cnt_glue_drain_inflight_cycle <= 64'b0;
            pmu_cnt_glue_busy_cycle <= 64'b0;

            pmu_cnt_dcache_core_access <= 64'b0;
            pmu_cnt_dcache_core_hit <= 64'b0;
            pmu_cnt_dcache_core_miss <= 64'b0;
            pmu_cnt_dcache_core_read_access <= 64'b0;
            pmu_cnt_dcache_core_write_access <= 64'b0;
            pmu_cnt_dcache_core_read_hit <= 64'b0;
            pmu_cnt_dcache_core_read_miss <= 64'b0;
            pmu_cnt_dcache_core_write_hit <= 64'b0;
            pmu_cnt_dcache_core_write_miss <= 64'b0;
            pmu_cnt_dcache_core_busy_cycle <= 64'b0;
            pmu_cnt_dcache_core_refill <= 64'b0;
            pmu_cnt_dcache_core_read_refill <= 64'b0;
            pmu_cnt_dcache_core_write_refill <= 64'b0;
            pmu_cnt_dcache_core_writeback <= 64'b0;
            pmu_cnt_dcache_mem_read_req <= 64'b0;
            pmu_cnt_dcache_mem_write_req <= 64'b0;
        end else begin
            pmu_cnt_cycle <= pmu_cnt_cycle + 64'd1;

            if (evt_instret_i) pmu_cnt_instret <= pmu_cnt_instret + 64'd1;
            if (lvl_id_valid_cycle_i) pmu_cnt_id_valid_cycle <= pmu_cnt_id_valid_cycle + 64'd1;
            if (lvl_ex_valid_cycle_i) pmu_cnt_ex_valid_cycle <= pmu_cnt_ex_valid_cycle + 64'd1;
            if (lvl_mem_valid_cycle_i) pmu_cnt_mem_valid_cycle <= pmu_cnt_mem_valid_cycle + 64'd1;
            if (lvl_wb_valid_cycle_i) pmu_cnt_wb_valid_cycle <= pmu_cnt_wb_valid_cycle + 64'd1;
            if (evt_id_fire_i) pmu_cnt_id_fire <= pmu_cnt_id_fire + 64'd1;
            if (evt_ex_fire_i) pmu_cnt_ex_fire <= pmu_cnt_ex_fire + 64'd1;
            if (evt_mem_fire_i) pmu_cnt_mem_fire <= pmu_cnt_mem_fire + 64'd1;

            if (lvl_if_pending_cycle_i) pmu_cnt_if_pending_cycle <= pmu_cnt_if_pending_cycle + 64'd1;
            if (lvl_ifq_empty_cycle_i) pmu_cnt_ifq_empty_cycle <= pmu_cnt_ifq_empty_cycle + 64'd1;
            if (lvl_front_end_hold_cycle_i) pmu_cnt_front_end_hold_cycle <= pmu_cnt_front_end_hold_cycle + 64'd1;
            if (lvl_stall_if_cycle_i) pmu_cnt_stall_if_cycle <= pmu_cnt_stall_if_cycle + 64'd1;
            if (lvl_stall_id_cycle_i) pmu_cnt_stall_id_cycle <= pmu_cnt_stall_id_cycle + 64'd1;
            if (lvl_stall_id_raw_cycle_i) pmu_cnt_stall_id_raw_cycle <= pmu_cnt_stall_id_raw_cycle + 64'd1;
            if (lvl_stall_id_serial_cycle_i) pmu_cnt_stall_id_serial_cycle <= pmu_cnt_stall_id_serial_cycle + 64'd1;
            if (lvl_stall_id_reg1_loaduse_cycle_i) pmu_cnt_stall_id_reg1_loaduse_cycle <= pmu_cnt_stall_id_reg1_loaduse_cycle + 64'd1;
            if (lvl_stall_id_reg2_loaduse_cycle_i) pmu_cnt_stall_id_reg2_loaduse_cycle <= pmu_cnt_stall_id_reg2_loaduse_cycle + 64'd1;
            if (lvl_stall_id_fpr_loaduse_cycle_i) pmu_cnt_stall_id_fpr_loaduse_cycle <= pmu_cnt_stall_id_fpr_loaduse_cycle + 64'd1;
            if (lvl_stall_id_csr_fflags_cycle_i) pmu_cnt_stall_id_csr_fflags_cycle <= pmu_cnt_stall_id_csr_fflags_cycle + 64'd1;
            if (lvl_stall_ex_cycle_i) pmu_cnt_stall_ex_cycle <= pmu_cnt_stall_ex_cycle + 64'd1;
            if (lvl_stall_ex_div_cycle_i) pmu_cnt_stall_ex_div_cycle <= pmu_cnt_stall_ex_div_cycle + 64'd1;
            if (lvl_stall_ex_fpu_cycle_i) pmu_cnt_stall_ex_fpu_cycle <= pmu_cnt_stall_ex_fpu_cycle + 64'd1;
            if (lvl_stall_mem_cycle_i) pmu_cnt_stall_mem_cycle <= pmu_cnt_stall_mem_cycle + 64'd1;
            if (evt_mem_new_exc_flush_i) pmu_cnt_mem_new_exc_flush <= pmu_cnt_mem_new_exc_flush + 64'd1;
            if (evt_redirect_id_i) pmu_cnt_redirect_id <= pmu_cnt_redirect_id + 64'd1;
            if (evt_redirect_wb_i) pmu_cnt_redirect_wb <= pmu_cnt_redirect_wb + 64'd1;

            if (evt_bp_pred_right_i) pmu_cnt_bp_pred_right <= pmu_cnt_bp_pred_right + 64'd1;
            if (evt_bp_pred_error_i) pmu_cnt_bp_pred_error <= pmu_cnt_bp_pred_error + 64'd1;
            if (evt_bp_target_error_i) pmu_cnt_bp_target_error <= pmu_cnt_bp_target_error + 64'd1;
            if (evt_bp_mispredict_total_i) pmu_cnt_bp_mispredict_total <= pmu_cnt_bp_mispredict_total + 64'd1;
            if (evt_bp_add_entry_i) pmu_cnt_bp_add_entry <= pmu_cnt_bp_add_entry + 64'd1;
            if (evt_ras_push_i) pmu_cnt_ras_push <= pmu_cnt_ras_push + 64'd1;
            if (evt_ras_pop_i) pmu_cnt_ras_pop <= pmu_cnt_ras_pop + 64'd1;

            if (evt_commit_gpr_write_i) pmu_cnt_commit_gpr_write <= pmu_cnt_commit_gpr_write + 64'd1;
            if (evt_commit_fpr_write_i) pmu_cnt_commit_fpr_write <= pmu_cnt_commit_fpr_write + 64'd1;
            if (evt_commit_csr_write_i) pmu_cnt_commit_csr_write <= pmu_cnt_commit_csr_write + 64'd1;
            if (evt_commit_fflags_write_i) pmu_cnt_commit_fflags_write <= pmu_cnt_commit_fflags_write + 64'd1;

            if (evt_retired_branch_i) pmu_cnt_retired_branch <= pmu_cnt_retired_branch + 64'd1;
            if (evt_retired_jal_i) pmu_cnt_retired_jal <= pmu_cnt_retired_jal + 64'd1;
            if (evt_retired_jalr_i) pmu_cnt_retired_jalr <= pmu_cnt_retired_jalr + 64'd1;
            if (evt_retired_load_i) pmu_cnt_retired_load <= pmu_cnt_retired_load + 64'd1;
            if (evt_retired_store_i) pmu_cnt_retired_store <= pmu_cnt_retired_store + 64'd1;
            if (evt_retired_csr_i) pmu_cnt_retired_csr <= pmu_cnt_retired_csr + 64'd1;
            if (evt_retired_fence_i) pmu_cnt_retired_fence <= pmu_cnt_retired_fence + 64'd1;
            if (evt_retired_mul_i) pmu_cnt_retired_mul <= pmu_cnt_retired_mul + 64'd1;
            if (evt_retired_divrem_i) pmu_cnt_retired_divrem <= pmu_cnt_retired_divrem + 64'd1;

            if (evt_sync_exception_i) pmu_cnt_sync_exception <= pmu_cnt_sync_exception + 64'd1;
            if (evt_exc_illegal_inst_i) pmu_cnt_exc_illegal_inst <= pmu_cnt_exc_illegal_inst + 64'd1;
            if (evt_exc_ecall_i) pmu_cnt_exc_ecall <= pmu_cnt_exc_ecall + 64'd1;
            if (evt_exc_breakpoint_i) pmu_cnt_exc_breakpoint <= pmu_cnt_exc_breakpoint + 64'd1;
            if (evt_exc_load_misaligned_i) pmu_cnt_exc_load_misaligned <= pmu_cnt_exc_load_misaligned + 64'd1;
            if (evt_exc_store_misaligned_i) pmu_cnt_exc_store_misaligned <= pmu_cnt_exc_store_misaligned + 64'd1;
            if (evt_exc_load_access_fault_i) pmu_cnt_exc_load_access_fault <= pmu_cnt_exc_load_access_fault + 64'd1;
            if (evt_exc_store_access_fault_i) pmu_cnt_exc_store_access_fault <= pmu_cnt_exc_store_access_fault + 64'd1;
            if (evt_mret_i) pmu_cnt_mret <= pmu_cnt_mret + 64'd1;
            if (evt_trap_total_i) pmu_cnt_trap_total <= pmu_cnt_trap_total + 64'd1;
            if (evt_interrupt_total_i) pmu_cnt_interrupt_total <= pmu_cnt_interrupt_total + 64'd1;
            if (evt_interrupt_mei_i) pmu_cnt_interrupt_mei <= pmu_cnt_interrupt_mei + 64'd1;
            if (evt_interrupt_msi_i) pmu_cnt_interrupt_msi <= pmu_cnt_interrupt_msi + 64'd1;
            if (evt_interrupt_mti_i) pmu_cnt_interrupt_mti <= pmu_cnt_interrupt_mti + 64'd1;
            if (lvl_irq_pending_cycle_i) pmu_cnt_irq_pending_cycle <= pmu_cnt_irq_pending_cycle + 64'd1;
            if (lvl_irq_blocked_pending_cycle_i) pmu_cnt_irq_blocked_pending_cycle <= pmu_cnt_irq_blocked_pending_cycle + 64'd1;

            if (evt_local_mmio_access_i) pmu_cnt_local_mmio_access <= pmu_cnt_local_mmio_access + 64'd1;
            if (evt_local_mmio_read_i) pmu_cnt_local_mmio_read <= pmu_cnt_local_mmio_read + 64'd1;
            if (evt_local_mmio_write_i) pmu_cnt_local_mmio_write <= pmu_cnt_local_mmio_write + 64'd1;
            if (evt_local_clint_access_i) pmu_cnt_local_clint_access <= pmu_cnt_local_clint_access + 64'd1;
            if (evt_local_plic_access_i) pmu_cnt_local_plic_access <= pmu_cnt_local_plic_access + 64'd1;

            if (evt_icache_access_i) pmu_cnt_icache_access <= pmu_cnt_icache_access + 64'd1;
            if (evt_icache_hit_i) pmu_cnt_icache_hit <= pmu_cnt_icache_hit + 64'd1;
            if (evt_icache_miss_i) pmu_cnt_icache_miss <= pmu_cnt_icache_miss + 64'd1;
            if (lvl_icache_busy_cycle_i) pmu_cnt_icache_busy_cycle <= pmu_cnt_icache_busy_cycle + 64'd1;
            if (evt_icache_refill_i) pmu_cnt_icache_refill <= pmu_cnt_icache_refill + 64'd1;
            if (evt_icache_mem_read_req_i) pmu_cnt_icache_mem_read_req <= pmu_cnt_icache_mem_read_req + 64'd1;

            if (evt_mem_req_access_i) pmu_cnt_mem_req_access <= pmu_cnt_mem_req_access + 64'd1;
            if (evt_mem_req_read_i) pmu_cnt_mem_req_read <= pmu_cnt_mem_req_read + 64'd1;
            if (evt_mem_req_write_i) pmu_cnt_mem_req_write <= pmu_cnt_mem_req_write + 64'd1;

            if (evt_dcache_req_access_i) pmu_cnt_dcache_req_access <= pmu_cnt_dcache_req_access + 64'd1;
            if (evt_dcache_req_read_i) pmu_cnt_dcache_req_read <= pmu_cnt_dcache_req_read + 64'd1;
            if (evt_dcache_req_write_i) pmu_cnt_dcache_req_write <= pmu_cnt_dcache_req_write + 64'd1;

            if (evt_sb_alloc_ok_i) pmu_cnt_sb_alloc_ok <= pmu_cnt_sb_alloc_ok + 64'd1;
            if (evt_sb_alloc_block_full_i) pmu_cnt_sb_alloc_block_full <= pmu_cnt_sb_alloc_block_full + 64'd1;
            if (evt_sb_commit_mark_i) pmu_cnt_sb_commit_mark <= pmu_cnt_sb_commit_mark + 64'd1;
            if (evt_sb_flush_drop_i) pmu_cnt_sb_flush_drop <= pmu_cnt_sb_flush_drop + 64'd1;
            if (lvl_sb_full_cycle_i) pmu_cnt_sb_full_cycle <= pmu_cnt_sb_full_cycle + 64'd1;
            if (lvl_sb_nonempty_cycle_i) pmu_cnt_sb_nonempty_cycle <= pmu_cnt_sb_nonempty_cycle + 64'd1;
            if (lvl_sb_has_committed_cycle_i) pmu_cnt_sb_has_committed_cycle <= pmu_cnt_sb_has_committed_cycle + 64'd1;

            if (evt_glue_load_full_forward_i) pmu_cnt_glue_load_full_forward <= pmu_cnt_glue_load_full_forward + 64'd1;
            if (evt_glue_load_partial_forward_i) pmu_cnt_glue_load_partial_forward <= pmu_cnt_glue_load_partial_forward + 64'd1;
            if (evt_glue_load_no_forward_i) pmu_cnt_glue_load_no_forward <= pmu_cnt_glue_load_no_forward + 64'd1;
            if (evt_glue_drain_launch_i) pmu_cnt_glue_drain_launch <= pmu_cnt_glue_drain_launch + 64'd1;
            if (evt_glue_drain_done_i) pmu_cnt_glue_drain_done <= pmu_cnt_glue_drain_done + 64'd1;
            if (lvl_glue_drain_inflight_cycle_i) pmu_cnt_glue_drain_inflight_cycle <= pmu_cnt_glue_drain_inflight_cycle + 64'd1;
            if (lvl_glue_busy_cycle_i) pmu_cnt_glue_busy_cycle <= pmu_cnt_glue_busy_cycle + 64'd1;

            if (evt_dcache_core_access_i) pmu_cnt_dcache_core_access <= pmu_cnt_dcache_core_access + 64'd1;
            if (evt_dcache_core_hit_i) pmu_cnt_dcache_core_hit <= pmu_cnt_dcache_core_hit + 64'd1;
            if (evt_dcache_core_miss_i) pmu_cnt_dcache_core_miss <= pmu_cnt_dcache_core_miss + 64'd1;
            if (evt_dcache_core_read_access_i) pmu_cnt_dcache_core_read_access <= pmu_cnt_dcache_core_read_access + 64'd1;
            if (evt_dcache_core_write_access_i) pmu_cnt_dcache_core_write_access <= pmu_cnt_dcache_core_write_access + 64'd1;
            if (evt_dcache_core_read_hit_i) pmu_cnt_dcache_core_read_hit <= pmu_cnt_dcache_core_read_hit + 64'd1;
            if (evt_dcache_core_read_miss_i) pmu_cnt_dcache_core_read_miss <= pmu_cnt_dcache_core_read_miss + 64'd1;
            if (evt_dcache_core_write_hit_i) pmu_cnt_dcache_core_write_hit <= pmu_cnt_dcache_core_write_hit + 64'd1;
            if (evt_dcache_core_write_miss_i) pmu_cnt_dcache_core_write_miss <= pmu_cnt_dcache_core_write_miss + 64'd1;
            if (lvl_dcache_core_busy_cycle_i) pmu_cnt_dcache_core_busy_cycle <= pmu_cnt_dcache_core_busy_cycle + 64'd1;
            if (evt_dcache_core_refill_i) pmu_cnt_dcache_core_refill <= pmu_cnt_dcache_core_refill + 64'd1;
            if (evt_dcache_core_read_refill_i) pmu_cnt_dcache_core_read_refill <= pmu_cnt_dcache_core_read_refill + 64'd1;
            if (evt_dcache_core_write_refill_i) pmu_cnt_dcache_core_write_refill <= pmu_cnt_dcache_core_write_refill + 64'd1;
            if (evt_dcache_core_writeback_i) pmu_cnt_dcache_core_writeback <= pmu_cnt_dcache_core_writeback + 64'd1;
            if (evt_dcache_mem_read_req_i) pmu_cnt_dcache_mem_read_req <= pmu_cnt_dcache_mem_read_req + 64'd1;
            if (evt_dcache_mem_write_req_i) pmu_cnt_dcache_mem_write_req <= pmu_cnt_dcache_mem_write_req + 64'd1;
        end
    end

endmodule

`endif
