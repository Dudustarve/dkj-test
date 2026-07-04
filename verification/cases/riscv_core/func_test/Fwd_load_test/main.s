.option norvc
.global main
main:

# ==============================================================
# Fwd_load_test: Load-use hazard verification
#
# Bug targets:
#   - Load result not forwarded / stall not inserted
#   - Load → ALU: data arrives too late
#   - Load → Branch: comparison uses stale value
#   - Load → Store: store data from load
# ==============================================================

# ---- Setup: store known values to DRAM ----
addi  x1, x0, 100            # x1 = 100
addi  x2, x0, 200            # x2 = 200
sw    x1, 0(x0)              # DRAM[0] = 100
sw    x2, 4(x0)              # DRAM[1] = 200

# ---- Test 1: Load → immediate ALU use (load-use stall) ----
lw    x3, 0(x0)              # x3 = 100
addi  x4, x3, 50             # x4 = 150 (needs load result)

# ---- Test 2: Load → 1-gap ALU use ----
lw    x5, 4(x0)              # x5 = 200
addi  x19, x0, 0             # (independent gap)
add   x6, x5, x5             # x6 = 400

# ---- Test 3: Load → immediate store data ----
lw    x7, 0(x0)              # x7 = 100
sw    x7, 8(x0)              # DRAM[2] = 100 (store data from load)

# ---- Test 4: Load → immediate branch comparison ----
addi  x8, x0, 100            # x8 = 100
lw    x9, 0(x0)              # x9 = 100
beq   x9, x8, load_br_ok     # branch if load result matches
addi  x18, x0, -1            # POISON

load_br_ok:
addi  x10, x0, 1             # x10 = 1 (branch target reached)

# ---- Test 5: Load → next instruction ALU ----
lw    x11, 4(x0)             # x11 = 200
addi  x12, x11, 1            # x12 = 201 (tight load-use)

# ---- Test 6: Two consecutive loads → use both ----
lw    x13, 0(x0)             # x13 = 100
lw    x14, 4(x0)             # x14 = 200
add   x15, x13, x14          # x15 = 300 (uses both load results)

# ---- Test 7: Load → add → chain (load-use + forwarding) ----
lw    x16, 0(x0)             # x16 = 100
add   x17, x16, x16          # x17 = 200 (load-use, then ALU)

# ---- Completion ----
addi  x20, x0, 0x5A5

exit:
