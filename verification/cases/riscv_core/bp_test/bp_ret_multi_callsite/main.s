.option norvc
.global main
main:

# ==============================================================
# bp_ret_multi_callsite: one RET site, multiple caller addresses
#
# Goal:
#   1. Two different call sites invoke the same callee
#   2. Callee has only one RET site: jalr x0, 0(x1)
#   3. Return target must follow dynamic top-of-stack caller address
# ============================================================== 

# ---- Setup ----
addi  x5,  x0, 0          # x5 = return count to callsite A
addi  x6,  x0, 0          # x6 = return count to callsite B
addi  x7,  x0, 0          # x7 = callee entry count
addi  x10, x0, 0          # x10 = poison after callsite A
addi  x11, x0, 0          # x11 = poison after callsite B
addi  x12, x0, 0          # x12 = poison after RET site
addi  x13, x0, 0          # x13 = driver loop counter
addi  x14, x0, 3          # x14 = repeat count

driver_loop:

callsite_a:
jal   x1,  func           # caller A: first return target
after_callsite_a:
addi  x5,  x5, 1          # count returns to caller A
beq   x0,  x0, do_callsite_b
addi  x10, x10, 0x7F      # POISON: must never execute

do_callsite_b:
callsite_b:
jal   x1,  func           # caller B: second return target
after_callsite_b:
addi  x6,  x6, 1          # count returns to caller B
beq   x0,  x0, after_pair
addi  x11, x11, 0x7F      # POISON: must never execute

after_pair:
addi  x13, x13, 1
blt   x13, x14, driver_loop

# ---- Completion marker ----
addi  x20, x0, 0x5A5

exit:
beq   x0, x0, exit

func:
addi  x7,  x7, 1          # callee body execution count
jalr  x0,  0(x1)          # single RET site, target from x1/RAS top
addi  x12, x12, 0x7F      # POISON: must never execute