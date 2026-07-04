
.option norvc
.global main
main:

# ==============================================================
# Beq_test: BEQ taken + not-taken verification
#
# Test 1: BEQ taken  (x1 == x2) → skip poison1
# Test 2: BEQ not-taken (x1 != x3) → fall through, skip poison2
# ==============================================================

# ---- Setup ----
lui   x1, 0x40              # x1 = 0x00040000
lui   x2, 0x40              # x2 = 0x00040000
lui   x3, 0x50              # x3 = 0x00050000
addi  x10, x0, 0            # x10 = 0 (sentinel for poison1)
addi  x11, x0, 0            # x11 = 0 (sentinel for poison2)

# ---- Test 1: BEQ taken (x1 == x2) ----
beq   x1, x2, taken_land   # taken → jump over poison1
addi  x10, x0, 0x7F         # POISON1: should NOT execute

taken_land:
addi  x5, x0, 1             # x5 = 1 (reached taken target)

# ---- Test 2: BEQ not-taken (x1 != x3) ----
beq   x1, x3, not_taken_skip  # not taken → fall through
addi  x6, x0, 2             # x6 = 2 (fall-through marker, SHOULD execute)
beq   x0, x0, merge         # unconditional jump over poison2

not_taken_skip:
addi  x11, x0, 0x7F         # POISON2: should NOT execute

merge:
addi  x20, x0, 0x5A5        # x20 = 0x5A5 (completion marker)

exit:
