.option norvc
.global main
main:

# ==============================================================
# bp_ret_nested: nested call/ret RAS ordering smoke test
#
# Goal:
#   1. main -> func1 -> func2 creates two nested return addresses
#   2. func2 RET must return to func1's after_func2 site
#   3. func1 RET must then return to main's after_func1 site
#   4. The nested sequence repeats twice to exercise prediction reuse
# ==============================================================

# ---- Setup ----
addi  x5,  x0, 0          # x5 = successful returns to main
addi  x6,  x0, 2          # x6 = number of nested call iterations
addi  x7,  x0, 0          # x7 = func1 body count
addi  x8,  x0, 0          # x8 = func2 body count
addi  x10, x0, 0          # x10 = outer RET poison
addi  x11, x0, 0          # x11 = inner RET poison
addi  x15, x0, 0          # x15 = saved outer RA
addi  x16, x0, 0          # x16 = returns from func2 to func1

main_loop:
jal   x1,  func1          # x1 = 0x24, jump to func1

after_func1:
addi  x5,  x5, 1          # x5 = returns to main
blt   x5,  x6, main_loop

# ---- Completion marker ----
addi  x20, x0, 0x5A5

exit:
beq   x0, x0, exit

func1:
addi  x7,  x7, 1          # x7 = func1 entries
addi  x15, x1, 0          # save outer RA before inner call
jal   x1,  func2          # x1 = 0x40, jump to func2

after_func2:
addi  x16, x16, 1         # x16 = returns from func2 to func1
addi  x1,  x15, 0         # restore outer RA for the outer RET
jalr  x0,  0(x1)          # outer RET: must jump back to after_func1
addi  x10, x10, 0x7F      # POISON: outer RET must never fall through

func2:
addi  x8,  x8, 1          # x8 = func2 entries
jalr  x0,  0(x1)          # inner RET: must jump back to after_func2
addi  x11, x11, 0x7F      # POISON: inner RET must never fall through
