.option norvc

# ==============================================================
# store_misaligned_no_write_test: Misaligned SW must not write memory
#
# Bug targets:
#   - Misaligned store still issues a memory write request
#   - Memory is partially written before trap (store side-effect not fully suppressed)
#
# Test method:
#   - Write known value 0x1234 to DRAM[0x100]
#   - Attempt SW to 0x101 (misaligned) => trap
#   - Verify DRAM[0x100] is still 0x1234 (not modified)
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000
    la x3, trap_handler
    csrw mtvec, x3

    addi x8, x0, 0x00

    addi x4, x0, 0x100               # base addr (4B aligned)
    li x14, 0x1234
    sw x14, 0(x4)                     # DRAM[0x100] = 0x1234

    li x5, 0x5678

    auipc x15, 0
    addi x15, x15, 8

fault_trigger:
    # SW to 0x101 (misaligned) — should trap
    sw x5, 1(x4)

    j resume

trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    csrr x12, mtval
    bne x11, x15, fail
    li x14, 6
    bne x10, x14, fail
    addi x8, x0, 1
    addi x11, x11, 4
    csrw mepc, x11
    mret

resume:
    li x14, 1
    bne x8, x14, fail

    # Critical check: DRAM[0x100] must still be 0x1234 (store fully suppressed)
    lw x16, 0(x4)
    li x14, 0x1234
    bne x16, x14, fail               # if value changed => store side-effect leaked: BUG!

    addi x6, x0, 0xAA
    addi x7, x0, 0xDD                # no-side-effect verification passed
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
