.option norvc
.global main
main:

# ==============================================================
# Itype_test: I-type ALU instruction verification
#
# Covers: ADDI, SLTI, SLTIU, SLLI, SRLI, SRAI
# Focus:  immediate boundaries, sign extension, shift edges
# ==============================================================

# ---- ADDI boundary tests ----
addi  x1, x0, 0x7FF          # x1 = 2047     (max positive 12-bit imm)
addi  x2, x0, -2048          # x2 = -2048    (0xFFFFF800, min negative)
addi  x3, x0, -1             # x3 = -1       (0xFFFFFFFF)
addi  x4, x1, 1              # x4 = 2048     (0x00000800)

# ---- SLTI: signed comparison with sign-extended immediate ----
slti  x5, x3, 0              # x5 = 1  (-1 < 0, signed)
slti  x6, x1, -1             # x6 = 0  (2047 NOT < -1 signed)
slti  x7, x0, 1              # x7 = 1  (0 < 1)

# ---- SLTIU: unsigned comparison, imm is sign-extended then compared unsigned ----
sltiu x8, x3, 1              # x8 = 0  (0xFFFFFFFF NOT < 1 unsigned)
sltiu x9, x0, -1             # x9 = 1  (0 < 0xFFFFFFFF unsigned)

# ---- XORI with sign-extended immediate ----
xori  x10, x1, -1            # x10 = 0x7FF ^ 0xFFFFFFFF = 0xFFFFF800

# ---- ORI with sign-extended negative immediate ----
ori   x11, x0, -256          # x11 = 0 | 0xFFFFFF00 = 0xFFFFFF00

# ---- ANDI with sign-extended immediates ----
andi  x12, x3, 0x7FF         # x12 = 0xFFFFFFFF & 0x000007FF = 0x000007FF
andi  x13, x3, -16           # x13 = 0xFFFFFFFF & 0xFFFFFFF0 = 0xFFFFFFF0

# ---- SLLI: shift left logical (boundary) ----
addi  x14, x0, 1
slli  x15, x14, 31           # x15 = 0x80000000 (shift to MSB)

# ---- SRLI: shift right logical (boundary) ----
srli  x16, x15, 31           # x16 = 1 (no sign extension)

# ---- SRAI: shift right arithmetic (boundary, sign fills) ----
srai  x17, x15, 31           # x17 = 0xFFFFFFFF (sign extends)

# ---- Shift by 0 (no change) ----
slli  x18, x14, 0            # x18 = 1

# ---- SRAI of -1 (all-ones stays all-ones) ----
srai  x19, x3, 16            # x19 = 0xFFFFFFFF

# ---- Completion marker ----
addi  x20, x0, 0x5A5

exit:
