.option norvc
.global main
main:

# ==============================================================
# Bge_test: BGE (signed >=) branch verification
#
# Tests:
#   1. BGE taken  (equal)
#   2. BGE taken  (greater)
#   3. BGE not-taken (less), with poison path
#   4. BGE taken  (positive >= negative, signed)
#   5. BGE not-taken (negative >= positive), with poison path
# ==============================================================

# ---- Setup ----
addi  x1, x0, 5              # x1 = 5
addi  x2, x0, 5              # x2 = 5
addi  x3, x0, 10             # x3 = 10
addi  x4, x0, -3             # x4 = 0xFFFFFFFD (-3)

# ---- Test 1: BGE taken (equal: 5 >= 5) ----
bge   x1, x2, bge_t1
addi  x10, x0, -1            # POISON

bge_t1:
addi  x5, x0, 1              # x5 = 1 (reached)

# ---- Test 2: BGE taken (greater: 10 >= 5) ----
bge   x3, x1, bge_t2
addi  x11, x0, -1            # POISON

bge_t2:
addi  x6, x0, 2              # x6 = 2 (reached)

# ---- Test 3: BGE not-taken (5 < 10, fall through) ----
bge   x1, x3, bge_t3_poison  # 5 >= 10? NO
addi  x7, x0, 3              # x7 = 3 (fall-through, SHOULD execute)
jal   x0, bge_t3_done        # skip poison

bge_t3_poison:
addi  x7, x0, -1             # POISON (would corrupt x7)

bge_t3_done:

# ---- Test 4: BGE taken (positive >= negative: 5 >= -3) ----
bge   x1, x4, bge_t4
addi  x12, x0, -1            # POISON

bge_t4:
addi  x8, x0, 4              # x8 = 4 (reached)

# ---- Test 5: BGE not-taken (negative < positive: -3 >= 5? NO) ----
bge   x4, x1, bge_t5_poison
addi  x9, x0, 5              # x9 = 5 (fall-through)
jal   x0, bge_t5_done

bge_t5_poison:
addi  x9, x0, -1             # POISON

bge_t5_done:

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
