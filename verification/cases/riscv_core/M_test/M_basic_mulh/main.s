.option norvc
.global main
main:

# ==============================================================
# M_basic_mulh: Mixed High-Word Multiplication Verification
#
# Bug targets:
#   - Incorrect sign extension of operands before multiplication
#   - Wrong selection of high 32 bits from 64-bit product
#   - Signed vs Unsigned handling mismatches (MULH treats both as signed)
#
# Description:
#   Tests the MULH instruction which performs a signed x signed multiplication
#   and returns the upper 32 bits of the full 64-bit product.
# ==============================================================

# ---- Test 1: Positive Large * Positive Large ----
# 0x12345678 * 0x10000000
# Product (64-bit): 0x01234567_80000000
# Expected High Word: 0x01234567
lui  x1, 0x12345             # Top 20 bits
addi x1, x1, 0x678           # Bottom 12 bits -> x1 = 0x12345678
lui  x2, 0x10000             # x2 = 0x10000000
mulh x3, x1, x2              # x3 = High(x1 * x2) = 0x01234567

# ---- Test 2: Maximum Positive * Negative One ----
# (MAX_INT) * (-1)
# 0x7FFFFFFF * 0xFFFFFFFF
# = 2147483647 * -1
# = -2147483647 (0xFFFFFFFF_80000001 in 64-bit hex)
# Expected High Word: 0xFFFFFFFF
lui  x4, 0x80000             # x4 = 0x80000000
addi x4, x4, -1              # x4 = 0x7FFFFFFF (Max Signed Int)
addi x5, x0, -1              # x5 = -1 (0xFFFFFFFF)
mulh x6, x4, x5              # x6 = High(0x7FFFFFFF * -1) = 0xFFFFFFFF

# ---- Test 3: Multiplication by Zero ----
# x1 * 0 = 0
# Expected High Word: 0x00000000
addi x7, x0, 0               # x7 = 0
mulh x8, x1, x7              # x8 = High(x1 * 0) = 0

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
