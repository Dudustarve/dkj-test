.option norvc

# ==============================================================================
# trap_flush_inflight_fetch_test
#
# 【测试目标】
#   验证 WB 阶段的 trap redirect 能正确冲刷（flush）所有流水线阶段，
#   包括 IF 中正在取指的"在途"指令，使错误路径上的 younger 指令
#   不会被执行并修改架构状态。
#
# 【Bug 场景】
#   如果 flush_if_id / flush_id_ex / flush_ex_mem 信号没有完整覆盖，
#   或者 IF 阶段在 redirect 到达前已经 latch 了 younger 指令且未废弃，
#   则 younger 指令会错误地写入寄存器。
#
# 【设计说明】
#   EBREAK/ECALL/非法指令在 ID 被标记为 serializing，前端会被 hold 住，
#   所以不会有 younger 指令进入流水线——这实际上无法测试 "flush inflight"。
#   
#   真正能测试 flush 的场景是 **MEM 阶段产生的 new_exc_flush**：
#   - misaligned load/store 在 MEM 阶段检测，此时 IF/ID/EX 中可能有
#     younger 指令已经进入流水线（因为 load/store 不是序列化指令）。
#   - new_exc_flush 必须冲刷 IF/ID/EX，且 MEM→WB 不能被 flush。
# 
# 【测试方法】
#   1. 初始化 x7=0, x8=0, x9=0（用于检测错误路径是否执行）
#   2. 执行 lw x5, 1(x0)→ misaligned（MEM 检测），
#      此时 IF/ID/EX 中的 younger 指令（addi x7/x8/x9）可能已进入流水线
#   3. misaligned 异常 flush 所有阶段 → trim handler
#   4. 在 handler 中验证 x7/x8/x9 仍为 0
#
# 【设计依据】
#   trap_design.md §9.1: mem_new_exc_flush 冲刷 IF/ID/EX 阶段。
#   §9.2: flush_mem_wb 不含 mem_new_exc_flush（异常指令必须前进到 WB）。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3

    addi x1, x0, 0x5A                # x1 = 0x5A（older 签名）

    # 初始化 "sentinel" 寄存器为 0
    addi x7, x0, 0                   # x7 = 0
    addi x8, x0, 0                   # x8 = 0
    addi x9, x0, 0                   # x9 = 0

    # ---- 触发 MEM 阶段异常 ----
    # lw 地址 = 1，bit[1:0]=01 → misaligned load → MEM 检测异常
    # 注意：load 不是序列化指令！后面的指令可能已进入 IF/ID/EX
    lw   x5, 1(x0)                   # misaligned → trap at MEM stage

    # 以下指令是错误路径——如果 flush 正确，它们不会执行
    addi x7, x0, 0xFF                # younger: 应被 flush
    addi x8, x0, 0xFF                # younger: 应被 flush
    addi x9, x0, 0xFF                # younger: 应被 flush
    j    fail                         # younger: 应被 flush

# ==============================================================================
# Trap handler
#   进入时 misaligned load 异常已提交：
#     mcause = 4（load addr misaligned）
#     mepc = lw 指令的 PC
#     mtval = 1
# ==============================================================================
trap_handler:
    csrr x10, mcause                  # x10 = mcause
    csrr x11, mepc                    # x11 = mepc

    # 验证 mcause == 4
    li   x14, 4
    bne  x10, x14, fail

    # 核心验证：younger 指令不应执行（x7/x8/x9 仍为 0）
    bne  x7, x0, fail                # 如果 x7!=0 说明 flush 失败
    bne  x8, x0, fail
    bne  x9, x0, fail

    # 跳过 faulting lw 及其后面的错误路径指令，直接 mret 到 resume
    la   x14, resume
    csrw mepc, x14
    mret

resume:
    addi x6, x0, 0xAA                # x6 = 0xAA，resume 签名
    li   x20, 0x5A5                   # PASS
    j    exit

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
