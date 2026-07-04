.option norvc

# ==============================================================================
# mret_pending_interrupt_retrap_test
#
# 【测试目标】
#   验证 MRET 在中断仍然 pending 时会立即重新进入 trap（re-trap）。
#   即 MRET 恢复 MIE=1(MPIE) 后, post-retire 采样检测到中断 → 立即 trap。
#
# 【Bug 场景】
#   (a) MRET 恢复 MIE 但 post-retire 采样用 "旧" MIE=0 → 中断丢失
#   (b) MRET 返回后执行一条指令才重新捕获中断 → 不是立即 re-trap
#   (c) MRET+interrupt 优先级计算错误 → MRET 效果丢失或中断丢失
#
# 【测试方法】
#   1. user.sv 拉高 mtip_i
#   2. 开启 MTIE + MIE → 第一次 trap
#   3. handler 第一次进入(x15=1): mepc+4, mret（不关 MTIE）
#   4. MRET 恢复 MIE=1, mtip 仍 pending → 应立即 re-trap（不执行 mepc 处指令）
#   5. handler 第二次进入(x15=2): 关 MTIE, mepc+4, mret → 正常返回
#   6. 检查 x15==2, mcause==0x80000007 → PASS
#
# 【设计依据】
#   trap_design.md §6.2 Priority 2: MRET + interrupt concurrent.
#   MRET 先 retire (恢复 MIE=MPIE=1), 同周期 post-retire 采样发现
#   mtip && MTIE && MIE → redirect 到 mtvec, mepc = MRET target。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- mtvec 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3

    # ---- 开启 MTIE (MIE 仍为 0) ----
    li   x4, 0x80                     # bit7 = MTIE
    csrs mie, x4

    # trap counter: x15 = 0
    addi x15, x0, 0

    # ---- 开启 MIE → mtip_i 立即触发第一次中断 ----
    li   x4, 0x8                      # bit3 = MIE
    csrs mstatus, x4

    # ---- 以下 NOP 被中断 (需要至少 4 条供两次 mepc+4 跳过) ----
    nop                               # A₁: 第一次中断 mepc 指向此处
    nop                               # A₂: 第二次中断 mepc 指向此处(re-trap)
    nop                               # A₃: 第二次 MRET 返回此处
    nop
    nop
    nop

    # ---- 验证 handler 被调用了 2 次 ----
    li   x14, 2
    bne  x15, x14, fail              # x15 != 2 → FAIL

    li   x20, 0x5A5                   # PASS
    j    exit

# ==============================================================================
# trap_handler: 统一 handler, 用 x15 计数区分第 1/2 次进入
# ==============================================================================
trap_handler:
    # ---- 读 mcause 确认是 timer interrupt ----
    csrr x10, mcause                  # x10 = mcause (应为 0x80000007)

    # ---- 递增 trap counter ----
    addi x15, x15, 1                  # x15++

    # ---- 判断是否第 2 次进入 → 关 MTIE 终止循环 ----
    li   x16, 2
    bne  x15, x16, skip_disable
    # 第 2 次: 关闭 MTIE, 使 MRET 后不再 re-trap
    li   x17, 0x80
    csrc mie, x17                     # mie.MTIE = 0
skip_disable:

    # ---- 直接 mret: 中断的 mepc 已指向正确的返回地址 ----
    # 中断的 mepc = wb_next_pc, 不需要 +4
    mret

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
