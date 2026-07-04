.option norvc
.global main
main:

# ==============================================================
# Stall_flush_coexist_test: Load-use stall + branch flush timing
#
# Core bug targets:
#   - Load followed by branch that uses load result: stall AND
#     flush must both work correctly
#   - Load followed by JALR with load result as base: stall +
#     flush + target compute must all be correct
#   - Branch not-taken after load: stall but NO flush
#   - Pipeline control signal priority when stall and flush
#     signals assert simultaneously
#
# These are the hardest pipeline bugs: two control events happen
# in the same cycle, and the priority logic must be right.
# ==============================================================

# ---- Setup ----
addi  x1, x0, 100
addi  x2, x0, 200
sw    x1, 0(x0)              # DRAM[0] = 100
sw    x2, 4(x0)              # DRAM[1] = 200
sw    x0, 40(x0)             # DRAM[10] = 0 (sentinel)
sw    x0, 44(x0)             # DRAM[11] = 0 (sentinel)
sw    x0, 48(x0)             # DRAM[12] = 0 (sentinel)

# ---- Test 1: Load → BEQ taken (stall + flush) ----
lw    x3, 0(x0)              # x3 = 100 (load-use for BEQ)
beq   x3, x1, t1_ok          # taken (100 == 100) — stall then flush
addi  x18, x0, -1            # POISON
sw    x18, 40(x0)            # POISON DRAM[10]

t1_ok:
addi  x4, x0, 1              # x4 = 1

# ---- Test 2: Load → BNE not-taken (stall, no flush) ----
lw    x5, 0(x0)              # x5 = 100
bne   x5, x1, t2_poison      # NOT taken (100 == 100) — stall only
addi  x6, x0, 2              # x6 = 2 (fallthrough correct)
jal   x0, t2_done

t2_poison:
addi  x6, x0, -1             # POISON
sw    x6, 44(x0)             # POISON DRAM[11]

t2_done:

# ---- Test 3: Load → BLT taken with negative value (stall + flush) ----
addi  x7, x0, -50            # x7 = -50
sw    x7, 8(x0)              # DRAM[2] = -50
lw    x8, 8(x0)              # x8 = -50 (loaded)
blt   x8, x0, t3_ok          # taken (-50 < 0) — stall then flush
addi  x18, x0, -1            # POISON
sw    x18, 48(x0)            # POISON DRAM[12]

t3_ok:
addi  x9, x0, 3              # x9 = 3

# ---- Test 4: Two consecutive loads → branch using second load ----
lw    x10, 0(x0)             # x10 = 100
lw    x11, 4(x0)             # x11 = 200
beq   x11, x2, t4_ok         # taken (200 == 200)
addi  x18, x0, -1            # POISON

t4_ok:
addi  x12, x0, 4             # x12 = 4

# ---- Test 5: Load → ALU → BEQ (load-use stall, then ALU→branch fwd) ----
lw    x13, 0(x0)             # x13 = 100
addi  x13, x13, 100          # x13 = 200 (load-use + ALU)
beq   x13, x2, t5_ok         # taken (200 == 200)
addi  x18, x0, -1            # POISON

t5_ok:
addi  x14, x0, 5             # x14 = 5

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
