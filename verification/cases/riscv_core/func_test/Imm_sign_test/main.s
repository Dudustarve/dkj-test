.option norvc
.global main
main:

# ==============================================================
# Imm_sign_test: Logical I-type immediate sign extension
#
# Key bug target: XORI/ORI/ANDI incorrectly zero-extend the
# 12-bit immediate instead of sign-extending it.
# ==============================================================

# ---- Test 1: XORI with -1 = bitwise NOT ----
addi  x1, x0, 0x55           # x1 = 0x00000055
xori  x2, x1, -1             # x2 = 0x55 ^ 0xFFFFFFFF = 0xFFFFFFAA

# ---- Test 2: ORI with negative immediate ----
ori   x3, x0, -256           # x3 = 0 | 0xFFFFFF00 = 0xFFFFFF00

# ---- Test 3: ANDI with negative immediate (mask low bits) ----
addi  x4, x0, -1             # x4 = 0xFFFFFFFF
andi  x5, x4, -16            # x5 = 0xFFFFFFFF & 0xFFFFFFF0 = 0xFFFFFFF0

# ---- Test 4: XORI with 0 (identity) ----
xori  x6, x1, 0              # x6 = 0x55 ^ 0 = 0x00000055

# ---- Test 5: ORI with -1 (set all bits) ----
lui   x7, 0x12345            # x7 = 0x12345000
ori   x8, x7, -1             # x8 = 0x12345000 | 0xFFFFFFFF = 0xFFFFFFFF

# ---- Test 6: ANDI with -1 (identity) ----
andi  x9, x7, -1             # x9 = 0x12345000 & 0xFFFFFFFF = 0x12345000

# ---- Test 7: ORI positive immediate (no sign-ext issue) ----
ori   x10, x0, 0x7FF         # x10 = 0x000007FF

# ---- Test 8: ANDI clear low 2 bits ----
addi  x11, x0, 0xFF          # x11 = 0x000000FF
andi  x12, x11, -4           # x12 = 0xFF & 0xFFFFFFFC = 0x000000FC

# ---- Test 9: XORI with positive immediate ----
addi  x13, x0, -1            # x13 = 0xFFFFFFFF
xori  x14, x13, 0x7FF        # x14 = 0xFFFFFFFF ^ 0x000007FF = 0xFFFFF800

# ---- Test 10: Chained logical ops ----
addi  x15, x0, 0x0F          # x15 = 0x0000000F
ori   x16, x15, -16          # x16 = 0x0F | 0xFFFFFFF0 = 0xFFFFFFFF
andi  x17, x16, 0xFF         # x17 = 0xFFFFFFFF & 0x000000FF = 0x000000FF
xori  x18, x17, -1           # x18 = 0xFF ^ 0xFFFFFFFF = 0xFFFFFF00

# ---- Completion marker ----
addi  x20, x0, 0x5A5

exit:
