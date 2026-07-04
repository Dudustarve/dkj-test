.option norvc

# ==============================================================
# load_lw_misaligned_test: LW to unaligned address — exception expected
#
# Bug targets:
#   - LW to unaligned address does not trigger trap
#   - mcause incorrect (must be 4, load address misaligned)
#   - mtval does not capture the effective address
#   - Memory request is still issued on exception (must be suppressed)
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

    # Prepare base address: use a known aligned address in the DRAM region
    # Use 0x100 as data base (4B-aligned address)
    addi x4, x0, 0x100

    auipc x15, 0
    addi x15, x15, 8

fault_trigger:
    # LW from x4+1 = 0x101: [1:0]=01 => unaligned
    lw x5, 1(x4)

    j resume

trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    csrr x12, mtval
    csrr x13, mstatus

    bne x11, x15, fail

    # mcause = 4 (load address misaligned)
    li x14, 4
    bne x10, x14, fail

    # mtval = effective address = 0x100 + 1 = 0x101
    addi x14, x4, 1
    bne x12, x14, fail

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
