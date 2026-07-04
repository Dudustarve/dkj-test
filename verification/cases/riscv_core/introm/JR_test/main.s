
.option norvc
.global main
main:

# ==============================================================
# JR_test: JALR (jump-and-link register) verification
#
# Test strategy:
#   1. Initialize data registers and store to DRAM
#   2. JALR jumps forward, skipping two "poison" SW instructions
#   3. SB instructions partially modify DRAM at the landing point
#   4. Verify: ra link address, DRAM not corrupted by poison,
#             final DRAM reflects only SB modifications
# ==============================================================

# ---- Data register setup ----
lui   x6, 0x1234           # x6 = 0x01234000
auipc x7, 0x8765           # x7 = 0x04 + 0x08765000 = 0x08765004
addi  x8, x0, -1           # x8 = 0xFFFFFFFF (poison value)

# ---- Store initial values to DRAM ----
sw    x6, 0x0(x0)          # DRAM[0] = 0x01234000
sw    x7, 0x4(x0)          # DRAM[1] = 0x08765004

# ---- JALR: jump forward, skip poison writes ----
# x1 = 0, JALR target = (0 + 0x24) & ~1 = 0x24 = skip_target
# ra(x1) = PC + 4 = 0x18 + 4 = 0x1C
addi  x1, x0, 0            # x1 = 0  (explicit base register init)
jalr  ra, 0x24(x1)         # ra(x1) = 0x1C, jump to 0x24

# ---- Poison zone: these must NOT execute ----
sw    x8, 0x0(x0)          # would write 0xFFFFFFFF to DRAM[0]
sw    x8, 0x4(x0)          # would write 0xFFFFFFFF to DRAM[1]

skip_target:
# ---- JALR landed here: partial byte writes ----
sb    x6, 0x2(x0)          # DRAM[0] byte2 <- 0x00 => 0x01004000
sb    x7, 0x7(x0)          # DRAM[1] byte3 <- 0x04 => 0x04765004

# ---- Force dirty line write-back to DRAM ----
# Step 1: ensure committed stores leave SB and reach dcache
fence                       # wait SB empty on this micro-architecture

# Step 2: create same-set conflicts to evict dirty line at addr 0x0/0x4
# DCache here is 4-way, 4 sets, line size 32B.
# Addresses separated by 0x80 map to same set with different tag.
lw    x11, 0x080(x0)
lw    x12, 0x100(x0)
lw    x13, 0x180(x0)
lw    x14, 0x200(x0)
lw    x15, 0x280(x0)
lw    x16, 0x300(x0)

# ---- Completion marker ----
addi  x20, x0, 0x5A5       # x20 = 0x5A5 (signals test complete)

exit:
