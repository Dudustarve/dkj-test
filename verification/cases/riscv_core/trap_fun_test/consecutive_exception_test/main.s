.option norvc

# ==============================================================
# consecutive_exception_test: Two consecutive exceptions handled correctly
#
# Bug targets:
#   - CSR state left over from the first trap affects the second trap
#   - Pipeline flush is incomplete, causing the second trap to be lost
#   - mepc/mcause/mtval not correctly overwritten by the second trap
#
# Test flow:
#   - ECALL (mcause=11) => handler skips it => returns
#   - Immediately EBREAK (mcause=3) => handler skips it => returns
#   - Verify both traps were handled correctly
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000
    la x3, trap_handler
    csrw mtvec, x3

    addi x8, x0, 0x00                # trap_count = 0
    addi x9, x0, 0x00                # store first mcause
    addi x16, x0, 0x00               # first mepc check result

    # ---- First exception: ECALL ----
    auipc x15, 0
    addi x15, x15, 8
fault1:
    ecall

    # After MRET resumes here
    # Verify first trap completed
    li x14, 1
    bne x8, x14, fail                # trap_count must be 1
    li x14, 11
    bne x9, x14, fail                # first mcause must be 11

    # ---- Second exception: EBREAK ----
    auipc x15, 0
    addi x15, x15, 8
fault2:
    ebreak

    # After MRET resumes here
    j resume

trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    csrr x12, mtval

    # mepc self-check
    bne x11, x15, fail

    # Increment trap count
    addi x8, x8, 1

    # Save first mcause (when trap_count == 1)
    li x14, 1
    bne x8, x14, skip_save
    addi x9, x10, 0                  # x9 = first mcause
skip_save:

    # Skip the faulting instruction
    addi x11, x11, 4
    csrw mepc, x11
    mret

resume:
    # Verify both traps occurred
    li x14, 2
    bne x8, x14, fail                # trap_count must be 2

    # Second mcause must be 3 (ebreak)
    li x14, 3
    bne x10, x14, fail

    # First mcause must be 11 (ecall), saved in x9
    li x14, 11
    bne x9, x14, fail

    addi x6, x0, 0xAA
    addi x7, x0, 0xCC                # consecutive exception verification passed
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
