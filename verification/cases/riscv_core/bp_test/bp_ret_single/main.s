.option norvc
.global main
main:

# ==============================================================
# bp_ret_single: single-level call/ret prediction smoke test
#
# Goal:
#   1. First RET should allocate a return-site entry
#   2. Later RETs at the same site should be predicted via RAS
#   3. Poison after RET must never retire
# ==============================================================

# ---- Setup ----
addi  x5,  x0, 0          # x5 = successful returns to caller
addi  x6,  x0, 3          # x6 = total call count
addi  x7,  x0, 0          # x7 = function body execution count
addi  x10, x0, 0          # x10 = RET poison register

main_loop:
jal   x1,  func           # x1 = 0x14, jump to func

after_call:
addi  x5,  x5, 1          # x5 = number of returns to caller
blt   x5,  x6, main_loop

# ---- Completion marker ----
addi  x20, x0, 0x5A5

exit:
beq   x0, x0, exit

func:
addi  x7,  x7, 1          # x7 = number of function entries
jalr  x0,  0(x1)          # RET: must jump back to after_call
addi  x10, x10, 0x7F      # POISON: must never execute
