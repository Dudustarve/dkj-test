.option norvc

# ==============================================================================
# branch_misaligned_no_redirect_test
#
# 【测试目标】
#   验证 JALR 跳转到非 4 字节对齐的目标地址时，必须触发
#   Instruction Address Misaligned 异常（mcause=0），而不是实际跳转。
#
# 【Bug 场景】
#   如果 ID 阶段的对齐检测缺失或 br 信号未被抑制，CPU 会错误地
#   跳转到 misaligned 地址，执行未对齐的"指令"导致不可预测行为。
#
# 【为什么用 JALR 而不是 JAL/Branch】
#   - JAL 的目标偏移在编码中是 20 位带符号立即数，bit[0]=0，
#     所以 JAL 目标地址 = pc + imm，imm 最低位固定为 0，
#     要产生 bit[1]=1 的 misaligned 需要 pc 本身奇数偏移，不方便。
#   - JALR 的目标 = (rs1 + imm) & ~1，然后检查 bit[1:0]!=00。
#     我们可以构造 rs1 + imm 的结果 bit[1]=1 使其 misaligned。
#   例：rs1=0x100, imm=2 → 目标=(0x102)&~1=0x102, bit[1:0]=10 → misaligned!
#
# 【测试方法】
#   1. 构造 x4 = 某个 4-byte-aligned 地址 + 2（使 bit[1]=1）
#   2. 执行 jalr x5, 0(x4)，目标为 x4&~1 = (aligned+2)&~1 = aligned+2
#      bit[1:0] = 10 → 非 4 字节对齐 → 触发 mcause=0
#   3. trap handler 读取 mcause, mepc, mtval 验证
#   4. mtval 应为计算出的 misaligned 目标地址
#
# 【设计依据】
#   trap_design.md §5.1: JALR 目标 = (rs1 + I_imm) & ~1，
#   若 bit[1:0]!=00 则触发异常。ID 阶段检测并设 exc_valid。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3

    addi x1, x0, 0x5A                # x1 = 0x5A（older 指令签名）

    # ---- 构造 misaligned 目标地址 ----
    # 取一个合法标签地址，然后 +2 使 bit[1]=1
    la   x4, aligned_ref              # x4 = aligned_ref 的地址（4字节对齐）
    addi x4, x4, 2                    # x4 = aligned_ref + 2（bit[1]=1, misaligned）

    # ---- 执行 JALR 到 misaligned 地址 ----
    # JALR 目标 = (x4 + 0) & ~1 = (aligned_ref+2) & 0xFFFF_FFFE
    # 结果 bit[1:0] = 10 → non-4-aligned → 应触发 mcause=0 异常
    jalr x5, 0(x4)                    # 应 trap，不应实际跳转

    # ---- handler 做 mepc+4 后 MRET 返回到此处 ----
    addi x6, x0, 0xAA                # x6 = 0xAA，resume 签名
    li   x20, 0x5A5                   # PASS
    j    exit

    # 提供一个对齐的参考标签，用于构造 misaligned 地址
    .balign 4
aligned_ref:
    # 如果错误地跳到附近也会 fail
    j    fail

# ==============================================================================
# Trap handler
# ==============================================================================
trap_handler:
    csrr x10, mcause                  # x10 = mcause，应为 0
    csrr x11, mepc                    # x11 = mepc，JALR 指令的 PC
    csrr x12, mtval                   # x12 = mtval，misaligned 目标地址

    # 验证 mcause == 0（Instruction Address Misaligned）
    bne  x10, x0, fail

    # 验证 x1 == 0x5A（older 指令已退休）
    li   x14, 0x5A
    bne  x1, x14, fail

    # 验证 mtval 的 bit[1]=1（确认是 misaligned 地址）
    andi x14, x12, 0x3               # 取 bit[1:0]
    li   x15, 2                       # 期望 bit[1:0] = 10 (即 2)
    bne  x14, x15, fail

    # 跳过 faulting JALR 指令
    addi x11, x11, 4
    csrw mepc, x11
    mret                              # 返回到 JALR 的下一条（addi x6 处）

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
