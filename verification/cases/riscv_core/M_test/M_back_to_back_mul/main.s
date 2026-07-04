.option norvc
.global main
main:

# ==============================================================
# M_back_to_back_mul: Back-to-Back Multiplication Operations
#
# Bug targets:
#   - Pipelined Multiplier structural hazards (if pipelined)
#   - Stall logic failure (if iterative/blocking)
#   - RAW Hazard detection between consecutive MULs
#   - Result forwarding from MUL stage to Issue stage
#
# Description:
#   Executes a tight sequence of dependent multiplication instructions.
#   This ensures the pipeline correctly creates bubbles or forwards data
#   when the M-unit is saturated.
# ==============================================================

# Initialization
addi x1, x0, 3               # x1 = 3
addi x2, x0, 4               # x2 = 4

# ---- Test 1: Dependent MUL Chain ----
mul  x3, x1, x2              # x3 = 3 * 4 = 12 (0x0C)
mul  x4, x3, x2              # x4 = 12 * 4 = 48 (0x30)
mul  x5, x4, x1              # x5 = 48 * 3 = 144 (0x90)
mul  x6, x5, x5              # x6 = 144 * 144 = 20736 (0x5100)

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
