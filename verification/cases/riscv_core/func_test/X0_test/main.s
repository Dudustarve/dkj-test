.option norvc
.global main
main:

# ==============================================================
# X0_test: Verify x0 is hardwired to zero
#
# Bug targets:
#   - x0 written by ALU/LUI/ADD/SUB/Load/JAL/JALR
#   - x0 read must always return 0
# ==============================================================

# ---- Test 1: ADDI to x0 ignored ----
addi  x0, x0, 100            # attempt x0 = 100
add   x1, x0, x0             # x1 = 0 (verify x0 = 0)

# ---- Test 2: LUI to x0 ignored ----
lui   x0, 0xABCDE            # attempt x0 = 0xABCDE000
add   x2, x0, x0             # x2 = 0

# ---- Test 3: ADD to x0 ignored ----
addi  x5, x0, 42             # x5 = 42
add   x0, x5, x5             # attempt x0 = 84
add   x3, x0, x0             # x3 = 0

# ---- Test 4: JAL rd=x0 (jump works, but no link save) ----
jal   x0, x0_t4              # jump; rd=x0 means no link write
addi  x10, x0, -1            # POISON

x0_t4:
add   x4, x0, x0             # x4 = 0 (x0 still 0 after JAL)

# ---- Test 5: LW to x0 ignored ----
sw    x5, 0(x0)              # DRAM[0] = 42
lw    x0, 0(x0)              # attempt load 42 into x0
add   x6, x0, x0             # x6 = 0

# ---- Test 6: JALR rd=x0 (jump works, but no link save) ----
auipc x7, 0                  # x7 = PC of this instruction
addi  x7, x7, 16             # x7 = PC + 16 (target)
jalr  x0, 0(x7)              # jump to x7; rd=x0, no link save
addi  x11, x0, -1            # POISON

x0_t6:
add   x8, x0, x0             # x8 = 0

# ---- Test 7: SUB to x0 ignored ----
sub   x0, x5, x0             # attempt x0 = 42 - 0
add   x9, x0, x0             # x9 = 0

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
