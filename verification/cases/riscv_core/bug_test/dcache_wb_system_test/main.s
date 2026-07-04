.option norvc
.global main
main:

# ==============================================================
# dcache_wb_system_test: DCache write-back/write-allocate system test
#
# Bug targets:
#   - read miss/refill returns wrong requested word
#   - refill后同line读取不命中或数据错误
#   - write miss未触发write-allocate
#   - byte/halfword merge掩码错误
#   - dirty line在冲突后未正确写回DRAM
#   - clean line冲突替换后错误污染DRAM
#
# Address policy:
#   - Data region starts from 0x400 to avoid low-address interference.
#   - Conflict addresses are selected to map to the same cache set.
# ==============================================================

# ---- Test 1: cold read miss returns requested word ----
lw    x1, 0x40C(x0)          # EXP: 0xA1B2C3D4

# ---- Test 2: same-line different word after refill ----
lw    x2, 0x418(x0)          # EXP: 0x13579BDF

# ---- Test 3: write miss + write-allocate + immediate readback ----
lui   x3, 0x12345
addi  x3, x3, 0x678          # x3 = 0x12345678
sw    x3, 0x480(x0)
lw    x4, 0x480(x0)          # EXP: 0x12345678

# ---- Test 4: byte-store merge on hit ----
lw    x5, 0x500(x0)          # EXP before merge: 0x11223344
addi  x6, x0, 0x0AA          # x6[7:0] = 0xAA
sb    x6, 0x501(x0)
lw    x7, 0x500(x0)          # EXP after merge: 0x1122AA44

# ---- Test 5: halfword-store miss + write-allocate + merge ----
lui   x8, 0x1
addi  x8, x8, 0x234          # x8 = 0x00001234
sh    x8, 0x582(x0)
lw    x9, 0x580(x0)          # EXP: 0x12347788

# ---- Test 6: dirty line must finally write back to DRAM ----
lui   x10, 0x11112
addi  x10, x10, 0x222        # x10 = 0x11112222
lui   x11, 0x33334
addi  x11, x11, 0x444        # x11 = 0x33334444
sw    x10, 0x600(x0)
sw    x11, 0x604(x0)

# Keep current micro-architecture ordering: wait store buffer empty.
fence

# Build base 0x800 for large conflict addresses (avoid immediate range limit).
lui   x21, 0x1
addi  x21, x21, -2048        # x21 = 0x00000800

# >=8 same-set conflict loads to force eviction/writeback eventually.
lw    x31, -256(x21)         # 0x700
lw    x31, -128(x21)         # 0x780
lw    x31,    0(x21)         # 0x800
lw    x31,  128(x21)         # 0x880
lw    x31,  256(x21)         # 0x900
lw    x31,  384(x21)         # 0x980
lw    x31,  512(x21)         # 0xA00
lw    x31,  640(x21)         # 0xA80

# ---- Test 7: clean line conflict eviction must not pollute DRAM ----
lw    x13, -384(x21)         # 0x680, EXP: 0xDEADBEEF

# Another same-set conflict round with disjoint tags.
lw    x31,  768(x21)         # 0xB00
lw    x31,  896(x21)         # 0xB80
lw    x31, 1024(x21)         # 0xC00
lw    x31, 1152(x21)         # 0xC80
lw    x31, 1280(x21)         # 0xD00
lw    x31, 1408(x21)         # 0xD80
lw    x31, 1536(x21)         # 0xE00
lw    x31, 1664(x21)         # 0xE80

# ---- Completion marker ----
addi  x20, x0, 0x5A5

exit:
