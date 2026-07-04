.option norvc
.global main
main:

# ==============================================================
# M_div_overflow: Division Overflow Detection
#
# Bug targets:
#   - Failure to detect MinInt / -1 corner case
#   - Incorrect sign bit handling during overflow normalization
#
# Description:
#   Checks the specific RISC-V requirement that -2^31 / -1 should allow
#   overflow and return -2^31, and that remainder should be 0.
# ==============================================================

# Initialization
lui  x1, 0x80000             # x1 = 0x80000000 (MinInt)
addi x2, x0, -1              # x2 = -1 (0xFFFFFFFF)

# ---- Test 1: DIV Overflow ----
# 0x80000000 / -1
# Expect: 0x80000000 (Spec Requirement)
div  x3, x1, x2              # x3 = 0x80000000

# ---- Test 2: REM Overflow ----
# 0x80000000 % -1
# Expect: 0
rem  x4, x1, x2              # x4 = 0

# ---- Test 3: Normal Division by -1 ----
# 7 / -1 = -7
addi x5, x0, 7               # x5 = 7
div  x6, x5, x2              # x6 = -7 (0xFFFFFFF9)

# ---- Test 4: Normal Remainder by -1 ----
# 7 % -1 = 0 (Remainder is always 0 when dividing by +/- 1)
rem  x7, x5, x2              # x7 = 0

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
