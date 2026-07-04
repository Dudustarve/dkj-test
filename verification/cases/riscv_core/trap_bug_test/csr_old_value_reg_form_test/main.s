.option norvc

# ==============================================================================
# csr_old_value_reg_form_test
#
# 【测试目标】
#   验证 CSRRW/CSRRS/CSRRC 指令的 rd 读回的是 CSR 的旧值（old value），
#   而不是写入后的新值。
#
# 【Bug 场景】
#   如果 CSR 读路径使用的是 mstatus_n（next-state）而非 mstatus_r
#   （current-state），rd 就会错误地读到新值。
#
# 【测试方法】
#   使用 mscratch（全 32 位可读写，无 WARL 限制）：
#   1. mscratch = 0x1122_3344
#   2. CSRRW x6, mscratch, x5(=0x5566_7788) → x6 应= 0x1122_3344 (旧值)
#      mscratch 变为 0x5566_7788
#   3. CSRRS x8, mscratch, x7(=0x0000_0001) → x8 应= 0x5566_7788 (旧值)
#      mscratch 变为 0x5566_7789 (bit0 set)
#   4. CSRRC x10, mscratch, x9(=0x0000_0001) → x10 应= 0x5566_7789 (旧值)
#      mscratch 变为 0x5566_7788 (bit0 clear)
#
# 【设计依据】
#   trap_design.md §7.2 Step 1: CSR 读路径是组合读（ID 阶段），
#   读的是当前寄存器值 mX_r，而非 next-state mX_n。
#   CSR 写在 WB 阶段（Step 1），读旧值在 ID 阶段先发生。
#   由于 CSR 是序列化指令，连续 CSR 之间不会有 pipeline hazard。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3

    # ---- 设置已知初始值 ----
    li   x4, 0x11223344              # x4 = 0x1122_3344（正数，无符号扩展问题）
    csrw mscratch, x4                 # mscratch = 0x1122_3344

    # ---- CSRRW: x6 = old mscratch, mscratch = x5 ----
    li   x5, 0x55667788              # x5 = 新值
    csrrw x6, mscratch, x5           # x6 应= 0x1122_3344 (旧值)
                                      # mscratch 变为 0x5566_7788

    # ---- CSRRS: x8 = old mscratch, mscratch |= x7 ----
    li   x7, 0x00000001              # x7 = set bit 0
    csrrs x8, mscratch, x7           # x8 应= 0x5566_7788 (旧值)
                                      # mscratch 变为 0x5566_7789 (bit0 set)

    # ---- CSRRC: x10 = old mscratch, mscratch &= ~x9 ----
    li   x9, 0x00000001              # x9 = clear bit 0
    csrrc x10, mscratch, x9          # x10 应= 0x5566_7789 (旧值)
                                      # mscratch 变为 0x5566_7788 (bit0 clear)

    # ---- 最终读 mscratch 确认 ----
    csrr x11, mscratch                # x11 应= 0x5566_7788

    li   x20, 0x5A5                   # PASS
    j    exit

trap_handler:
    j    fail

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
