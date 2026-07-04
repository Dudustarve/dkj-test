.option norvc
.global main
main:

# ==============================================================
# Fwd_store_addr_test: ALU result forwarded to store address
#
# Core bug targets:
#   - ALU → immediate SW (EX forwarding to store addr base)
#   - ALU → immediate SB (EX forwarding + byte lane select)
#   - ALU → immediate SH (EX forwarding + half lane select)
#   - Load → store address (load-use for address)
#   - ALU computes offset, forwarded to SW/SB/SH
#
# If the store address is computed from a stale value (forwarding
# missing), the store writes to the wrong memory location.
# ==============================================================

# ---- Test 1: ALU → SW address (EX forwarding) ----
addi  x1, x0, 0              # x1 = 0 (addr for DRAM[0])
addi  x2, x0, 0x11           # x2 = 0x11 (data)
addi  x1, x0, 0              # x1 = 0 (re-written, but same value)
sw    x2, 0(x1)              # DRAM[0] = 0x11 (addr from x1, EX fwd)

# ---- Test 2: ALU → SW with computed address ----
addi  x3, x0, 4              # x3 = 4 (addr for DRAM[1])
addi  x4, x0, 0x22           # x4 = 0x22
sw    x4, 0(x3)              # DRAM[1] = 0x22 (addr from x3)

# ---- Test 3: ALU chain → SW address ----
addi  x5, x0, 2              # x5 = 2
add   x5, x5, x5             # x5 = 4
add   x5, x5, x5             # x5 = 8 (addr for DRAM[2])
addi  x6, x0, 0x33           # x6 = 0x33
sw    x6, 0(x5)              # DRAM[2] = 0x33 (addr from chain)

# ---- Test 4: ALU → SB address (byte lane controlled by addr) ----
addi  x7, x0, 12             # x7 = 12 (byte addr for DRAM[3] byte0)
sw    x0, 12(x0)             # clear DRAM[3] = 0
addi  x8, x0, 0xAB           # x8[7:0] = 0xAB
sb    x8, 0(x7)              # DRAM[3] byte0 = 0xAB (addr from x7)
# Now SB to byte2 of same word
addi  x9, x0, 14             # x9 = 14 (byte addr = DRAM[3] byte2)
addi  x10, x0, 0xCD          # x10[7:0] = 0xCD
sb    x10, 0(x9)             # DRAM[3] byte2 = 0xCD
# DRAM[3] should = 0x00CD00AB

# ---- Test 5: ALU → SH address ----
sw    x0, 16(x0)             # clear DRAM[4] = 0
addi  x11, x0, 16            # x11 = 16 (byte addr = DRAM[4] half0)
addi  x12, x0, 0x5678        # sign-ext: x12 = 0x00005678
# Actually 0x5678 > 0x7FF, let's use a value that fits 12-bit
addi  x12, x0, 0x678         # x12 = 0x678
sh    x12, 0(x11)            # DRAM[4] half0 = 0x0678
addi  x13, x0, 18            # x13 = 18 (byte addr = DRAM[4] half1)
addi  x14, x0, 0x12          # x14 = 0x12 (x14[15:0] = 0x0012)
sh    x14, 0(x13)            # DRAM[4] half1 = 0x0012
# DRAM[4] should = 0x00120678

# ---- Test 6: Load → store address (load-use for addr) ----
addi  x15, x0, 20            # addr 20 → DRAM[5]
sw    x15, 24(x0)            # DRAM[6] = 20 (store the address itself)
lw    x16, 24(x0)            # x16 = 20 (load the address)
addi  x17, x0, 0x55          # x17 = 0x55
sw    x17, 0(x16)            # DRAM[5] = 0x55 (store addr from load)

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
