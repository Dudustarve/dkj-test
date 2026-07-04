.option norvc

# ==============================================================================
# mret_retire_only_test
#
# 【测试目标】
#   验证 MRET 指令只在 WB 阶段才生效（redirect PC = mepc），不能在
#   ID 或 EX 阶段提前重定向。同时验证 MRET 正确恢复了 mstatus。
#
# 【Bug 场景】
#   如果 MRET 在 ID 阶段就产生了 redirect（类似 branch），那么
#   MRET 之前的 older 指令可能还在 EX/MEM 中未退休，就被冲刷了。
#   另外，如果 MRET 提前生效，mstatus 恢复也会在错误的时间发生。
#
# 【测试方法】
#   1. 先通过 ECALL 进入 trap handler（制造真实的 trap 场景）
#   2. handler 中设置 mepc = resume，然后执行 MRET
#   3. MRET 前有 older 指令修改寄存器，验证这些修改在 MRET 执行前完成
#   4. 验证 MRET 后 mstatus.MIE 被正确恢复（从 MPIE）
#
# 【设计依据】
#   trap_design.md §8: MRET 在 ID 设 serializing_o=1，前端 hold，
#   让 MRET 独自流过流水线至 WB。WB 确认 wb_is_mret=1 后才执行
#   commit_mret=1 和 redirect。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3

    # 使能 MIE 以便验证 MRET 恢复 mstatus
    li   x4, 0x8
    csrs mstatus, x4                  # mstatus.MIE = 1

    # 触发 ECALL 进入 trap（制造真实场景，不是直接 csrw mepc + mret）
    ecall                             # mcause=11, mepc=ecall PC

    # ecall 后不应到达
    j    fail

# ==============================================================================
# Trap handler
#   通过真实 trap 进入。MIE 已被硬件清零。
#   MPIE = 1（保存了原来的 MIE=1）。
# ==============================================================================
trap_handler:
    csrr x10, mcause                  # x10 = 11 (ecall from M-mode)

    # 验证 MIE 已被清零（trap 入口效果）
    csrr x15, mstatus
    andi x15, x15, 0x8               # 取 MIE 位
    bne  x15, x0, fail               # MIE 应为 0

    # 设置 mepc = resume
    la   x14, resume
    csrw mepc, x14

    # ---- older 指令，必须在 MRET 退休前完成 ----
    addi x1, x0, 0x55                # x1 = 0x55
    addi x1, x1, 5                   # x1 = 0x5A（依赖前一条）

    # MRET（序列化，WB 才 redirect）
    mret

    # 不应到达
    j    fail

resume:
    # 验证 older 指令已退休
    li   x14, 0x5A
    bne  x1, x14, fail

    # 验证 MRET 恢复了 mstatus.MIE（从 MPIE=1 恢复）
    csrr x15, mstatus
    andi x15, x15, 0x8               # 取 MIE 位
    li   x14, 0x8
    bne  x15, x14, fail              # MIE 应恢复为 1

    addi x6, x0, 0xAA                # x6 = 0xAA，resume 签名
    li   x20, 0x5A5                   # PASS
    j    exit

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
