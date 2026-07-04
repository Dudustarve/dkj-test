.option norvc

# ==============================================================
# Load_test: comprehensive SW/SB/SH + LW/LH/LB/LHU/LBU test
# ==============================================================

# ----- Setup registers -----
lui   x1, 0xfffff          # x1 = 0xFFFFF000
addi  x2, x0, 0xff         # x2 = 0x000000FF
slli  x3, x2, 4            # x3 = 0x00000FF0
addi  x3, x3, 0xf          # x3 = 0x00000FFF
add   x4, x3, x1           # x4 = 0xFFFFFFFF
auipc x5, 0xfff            # x5 = PC(0x14) + 0x00FFF000 = 0x00FFF014

# ----- Store words (initialize 5 DRAM words) -----
sw x5, 0x0(x0)             # DRAM[0] = 0x00FFF014
sw x5, 0x4(x0)             # DRAM[1] = 0x00FFF014
sw x5, 0x8(x0)             # DRAM[2] = 0x00FFF014
sw x5, 0xC(x0)             # DRAM[3] = 0x00FFF014
sw x5, 0x10(x0)            # DRAM[4] = 0x00FFF014

# ----- Store bytes (partial write) -----
sb x5, 0x1(x0)             # DRAM[0] byte1 <- 0x14 => 0x00FF1414
sb x5, 0x6(x0)             # DRAM[1] byte2 <- 0x14 => 0x0014F014
sb x5, 0xB(x0)             # DRAM[2] byte3 <- 0x14 => 0x14FFF014

# ----- Store halfwords (partial write) -----
sh x5, 0xC(x0)             # DRAM[3] half0 <- 0xF014 => 0x00FFF014 (unchanged)
sh x5, 0x12(x0)            # DRAM[4] half1 <- 0xF014 => 0xF014F014

# ============================================================
# Load tests — original (addr[1:0] = 00 and 10)
# ============================================================
lw   x6,  0x0(x0)          # x6  = 0x00FF1414  (LW)
lh   x7,  0x4(x0)          # x7  = 0xFFFFF014  (LH  low half, sign-ext)
lb   x8,  0x2(x0)          # x8  = 0xFFFFFFFF  (LB  byte2, sign-ext 0xFF)
lhu  x9,  0x4(x0)          # x9  = 0x0000F014  (LHU low half, zero-ext)
lbu  x10, 0x2(x0)          # x10 = 0x000000FF  (LBU byte2, zero-ext)

# ============================================================
# Load tests — additional coverage for all byte/half alignments
# ============================================================
# LH / LHU high halfword (addr[1:0]=10) — KEY: tests sign-ext bug fix
lh   x11, 0x12(x0)         # x11 = 0xFFFFF014  (DRAM[4][31:16]=0xF014, sign-ext)
lhu  x12, 0x12(x0)         # x12 = 0x0000F014  (DRAM[4][31:16]=0xF014, zero-ext)

# LB / LBU byte offset 1
lb   x13, 0x9(x0)          # x13 = 0xFFFFFFF0  (DRAM[2] byte1=0xF0, sign-ext)
lbu  x14, 0x9(x0)          # x14 = 0x000000F0  (DRAM[2] byte1=0xF0, zero-ext)

# LB byte offset 3
lb   x15, 0xB(x0)          # x15 = 0x00000014  (DRAM[2] byte3=0x14, sign-ext)

# LBU byte offset 0
lbu  x16, 0x4(x0)          # x16 = 0x00000014  (DRAM[1] byte0=0x14, zero-ext)

# LH high halfword with positive sign bit
lh   x17, 0xA(x0)          # x17 = 0x000014FF  (DRAM[2][31:16]=0x14FF, sign-ext)

# ----- Force dirty line sink to DRAM (write-back policy) -----
fence                       # ensure committed stores leave SB first
# Same-set conflict accesses: 0x0/0x4/... line uses set index 0.
# Addresses spaced by 0x80 keep set index but change tag.
lw   x31, 0x080(x0)
lw   x31, 0x100(x0)
lw   x31, 0x180(x0)
lw   x31, 0x200(x0)
lw   x31, 0x280(x0)
lw   x31, 0x300(x0)

# ----- Completion marker -----
addi x20, x0, 0x5A5        # x20 = 0x000005A5 (signals all done)

