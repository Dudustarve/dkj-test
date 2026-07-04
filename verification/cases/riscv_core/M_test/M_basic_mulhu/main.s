.option norvc
.global main
main:

# ==============================================================
# M_basic_mulhu: Unsigned High Multiplication
#
# Bug targets:
#   - Incorrect treating of operands as signed (especially if MSB=1)
#   - High-part result correctness
#
# Description:
#   Tests MULHU with large unsigned values.
# ==============================================================

# ---- Test 1: MaxUInt * MaxUInt ----
# (2^32 - 1)^2 = 2^64 - 2*2^32 + 1
# Hex: FFFFFFFE_00000001
# High Expect: 0xFFFFFFFE
addi x1, x0, -1              # x1 = 0xFFFFFFFF
mulhu x2, x1, x1             # x2 = 0xFFFFFFFE

# ---- Test 2: MaxUInt * 2 ----
# (2^32 - 1) * 2 = 2^33 - 2
# Hex: 00000001_FFFFFFFE
# High Expect: 1
addi x3, x0, 2
mulhu x4, x1, x3             # x4 = 1

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
