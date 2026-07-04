.option norvc
.global main
main:

# ==============================================================
# M_mix_mul_div: Mixed MUL/DIV Operation Chain
#
# Bug targets:
#   - Incorrect sharing or switching of M-extension resources
#   - Pipeline confusion when switching between long-latency (DIV)
#     and short-latency (MUL) operations
#   - Writeback conflicts if varying latencies are not tracked correctly
#
# Description:
#   Alternates between Multiplication and Division instructions in a
#   dependent chain to verify robust handling of mixed M-ops.
# ==============================================================

# Initialization
addi x1, x0, 81              # x1 = 81 (0x51)
addi x2, x0, 9               # x2 = 9

# ---- Dependent Chain ----

# 1. MUL
mul  x3, x1, x2              # x3 = 81 * 9 = 729 (0x2D9)

# 2. DIV (Dependent on MUL Result)
div  x4, x3, x2              # x4 = 729 / 9 = 81 (0x51)

# 3. REM (Dependent on MUL Result)
rem  x5, x3, x2              # x5 = 729 % 9 = 0

# 4. MUL (Dependent on DIV Result)
mul  x6, x4, x2              # x6 = 81 * 9 = 729 (0x2D9)

# 5. DIVU (Dependent on MUL Result)
divu x7, x6, x1              # x7 = 729 / 81 = 9

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
