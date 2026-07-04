.option norvc
.global main
main:

# ==============================================================
# Fwd_priority_test: Forwarding source priority verification
#
# Core bug targets:
#   - EX stage vs MEM stage forwarding priority when BOTH write
#     the same destination register in consecutive cycles
#   - The newest (EX) value MUST win over the older (MEM) value
#   - If priority is wrong, the older value leaks through
#
# Test strategy:
#   - Write same register back-to-back, then consume immediately
#   - Vary the consumer: ALU / branch / store data / store addr
#   - Also test triple-write priority
# ==============================================================

# ---- Test 1: Double write → ALU consume (EX must win over MEM) ----
# x1 written twice: first 10, then 20. Consumer should see 20.
addi  x1, x0, 10             # x1 = 10 (will be in MEM when x2 executes)
addi  x1, x0, 20             # x1 = 20 (will be in EX when x2 executes)
addi  x2, x1, 0              # x2 = x1 = 20 (must forward from EX, not MEM)

# ---- Test 2: Double write → ALU both operands ----
# x3 written twice: first 0x11, then 0x22
addi  x3, x0, 0x11           # x3 = 0x11 (old)
addi  x3, x0, 0x22           # x3 = 0x22 (new, must win)
add   x4, x3, x3             # x4 = 0x22 + 0x22 = 0x44

# ---- Test 3: Triple write → consume ----
# x5 written three times: 1, 2, 3. Consumer sees 3.
addi  x5, x0, 1              # x5 = 1 (oldest)
addi  x5, x0, 2              # x5 = 2 (old)
addi  x5, x0, 3              # x5 = 3 (newest, in EX)
addi  x6, x5, 0              # x6 = 3

# ---- Test 4: Double write → branch consume ----
# x7 written twice: 100 then 200. Branch compares x7 to x8=200.
addi  x8, x0, 200            # x8 = 200 (reference)
addi  x19, x0, 0             # gap
addi  x7, x0, 100            # x7 = 100 (old)
addi  x7, x0, 200            # x7 = 200 (new, must win)
beq   x7, x8, t4_ok          # should be taken (200 == 200)
addi  x18, x0, -1            # POISON: branch not taken = bug

t4_ok:
addi  x9, x0, 1              # x9 = 1 (reached target)

# ---- Test 5: Double write → store data ----
# x10 written twice: 0xAA then 0xBB. SW should store 0xBB.
addi  x10, x0, 0xAA          # x10 = 0xAA (old)
addi  x10, x0, 0xBB          # x10 = 0xBB (new, must win)
sw    x10, 0(x0)             # DRAM[0] = 0xBB

# ---- Test 6: Double write → store address ----
# x11 written twice: 0 then 4. SW should use address 4.
addi  x12, x0, 0x55          # x12 = 0x55 (data to store)
addi  x11, x0, 0             # x11 = 0 (old address)
addi  x11, x0, 4             # x11 = 4 (new address, must win)
sw    x12, 0(x11)            # DRAM[1] = 0x55

# ---- Test 7: MEM stage forward (1-gap) after double write ----
# x13 written twice: 0x10, 0x20. Then a gap. Consumer should see 0x20.
addi  x13, x0, 0x10          # x13 = 0x10
addi  x13, x0, 0x20          # x13 = 0x20
addi  x19, x0, 0             # gap (x13 now in MEM stage)
addi  x14, x13, 0            # x14 = 0x20 (forwarded from MEM)

# ---- Test 8: EX forward rs1 + MEM forward rs2 ----
# x15 from EX, x16 from MEM
addi  x16, x0, 100           # x16 = 100 (will be in MEM)
addi  x15, x0, 50            # x15 = 50  (will be in EX)
add   x17, x15, x16          # x17 = 50 + 100 = 150

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
