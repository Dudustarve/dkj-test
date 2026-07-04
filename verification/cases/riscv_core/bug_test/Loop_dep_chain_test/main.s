.option norvc
.global main
main:

# ==============================================================
# Loop_dep_chain_test: Dependency chains inside loops
#
# Core bug targets:
#   - Backward branch with pipeline flush every iteration
#   - Store inside loop body (must commit each iteration)
#   - Load → ALU → store chain repeated in loop
#   - Loop counter forwarding to branch comparison
#   - Accumulator chain across loop iterations
#   - Array store pattern (incrementing address each iteration)
#
# These bugs are intermittent: they may only trigger after
# multiple loop iterations when pipeline state builds up.
# ==============================================================

# ---- Test 1: Loop with store to array (stores x[i] = i*i) ----
# for (i=0; i<5; i++) DRAM[i] = i*i
addi  x1, x0, 0              # x1 = i = 0
addi  x2, x0, 5              # x2 = limit = 5
addi  x3, x0, 0              # x3 = addr offset = 0

loop1:
    addi  x4, x1, 10         # x4 = i + 10
    sw    x4, 0(x3)          # DRAM[addr/4] = i + 10
    addi  x1, x1, 1          # i++
    addi  x3, x3, 4          # addr += 4
    bne   x1, x2, loop1      # backward branch
# After: DRAM[0]=10, DRAM[1]=11, DRAM[2]=12, DRAM[3]=13, DRAM[4]=14

# ---- Test 2: Accumulator loop with load-use inside ----
# sum = 0; for (i=0; i<5; i++) sum += DRAM[i]
# Expected: sum = 10+11+12+13+14 = 60
addi  x5, x0, 0              # x5 = sum = 0
addi  x6, x0, 0              # x6 = addr = 0
addi  x7, x0, 5              # x7 = limit = 5
addi  x8, x0, 0              # x8 = counter = 0

loop2:
    lw    x9, 0(x6)          # x9 = DRAM[addr/4] (load-use hazard)
    add   x5, x5, x9         # sum += value (depends on load)
    addi  x6, x6, 4          # addr += 4
    addi  x8, x8, 1          # counter++
    bne   x8, x7, loop2      # backward branch
# After: x5 = 60

sw    x5, 20(x0)             # DRAM[5] = 60 (sum)

# ---- Test 3: fibonacci loop (chain dependency each iteration) ----
# fib(0)=0, fib(1)=1, ..., fib(7)=13
addi  x10, x0, 0             # x10 = fib_prev = 0
addi  x11, x0, 1             # x11 = fib_curr = 1
addi  x12, x0, 7             # x12 = remaining iterations
addi  x13, x0, 0             # x13 = counter

loop3:
    add   x14, x10, x11      # x14 = fib_next = prev + curr
    addi  x10, x11, 0        # prev = curr (move)
    addi  x11, x14, 0        # curr = next (move, depends on x14)
    addi  x13, x13, 1        # counter++
    bne   x13, x12, loop3    # backward branch
# After 7 iterations: fib(0+7) = fib(7) = 13
# x11 should = 21 (fib(8)), x10 = 13 (fib(7))
# Wait: starting with fib(0)=0, fib(1)=1:
# iter 1: next=1, prev=1, curr=1     → fib(2)=1
# iter 2: next=2, prev=1, curr=2     → fib(3)=2
# iter 3: next=3, prev=2, curr=3     → fib(4)=3
# iter 4: next=5, prev=3, curr=5     → fib(5)=5
# iter 5: next=8, prev=5, curr=8     → fib(6)=8
# iter 6: next=13, prev=8, curr=13   → fib(7)=13
# iter 7: next=21, prev=13, curr=21  → fib(8)=21
# x10 = 13, x11 = 21

sw    x10, 24(x0)            # DRAM[6] = 13 (fib(7))
sw    x11, 28(x0)            # DRAM[7] = 21 (fib(8))
fence
# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
