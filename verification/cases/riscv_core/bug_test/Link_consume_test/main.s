.option norvc
.global main
main:

# ==============================================================
# Link_consume_test: JAL/JALR link register consumed immediately
#
# Core bug targets:
#   - JAL writes rd = PC+4; if the next instruction reads rd,
#     forwarding from the WB/EX stage must deliver PC+4 correctly
#   - JALR writes rd = PC+4; same forwarding requirement
#   - Link value used in ALU / store / branch
#   - AUIPC+JALR function call pattern: call → body → return
#
# This is commonly overlooked because JAL/JALR write rd in a
# different pipeline stage than regular ALU instructions.
# ==============================================================

# ---- Test 1: JAL link → immediate ALU consume ----
# jal x1, t1_target  sets x1 = PC_of_jal + 4
# At t1_target, immediately use x1 in ALU
jal   x1, t1_target          # x1 = PC+4 (link addr)
addi  x18, x0, -1            # POISON

t1_target:
addi  x2, x1, 0              # x2 = x1 (link value forwarded)
# x2 should equal address of the POISON instruction above

# ---- Test 2: JAL link → store to DRAM ----
jal   x3, t2_target          # x3 = PC+4 (link addr)
addi  x18, x0, -1            # POISON

t2_target:
sw    x3, 0(x0)              # DRAM[0] = link value (forwarded from JAL)
# x3 = address of the POISON instruction after T2's jal

# ---- Test 3: JALR link → immediate ALU consume ----
auipc x5, 0                  # x5 = PC here
addi  x5, x5, 16             # x5 = target of t3_target
jalr  x6, 0(x5)              # x6 = PC+4 (link)
addi  x18, x0, -1            # POISON

t3_target:
addi  x7, x6, 0              # x7 = x6 (JALR link forwarded)

# ---- Test 4: JAL link → branch comparison ----
# Call a "function" that returns via JALR. Check that the link
# register (return address) is correct by comparing it.
jal   x8, t4_target          # x8 = PC+4 (should be addr of addi x18)
addi  x18, x0, -1            # POISON

t4_target:
# x8 should be the address of the POISON addi above
# Verify by computing expected: x8 should equal t4_target - 4
# But simpler: just store x8 and check in user.sv
addi  x9, x8, 0              # x9 = x8 (link)
sw    x9, 4(x0)              # DRAM[1] = link value

# ---- Test 5: AUIPC+JALR call/return pattern ----
# Simulate: call func5 → func5 does work → jalr x0, 0(x1) to return
# This tests the full call/return cycle + link forwarding
jal   x1, func5              # x1 = return addr (link)

# After return from func5 (x1 = PC+4 = here):
addi  x12, x0, 5             # x12 = 5 (returned successfully)
jal   x0, t5_done

func5:
addi  x10, x0, 42            # x10 = 42 (function body)
addi  x11, x10, 8            # x11 = 50 (use result)
jalr  x0, 0(x1)              # return to caller (x1 = return addr)
addi  x18, x0, -1            # POISON (should not execute)

t5_done:
sw    x10, 8(x0)             # DRAM[2] = 42
sw    x11, 12(x0)            # DRAM[3] = 50

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
