.option norvc
.global main
main:

# ==============================================================
# Fwd_alu_test: ALU-to-ALU forwarding path verification
#
# Tests EX→ID and MEM→ID forwarding for:
#   - Back-to-back dependent instructions
#   - 1-gap dependent instructions
#   - Long dependency chains
#   - Both operands from recent ALU
#   - ALU result → Store data/address
#   - ALU result → Branch condition
# ==============================================================

# ---- Test 1: EX→ID forwarding (back-to-back) ----
addi  x1, x0, 10             # x1 = 10
addi  x2, x1, 20             # x2 = 30 (x1 forwarded from EX)

# ---- Test 2: MEM→ID forwarding (1-gap) ----
addi  x3, x0, 7              # x3 = 7
addi  x19, x0, 0             # (independent, creates gap)
add   x4, x3, x3             # x4 = 14 (x3 forwarded from MEM)

# ---- Test 3: Long dependency chain (repeated EX→ID) ----
addi  x5, x0, 1              # x5 = 1
add   x6, x5, x5             # x6 = 2
add   x7, x6, x6             # x7 = 4
add   x8, x7, x7             # x8 = 8
add   x9, x8, x8             # x9 = 16

# ---- Test 4: Both operands from recent ALU ----
# When add x12 is in ID: x10 from MEM, x11 from EX
addi  x10, x0, 100           # x10 = 100
addi  x11, x0, 200           # x11 = 200
add   x12, x10, x11          # x12 = 300

# ---- Test 5: ALU result → Store data (EX→ID) ----
addi  x13, x0, 0x5A          # x13 = 0x5A
sw    x13, 0(x0)             # DRAM[0] = 0x5A (data forwarded from EX)

# ---- Test 6: ALU result → Store address ----
addi  x14, x0, 4             # x14 = 4
addi  x15, x0, 0x7B          # x15 = 0x7B
sw    x15, 0(x14)            # DRAM[1] = 0x7B (addr from x14)

# ---- Test 7: ALU result → Branch condition ----
# Both operands just computed: x16 from MEM, x17 from EX
addi  x16, x0, 42            # x16 = 42
addi  x17, x0, 42            # x17 = 42
beq   x16, x17, fwd_br_ok    # branch on forwarded values
addi  x18, x0, -1            # POISON

fwd_br_ok:

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
