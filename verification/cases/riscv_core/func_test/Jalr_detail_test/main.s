.option norvc
.global main
main:

# ==============================================================
# Jalr_detail_test: JALR advanced verification
#
# Tests:
#   1. JALR target bit0 clearing (odd target → bit0 forced to 0)
#   2. JALR base from immediately prior ALU (EX→ID forwarding)
#   3. JALR with negative immediate
#
# Address layout (each instruction = 4 bytes, start at 0x00):
#   0x00-0x14: Test 1
#   0x18-0x28: Test 2
#   0x2C-0x3C: Test 3
#   0x40:      Completion marker
# ==============================================================

# ---- Test 1: JALR target bit0 clearing ----
# Target = (x1 + 0) & ~1 = 0x15 & ~1 = 0x14
auipc x1, 0                  # 0x00: x1 = 0
addi  x1, x1, 21             # 0x04: x1 = 21 = 0x15 (odd!)
jalr  x2, 0(x1)              # 0x08: x2 = 0x0C (link), target = 0x14
addi  x10, x0, -1            # 0x0C: POISON
addi  x10, x0, -1            # 0x10: POISON

jalr_bit0_tgt:                # 0x14
addi  x3, x0, 1              # 0x14: x3 = 1 (test 1 landed)

# ---- Test 2: JALR base from prior ALU (forwarding test) ----
auipc x4, 0                  # 0x18: x4 = 0x18
addi  x4, x4, 16             # 0x1C: x4 = 0x28 (forwarded to JALR below)
jalr  x5, 0(x4)              # 0x20: x5 = 0x24 (link), target = 0x28
addi  x11, x0, -1            # 0x24: POISON

jalr_fwd_tgt:                 # 0x28
addi  x6, x0, 2              # 0x28: x6 = 2 (test 2 landed)

# ---- Test 3: JALR with negative immediate ----
auipc x7, 0                  # 0x2C: x7 = 0x2C
addi  x7, x7, 24             # 0x30: x7 = 0x44
jalr  x8, -8(x7)             # 0x34: x8 = 0x38 (link), target = 0x3C
addi  x12, x0, -1            # 0x38: POISON

jalr_neg_tgt:                 # 0x3C
addi  x9, x0, 3              # 0x3C: x9 = 3 (test 3 landed)

# ---- Completion ----
addi  x20, x0, 0x5A5         # 0x40

exit:
