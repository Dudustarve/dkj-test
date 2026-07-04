.option norvc
.global main
main:

# ==============================================================
# Wrong_path_store_test: Verify branch/jump flush suppresses stores
#
# Core bug targets:
#   - Branch taken → wrong-path SW/SB not flushed → DRAM corrupted
#   - JAL → wrong-path SW not flushed → DRAM corrupted
#   - JALR → wrong-path SW not flushed → DRAM corrupted
#   - Wrong-path contains completion marker write → false pass
#
# Strategy:
#   1. Initialize DRAM sentinel words to known clean values
#   2. Execute branch/jal/jalr that skip over poison stores
#   3. Poison stores write distinct bad patterns to DRAM
#   4. Check DRAM sentinels remain clean
# ==============================================================

# ---- Initialize DRAM sentinels to known clean values ----
addi  x1, x0, 0              # clean value = 0
sw    x1, 40(x0)             # DRAM[10] = 0 (sentinel for T1)
sw    x1, 44(x0)             # DRAM[11] = 0 (sentinel for T2)
sw    x1, 48(x0)             # DRAM[12] = 0 (sentinel for T3)
sw    x1, 52(x0)             # DRAM[13] = 0 (sentinel for T4)
sw    x1, 56(x0)             # DRAM[14] = 0 (sentinel for T5)

# ---- Test 1: BEQ taken → wrong-path SW must NOT execute ----
addi  x2, x0, 42
addi  x3, x0, 42
beq   x2, x3, t1_ok          # taken
sw    x2, 40(x0)             # POISON: DRAM[10] = 42 if flush fails
addi  x18, x0, -1            # POISON REG

t1_ok:
addi  x4, x0, 1              # x4 = 1 (T1 landed)

# ---- Test 2: BNE taken → wrong-path SW must NOT execute ----
addi  x5, x0, 10
addi  x6, x0, 20
bne   x5, x6, t2_ok          # taken (10 != 20)
sw    x5, 44(x0)             # POISON: DRAM[11] = 10 if flush fails
addi  x18, x0, -1            # POISON REG

t2_ok:
addi  x7, x0, 2              # x7 = 2 (T2 landed)

# ---- Test 3: JAL → wrong-path SW must NOT execute ----
jal   x1, t3_ok              # x1 = link addr
sw    x5, 48(x0)             # POISON: DRAM[12] = 10 if flush fails
addi  x18, x0, -1            # POISON REG

t3_ok:
addi  x8, x0, 3              # x8 = 3 (T3 landed)

# ---- Test 4: JALR → wrong-path SW must NOT execute ----
auipc x9, 0                  # x9 = PC here
addi  x9, x9, 20             # x9 = target of JALR (skip 5 insns to t4_ok)
jalr  x1, 0(x9)              # jump to t4_ok
sw    x5, 52(x0)             # POISON: DRAM[13] = 10 if flush fails
addi  x18, x0, -1            # POISON REG

t4_ok:
addi  x10, x0, 4             # x10 = 4 (T4 landed)

# ---- Test 5: BLT taken → wrong-path SB must NOT execute ----
addi  x11, x0, -5            # x11 = -5
addi  x12, x0, 1             # x12 = 1
blt   x11, x12, t5_ok        # taken (-5 < 1)
sb    x12, 56(x0)            # POISON: DRAM[14] byte0 = 1 if flush fails
addi  x18, x0, -1            # POISON REG

t5_ok:
addi  x13, x0, 5             # x13 = 5 (T5 landed)

# ---- Test 6: Wrong-path contains completion marker ----
# This is the most dangerous bug: if flush fails, x20 gets 0x5A5 prematurely
addi  x14, x0, 77
addi  x15, x0, 77
beq   x14, x15, t6_ok        # taken
addi  x20, x0, 0x5A5         # POISON: false completion if flush fails!
addi  x18, x0, -1            # POISON REG

t6_ok:
addi  x16, x0, 6             # x16 = 6 (T6 landed)

# ---- Actual completion ----
addi  x20, x0, 0x5A5

exit:
