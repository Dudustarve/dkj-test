.option norvc
.global main
main:

# ==============================================================
# M_mul_sign_corner: Multiplication Sign Integity & Corner Cases
#
# Bug targets:
#   - Signed/Unsigned decoding logic for rs1 and rs2
#   - High-part result calculation (MULH, MULHSU, MULHU)
#   - Corner cases involving Maximum Negative Number (0x80000000)
#
# Description:
#   Tests the most difficult sign-extension and overflow scenarios
#   for the multiplication unit, focusing on the upper 32-bits of
#   the 64-bit product.
# ==============================================================

# Initialization
addi x1, x0, -1              # x1 = 0xFFFFFFFF (-1)
lui  x2, 0x80000             # x2 = 0x80000000 (Min Int / Max Neg)
addi x3, x2, -1              # x3 = 0x7FFFFFFF (Max Int / Max Pos)

# ---- Test 1: -1 * -1 ----
# Low: 1. High: 0.
mul    x4, x1, x1            # x4 = 1
mulh   x5, x1, x1            # x5 = 0

# ---- Test 2: Min Int * -1 ----
# 0x80000000 * -1 = -2147483648 * -1 = +2147483648
# 64-bit result: 0x00000000_80000000
mul    x6, x2, x1            # x6 = 0x80000000 (Overflows to signed neg in 32-bit world)
mulh   x7, x2, x1            # x7 = 0

# ---- Test 3: Max Pos * -1 ----
# 0x7FFFFFFF * -1 = -2147483647
# 64-bit result: 0xFFFFFFFF_80000001
mul    x8, x3, x1            # x8 = 0x80000001
mulh   x9, x3, x1            # x9 = 0xFFFFFFFF (-1)

# ---- Test 4: MULHSU (Signed * Unsigned) ----
# rs1 (Signed) = -1 (0xFFFFFFFF)
# rs2 (Unsigned) = 0x7FFFFFFF
# -1 * 2147483647 = -2147483647
# 64-bit Hex: FFFFFFFF_80000001
mulhsu x10, x1, x3           # x10 = 0xFFFFFFFF

# Reverse operands:
# rs1 (Signed) = 0x7FFFFFFF
# rs2 (Unsigned) = 0xFFFFFFFF (Max Unsigned)
# 2147483647 * 4294967295 = 9223372030412324865
# 64-bit Hex: 7FFFFFFE_80000001
mulhsu x11, x3, x1           # x11 = 0x7FFFFFFE

# ---- Test 5: MULHU (Unsigned * Unsigned) ----
# 0xFFFFFFFF * 0xFFFFFFFF = (2^32 - 1)^2
# = 2^64 - 2*2^32 + 1
# Hex: FFFFFFFE_00000001
mulhu  x12, x1, x1           # x12 = 0xFFFFFFFE

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
