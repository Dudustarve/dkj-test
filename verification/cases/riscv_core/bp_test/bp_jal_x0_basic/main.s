.option norvc
.global main
main:

# ==============================================================
# bp_jal_x0_basic: repeated direct JAL smoke test (no link write)
#
# Goal:
#   1. First execution of JAL should allocate a BTB entry
#   2. Later executions at the same PC should be predicted taken
#   3. Use jal x0 to avoid RAS push side effect from x1 link write
# ==============================================================

# ---- Setup ----
addi  x5,  x0, 0          # x5 = JAL landing count
addi  x6,  x0, 3          # x6 = total iteration count
addi  x10, x0, 0          # x10 = poison register

loop_head:
jal   x0,  jal_target     # direct jump only, no link register update
addi  x10, x10, 0x7F      # POISON: must never execute

jal_target:
addi  x5,  x5, 1          # x5 = number of successful landings
blt   x5,  x6, loop_head  # run the same JAL site 3 times

# ---- Completion marker ----
addi  x20, x0, 0x5A5

exit:
beq   x0, x0, exit