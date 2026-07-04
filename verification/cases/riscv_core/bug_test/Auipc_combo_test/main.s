.option norvc
.global main
main:

# ==============================================================
# Auipc_combo_test: AUIPC + PC-relative address combinations
#
# Core bug targets:
#   - AUIPC uses wrong PC (off by 4 or using next PC)
#   - AUIPC + ADDI for full 32-bit address computation
#   - AUIPC → store address (PC-relative data access)
#   - AUIPC → JALR (PC-relative call)
#   - AUIPC result forwarded to next instruction
#   - Multiple AUIPCs in sequence (PC tracking)
# ==============================================================

# ---- Test 1: AUIPC captures correct PC ----
# At address 0x00: first instruction
auipc x1, 0                  # x1 = PC = 0x00
addi  x2, x0, 0              # x2 = 0 (expected PC of auipc above)
# x1 should equal 0

# ---- Test 2: AUIPC at a known offset ----
# This is the 3rd instruction (at addr 0x08)
auipc x3, 0                  # x3 = 0x08
addi  x4, x0, 8              # x4 = 8 (expected)

# ---- Test 3: AUIPC + ADDI for 32-bit address ----
# Compute addr = PC + 0x1000 (4096)
auipc x5, 1                  # x5 = PC(0x10) + 0x1000 = 0x1010
addi  x5, x5, 0              # x5 = 0x1010 (no extra offset)

# ---- Test 4: AUIPC forwarded to immediate ALU consumer ----
auipc x6, 0                  # x6 = PC(0x18) = 0x18
addi  x7, x6, 4              # x7 = 0x18 + 4 = 0x1C (EX forwarding)

# ---- Test 5: AUIPC forwarded to store address ----
# Store x8 to address computed via AUIPC
# We use DRAM address 0: store data using AUIPC-computed base
addi  x8, x0, 0x77           # x8 = 0x77
auipc x9, 0                  # x9 = PC(0x24) = 0x24
# We want to store to DRAM[0] = addr 0
# Can't easily use AUIPC for DRAM addr directly; test forwarding path instead
# Just verify x9 is forwarded correctly
addi  x10, x9, 0             # x10 = x9 = 0x24 (verify forwarding)

# ---- Test 6: Two consecutive AUIPCs ----
auipc x11, 0                 # x11 = PC(0x30) = 0x30
auipc x12, 0                 # x12 = PC(0x34) = 0x34
sub   x13, x12, x11          # x13 = 4 (difference should always be 4)

# ---- Test 7: AUIPC → JALR (PC-relative call) ----
auipc x14, 0                 # x14 = PC(0x3C) = 0x3C
addi  x14, x14, 20           # x14 = 0x3C + 20 = 0x50 → target of t7_target
jalr  x15, 0(x14)            # x15 = link = 0x48, target = 0x50
addi  x18, x0, -1            # POISON (0x48)
addi  x18, x0, -1            # POISON (0x4C)

t7_target:                    # aligned to 0x50
addi  x16, x0, 7             # x16 = 7 (T7 landed)

# ---- Store results for checking ----
sw    x1, 0(x0)              # DRAM[0] = x1
sw    x3, 4(x0)              # DRAM[1] = x3
sw    x13, 8(x0)             # DRAM[2] = x13 (should be 4)
fence
# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
