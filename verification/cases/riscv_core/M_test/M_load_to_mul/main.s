.option norvc
.global main
main:

# ==============================================================
# M_load_to_mul: Load-Use Hazard into M-Unit
#
# Bug targets:
#   - Failure to stall when MUL consumes a Load result immediately (RAW Hazard)
#   - M-Unit reading stale register values before Load writeback
#
# Description:
#   Tests the pipeline's ability to handle a Load-Use dependency where the
#   consumer is a MUL instruction.
# ==============================================================

# Initialize Memory
addi x1, x0, 7
addi x2, x0, 9
sw   x1, 0(x0)               # Mem[0] = 7
sw   x2, 4(x0)               # Mem[4] = 9

# ---- Test 1: Load -> MUL Dependency ----
# The MUL depends on x3 and x4, which are loaded immediately before.
# Pipeline must stall waiting for Memory Access (MEM stage usually).
lw   x3, 0(x0)               # x3 = 7
lw   x4, 4(x0)               # x4 = 9
mul  x5, x3, x4              # x5 = 7 * 9 = 63 (0x3F)

# ---- Test 2: MUL -> DIV Dependency ----
# The DIV depends on x5, which is produced by the MUL immediately before.
div  x6, x5, x3              # x6 = 63 / 7 = 9

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
