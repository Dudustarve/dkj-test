.option norvc
.global main
main:

# ==============================================================
# And_test: R-type AND instruction verification
#
# R_test covers ADD/SUB/SLL/SLT/SLTU/XOR/SRL/SRA/OR
# but is MISSING the AND instruction. This test fills that gap.
#
# Bug targets:
#   - AND executed as OR / XOR / ANDI mismatch
#   - AND result bits cleared incorrectly
#   - AND with all-ones / all-zeros / mixed patterns
# ==============================================================

# ---- Setup ----
addi  x1, x0, -1             # x1 = 0xFFFFFFFF
lui   x2, 0xAAAAA            # x2 = 0xAAAAA000
addi  x2, x2, -1366          # x2 = 0xAAAAA000 + 0xFFFFFAAA = 0xAAAA9AAA
                              # Actually let me use a simpler approach
# Simpler setup:
addi  x1, x0, -1             # x1 = 0xFFFFFFFF
addi  x2, x0, 0              # x2 = 0x00000000
lui   x3, 0xFF00F            # x3 = 0xFF00F000
addi  x4, x0, 0xFF           # x4 = 0x000000FF

# ---- Test 1: AND with all-ones (identity) ----
and   x5, x3, x1             # x5 = 0xFF00F000 & 0xFFFFFFFF = 0xFF00F000

# ---- Test 2: AND with zero (clear all) ----
and   x6, x3, x2             # x6 = 0xFF00F000 & 0x00000000 = 0x00000000

# ---- Test 3: AND with partial mask ----
and   x7, x3, x4             # x7 = 0xFF00F000 & 0x000000FF = 0x00000000

# ---- Test 4: AND two identical values (idempotent) ----
and   x8, x3, x3             # x8 = 0xFF00F000 & 0xFF00F000 = 0xFF00F000

# ---- Test 5: AND with complement → 0 ----
# Build complement of x4: ~0xFF = 0xFFFFFF00
xori  x9, x4, -1             # x9 = NOT(0xFF) = 0xFFFFFF00
and   x10, x4, x9            # x10 = 0xFF & 0xFFFFFF00 = 0x00000000

# ---- Test 6: AND selective bits ----
lui   x11, 0x12345           # x11 = 0x12345000
addi  x12, x0, -16           # x12 = 0xFFFFFFF0
and   x13, x11, x12          # x13 = 0x12345000 & 0xFFFFFFF0 = 0x12345000

# ---- Test 7: AND low byte extraction ----
addi  x14, x0, -1            # x14 = 0xFFFFFFFF
addi  x15, x0, 0xFF          # x15 = 0x000000FF
and   x16, x14, x15          # x16 = 0xFFFFFFFF & 0x000000FF = 0x000000FF

# ---- Test 8: AND both operands from recent ALU (forwarding) ----
addi  x17, x0, 0x0F          # x17 = 0x0F
addi  x18, x0, 0x3C          # x18 = 0x3C
and   x19, x17, x18          # x19 = 0x0F & 0x3C = 0x0C

# ---- Completion marker ----
addi  x20, x0, 0x5A5

exit:
