.option norvc

# ==============================================================================
# interrupt_not_lose_current_retire_test
#
# 【测试目标】
#   验证 post-retire 中断模型的核心保证：
#   当中断在某条指令 retire(WB) 时被采样到，该指令的结果必须已经 commit,
#   不能因为 interrupt redirect 被 "吃掉"。
#
# 【Bug 场景】
#   若 interrupt redirect 在 WB 阶段覆盖了 regfile write-back,
#   则当前 WB 指令的 GPR 写入丢失, 后续 handler 和返回后看到的是旧值。
#
# 【测试方法】
#   1. 开启 MTIE + MIE
#   2. 写 DRAM[4]=0xCAFE 通知 user.sv 可以注入 mtip_i
#   3. 继续执行一系列 ADDI, 每条都写一个关键寄存器
#      (x1=0x5A, x6=0xBB, x7=0xCC, x8=0xDD)
#   4. user.sv 看到 DRAM[4]=0xCAFE 后拉高 mtip_i
#   5. 中断将在某条 ADDI 或后续 NOP retire 时触发
#   6. handler: 关 MTIE, mepc+4, mret
#   7. 返回后验证 x1/x6/x7/x8 全部正确 → 说明所有 retire 都保留了
#
# 【设计依据】
#   trap_design.md §6.1: Priority 4 (normal + interrupt)
#   "WB 指令正常 commit (GPR + store), 同时 redirect to mtvec"
#   mepc = wb_pc + 4（被中断指令的下一条）
# ==============================================================================

.section .text
.global _start

_start:
    # ---- mtvec 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3

    # ---- 开启 MTIE + MIE ----
    li   x4, 0x80
    csrs mie, x4                      # MTIE = 1
    li   x4, 0x8
    csrs mstatus, x4                  # MIE = 1

    # trap_fired 标志: 必须在 DRAM 标记之前初始化（在中断注入之前）
    # 若放在关键写入之后, 中断可能在 ADDI 区间触发,
    # handler 设 x15=1, MRET 返回后 addi x15,x0,0 把它覆盖回 0
    addi x15, x0, 0

    # ---- DRAM 标记: 通知 user.sv 可以注入 mtip_i ----
    li   x18, 0xCAFE
    sw   x18, 16(x0)                  # DRAM[4] = 0xCAFE

    # ---- 关键寄存器写入序列 ----
    # 这些指令可能在执行过程中被中断
    # post-retire 模型保证已退休的结果必须保留
    addi x1, x0, 0x5A                 # critical write 1
    addi x6, x0, 0xBB                 # critical write 2
    addi x7, x0, 0xCC                 # critical write 3
    addi x8, x0, 0xDD                 # critical write 4

    # ---- NOP 等待区: 供 mtip 同步 + 中断触发 ----
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop

    # ---- 验证 handler 是否执行 ----
    li   x14, 1
    bne  x15, x14, fail

    # ---- 验证所有关键写入结果未丢失 ----
    li   x14, 0x5A
    bne  x1, x14, fail
    li   x14, 0xBB
    bne  x6, x14, fail
    li   x14, 0xCC
    bne  x7, x14, fail
    li   x14, 0xDD
    bne  x8, x14, fail

    li   x20, 0x5A5                   # PASS
    j    exit

# ==============================================================================
# trap_handler: 确认 timer 中断, 关 MTIE, mret
#   注意: 对于中断, mepc = post_retire_pc = wb_next_pc (已经是下一条地址)
#   不需要 mepc+4! (与同步异常不同: 同步异常 mepc = faulting PC, 需要 +4 跳过)
# ==============================================================================
trap_handler:
    csrr x10, mcause                  # x10 = 0x80000007 (timer interrupt)
    addi x15, x0, 1                   # trap_fired = 1

    # 关闭 MTIE 防止重入
    li   x16, 0x80
    csrc mie, x16

    # 直接 mret: 中断的 mepc 已指向正确的返回地址
    mret

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
