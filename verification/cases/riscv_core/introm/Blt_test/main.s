
.option norvc
.global main
main:

# ==============================================================
# Blt_test: BLT taken + not-taken + negative number verification
#
# Test 1: BLT taken     (x1 < x3, both positive)
# Test 2: BLT not-taken (x1 == x2, not less)
# Test 3: BLT taken     (x4 < 0 < x1, signed negative)
# ==============================================================

# ---- Setup ----
lui   x1, 0x40              # x1 = 0x00040000 (positive)
lui   x2, 0x40              # x2 = 0x00040000 (positive, == x1)
lui   x3, 0x50              # x3 = 0x00050000 (positive, > x1)
addi  x4, x0, -1            # x4 = 0xFFFFFFFF (-1, negative)
addi  x10, x0, 0            # x10 = 0 (sentinel for poison1)
addi  x11, x0, 0            # x11 = 0 (sentinel for poison2)
addi  x12, x0, 0            # x12 = 0 (sentinel for poison3)

# ---- Test 1: BLT taken (x1 < x3) ----
blt   x1, x3, t1_land      # 0x40000 < 0x50000 → taken
addi  x10, x0, 0x7F         # POISON1: should NOT execute

t1_land:
addi  x5, x0, 1             # x5 = 1 (taken target reached)

# ---- Test 2: BLT not-taken (x1 == x2, not less) ----
blt   x1, x2, t2_skip      # 0x40000 < 0x40000 → not taken (equal)
addi  x6, x0, 2             # x6 = 2 (fall-through, SHOULD execute)
beq   x0, x0, t3_start     # jump over poison2

t2_skip:
addi  x11, x0, 0x7F         # POISON2: should NOT execute

# ---- Test 3: BLT taken with negative (x4=-1 < x1=0x40000) ----
t3_start:
blt   x4, x1, t3_land      # -1 < 0x40000 → taken (signed)
addi  x12, x0, 0x7F         # POISON3: should NOT execute

t3_land:
addi  x7, x0, 3             # x7 = 3 (negative BLT target reached)

# ---- Completion marker ----
addi  x20, x0, 0x5A5        # x20 = 0x5A5

exit:
