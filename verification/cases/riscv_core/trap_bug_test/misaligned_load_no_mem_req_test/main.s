.option norvc

# ==============================================================================
# misaligned_load_no_mem_req_test
#
# 【测试目标】
#   验证 misaligned load（LW 地址 bit[1:0]!=00）必须触发 Load Address
#   Misaligned 异常（mcause=4），且不能向内存发出实际的读请求。
#
# 【Bug 场景】
#   如果 stage_mem 在检测到地址未对齐时没有立刻清零 mem_re，
#   就会向 dcache/AXI 发出读请求。虽然最终数据没用，但这笔请求
#   可能导致总线副作用（如清除 FIFO、刷新缓存行等）。
#
# 【测试方法】
#   1. 先向 DRAM[0] 写入 sentinel 值 0xA5A5_A5A5
#   2. 执行 lw x5, 1(x0)（地址=1，bit[1:0]=01，misaligned）
#   3. 预期：trap 触发，mcause=4，mtval=1（misaligned 地址）
#   4. 在 handler 中验证 x5 未被修改（仍为初始值 0）
#   5. user.sv 验证 DRAM sentinel 未被意外修改
#
# 【设计依据】
#   trap_design.md §5.2: MEM 阶段对齐检测为纯组合逻辑，
#   一旦检测到未对齐，mem_re/mem_we 立即置 0，不发出实际访问请求。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3

    # ---- 写 sentinel 到 DRAM[0]，便于 user.sv 验证无意外写入 ----
    li   x14, 0xA5A5A5A5
    sw   x14, 0(x0)                   # DRAM[0] = 0xA5A5_A5A5

    addi x1, x0, 0x5A                # x1 = 0x5A（older 指令签名）
    addi x5, x0, 0                   # x5 = 0（load 目标寄存器初始值）

    # ---- 触发 misaligned load ----
    # lw 地址 = x0 + 1 = 1，bit[1:0]=01 → misaligned
    lw   x5, 1(x0)                    # 应 trap，不应实际发出内存请求

    # ---- handler 做 mepc+4 后 MRET 返回到此处 ----
    addi x6, x0, 0xAA                # x6 = 0xAA，resume 签名
    li   x20, 0x5A5                   # PASS
    j    exit

# ==============================================================================
# Trap handler
# ==============================================================================
trap_handler:
    csrr x10, mcause                  # x10 = mcause，应为 4
    csrr x11, mepc                    # x11 = mepc
    csrr x12, mtval                   # x12 = mtval，应为 1（misaligned 地址）

    # 验证 mcause == 4（Load Address Misaligned）
    li   x14, 4
    bne  x10, x14, fail

    # 验证 mtval == 1（出错的有效地址）
    li   x14, 1
    bne  x12, x14, fail

    # 验证 x5 仍为 0（load 没有实际执行，目标寄存器不应修改）
    bne  x5, x0, fail

    # 跳过 faulting load
    addi x11, x11, 4
    csrw mepc, x11
    mret                              # 返回到 lw 的下一条（addi x6 处）

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
