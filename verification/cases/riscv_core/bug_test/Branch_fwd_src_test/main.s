.option norvc
.global main
main:

# ==============================================================
# Branch_fwd_src_test: Branch operands from all forwarding sources
#
# Core bug targets:
#   - Branch rs1 from regfile, rs2 from EX forward
#   - Branch rs1 from EX forward, rs2 from regfile
#   - Both rs1 and rs2 from EX forward (same cycle)
#   - Branch rs1 from MEM forward (1-gap)
#   - Branch rs2 from MEM forward (1-gap)
#   - rs1 from EX, rs2 from MEM (mixed sources)
#   - Branch after forwarding priority (double write)
#
# Branch comparison happens in ID stage. The forwarding mux
# for branch operands must select correctly from:
#   - Regfile (no hazard)
#   - EX stage (1 cycle ago)
#   - MEM stage (2 cycles ago)
# ==============================================================

# ---- Setup ----
addi  x1, x0, 10             # x1 = 10 (stable in regfile)
addi  x2, x0, 20             # x2 = 20 (stable in regfile)

# ---- Test 1: rs1 from regfile, rs2 from EX ----
addi  x19, x0, 0             # gap
addi  x19, x0, 0             # gap (ensure x1 in regfile)
addi  x3, x0, 10             # x3 = 10 (EX stage when BEQ fires)
beq   x1, x3, t1_ok          # rs1=regfile(x1=10), rs2=EX(x3=10) → taken
addi  x18, x0, -1            # POISON

t1_ok:
addi  x4, x0, 1              # x4 = 1

# ---- Test 2: rs1 from EX, rs2 from regfile ----
addi  x19, x0, 0             # gap
addi  x5, x0, 20             # x5 = 20 (EX stage)
beq   x5, x2, t2_ok          # rs1=EX(x5=20), rs2=regfile(x2=20) → taken
addi  x18, x0, -1            # POISON

t2_ok:
addi  x6, x0, 2              # x6 = 2

# ---- Test 3: Both from EX (consecutive ALU writes) ----
addi  x7, x0, 30             # x7 = 30 (will be in MEM when BEQ fires)
addi  x8, x0, 30             # x8 = 30 (will be in EX when BEQ fires)
beq   x7, x8, t3_ok          # rs1=MEM(x7), rs2=EX(x8) → taken
addi  x18, x0, -1            # POISON

t3_ok:
addi  x9, x0, 3              # x9 = 3

# ---- Test 4: rs1 from MEM (1-gap) ----
addi  x10, x0, 40            # x10 = 40
addi  x19, x0, 0             # gap (x10 now in MEM)
beq   x10, x10, t4_ok        # rs1=MEM(x10), rs2=MEM(x10) → taken
addi  x18, x0, -1            # POISON

t4_ok:
addi  x11, x0, 4             # x11 = 4

# ---- Test 5: BNE with rs1=EX, rs2=regfile, not-taken ----
addi  x12, x0, 10            # x12 = 10 (EX stage)
bne   x12, x1, t5_poison     # rs1=EX(x12=10), rs2=regfile(x1=10) → NOT taken
addi  x13, x0, 5             # x13 = 5 (correct fallthrough)
jal   x0, t5_done

t5_poison:
addi  x13, x0, -1            # POISON

t5_done:

# ---- Test 6: BLT with forwarding priority (double write → branch) ----
addi  x14, x0, 100           # x14 = 100 (old value, MEM stage)
addi  x14, x0, 5             # x14 = 5 (new value, EX stage — must win)
blt   x14, x1, t6_ok         # 5 < 10 → taken (if EX wins priority)
addi  x18, x0, -1            # POISON

t6_ok:
addi  x15, x0, 6             # x15 = 6

# ---- Test 7: BGEU with unsigned comparison, both forwarded ----
addi  x16, x0, -1            # x16 = 0xFFFFFFFF (EX, MEM by branch time)
addi  x17, x0, 1             # x17 = 1 (EX stage when BGEU fires)
bgeu  x16, x17, t7_ok        # 0xFFFFFFFF >= 1 (unsigned) → taken
addi  x18, x0, -1            # POISON

t7_ok:

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
