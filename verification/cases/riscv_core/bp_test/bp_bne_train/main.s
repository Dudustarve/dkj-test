.option norvc
.global main
main:

# ==============================================================
# bp_bne_train: BNE taken-training then not-taken exit
#
# Goal:
#   1. First taken BNE should allocate a predictor entry
#   2. Repeated taken BNE should train the predictor
#   3. Final not-taken BNE should exit the loop cleanly
# ============================================================== 

# ---- Setup ----
addi  x1,  x0, 0          # x1 = compare operand A
addi  x2,  x0, 1          # x2 = compare operand B
addi  x5,  x0, 0          # x5 = taken iteration count
addi  x6,  x0, 3          # x6 = number of taken iterations
addi  x10, x0, 0          # x10 = exit count
addi  x11, x0, 0          # x11 = poison register

loop_head:
bne   x1,  x2, taken_path # same BNE site: taken 3 times, then not taken once
addi  x10, x10, 1         # final exit path: should execute exactly once
beq   x0,  x0, done       # skip loop-back poison

taken_path:
addi  x5,  x5, 1          # x5 = number of taken branches
blt   x5,  x6, keep_taken # keep x2 != x1 for the first 2 taken iterations
addi  x2,  x0, 0          # after the 3rd taken, force next BNE to be not taken

keep_taken:
jal   x0,  loop_head      # loop back to the same BNE PC
addi  x11, x11, 0x7F      # POISON: must never execute

done:
addi  x20, x0, 0x5A5

exit:
beq   x0, x0, exit