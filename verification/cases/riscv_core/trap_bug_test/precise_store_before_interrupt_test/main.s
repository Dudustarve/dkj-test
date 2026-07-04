.option norvc

# ==============================================================================
# precise_store_before_interrupt_test
#
# 【测试目标】
#   验证中断不能打断已在 MEM 阶段完成或 EX 阶段待发出的 store。
#   即：当 store 已写入 AXI 总线后，即使同拍触发了中断，store 的
#   副作用（DRAM 写入）也不能丢失。
#
# 【Bug 场景】
#   1. store 在 MEM 发出写请求的同一拍，WB 的 wb_redirect_valid 为 1，
#      导致 wb_kill_mem 错误地杀掉了这笔 store→ 数据丢失
#   2. interrupt_block 逻辑没有正确阻塞 EX 阶段的 store，
#      导致还没写出去的 store 被 flush→ 数据丢失
#
# 【测试方法】
#   1. 先做 store: sw DRAM[0] = 0xDEAD_BEEF
#   2. store 后写 ready 标记到 DRAM[4]，通知 user.sv 注入 mtip_i
#   3. 在 wait_loop 中等待中断
#   4. trap handler 验证 DRAM[0] 仍为 0xDEAD_BEEF
#
# 【外部中断驱动】
#   本 CPU 没有 mtimecmp CSR，timer interrupt 由 user.sv 通过
#   force tbtop.U_CHIP_TOP.mtip_i = 1 来注入。
#
# 【设计依据】
#   trap_design.md §6.3: ex_is_store 和 mem_interrupt_block 共同保证
#   "中断响应总在最近一条 Load/Store 已全部完成之后"。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3

    # ---- 先做关键 store ----
    li   x6, 0xDEADBEEF              # x6 = 要写入的数据
    sw   x6, 0(x0)                    # DRAM[0] = 0xDEAD_BEEF（必须保留）

    # ---- 使能中断 ----
    li   x4, 0x80                     # MTIE bit
    csrs mie, x4                      # mie.MTIE = 1
    li   x4, 0x8                      # MIE bit
    csrs mstatus, x4                  # mstatus.MIE = 1

    # ---- 写 ready 标记，通知 user.sv 可以注入 mtip_i ----
    li   x14, 0xCAFE
    sw   x14, 16(x0)                  # DRAM[4] = 0xCAFE（ready marker）

    # ---- 等待中断 ----
wait_loop:
    nop
    nop
    nop
    j    wait_loop

# ==============================================================================
# Trap handler
#   中断进入时，mepc 指向被中断指令的下一条 PC。
#   核心检查：DRAM[0] 是否仍为 0xDEAD_BEEF。
# ==============================================================================
trap_handler:
    csrr x10, mcause                  # x10 = mcause
    csrr x11, mepc                    # x11 = mepc

    # 验证是 timer interrupt
    lui  x14, 0x80000
    addi x14, x14, 7                  # x14 = 0x8000_0007
    bne  x10, x14, fail

    # 关键检查：load 回 DRAM[0]，store 副作用必须存在
    lw   x12, 0(x0)                   # x12 = DRAM[0]
    li   x14, 0xDEADBEEF
    bne  x12, x14, fail              # 如果 store 被中断吞掉，这里 fail

    addi x8, x0, 1                    # x8 = 1，trap_fired 标志

    # mret 到 resume（退出 wait_loop）
    la   x14, resume
    csrw mepc, x14
    mret

resume:
    addi x7, x0, 0xAA                # x7 = 0xAA，resume 签名
    li   x20, 0x5A5                   # PASS
    j    exit

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
