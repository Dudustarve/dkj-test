.option norvc
.global main
main:

# ==============================================================
# M_mem_mix: Mixed ALU, Memory, and M-Unit Operations
#
# Bug targets:
#   - Cross-pipeline hazards (ALU vs MUL vs Load/Store)
#   - Resource contention or incorrect result muxing in Writeback
#   - Dependency chains spanning multiple functional units
#
# Description:
#   A comprehensive mix of integer ALU, Memory access, and M-extension ops
#   interleaved to stress the issue and writeback logic.
# ==============================================================

# Initialization
addi x1, x0, 30              # x1 = 30 (0x1E)
addi x2, x0, 6               # x2 = 6  (0x06)
sw   x1, 0(x0)               # Mem[0] = 30
sw   x2, 4(x0)               # Mem[4] = 6

# Data Load
lw   x3, 0(x0)               # x3 = 30
lw   x4, 4(x0)               # x4 = 6

# ---- Block 1: M-Unit Heavy ----
mul  x5, x3, x4              # x5 = 30 * 6 = 180 (0xB4)
div  x6, x5, x2              # x6 = 180 / 6 = 30 (0x1E)
rem  x7, x5, x3              # x7 = 180 % 30 = 0

# ---- Block 2: ALU / Dependency Mix ----
addi x8, x6, 5               # x8 = 30 + 5 = 35 (0x23)
# XOR: 35 (100011) ^ 6 (000110) = 37 (100101)
xor  x9, x8, x4              # x9 = 37 (0x25)

# OR: 0 | 37 = 37
or   x10, x7, x9             # x10 = 37 (0x25)

# AND: 37 (100101) & 30 (011110) = 4 (000100)
and  x12, x10, x1            # x12 = 4

# ---- Block 3: Memory Store/Load verification ----
sw   x10, 12(x0)             # Mem[12] = 37
lw   x11, 12(x0)             # x11 = 37

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
