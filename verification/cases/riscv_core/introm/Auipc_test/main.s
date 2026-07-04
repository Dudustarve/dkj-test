.option norvc
.global main
main:

# ==============================================================
# Auipc_test: AUIPC PC-relative address verification
#
# Bug targets:
#   - AUIPC uses wrong PC (e.g. PC+4 instead of PC)
#   - AUIPC immediate shift incorrect
#   - AUIPC + ADDI address construction wrong
#   - AUIPC + JALR position-independent call broken
#
# Address layout: starts at 0x00, each instruction 4 bytes
# ==============================================================

# ---- Test 1: AUIPC at address 0x00 ----
auipc x1, 0                  # 0x00: x1 = 0x00000000

# ---- Test 2: AUIPC at address 0x04 ----
auipc x2, 0                  # 0x04: x2 = 0x00000004

# ---- Test 3: AUIPC with non-zero immediate ----
auipc x3, 1                  # 0x08: x3 = 0x08 + 0x1000 = 0x00001008

# ---- Test 4: PC difference = 4 (sequential verification) ----
sub   x4, x2, x1             # 0x0C: x4 = 4 (proves two AUIPCs at adjacent PCs)

# ---- Test 5: AUIPC + ADDI = full 32-bit address ----
auipc x5, 0                  # 0x10: x5 = 0x10
addi  x5, x5, 0x10           # 0x14: x5 = 0x20

# ---- Test 6: LUI vs AUIPC consistency ----
lui   x6, 0x00001            # 0x18: x6 = 0x00001000
auipc x7, 1                  # 0x1C: x7 = 0x1C + 0x1000 = 0x0000101C

# ---- Test 7: AUIPC with maximum immediate ----
auipc x8, 0xFFFFF            # 0x20: x8 = 0x20 + 0xFFFFF000 = 0xFFFFF020

# ---- Store results to DRAM for verification ----
sw    x1, 0(x0)              # 0x24: DRAM[0] = 0
sw    x2, 4(x0)              # 0x28: DRAM[1] = 4
sw    x4, 8(x0)              # 0x2C: DRAM[2] = 4

# ---- Test 8: AUIPC + JALR (position-independent jump) ----
auipc x9, 0                  # 0x30: x9 = 0x30
addi  x9, x9, 16             # 0x34: x9 = 0x40
jalr  x0, 0(x9)              # 0x38: jump to 0x40, rd=x0
addi  x19, x0, -1            # 0x3C: POISON

auipc_jalr_tgt:               # 0x40
addi  x10, x0, 1             # 0x40: x10 = 1 (reached via AUIPC + JALR)

# ---- Force dirty line sink to DRAM (write-back policy) ----
fence                        # ensure committed stores leave SB first
# DRAM[0..2] stores are in line 0x0~0x1f (set index 0), force eviction.
lw    x31, 0x080(x0)
lw    x31, 0x100(x0)
lw    x31, 0x180(x0)
lw    x31, 0x200(x0)
lw    x31, 0x280(x0)
lw    x31, 0x300(x0)

# ---- Completion ----
addi  x20, x0, 0x5A5         # 0x44

exit:
