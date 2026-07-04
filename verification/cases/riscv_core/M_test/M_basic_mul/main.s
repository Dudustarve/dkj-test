.option norvc
.global main
main:

# ==============================================================
# M_basic_mul: Basic MUL Instruction Verification
#
# Bug targets:
#   - Wrong sign handling for MUL (though MUL is low 32-bit, inputs matter)
#   - Incorrect low-32 bit product calculation
#   - Zero operand handling failing to produce zero
#   - Sign extension logic for partial products
#
# Description:
#   This test verifies the functionality of the MUL instruction for the
#   RISC-V M extension. It covers positive, negative (mixed sign), and
#   zero operands to ensure the multiplier handles basic integer
#   multiplication correctly.
#
#   Expected results are calculated based on 32-bit 2's complement arithmetic.
# ==============================================================

# ---- Test 1: Positive * Positive ----
# Typical multiplication case: 7 * 9
addi x1, x0, 7               # x1 = 0x00000007
addi x2, x0, 9               # x2 = 0x00000009
mul  x3, x1, x2              # x3 = 7 * 9 = 63 (0x0000003F)

# ---- Test 2: Negative * Positive ----
# Mixed sign multiplication: -3 * 7
# Verifies that signed operands are handled correctly (implicitly)
# and the result is the correct 2's complement representation.
addi x4, x0, -3              # x4 = 0xFFFFFFFD (-3)
addi x5, x0, 7               # x5 = 0x00000007
mul  x6, x4, x5              # x6 = -3 * 7 = -21 (0xFFFFFFEB)

# ---- Test 3: Multiplication by Zero ----
# Corner case: Any number multiplied by zero must be zero.
# Verifies that no partial products remain or incorrect logic occurs.
addi x7, x0, 0               # x7 = 0x00000000
mul  x8, x7, x1              # x8 = 0 * 7 = 0 (0x00000000)

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
