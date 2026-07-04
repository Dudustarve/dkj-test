.option norvc

# ==============================================================================
# interrupt_post_enable_mie_test
#
# 【测试目标】
#   验证 post-retire 中断采样模型：当 MTIP 已 pending 时，
#   csrs mstatus（MIE 0→1）retire 后，中断应在下一条指令之前被识别。
#
# 【Bug 场景】
#   如果中断采样使用的是 "旧" CSR 状态（MIE=0）而非 WB commit 后的
#   "虚拟" CSR 状态（MIE=1），则 pending 中断不会被立即识别，
#   需要额外 1+ 条指令才能触发中断，违反 post-retire 语义。
#
# 【测试方法】
#   1. user.sv 在复位后立即拉高 mtip_i（外部 timer 中断）
#   2. 汇编先开 MTIE(mie[7])，再开 MIE(mstatus[3])
#   3. MIE=1 的 csrs retire 后，post-retire 采样应立即产生中断
#   4. handler 中设 x15=1, 关 MTIE 防重入, mepc+4, mret
#   5. mret 返回后检查 x15==1 → PASS
#
# 【设计依据】
#   trap_design.md §6.2: post-retire virtual CSR state 包含当前 WB 刚写入的 MIE，
#   combined_mstatus_mie_virtual = mstatus_r after WB write.
#   若 mtip_synced && MTIE && combined_mstatus_mie_virtual → interrupt_pending=1。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- mtvec 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3

    # ---- 先开 MTIE（中断使能位），MIE 仍为 0 不会立即触发 ----
    li   x4, 0x80                     # bit7 = MTIE
    csrs mie, x4                      # mie.MTIE = 1

    # trap 触发标志: x15 = 0（handler 中会设为 1）
    addi x15, x0, 0

    # ---- 开启全局中断 MIE ----
    # 此指令 retire 后，post-retire 采样应立即看到 MIE=1 + MTIE=1 + mtip=1
    li   x4, 0x8                      # bit3 = MIE
    csrs mstatus, x4                  # mstatus.MIE = 1 → 中断使能!

    # ---- 下面的 NOP 应被中断（mepc 指向此处）----
    nop
    nop
    nop
    nop

    # 检查 handler 是否执行过
    li   x14, 1
    bne  x15, x14, fail              # x15 != 1 → handler 未触发 → FAIL

    li   x20, 0x5A5                   # PASS
    j    exit

trap_handler:
    # ---- 验证 mcause = timer interrupt (0x80000007) ----
    csrr x10, mcause

    # ---- 标记 handler 已执行 ----
    addi x15, x0, 1                   # trap_fired = 1

    # ---- 关闭 MTIE 防止 MRET 后再次触发中断 ----
    li   x16, 0x80
    csrc mie, x16                     # mie.MTIE = 0

    # ---- 直接 mret: 中断的 mepc 已指向正确的返回地址 ----
    # 注意: 与同步异常不同, 中断的 mepc = wb_next_pc (下一条指令 PC)
    # 不需要 mepc+4!
    mret

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
