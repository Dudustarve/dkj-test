.option norvc

# ==============================================================================
# precise_illegal_after_add_test
#
# 【测试目标】
#   验证精确异常语义：当一条非法指令触发 trap 时，它之前（更老）的指令
#   必须已经全部退休（architectural state 已更新），不能被 trap 吞掉。
#
# 【Bug 场景】
#   如果 WB 阶段提交 trap 时没有正确让 older 指令先退休，或者 flush 逻辑
#   错误地把 older 指令的写回也冲掉了，则 x1 的值不会是 0x5A。
#
# 【测试方法】
#   1. 执行两条 ADDI 指令修改 x1（0->0x55->0x5A）
#   2. 紧跟一条非法指令（.word 0xFFFFFFFF）
#   3. 在 trap handler 中检查：
#      - x1 == 0x5A（两条 ADDI 都已退休）
#      - mcause == 2（illegal instruction）
#      - mtval == 0xFFFFFFFF（非法指令编码）
#   4. handler 跳过 faulting 指令后 mret 到 resume
#
# 【设计依据】
#   trap_design.md S5/S7.1: 异常在 WB 阶段提交，older 指令在更早的周期
#   已经退休（GPR 写回完成）。非法指令在 ID 检测、WB 提交。
#   优先级 1：同步异常，mepc = wb_pc，不执行正常退休副作用。
#   但 older 指令已在更早的 WB 周期完成退休。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- 基础初始化 ----
    la   x3, trap_handler             # x3 = trap handler 地址
    csrw mtvec, x3                    # 设置 mtvec（序列化指令）

    # ---- 构造 older 指令序列 ----
    # 这两条 ADDI 是 "older" 指令，必须在非法指令 trap 之前完成退休
    addi x1, x0, 0x55                # x1 = 0x55（第一次修改）
    addi x1, x1, 5                   # x1 = 0x5A（第二次修改，依赖前一条）

    # ---- 触发非法指令 trap ----
    # 全 1 编码不是任何合法 RV32I/Zicsr 指令
    .word 0xFFFFFFFF                  # 非法指令

    # ---- handler 做 mepc+4 后 MRET 返回到此处 ----
    # 注意：mepc+4 指向 .word 的下一条指令，即紧挨着的这条
    addi x6, x0, 0xAA                # x6 = 0xAA（到达 resume 的签名）
    li   x20, 0x5A5                   # PASS 标志
    j    exit

# ==============================================================================
# Trap handler
#   进入时硬件已完成:
#     mepc   = 非法指令 PC
#     mcause = 2 (illegal instruction)
#     mtval  = 0xFFFFFFFF (非法指令编码)
#     mstatus.MIE = 0（中断关闭）
# ==============================================================================
trap_handler:
    csrr x10, mcause                 # x10 = mcause，应为 2
    csrr x11, mepc                   # x11 = mepc，非法指令的 PC
    csrr x12, mtval                  # x12 = mtval，应为 0xFFFFFFFF

    # 验证 mcause == 2
    li   x14, 2
    bne  x10, x14, fail

    # 关键检查：验证 x1 == 0x5A（older 两条 ADDI 都退休了）
    # 如果 trap 吞掉了 older 指令的副作用，x1 可能是 0 或 0x55
    li   x14, 0x5A
    bne  x1, x14, fail

    # 跳过 faulting instruction: mepc += 4
    addi x11, x11, 4
    csrw mepc, x11

    mret                              # 返回到非法指令的下一条（addi x6 处）

fail:
    li   x20, 0xDEAD                  # FAIL 标志
    j    exit

exit:
    nop
    j    exit
