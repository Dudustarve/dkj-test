.option norvc
.global main
main:

# ==============================================================
# M_raw_div_dep: Read-After-Write Dependency on Division
#
# Bug targets:
#   - Scoreboard/Hazard logic failing to stall for multi-cycle DIV
#   - Premature forwarding of unstable DIV intermediate results
#   - Register file writeback conflicts
#
# Description:
#   Forces the pipeline to stall by scheduling an instruction that uses
#   the result of a division immediately after the division issues.
# ==============================================================

# Initialization
addi x1, x0, 100             # x1 = 100
addi x2, x0, 7               # x2 = 7

# ---- Test 1: DIV Dependency ----
# x3 depends on DIV result. Pipeline MUST stall until DIV completes.
div  x3, x1, x2              # x3 = 100 / 7 = 14 (0x0E)
addi x4, x3, 1               # x4 = 14 + 1 = 15 (0x0F)

# ---- Test 2: REM Dependency ----
# x6 depends on REM result.
rem  x5, x1, x2              # x5 = 100 % 7 = 2
add  x6, x5, x4              # x6 = 2 + 15 = 17 (0x11)

# ---- Test 3: Delayed Dependency ----
# Insert NOPs (or unrelated instrs) to test separation
div  x7, x1, x2              # x7 = 14
nop
nop
add  x8, x7, x5              # x8 = 14 + 2 = 16 (0x10)

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
