.option norvc
.global main
main:

# ==============================================================
# Store_load_hazard_test: Store → Load same address hazards
#
# Core bug targets:
#   - SW then immediate LW same address → load reads old value
#   - SB then immediate LB same byte → load reads old byte
#   - SH then immediate LH same halfword → load reads old half
#   - SW then SB overwrite then LW → byte lane corrupted
#   - Multiple stores to same word, then LW verification
#
# In a simple 5-stage pipeline without store buffer bypass,
# the store must hit memory before the load can read it.
# If the pipeline does not stall or forward correctly, the
# load returns stale data.
# ==============================================================

# ---- Test 1: SW → immediate LW same address ----
addi  x1, x0, 0x123
sw    x1, 0(x0)              # DRAM[0] = 0x123
lw    x2, 0(x0)              # x2 should = 0x123

# ---- Test 2: SW → 1-gap → LW same address ----
addi  x3, x0, 0x456
sw    x3, 4(x0)              # DRAM[1] = 0x456
addi  x19, x0, 0             # gap
lw    x4, 4(x0)              # x4 should = 0x456

# ---- Test 3: SB → immediate LB same byte ----
addi  x5, x0, 0x7F           # 0x7F (positive in signed byte)
sb    x5, 8(x0)              # DRAM[2] byte0 = 0x7F
lb    x6, 8(x0)              # x6 should = 0x0000_007F (sign-ext)
lbu   x7, 8(x0)              # x7 should = 0x0000_007F (zero-ext)

# ---- Test 4: SH → immediate LH same halfword ----
lui   x8, 0xFFFFF            # x8 = 0xFFFFF000
addi  x8, x8, 0x123          # x8 = 0xFFFFF123, x8[15:0] = 0xF123
sh    x8, 12(x0)             # DRAM[3] half0 = 0xF123
lh    x9, 12(x0)             # x9 should = 0xFFFF_F123 (sign-ext)
lhu   x10, 12(x0)            # x10 should = 0x0000_F123 (zero-ext)

# ---- Test 5: SW then SB overwrite byte1, then LW ----
addi  x11, x0, 0             # clear
lui   x11, 0xABCDE           # x11 = 0xABCDE000
addi  x11, x11, 0x78         # x11 = 0xABCDE078
sw    x11, 16(x0)            # DRAM[4] = 0xABCDE078
addi  x12, x0, 0xFF          # x12[7:0] = 0xFF
sb    x12, 17(x0)            # DRAM[4] byte1 = 0xFF → 0xABCDFF78
lw    x13, 16(x0)            # x13 should = 0xABCDFF78

# ---- Test 6: SW then SH overwrite high half, then LW ----
sw    x11, 20(x0)            # DRAM[5] = 0xABCDE078
addi  x14, x0, 0x55
sh    x14, 22(x0)            # DRAM[5] half1 = 0x0055 → 0x0055E078
lw    x15, 20(x0)            # x15 should = 0x0055E078

# ---- Test 7: Two SWs to same address, load final value ----
addi  x16, x0, 111           # x16 = 111
addi  x17, x0, 222           # x17 = 222
sw    x16, 24(x0)            # DRAM[6] = 111
sw    x17, 24(x0)            # DRAM[6] = 222 (overwrite)
lw    x16, 24(x0)            # x16 should = 222

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
