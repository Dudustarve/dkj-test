.option norvc
.global main
main:

# ==============================================================
# M_basic_rem: Signed Remainder Verification
#
# Bug targets:
#   - Sign handling in REM (matches Dividend sign)
#   - Correctness for negative operands
#
# Description:
#   Tests REM with various sign combinations.
#   Rule: Sign of Remainder == Sign of Dividend.
# ==============================================================

# ---- Test 1: +20 % +3 ----
# 20 = 3 * 6 + 2. Remainder = 2.
addi x1, x0, 20
addi x2, x0, 3
rem  x3, x1, x2              # x3 = 2

# ---- Test 2: -20 % +3 ----
# -20 = 3 * (-6) + (-2). Remainder = -2.
addi x4, x0, -20
rem  x6, x4, x2              # x6 = -2 (0xFFFFFFFE)

# ---- Test 3: -20 % -3 ----
# -20 = (-3) * 6 + (-2). Remainder = -2.
addi x5, x0, -3
rem  x9, x4, x5              # x9 = -2 (0xFFFFFFFE)

# ---- Test 4: +20 % -3 ----
# 20 = (-3) * (-6) + 2. Remainder = 2.
rem  x10, x1, x5             # x10 = 2

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
