.option norvc
.global main
main:

# ==============================================================
# Branch_bwd_test: Backward branch (loop) verification
#
# Bug targets:
#   - Backward branch redirect fails
#   - Wrong-path instruction past backward branch executes
#   - Loop counter logic corrupted by stale forwarding
# ==============================================================

# ---- Test 1: Simple count-up loop (backward BNE) ----
addi  x1, x0, 0              # x1 = counter = 0
addi  x2, x0, 5              # x2 = limit = 5

loop1:
addi  x1, x1, 1              # x1++
bne   x1, x2, loop1          # backward branch until x1 == 5

# After loop: x1 = 5
sw    x1, 0(x0)              # DRAM[0] = 5

# ---- Test 2: Accumulator loop (1+2+3+4 = 10) ----
addi  x3, x0, 0              # x3 = accumulator
addi  x4, x0, 0              # x4 = counter
addi  x5, x0, 4              # x5 = limit

loop2:
addi  x4, x4, 1              # x4++
add   x3, x3, x4             # x3 += x4
bne   x4, x5, loop2          # backward branch

# After loop: x3 = 10, x4 = 4
sw    x3, 4(x0)              # DRAM[1] = 10

# ---- Test 3: Forward/backward branch mix ----
# Loop body: increment x6, forward-branch exit when x6 == 3,
#            else backward-jump to loop top
addi  x6, x0, 0              # x6 = counter
addi  x7, x0, 3              # x7 = exit condition

loop3:
addi  x6, x6, 1              # x6++
beq   x6, x7, loop3_exit     # forward branch (exit loop)
jal   x0, loop3              # backward jump (continue loop)

loop3_exit:
sw    x6, 8(x0)              # DRAM[2] = 3
fence
# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
