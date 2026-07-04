.option norvc
.global main
main:

# ==============================================================
# M_write_x0: Suppression of Writes to Zero Register
#
# Bug targets:
#   - Forwarding logic that bypasses the register file (forwarding result even if rd=x0)
#   - Writeback stage not checking rd != 0
#   - DIV/MUL state machines not cleaning up properly if rd=0
#
# Description:
#   Executes multiply and divide instructions with the destination set to x0.
#   Verifies that x0 remains 0 and that no internal forwarding corruption occurs.
# ==============================================================

# Initialization
addi x1, x0, 7               # x1 = 7
addi x2, x0, 6               # x2 = 6

# ---- Test 1: MUL to x0 ----
# Result should be 42, but discarded.
mul  x0, x1, x2

# ---- Test 2: Check x0 persistence ----
# If forwarding logic is buggy, 'add' might pick up the 42 from the bypass network.
# x3 should be 0 + 7 = 7
add  x3, x0, x1

# ---- Test 3: DIV to x0 ----
# Result should be 1, but discarded.
div  x0, x1, x2

# ---- Test 4: Check x0 persistence ----
# x4 should be 0 + 6 = 6
add  x4, x0, x2

# ---- Test 5: Explicit Read of x0 ----
# Copy x0 to x5. Should be 0.
addi x5, x0, 0

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
