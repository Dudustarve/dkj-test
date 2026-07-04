.option norvc
.global main
main:

# ==============================================================
# X0_deep_test: x0 hardwired-zero in complex pipeline scenarios
#
# Core bug targets beyond basic X0_test:
#   - x0 as destination in forwarding chain (EX/MEM stage)
#   - ALU writes x0, next instruction reads x0 via forwarding
#     → forwarding logic must NOT forward the "write" to x0
#   - load writes x0, next instruction reads x0 via forwarding
#   - x0 as branch operand after attempted write
#   - x0 as store data source after attempted write
#   - x0 used as JALR base (must be 0 → target = 0+imm)
#
# These test whether the forwarding network correctly ignores
# writes to x0 (rd=0 should not create a forwarding path).
# ==============================================================

# ---- Test 1: ALU writes x0 → immediate read via forwarding ----
# If forwarding doesn't check rd!=0, next instruction gets garbage
addi  x0, x0, 999            # attempt x0 = 999 (should be ignored)
add   x1, x0, x0             # x1 = 0 + 0; if x0 forwarded as 999, x1 = 1998
addi  x2, x0, 1              # x2 = 0 + 1; if x0 forwarded as 999, x2 = 1000

# ---- Test 2: Two ALU writes to x0 → priority + forwarding ----
addi  x0, x0, 111             # attempt x0 = 111
addi  x0, x0, 222             # attempt x0 = 222
add   x3, x0, x0             # x3 = 0 (must not forward 111 or 222)

# ---- Test 3: Load writes x0 → immediate read via forwarding ----
addi  x4, x0, 42
sw    x4, 0(x0)              # DRAM[0] = 42
lw    x0, 0(x0)              # attempt load 42 into x0
add   x5, x0, x0             # x5 = 0 (load-use forwarding must NOT forward)
addi  x6, x0, 1              # x6 = 1 (verify x0 still 0)

# ---- Test 4: x0 as branch operand after write attempt ----
addi  x0, x0, 50             # attempt x0 = 50
beq   x0, x0, t4_ok          # 0 == 0 → taken (x0 must be 0)
addi  x18, x0, -1            # POISON
sw    x18, 40(x0)            # POISON DRAM[10]

t4_ok:
addi  x7, x0, 4              # x7 = 4 (T4 landed)

# ---- Test 5: x0 as store data after write attempt ----
addi  x0, x0, 0x7FF          # attempt x0 = 2047
sw    x0, 4(x0)              # DRAM[1] = 0 (x0 must be 0)

# ---- Test 6: x0 as store address base (x0=0 always) ----
addi  x0, x0, 100            # attempt x0 = 100
addi  x8, x0, 0x33           # x8 = 0x33
sw    x8, 8(x0)              # DRAM[2] = 0x33 (addr must be 8, not 108)

# ---- Test 7: JAL rd=x0 → forwarding must not forward link ----
jal   x0, t7_target          # x0 = don't care (rd=0, no write)
addi  x18, x0, -1            # POISON

t7_target:
add   x9, x0, x0             # x9 = 0 (x0 must not have link value)

# ---- Test 8: JALR rd=x0 → forwarding must not forward link ----
auipc x10, 0                 # x10 = PC
addi  x10, x10, 16           # x10 = target
jalr  x0, 0(x10)             # rd=x0, no link written
addi  x18, x0, -1            # POISON

t8_target:
add   x11, x0, x0            # x11 = 0

# ---- Test 9: x0 in complex forwarding chain ----
addi  x0, x0, 5              # attempt write x0
addi  x12, x0, 10            # x12 = 10 (x0 must be 0, so x12=10)
add   x13, x12, x0           # x13 = 10 + 0 = 10
add   x14, x0, x12           # x14 = 0 + 10 = 10

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
