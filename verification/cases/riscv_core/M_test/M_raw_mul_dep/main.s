.option norvc
.global main
main:

# ==============================================================
# M_raw_mul_dep: Read-After-Write Dependency on Multiplication
#
# Bug targets:
#   - M-Stage to Ex-Stage forwarding logic
#   - Stall latency calculation for Multiplier
#
# Description:
#   Tests the hazard resolution when an instruction immediately consumes
#   the result of a multiplication.
# ==============================================================

# Initialization
addi x1, x0, 11              # x1 = 11
addi x2, x0, 13              # x2 = 13

# ---- Test 1: MUL -> ALU Dependency ----
mul  x3, x1, x2              # x3 = 11 * 13 = 143 (0x8F)
addi x4, x3, 5               # x4 = 143 + 5 = 148 (0x94)

# ---- Test 2: ALU -> MUL Dependency ----
mul  x5, x4, x1              # x5 = 148 * 11 = 1628 (0x65C)

# ---- Test 3: MUL -> MUL Chain ----
add  x6, x5, x3              # x6 = 1628 + 143 = 1771 (0x6EB)

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
