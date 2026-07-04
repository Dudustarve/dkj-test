.option norvc
.global main
main:

# ==============================================================
# M_back_to_back_div: Back-to-Back Division Operations
#
# Bug targets:
#   - Divider State Machine re-entrancy (starting new DIV immediately after previous finishes)
#   - Incorrect Busy signal assertion blocking the second instruction
#   - Result bus contention if writeback overlaps with next issue
#
# Description:
#   Executes a sequence of division and remainder operations without any
#   intervening instructions. This stresses the control logic for
#   serialized multi-cycle operations.
# ==============================================================

# Initialization
addi x1, x0, 1000            # x1 = 1000
addi x2, x0, 10              # x2 = 10

# ---- Test 1: Immediate Back-to-Back DIV/REM ----
# Expected Sequence:
# 1. DIV issues, stalls pipeline for N cycles. Writes x3.
# 2. DIV issues immediately next cycle (or as soon as ready). Stalls. Writes x4.
# 3. REM issues immediately. Stalls. Writes x5.
# 4. DIVU issues immediately. Stalls. Writes x6.

div  x3, x1, x2              # x3 = 1000 / 10 = 100 (0x64)
div  x4, x3, x2              # x4 = 100 / 10 = 10   (0x0A)
rem  x5, x1, x3              # x5 = 1000 % 100 = 0
divu x6, x1, x4              # x6 = 1000 / 10 = 100 (0x64)

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
