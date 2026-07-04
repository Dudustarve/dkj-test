.option norvc
.global main
main:

# ==============================================================
# Imm_boundary_test: 12-bit immediate boundaries & signed/unsigned
#
# Core bug targets:
#   - 12-bit immediate max/min: 0x7FF (2047) and 0x800 (-2048)
#   - Sign extension errors in ADDI/SLTI/SLTIU/ANDI/ORI/XORI
#   - SLTI vs SLTIU confusion (signed vs unsigned compare)
#   - Shift amount boundary: 0, 1, 31
#   - SLT/SLTU with extreme values (0, -1, max_pos, min_neg)
#   - BEQ/BNE/BLT/BGE/BLTU/BGEU with boundary operands
# ==============================================================

# ---- Test 1: ADDI with max positive imm (2047) ----
addi  x1, x0, 0x7FF          # x1 = 2047

# ---- Test 2: ADDI with min negative imm (-2048) ----
addi  x2, x0, -2048          # x2 = 0xFFFFF800 = -2048

# ---- Test 3: ADDI overflow wrap (2047 + 1 = 2048) ----
addi  x3, x1, 1              # x3 = 2048

# ---- Test 4: ADDI negative + negative ----
addi  x4, x2, -1             # x4 = -2049 = 0xFFFFF7FF

# ---- Test 5: SLTI signed compare boundary ----
# -1 < 0 → true (signed)
addi  x5, x0, -1             # x5 = 0xFFFFFFFF = -1
slti  x6, x5, 0              # x6 = 1 (−1 < 0)

# ---- Test 6: SLTIU unsigned compare boundary ----
# 0xFFFFFFFF < 0 (unsigned, imm sign-extends to 0xFFFFFFFF) → false
# Per RISC-V spec: SLTIU sign-extends imm to 32-bit, then does unsigned compare
# -1 sign-ext = 0xFFFFFFFF, compare 0xFFFFFFFF < 0xFFFFFFFF → 0
sltiu x7, x5, -1             # x7 = 0 (0xFFFFFFFF !< 0xFFFFFFFF)

# ---- Test 7: SLTIU with imm=1 → special "set if != 0" ----
sltiu x8, x5, 1              # x8 = 0 (0xFFFFFFFF unsigned !< 1? Actually 0xFFFFFFFF > 1 → 0)
sltiu x9, x0, 1              # x9 = 1 (0 < 1 → true)

# ---- Test 8: Shift boundary — sll/srl/sra by 0, 1, 31 ----
addi  x10, x0, 1             # x10 = 1
slli  x11, x10, 0            # x11 = 1 (shift by 0)
slli  x12, x10, 31           # x12 = 0x80000000 (shift by 31)
srli  x13, x12, 31           # x13 = 1 (logical right shift 31)
srai  x14, x12, 31           # x14 = 0xFFFFFFFF (arithmetic right shift 31, sign fill)

# ---- Test 9: SLT signed vs SLTU unsigned extreme values ----
# 0x80000000 is most negative signed but large unsigned
lui   x15, 0x80000           # x15 = 0x80000000
slt   x16, x15, x0           # x16 = 1 (0x80000000 < 0 signed → true)
sltu  x17, x15, x0           # x17 = 0 (0x80000000 > 0 unsigned → false)

# ---- Test 10: Branch signed/unsigned confusion ----
# x15 = 0x80000000 (negative signed, large unsigned)
# x10 = 1 (positive signed, small unsigned)
# BLT: 0x80000000 < 1 → taken (signed)
blt   x15, x10, t10_ok       # taken (signed)
addi  x18, x0, -1            # POISON

t10_ok:
# BGEU: 0x80000000 >= 1 → taken (unsigned)
bgeu  x15, x10, t10b_ok      # taken (unsigned)
addi  x18, x0, -1            # POISON

t10b_ok:
# BLTU: 1 < 0x80000000 → taken (unsigned)
bltu  x10, x15, t10c_ok      # taken (unsigned)
addi  x18, x0, -1            # POISON

t10c_ok:

# ---- Test 11: ANDI with negative immediate ----
# ANDI sign-extends 12-bit imm: andi x, r, -1 should not change r
lui   x1, 0xABCDE            # x1 = 0xABCDE000
addi  x1, x1, 0x123          # x1 = 0xABCDE123
andi  x2, x1, -1             # x2 = x1 & 0xFFFFFFFF = 0xABCDE123
andi  x3, x1, 0x0F           # x3 = x1 & 0x0000000F = 0x00000003

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
