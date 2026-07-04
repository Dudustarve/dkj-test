.option norvc
.global main
main:

# ==============================================================
# Load_branch_test: Load result consumed by branch comparison
#
# Core bug targets:
#   - Branch reads stale value instead of load result
#   - Load-use stall missing for branch operand
#   - Load → ALU → branch chain stall/forwarding error
#   - Load result as BOTH branch operands
#
# Strategy: Each sub-test loads a value, then immediately uses
#           it in a branch comparison. Poison paths detect failure.
# ==============================================================

# ---- Setup: store known values to DRAM ----
addi  x1, x0, 100            # x1 = 100
addi  x2, x0, 200            # x2 = 200
addi  x3, x0, 50             # x3 = 50
sw    x1, 0(x0)              # DRAM[0] = 100
sw    x2, 4(x0)              # DRAM[1] = 200
sw    x3, 8(x0)              # DRAM[2] = 50

# ---- Test 1: Load → immediate BEQ (rs1 from load) ----
lw    x4, 0(x0)              # x4 = 100 (from DRAM)
beq   x4, x1, t1_ok          # should be taken (100 == 100)
addi  x18, x0, -1            # POISON
sw    x18, 40(x0)            # POISON DRAM[10]

t1_ok:
addi  x5, x0, 1              # x5 = 1 (T1 target reached)

# ---- Test 2: Load → immediate BNE (rs2 from load) ----
lw    x6, 4(x0)              # x6 = 200
bne   x6, x1, t2_ok          # should be taken (200 != 100)
addi  x18, x0, -1            # POISON
sw    x18, 44(x0)            # POISON DRAM[11]

t2_ok:
addi  x7, x0, 2              # x7 = 2

# ---- Test 3: Load → immediate BLT (signed compare) ----
# Load 50, compare with 100: 50 < 100 → taken
lw    x8, 8(x0)              # x8 = 50
blt   x8, x1, t3_ok          # taken (50 < 100)
addi  x18, x0, -1            # POISON
sw    x18, 48(x0)            # POISON DRAM[12]

t3_ok:
addi  x9, x0, 3              # x9 = 3

# ---- Test 4: Load → immediate BGE (not taken, fall through) ----
# Load 50, compare 50 >= 100 → not taken
lw    x10, 8(x0)             # x10 = 50
bge   x10, x1, t4_poison     # NOT taken (50 < 100)
addi  x11, x0, 4             # x11 = 4 (correct fallthrough)
jal   x0, t4_done

t4_poison:
addi  x11, x0, -1            # POISON: should not reach here
sw    x11, 52(x0)            # POISON DRAM[13]

t4_done:

# ---- Test 5: Two loads → branch compares both ----
# Load x12=100 and x13=100 from same address → BEQ taken
lw    x12, 0(x0)             # x12 = 100
lw    x13, 0(x0)             # x13 = 100
beq   x12, x13, t5_ok        # taken (100 == 100)
addi  x18, x0, -1            # POISON

t5_ok:
addi  x14, x0, 5             # x14 = 5

# ---- Test 6: Load → ALU → branch chain ----
# Load 50, add 50 to get 100, then compare with 100
lw    x15, 8(x0)             # x15 = 50
addi  x15, x15, 50           # x15 = 100 (load-use + ALU)
beq   x15, x1, t6_ok         # taken (100 == 100)
addi  x18, x0, -1            # POISON

t6_ok:
addi  x16, x0, 6             # x16 = 6

# ---- Test 7: Load → 1-gap → branch ----
lw    x17, 4(x0)             # x17 = 200
addi  x19, x0, 0             # gap (independent)
beq   x17, x2, t7_ok         # taken (200 == 200)
addi  x18, x0, -1            # POISON

t7_ok:

# ---- Store results for DRAM checking ----
sw    x5, 12(x0)             # DRAM[3] = 1
sw    x7, 16(x0)             # DRAM[4] = 2
sw    x9, 20(x0)             # DRAM[5] = 3
fence
# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
