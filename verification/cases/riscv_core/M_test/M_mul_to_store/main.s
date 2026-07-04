.option norvc
.global main
main:

# ==============================================================
# M_mul_to_store: M-Unit Result Forwarding to Store
#
# Bug targets:
#   - Forwarding path from M-Unit (EX/WB) to Store Data (MEM stage)
#   - Pipeline bubbles when Store depends on multi-cycle operation
#
# Description:
#   Executes M-Extension instructions immediately followed by a STORE
#   instruction that uses the result as data to write to memory.
# ==============================================================

# Initialization
addi x1, x0, 10              # x1 = 10
addi x2, x0, 5               # x2 = 5
addi x3, x0, 3               # x3 = 3

# ---- Test 1: MUL -> SW ----
mul  x4, x1, x2              # x4 = 10 * 5 = 50
sw   x4, 0(x0)               # Mem[0] = 50

# ---- Test 2: DIV -> SW ----
div  x5, x1, x2              # x5 = 10 / 5 = 2
sw   x5, 4(x0)               # Mem[4] = 2

# ---- Test 3: REM -> SW ----
rem  x6, x1, x3              # x6 = 10 % 3 = 1
sw   x6, 8(x0)               # Mem[8] = 1

# ---- Readback Verification ----
lw   x7, 0(x0)               # x7 = 50
lw   x8, 4(x0)               # x8 = 2
lw   x9, 8(x0)               # x9 = 1

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
