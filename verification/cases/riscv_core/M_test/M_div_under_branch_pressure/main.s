.option norvc
.global main
main:

# ==============================================================
# M_div_under_branch_pressure: Divider and Branch Interaction
#
# Bug targets:
#   - Divider state machine failing under frequent redirects (Branch/Jump)
#   - Stale results from a killed division being committed
#   - Incorrect handling of "Divide by Zero" poison instruction in shadow
#
# Description:
#   This test stresses the interaction between the multi-cycle Divider and the
#   control flow logic. It forces the CPU to repeatedly branch, potentially
#   while a division is starting or completing. It also includes a poison
#   division (div-by-zero) that must be skipped by a branch.
# ==============================================================

# Initialization
addi x31, x0, 0              # x31 = 0 (Poison indicator)
addi x1,  x0, 100            # x1 = 100 (Dividend iterator)
addi x2,  x0, 5              # x2 = 5 (Constant Divisor)
addi x3,  x0, 0              # x3 = 0 (Accumulator)
addi x4,  x0, 4              # x4 = 4 (Loop Counter)

# ---- Test 1: Branch over Divide-by-Zero ----
# The BEQ is taken. The DIV x31 must be killed/flushed.
# If x31 becomes -1 (0xFFFFFFFF), the flush failed.
beq  x0, x0, skip_poison
div  x31, x1, x0             # POISON: Should NOT execute.

skip_poison:
# ---- Test 2: Division Loop ----
# Perform division inside a loop 4 times.
# Verifies that DIV works correctly even when jumped to and from.
loop_dp:
beq  x4, x0, done_dp         # Exit loop if x4 == 0

# Computation Body
div  x5, x1, x2              # x5 = x1 / 5
add  x3, x3, x5              # Accumulate result: x3 += x5
addi x1, x1, 10              # Increment Dividend: x1 += 10
addi x4, x4, -1              # Decrement counter
jal  x0, loop_dp             # Unconditional Jump back

done_dp:
addi x6, x1, 0               # Capture final x1 value for check

# Loop Execution Trace:
# Iter 1: x1=100. Div=20. x3=0+20=20. x1=110. x4=3.
# Iter 2: x1=110. Div=22. x3=20+22=42. x1=120. x4=2.
# Iter 3: x1=120. Div=24. x3=42+24=66. x1=130. x4=1.
# Iter 4: x1=130. Div=26. x3=66+26=92. x1=140. x4=0.
# Loop End.
# Final x1 = 140.
# Final x3 = 92 (0x5C).

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
