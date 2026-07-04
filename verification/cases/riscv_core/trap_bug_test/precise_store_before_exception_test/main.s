.option norvc

# ==============================================================================
# precise_store_before_exception_test
#
# 【测试目标】
#   验证精确异常语义：当年轻的指令触发同步异常时，它之前的 store 指令
#   的副作用（内存写入）必须已经完成，不能被 trap 吞掉。
#
# 【Bug 场景】
#   如果 wb_kill_mem 逻辑错误地在 older store 已发出时仍将其取消，
#   或者 flush 逻辑在 MEM 完成写操作前就把 store 冲掉了，
#   则 DRAM 中不会有 0xBEEF_1234。
#
# 【测试方法】
#   1. 向 DRAM 地址 0（word 0）写入 0xBEEF_1234
#   2. 紧跟一条非法指令触发 trap
#   3. 在 trap handler 中 load 回来验证 store 数据已写入
#   4. user.sv 也通过层次路径检查 DRAM 内容
#
# 【设计依据】
#   trap_design.md §11: store 在 MEM 阶段通过 AXI-Lite 发出写请求。
#   只有 wb_kill_mem=1 时才取消 MEM 存储。由于 store 比非法指令更老，
#   store 先到达 MEM 并完成，非法指令在后续 WB 才提交 trap。
#   因此 store 副作用必须保留。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3                    # 设置 trap 向量

    # ---- older store 指令 ----
    # 使用 DRAM 地址 0x00（sw 到绝对地址 0，即 DRAM word[0]）
    li   x6, 0xBEEF1234              # x6 = 要写入的数据 (lui+addi 展开为32位)
    # 注意：li 展开为 lui x6, 0xBEEF1 + addi x6, x6, 0x234
    sw   x6, 0(x0)                    # DRAM[0] = 0xBEEF1234（older，必须完成）

    # ---- younger 非法指令 ----
    .word 0xFFFFFFFF                  # 非法指令，触发 trap

    # ---- handler 做 mepc+4 后 MRET 返回到此处 ----
    addi x7, x0, 0xAA                # x7 = 0xAA，resume 签名
    li   x20, 0x5A5                   # PASS
    j    exit

# ==============================================================================
# Trap handler
# ==============================================================================
trap_handler:
    csrr x10, mcause                  # x10 = mcause，应为 2
    csrr x11, mepc                    # x11 = mepc

    # 验证 mcause == 2（illegal instruction）
    li   x14, 2
    bne  x10, x14, fail

    # 关键检查：load 回 DRAM[0]，验证 older store 确实完成了
    lw   x12, 0(x0)                   # x12 = DRAM[0]
    li   x14, 0xBEEF1234
    # 注意：li 0xBEEF1234 展开为 lui+addi
    bne  x12, x14, fail              # store 副作用丢失则 fail

    # 跳过 faulting instruction
    addi x11, x11, 4
    csrw mepc, x11
    mret                              # 返回到非法指令的下一条（addi x7 处）

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
