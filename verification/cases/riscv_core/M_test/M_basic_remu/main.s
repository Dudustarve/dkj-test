.option norvc
.global main
main:

# ==============================================================
# M_basic_remu: Unsigned Remainder Verification
#
# Bug targets:
#   - Incorrect sign extension of operands
#   - Handling of large unsigned numbers (MSB=1)
#
# Description:
#   Tests REMU with standard and boundary unsigned values.
# ==============================================================

# ---- Test 1: 20 % 3 ----
# Unsigned 20 / 3 = 6 R 2
addi x1, x0, 20
addi x2, x0, 3
remu x3, x1, x2              # x3 = 2

# ---- Test 2: Large Unsigned % Small Unsigned ----
# 0xFFFFFFFF (MaxUInt) % 5
# 4294967295 % 5 = 0
addi x4, x0, -1              # x4 = 0xFFFFFFFF
addi x5, x0, 5
remu x6, x4, x5              # x6 = 0

# ---- Test 3: Large % Large ----
# 0xFFFFFFFF % 0xFFFFFFFE (Max - 1)
# Remainder should be 1.
addi x7, x0, -2              # x7 = 0xFFFFFFFE
remu x8, x4, x7              # x8 = 1

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
