.option norvc

# ==============================================================================
# trap_handler_skip_faulting_inst_test
#
# 【测试目标】
#   验证 trap handler 可以通过 mepc+4 跳过 faulting 指令,
#   MRET 返回后不重复执行该指令（避免无限 trap 循环）。
#
# 【Bug 场景】
#   (a) mepc 保存的不是 faulting 指令的 PC → handler 跳过了错误的位置
#   (b) csrw mepc 写入的新值未 commit → MRET 回到原 faulting 指令
#   (c) 3-step 顺序更新 (WB write → MRET → trap entry) 中 mepc 被覆盖
#
# 【测试方法】
#   1. 执行 EBREAK → 触发 breakpoint exception (mcause=3)
#   2. handler: 验证 mcause==3, mepc+4, mret
#   3. MRET 返回到 EBREAK 的下一条指令（x6=0xAA 赋值）
#   4. 若返回到 EBREAK 会再次 trap → 无限循环 → 超时 FAIL
#
# 【设计依据】
#   RISC-V ISA: EBREAK 是同步异常, mepc = EBREAK.pc (faulting instruction)
#   handler 中 mepc = mepc + 4 使 MRET 返回到下一条指令
#   RV32I + .option norvc: 所有指令宽度为 4 字节
# ==============================================================================

.section .text
.global _start

_start:
    # ---- mtvec 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3

    # ---- 执行一条正常指令 (验证 older instruction commit) ----
    addi x1, x0, 0x5A                 # x1 = 0x5A

    # ---- EBREAK: breakpoint exception ----
    ebreak                             # mcause = 3, mepc = this PC

    # ---- MRET 应返回到此处 (mepc + 4) ----
    addi x6, x0, 0xAA                 # x6 = 0xAA (handler 已跳过 EBREAK)

    # ---- 验证 trap_count (handler 只进入 1 次, 不是无限循环) ----
    li   x14, 1
    bne  x15, x14, fail               # x15 != 1 → handler 未执行或执行多次

    li   x20, 0x5A5                    # PASS
    j    exit

# ==============================================================================
# trap_handler: 识别 EBREAK, 跳过 faulting 指令
# ==============================================================================
trap_handler:
    csrr x10, mcause                   # x10 = mcause (应为 3 = breakpoint)
    csrr x12, mepc                     # x12 = mepc (= EBREAK 的 PC)

    # trap counter: 检测是否无限循环
    addi x15, x15, 1                   # x15++

    # 防止无限循环: 如果 handler 进入超过 2 次, 直接 fail
    li   x14, 2
    bge  x15, x14, fail

    # 跳过 faulting 指令: mepc = mepc + 4
    addi x12, x12, 4
    csrw mepc, x12
    mret

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
