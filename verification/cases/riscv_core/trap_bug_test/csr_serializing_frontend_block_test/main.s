.option norvc

# ==============================================================================
# csr_serializing_frontend_block_test
#
# 【测试目标】
#   验证 CSR 指令是序列化的（serializing）——在 CSR 指令位于 pipeline 中时，
#   front_end_hold 必须阻止 IF 取新指令。
#
# 【Bug 场景】
#   若 front_end_hold 计算缺少 id_serializing / ex_serializing 项,
#   IF 会继续 fetch 后续指令，导致：
#   (a) 后续指令可能读到 CSR 更新前的过时值
#   (b) pipeline hazard 无法正确解决（CSR 无 bypass）
#
# 【测试方法】
#   1. 执行 csrw mscratch, x4（序列化指令）
#   2. 紧跟 4 条独立 ADDI 指令
#   3. 再用 csrr 读回 mscratch
#   4. user.sv 监测: CSR 指令在 EX/MEM/WB 阶段时 front_end_hold 必须为 1
#      如果 front_end_hold 在 CSR 尚未退休时就降为 0，说明序列化失效 → FAIL
#
# 【设计依据】
#   trap_design.md §5: CSR/MRET/FENCE 指令设置 serializing_o=1,
#   front_end_hold = (id_valid && id_serializing) || older_serializing_active || ...
#   保证 CSR 在 pipeline 中单独执行，后续指令等 CSR commit 后才 fetch。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- 初始化 mtvec ----
    la   x3, trap_handler
    csrw mtvec, x3

    # ---- 写 mscratch（序列化指令）----
    li   x4, 0x1234
    csrw mscratch, x4                 # 序列化: front_end_hold 应阻塞 IF

    # ---- 后续指令（CSR commit 后才能 fetch）----
    addi x5, x0, 1
    addi x6, x0, 2
    addi x7, x0, 3
    addi x12, x0, 4

    # ---- 读回 mscratch 确认 ----
    csrr x8, mscratch                 # x8 应= 0x1234

    # ---- 验证 ----
    li   x14, 0x1234
    bne  x8, x14, fail

    li   x20, 0x5A5                   # PASS
    j    exit

trap_handler:
    j    fail                          # 本测试不应触发异常

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
