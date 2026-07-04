.option norvc

# ==============================================================
# S_test: SW / SB / SH store verification
#
# Strategy:
#   1. Prepare a known data value in x5
#   2. SW x5 to 6 consecutive words
#   3. SB x5 to byte offsets 0,1,2,3 (one per word)
#   4. SH x5 to halfword offsets 0 and 2
#   5. Verify final DRAM state in user.sv
# ==============================================================

# ---- Data register setup ----
lui   x1, 0xfffff          # x1 = 0xFFFFF000
addi  x2, x0, 0xff         # x2 = 0x000000FF
slli  x3, x2, 4            # x3 = 0x00000FF0
addi  x3, x3, 0xf          # x3 = 0x00000FFF
add   x4, x3, x1           # x4 = 0xFFFFFFFF
auipc x5, 0xfff            # x5 = PC(0x14) + 0x00FFF000 = 0x00FFF014

# ---- SW: initialize 6 DRAM words to 0x00FFF014 ----
sw x5, 0x0(x0)             # DRAM[0] = 0x00FFF014
sw x5, 0x4(x0)             # DRAM[1] = 0x00FFF014
sw x5, 0x8(x0)             # DRAM[2] = 0x00FFF014
sw x5, 0xC(x0)             # DRAM[3] = 0x00FFF014
sw x5, 0x10(x0)            # DRAM[4] = 0x00FFF014
sw x5, 0x14(x0)            # DRAM[5] = 0x00FFF014

# ---- SB: partial byte writes (x5[7:0] = 0x14) ----
sb x5, 0x0(x0)             # DRAM[0] byte0 <- 0x14 => 0x00FFF014 (unchanged)
sb x5, 0x5(x0)             # DRAM[1] byte1 <- 0x14 => 0x00FF1414
sb x5, 0xA(x0)             # DRAM[2] byte2 <- 0x14 => 0x0014F014
sb x5, 0xF(x0)             # DRAM[3] byte3 <- 0x14 => 0x14FFF014

# ---- SH: partial halfword writes (x5[15:0] = 0xF014) ----
sh x5, 0x10(x0)            # DRAM[4] half0 <- 0xF014 => 0x00FFF014 (unchanged)
sh x5, 0x16(x0)            # DRAM[5] half1 <- 0xF014 => 0xF014F014

# ---- Force dirty line sink to DRAM (write-back policy) ----
fence                       # ensure committed stores leave SB first
# Same-set conflict accesses: target line is in set index 0.
lw x31, 0x080(x0)
lw x31, 0x100(x0)
lw x31, 0x180(x0)
lw x31, 0x200(x0)
lw x31, 0x280(x0)
lw x31, 0x300(x0)

# ---- Completion marker ----
addi x20, x0, 0x5A5        # x20 = 0x5A5

