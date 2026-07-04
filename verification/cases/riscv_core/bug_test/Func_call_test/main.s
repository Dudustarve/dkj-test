.option norvc
.global main
main:

# ==============================================================
# Func_call_test: Function call/return with stack operations
#
# Core bug targets:
#   - JAL link register forwarding to JALR return
#   - Stack push/pop (SW/LW with SP offset)
#   - Nested function call: main → func_a → func_b → return
#   - Register save/restore across calls
#   - Wrong-path after return not executed
#
# func_a(a0, a1) = a0 + a1 + func_b(a0)
# func_b(a0) = a0 + a0 + a0 = a0 * 3
# main: func_a(10, 20) = 10 + 20 + 30 = 60
# ==============================================================

# ---- Initialize stack pointer (SP = x2) ----
addi  x2, x0, 0x100          # SP = 256 (byte addr)

# ---- Prepare arguments ----
addi  x10, x0, 10            # a0 = 10
addi  x11, x0, 20            # a1 = 20

# ---- Call func_a ----
jal   x1, func_a             # ra = return addr

# After return: x10 = result = 60
sw    x10, 0(x0)             # DRAM[0] = result
sw    x2,  4(x0)             # DRAM[1] = SP (should be 0x100)
fence

# ---- Completion ----
addi  x20, x0, 0x5A5
jal   x0, the_end

# ==============================================================
# func_a(a0=x10, a1=x11): returns a0 + a1 + func_b(a0) in x10
# ==============================================================
func_a:
    # Push frame: ra, a0, a1
    addi  x2, x2, -12        # SP -= 12
    sw    x1, 8(x2)          # save ra
    sw    x10, 4(x2)         # save a0 = 10
    sw    x11, 0(x2)         # save a1 = 20
    fence

    # Call func_b(a0) — x10 still = 10 on entry
    jal   x1, func_b         # ra = return addr

    # x10 now = func_b(10) = 30
    addi  x15, x10, 0        # x15 = 30 (save func_b result)

    # Restore saved a0, a1
    lw    x10, 4(x2)         # restore a0 = 10
    lw    x11, 0(x2)         # restore a1 = 20

    # result = a0 + a1 + func_b_result
    add   x10, x10, x11      # x10 = 10 + 20 = 30
    add   x10, x10, x15      # x10 = 30 + 30 = 60

    # Pop frame: restore ra
    lw    x1, 8(x2)          # restore ra
    addi  x2, x2, 12         # SP += 12

    # Return
    jalr  x0, 0(x1)
    addi  x18, x0, -1        # POISON

# ==============================================================
# func_b(a0=x10): returns a0 * 3 in x10 (leaf function)
# ==============================================================
func_b:
    # x10 = a0 on entry
    add   x16, x10, x10      # x16 = a0 * 2
    add   x10, x16, x10      # x10 = a0 * 2 + a0 = a0 * 3

    # Return
    jalr  x0, 0(x1)
    addi  x18, x0, -1        # POISON

the_end:

