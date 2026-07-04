.option norvc
.global main
main:

# ==============================================================
# Byte_interleave_test: Interleaved byte/half writes to same word
#
# Core bug targets:
#   - SB to different byte offsets within same word → LW inconsistent
#   - SH to different half offsets within same word → LW inconsistent
#   - SB/SH byte lane mask wrong → adjacent bytes corrupted
#   - LB/LBU/LH/LHU after interleaved writes → wrong sign extension
#
# Strategy:
#   - Build a known word pattern by writing individual bytes
#   - Then verify with LW, LB, LBU, LH, LHU
# ==============================================================

# ---- Test 1: Build word from 4 individual SB writes ----
# Target: DRAM[0] = 0xDEADBEEF
# byte0=0xEF, byte1=0xBE, byte2=0xAD, byte3=0xDE
addi  x1, x0, 0              # clear DRAM[0] first
sw    x1, 0(x0)              # DRAM[0] = 0x00000000

lui   x2, 0xFFFFF            # x2 = 0xFFFFF000
addi  x2, x2, 0x0EF          # x2[7:0] = 0xEF (actually 0xFFFFFeEF)
# Simpler: just use small values
addi  x2, x0, -17            # x2 = 0xFFFFFFEF, x2[7:0] = 0xEF
sb    x2, 0(x0)              # DRAM[0] byte0 = 0xEF

addi  x3, x0, -66            # x3 = 0xFFFFFFBE, x3[7:0] = 0xBE
sb    x3, 1(x0)              # DRAM[0] byte1 = 0xBE

addi  x4, x0, -83            # x4 = 0xFFFFFFAD, x4[7:0] = 0xAD
sb    x4, 2(x0)              # DRAM[0] byte2 = 0xAD

addi  x5, x0, -34            # x5 = 0xFFFFFFDE, x5[7:0] = 0xDE
sb    x5, 3(x0)              # DRAM[0] byte3 = 0xDE
# DRAM[0] should now be 0xDEADBEEF

# Verify with LW
lw    x6, 0(x0)              # x6 should = 0xDEADBEEF

# Verify individual bytes
lb    x7,  0(x0)             # x7  = sign_ext(0xEF) = 0xFFFFFFEF
lbu   x8,  0(x0)             # x8  = 0x000000EF
lb    x9,  1(x0)             # x9  = sign_ext(0xBE) = 0xFFFFFFBE
lbu   x10, 1(x0)             # x10 = 0x000000BE
lb    x11, 2(x0)             # x11 = sign_ext(0xAD) = 0xFFFFFFAD
lbu   x12, 2(x0)             # x12 = 0x000000AD
lb    x13, 3(x0)             # x13 = sign_ext(0xDE) = 0xFFFFFFDE
lbu   x14, 3(x0)             # x14 = 0x000000DE

# ---- Test 2: Build word from 2 SH writes ----
# Target: DRAM[1] = 0x1234_5678
sw    x1, 4(x0)              # DRAM[1] = 0 (clear)

lui   x15, 0x00005           # x15 = 0x00005000
addi  x15, x15, 0x678        # x15 = 0x00005678, x15[15:0] = 0x5678
sh    x15, 4(x0)             # DRAM[1] half0 = 0x5678

addi  x16, x0, 0x234         # x16 = 0x234, x16[15:0] = 0x0234
# We need 0x1234 → use LUI + ADDI
lui   x16, 0x00001           # x16 = 0x1000
addi  x16, x16, 0x234        # x16 = 0x1234
sh    x16, 6(x0)             # DRAM[1] half1 = 0x1234
# DRAM[1] should now be 0x12345678

lw    x17, 4(x0)             # x17 should = 0x12345678

# Verify halves
lh    x15, 4(x0)             # x15 = sign_ext(0x5678) = 0x00005678
lhu   x16, 6(x0)             # x16 = 0x00001234

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
