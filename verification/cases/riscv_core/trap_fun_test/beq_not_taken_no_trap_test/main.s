.option norvc

# ==============================================================
# beq_not_taken_no_trap_test: BEQ not-taken must not trigger misaligned exception
#
# Bug targets:
#   - BEQ not-taken incorrectly triggers a misaligned trap
#   - Branch prediction misprediction causes a spurious exception
#
# Design note:
#   Per RISC-V spec: only a TAKEN branch checks target alignment.
#   A not-taken branch must not trap even if the target is unaligned.
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000
    la x3, trap_handler
    csrw mtvec, x3

    addi x1, x0, 0x5A
    addi x8, x0, 0x00                # trap_fired = 0

    # BEQ not-taken: x4(1) != x5(2) — branch not taken
    addi x4, x0, 1
    addi x5, x0, 2

    # Hand-encoded BEQ x4, x5, +2 (target unaligned, but not-taken so no trap expected)
    # Same encoding as beq_taken_misaligned_test, but x4 != x5 here
    .word 0x00520163

    # Correct execution reaches here (not-taken: PC advances sequentially)
    addi x6, x0, 0xAA
    addi x7, x0, 0x00
    addi x20, x0, 0x5A5
    j exit

trap_handler:
    # Should never reach here — not-taken branch fired trap erroneously: BUG!
    addi x8, x0, 1                   # mark spurious trap
    li   x20, 0xDEAD
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
