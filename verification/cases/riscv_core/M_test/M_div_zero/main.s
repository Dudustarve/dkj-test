.option norvc
.global main
main:

# ==============================================================
# M_div_zero: Division by Zero Verification
#
# Bug targets:
#   - Spec compliance: x / 0 must return -1 (0xFFFFFFFF) for DIV
#   - Spec compliance: x % 0 must return x (Dividend) for REM
#   - DIVU/REMU handling of zero divisor
#   - Divide-by-zero exception logic (RISC-V spec mandates no exception)
#
# Description:
#   Verifies corner cases where the divisor is zero for all division OP variants
#   (DIV, DIVU, REM, REMU). Per RISC-V M Extension specification, division by
#   zero does NOT cause a trap but returns defined values.
# ==============================================================

addi x1, x0, 123             # x1 = 123 (0x0000007B) -- Dividend
addi x2, x0, 0               # x2 = 0                -- Divisor

# ---- Test 1: DIV by Zero ----
# Signed division by zero.
# Expect: -1 (0xFFFFFFFF)
div  x3, x1, x2              # x3 = 123 / 0 = -1 (Spec Defined)

# ---- Test 2: DIVU by Zero ----
# Unsigned division by zero.
# Expect: Max Unsigned Int (0xFFFFFFFF)
divu x4, x1, x2              # x4 = 123 / 0 = 0xFFFFFFFF (Spec Defined)

# ---- Test 3: REM by Zero ----
# Signed remainder by zero.
# Expect: Dividend (123)
rem  x5, x1, x2              # x5 = 123 % 0 = 123 (0x0000007B)

# ---- Test 4: REMU by Zero (with large unsigned dividend) ----
# Unsigned remainder by zero.
# Check that it returns the full unsigned dividend correctly.
lui  x6, 0x80000             # x6 = 0x80000000
addi x6, x6, 1               # x6 = 0x80000001
remu x7, x6, x2              # x7 = 0x80000001 % 0 = 0x80000001

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
