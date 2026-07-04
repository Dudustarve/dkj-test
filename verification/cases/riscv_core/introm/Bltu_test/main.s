
.option norvc
.global main
main:

# ==============================================================
# Bltu_test: BLTU taken + not-taken + unsigned semantics
#
# Test 1: BLTU taken      (x1=0x40000 <u x3=0x50000)
# Test 2: BLTU not-taken  (x1=0x40000 ==  x2=0x40000, not less)
# Test 3: BLTU not-taken  (x4=0xFFFFFFFF >u x1=0x40000)
#          KEY: BLT would say -1 < 0x40000 (taken),
#               BLTU must say 0xFFFFFFFF > 0x40000 (not taken)
# ==============================================================

# ---- Setup ----
lui   x1, 0x40              # x1 = 0x00040000
lui   x2, 0x40              # x2 = 0x00040000
lui   x3, 0x50              # x3 = 0x00050000
addi  x4, x0, -1            # x4 = 0xFFFFFFFF (unsigned max)
addi  x10, x0, 0            # x10 = 0 (sentinel for poison1)
addi  x11, x0, 0            # x11 = 0 (sentinel for poison2)
addi  x12, x0, 0            # x12 = 0 (sentinel for poison3)

# ---- Test 1: BLTU taken (x1 <u x3) ----
bltu  x1, x3, t1_land      # 0x40000 <u 0x50000 → taken
addi  x10, x0, 0x7F         # POISON1: should NOT execute

t1_land:
addi  x5, x0, 1             # x5 = 1 (taken target)

# ---- Test 2: BLTU not-taken (x1 == x2) ----
bltu  x1, x2, t2_skip      # 0x40000 <u 0x40000 → not taken
addi  x6, x0, 2             # x6 = 2 (fall-through, SHOULD execute)
beq   x0, x0, t3_start     # jump over poison2

t2_skip:
addi  x11, x0, 0x7F         # POISON2: should NOT execute

# ---- Test 3: BLTU not-taken (x4=0xFFFFFFFF >u x1=0x40000) ----
# This is the KEY test: unsigned 0xFFFFFFFF is NOT less than 0x40000
t3_start:
bltu  x4, x1, t3_skip      # 0xFFFFFFFF <u 0x40000 → NOT taken
addi  x7, x0, 3             # x7 = 3 (fall-through, SHOULD execute)
beq   x0, x0, done         # jump over poison3

t3_skip:
addi  x12, x0, 0x7F         # POISON3: should NOT execute

done:
addi  x20, x0, 0x5A5        # x20 = 0x5A5 (completion marker)

exit:
