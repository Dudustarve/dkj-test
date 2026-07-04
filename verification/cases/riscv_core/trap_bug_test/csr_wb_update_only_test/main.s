.option norvc

# ==============================================================================
# csr_wb_update_only_test
#
# 【测试目标】
#   验证 CSR 寄存器仅在 WB 阶段 commit 时才更新（mscratch_r <= mscratch_n），
#   而不会在 EX 或 MEM 阶段提前写入。
#
# 【Bug 场景】
#   若 RTL 在 EX/MEM 阶段就写入 mscratch_r，则：
#   (a) 被 flush 的 CSR 指令仍然生效，违反精确异常语义
#   (b) 后续指令可能观察到中间状态
#
# 【测试方法】
#   软件 + user.sv 信号监测双管齐下：
#   1. 汇编设置 mscratch = 0, 然后 CSRRW 写入 0x5A5A, CSRR 读回确认
#   2. user.sv 在每个 posedge clk 检查：
#      若 mscratch_r 发生变化，必须同周期 wb_csr_we_i=1 且 addr=0x340
#      否则说明 CSR 在非 WB commit 时被提前更新 → FAIL
#
# 【设计依据】
#   trap_design.md §7.2 Step 1: CSR 写入仅在 WB 阶段组合块中生成 _n，
#   在 posedge clk 触发 _r <= _n。CSR 指令是序列化指令，
#   front_end_hold 阻止 IF 取后续指令直到 CSR 退休。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- 初始化 mtvec ----
    la   x3, trap_handler
    csrw mtvec, x3

    # ---- mscratch = 0（基线值）----
    csrw mscratch, x0                 # mscratch = 0

    # ---- NOP 填充: 保证 csrw mscratch 已 commit 到 WB ----
    nop
    nop

    # ---- CSRRW: mscratch = 0x5A5A, x6 = old value (0) ----
    li   x5, 0x5A5A
    csrrw x6, mscratch, x5           # x6 = 0 (旧值), mscratch → 0x5A5A

    # ---- CSRR: 读回确认 ----
    csrr x7, mscratch                 # x7 应 = 0x5A5A

    # ---- 验证 x7 正确 ----
    li   x14, 0x5A5A
    bne  x7, x14, fail

    # ---- 成功 ----
    li   x20, 0x5A5                   # PASS
    j    exit

trap_handler:
    j    fail                          # 本测试不应触发任何异常

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
