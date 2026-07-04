.option norvc
.global main
main:

# ==============================================================
# M_basic_div: Signed Division Verification
#
# Bug targets:
#   - Signed division logic failing on negative operands
#   - Truncation-towards-zero behavior (RISC-V/C99 standard)
#   - Multi-cycle Latency handling
#   - Sign bit management in partial remainder/quotient registers
#
# Description:
#   Tests the DIV instruction with various combinations of positive and negative
#   operands to ensure correct signed arithmetic.
# ==============================================================

# ---- Test 1: Positive / Positive ----
# 20 / 3 = 6 (remainder 2)
addi x1, x0, 20              # x1 = 20
addi x2, x0, 3               # x2 = 3
div  x3, x1, x2              # x3 = 20 / 3 = 6 (0x00000006)

# ---- Test 2: Negative / Positive ----
# -20 / 3 = -6 (remainder -2)
# Verifies that result is negative when signs differ.
addi x4, x0, -20             # x4 = -20 (0xFFFFFFEC)
addi x5, x0, 3               # x5 = 3
div  x6, x4, x5              # x6 = -20 / 3 = -6 (0xFFFFFFFA)

# ---- Test 3: Negative / Negative ----
# -20 / -3 = 6 (remainder -2)
# Verifies that result is positive when signs are same (both negative).
addi x7, x0, -20             # x7 = -20 (0xFFFFFFEC)
addi x8, x0, -3              # x8 = -3  (0xFFFFFFFD)
div  x9, x7, x8              # x9 = -20 / -3 = 6 (0x00000006)

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
