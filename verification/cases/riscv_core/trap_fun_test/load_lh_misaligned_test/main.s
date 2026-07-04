.option norvc

# ==============================================================
# load_lh_misaligned_test: LH to unaligned address
#
# LH from 0x101 (odd address) triggers load address misaligned
# exception. mcause=4, mtval = effective address.
#
# Bug targets:
#   - LH to unaligned address does not trigger trap
#   - mcause incorrect (must be 4)
#   - mtval does not capture the effective address
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000
    la x3, trap_handler
    csrw mtvec, x3
    addi x6, x0, 0x00
    addi x8, x0, 0x00
    addi x1, x0, 0x5A

    addi x4, x0, 0x100               # aligned base address

    auipc x15, 0
    addi x15, x15, 8

fault_trigger:
    lh x5, 1(x4)                     # LH to 0x101: [0]!=0 => unaligned

    j resume

trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    csrr x12, mtval
    csrr x13, mstatus
    bne x11, x15, fail
    li x14, 4
    bne x10, x14, fail
    addi x14, x4, 1
    bne x12, x14, fail               # mtval = 0x101
    addi x8, x0, 1
    addi x11, x11, 4
    csrw mepc, x11
    mret

resume:
    li x14, 1
    bne x8, x14, fail
    li x14, 0x5A
    bne x1, x14, fail
    addi x6, x0, 0xAA
    addi x7, x0, 0x04
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
