.option norvc
.global main
main:

# ==============================================================
# bp_beq_never_taken: same BEQ site repeatedly not-taken
#
# Goal:
#   1. Execute the same BEQ PC multiple times and keep it not taken
#   2. Functional path remains correct under repeated miss+untaken
#   3. Under current policy, this pattern should not need allocation
# ============================================================== 

# ---- Setup ----
addi  x1,  x0, 0          # x1 = compare operand A
addi  x2,  x0, 1          # x2 = compare operand B (always != x1)
addi  x5,  x0, 0          # x5 = loop iteration count
addi  x6,  x0, 4          # x6 = total not-taken iterations
addi  x10, x0, 0          # x10 = not-taken path execution count
addi  x11, x0, 0          # x11 = poison register (taken path)

loop_head:
beq   x1,  x2, taken_path # same BEQ site, expected not taken every time
addi  x10, x10, 1         # not-taken path: should execute 4 times
addi  x5,  x5, 1          # x5 = loop count
blt   x5,  x6, loop_head
beq   x0,  x0, done

taken_path:
addi  x11, x11, 0x7F      # POISON: must never execute
jal   x0,  done

done:
addi  x20, x0, 0x5A5

exit:
beq   x0, x0, exit