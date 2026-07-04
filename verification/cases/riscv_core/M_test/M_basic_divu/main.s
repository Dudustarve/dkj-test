.option norvc
.global main
main:

# ==============================================================
# M_basic_divu: Unsigned Division Verification
#
# Bug targets:
#   - Incorrect treating of MSB as sign bit
#   - Unsigned large number handling
#   - Control sequencing for DIVU opcodes
#
# Description:
#   Tests the DIVU instruction. Particularly focuses on large numbers that
#   would be negative if interpreted as signed integers.
# ==============================================================

# ---- Test 1: Small Positive / Small Positive ----
# 20 / 3 = 6
addi x1, x0, 20              # x1 = 20
addi x2, x0, 3               # x2 = 3
divu x3, x1, x2              # x3 = 20 / 3 = 6 (0x00000006)

# ---- Test 2: Large Unsigned (Negative Signed) / Small Positive ----
# 0xFFFFFFF0 (-16 signed) / 0x00000010 (16)
# Unsigned: 4,294,967,280 / 16 = 268,435,455 (0x0FFFFFFF)
# This checks that 0xFF... is NOT treated as -16.
addi x4, x0, -16             # x4 = 0xFFFFFFF0 (Large Unsigned)
addi x5, x0, 16              # x5 = 16
divu x6, x4, x5              # x6 = 0xFFFFFFF0 / 16 = 0x0FFFFFFF

# ---- Test 3: Large Unsigned / Small Positive (Power of 2) ----
# 0x80000000 / 16
# Unsigned: 2,147,483,648 / 16 = 134,217,728 (0x08000000)
# Signed interpretation would be MinInt / 16 -> -134...
lui  x7, 0x80000             # x7 = 0x80000000
divu x8, x7, x5              # x8 = 0x80000000 / 16 = 0x08000000

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
