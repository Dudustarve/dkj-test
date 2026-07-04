.option norvc

# ==============================================================================
# misaligned_store_no_mem_req_test
#
# 【测试目标】
#   验证 misaligned store（SW 地址 bit[1:0]!=00）必须触发 Store Address
#   Misaligned 异常（mcause=6），且不能向内存发出实际的写请求。
#
# 【Bug 场景】
#   如果 stage_mem 在检测到 store 地址未对齐时没有立刻清零 mem_we，
#   就会向 dcache/AXI 发出错误的写请求，导致 DRAM 数据被部分破坏。
#
# 【测试方法】
#   1. 先向 DRAM[0] 写入 sentinel 值 0xA5A5_A5A5
#   2. 执行 sw x5, 1(x0)（地址=1，bit[1:0]=01，misaligned）
#   3. 预期：trap 触发，mcause=6，mtval=1
#   4. user.sv 验证 DRAM[0] sentinel 未被破坏（store 未实际写入）
#
# 【设计依据】
#   trap_design.md §5.2: MEM 阶段检测到 store misaligned 时，
#   mem_we 立即置 0，不发出实际写请求。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3

    # ---- 写 sentinel 到 DRAM[0] ----
    li   x14, 0xA5A5A5A5
    sw   x14, 0(x0)                   # DRAM[0] = 0xA5A5_A5A5（sentinel）

    addi x1, x0, 0x5A                # x1 = 0x5A（older 指令签名）

    # ---- 尝试 misaligned store ----
    li   x5, 0xDEADBEEF              # x5 = 要写入的数据
    sw   x5, 1(x0)                    # 地址=1，misaligned → 应 trap

    # ---- handler 做 mepc+4 后 MRET 返回到此处 ----
    addi x6, x0, 0xAA                # x6 = 0xAA，resume 签名
    li   x20, 0x5A5                   # PASS
    j    exit

# ==============================================================================
# Trap handler
# ==============================================================================
trap_handler:
    csrr x10, mcause                  # x10 = mcause，应为 6
    csrr x11, mepc                    # x11 = mepc
    csrr x12, mtval                   # x12 = mtval，应为 1（misaligned 地址）

    # 验证 mcause == 6（Store/AMO Address Misaligned）
    li   x14, 6
    bne  x10, x14, fail

    # 验证 mtval == 1（出错的有效地址）
    li   x14, 1
    bne  x12, x14, fail

    # 跳过 faulting store
    addi x11, x11, 4
    csrw mepc, x11
    mret                              # 返回到 sw 的下一条（addi x6 处）

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
