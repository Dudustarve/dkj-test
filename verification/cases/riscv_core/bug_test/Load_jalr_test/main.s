.option norvc
.global main
main:

# ==============================================================
# Load_jalr_test: Load result as JALR base address
#
# Core bug targets:
#   - Load-use stall missing for JALR base register
#   - JALR target computed from stale (not-yet-loaded) value
#   - Load → JALR with bit0 clearing
#   - Load → ALU → JALR chain
#   - Link address (PC+4) correctness after stall
#
# Strategy: Store target addresses to DRAM, load them back,
#           then use as JALR base. Poison paths detect wrong target.
# ==============================================================

# ---- Store target addresses to DRAM ----
# We need to know the PC offsets. We'll use AUIPC to get base PC,
# then compute target addresses and store them.

# T1 target will be at t1_ok label
# Since we can't easily predict label addresses in this style,
# we use AUIPC-relative addressing stored to DRAM

# ---- Test 1: Load → immediate JALR ----
# Store the target address for T1 into DRAM[0]
auipc x1, 0                  # x1 = PC_of_this_insn (0x00)
addi  x1, x1, 36             # x1 = addr of t1_ok (0x00 + 36 = 0x24)
sw    x1, 0(x0)              # DRAM[0] = target addr for T1

# Now load it back and use as JALR base
lw    x2, 0(x0)              # x2 = target addr (load-use for JALR)
jalr  x3, 0(x2)              # x3 = link = PC+4, target = x2
addi  x18, x0, -1            # POISON
sw    x18, 40(x0)            # POISON DRAM[10]
addi  x18, x0, -1            # POISON
addi  x18, x0, -1            # POISON

t1_ok:
addi  x4, x0, 1              # x4 = 1 (T1 landed)

# ---- Test 2: Load → 1-gap → JALR ----
auipc x5, 0                  # x5 = PC here
addi  x5, x5, 32             # x5 = addr of t2_ok
sw    x5, 4(x0)              # DRAM[1] = target addr for T2

lw    x6, 4(x0)              # x6 = target addr
addi  x19, x0, 0             # gap (1-cycle gap)
jalr  x7, 0(x6)              # x7 = link, target = x6
addi  x18, x0, -1            # POISON
sw    x18, 44(x0)            # POISON DRAM[11]

t2_ok:
addi  x8, x0, 2              # x8 = 2 (T2 landed)

# ---- Test 3: Load → ALU (add offset) → JALR chain ----
auipc x9, 0                  # x9 = PC here
addi  x9, x9, 8              # x9 = addr of "addi x9, x9, 32" + 4
sw    x9, 8(x0)              # DRAM[2] = base addr
# The target is 28 bytes ahead of the load instruction below
# load x10 = base, then add offset → JALR

lw    x10, 8(x0)             # x10 = base addr
addi  x10, x10, 24           # x10 = base + 24 = target of t3_ok
jalr  x11, 0(x10)            # x11 = link, target = x10
addi  x18, x0, -1            # POISON
sw    x18, 48(x0)            # POISON DRAM[12]

t3_ok:
addi  x12, x0, 3             # x12 = 3 (T3 landed)

# ---- Test 4: Load → JALR with rd=x0 (no link save) ----
auipc x13, 0                 # x13 = PC here
addi  x13, x13, 28           # x13 = addr of t4_ok
sw    x13, 12(x0)            # DRAM[3] = target

lw    x14, 12(x0)            # x14 = target
jalr  x0, 0(x14)             # rd=x0, no link written
addi  x18, x0, -1            # POISON
sw    x18, 52(x0)            # POISON DRAM[13]

t4_ok:
addi  x15, x0, 4             # x15 = 4 (T4 landed)

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
