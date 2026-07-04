.option norvc
.global main
main:

# ==============================================================
# M_branch_flush_poison: Branch Shadow Flush Verification
#
# Bug targets:
#   - Branch misprediction flush failure
#   - Instructions in branch shadow erroneously executing
#   - "Poison" values leaking into architectural registers
#
# Description:
#   Places a DIV/REM operation in the shadow of a taken branch.
#   These instructions must be flushed and not write to registers.
# ==============================================================

# Initialization
addi x31, x0, 0              # x31 = 0 (Poison Trap)
addi x10, x0, 20             # x10 = 20
addi x11, x0, 2              # x11 = 2

# ---- Test 1: BEQ Taken (Shadow Flush) ----
addi x1, x0, 1
beq  x1, x1, label_taken     # Taken Branch

# [SHADOW START]
div  x31, x10, x11           # POISON: Should NOT execute. Result would be 10.
# [SHADOW END]

label_taken:
# ---- Test 2: BNE Not Taken (Fallthrough) ----
bne  x1, x1, label_error     # Not Taken

# Fallthrough should execute
add  x2, x1, x1              # x2 = 1 + 1 = 2

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion
beq  x0, x0, exit

label_error:
addi x30, x0, 1              # x30 = 1 (Error indicator)

exit:
