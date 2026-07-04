.option norvc
.global main
main:

# ==============================================================
# Bgeu_test: BGEU (unsigned >=) branch verification
#
# Key: 0xFFFFFFFF is the LARGEST unsigned value.
#      Contrast with BGE where 0xFFFFFFFF = -1 (smallest).
# ==============================================================

# ---- Setup ----
addi  x1, x0, 5              # x1 = 5
addi  x2, x0, 5              # x2 = 5
addi  x3, x0, -1             # x3 = 0xFFFFFFFF (max unsigned)
addi  x4, x0, 1              # x4 = 1

# ---- Test 1: BGEU taken (equal: 5 >= 5) ----
bgeu  x1, x2, bgeu_t1
addi  x10, x0, -1            # POISON

bgeu_t1:
addi  x5, x0, 1

# ---- Test 2: BGEU taken (0xFFFFFFFF >= 5 unsigned) ----
bgeu  x3, x1, bgeu_t2
addi  x11, x0, -1            # POISON

bgeu_t2:
addi  x6, x0, 2

# ---- Test 3: BGEU not-taken (1 < 5 unsigned) ----
bgeu  x4, x1, bgeu_t3_poison
addi  x7, x0, 3              # fall-through
jal   x0, bgeu_t3_done

bgeu_t3_poison:
addi  x7, x0, -1             # POISON

bgeu_t3_done:

# ---- Test 4: BGEU not-taken (0 < 1 unsigned) ----
bgeu  x0, x4, bgeu_t4_poison
addi  x8, x0, 4              # fall-through
jal   x0, bgeu_t4_done

bgeu_t4_poison:
addi  x8, x0, -1             # POISON

bgeu_t4_done:

# ---- Test 5: BGEU taken (0 >= 0) ----
bgeu  x0, x0, bgeu_t5
addi  x12, x0, -1            # POISON

bgeu_t5:
addi  x9, x0, 5

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
