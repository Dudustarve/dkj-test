.option norvc

# ==============================================================
# ebreak_basic_test: EBREAK breakpoint exception verification
#
# Bug targets:
#   - EBREAK does not trigger trap
#   - mepc written as PC+4 instead of EBREAK PC
#   - mcause incorrect (must be 3)
#   - mtval is non-zero
#   - Preceding instruction retirement timing incorrect
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000
    la x3, trap_handler
    csrw mtvec, x3

    addi x6, x0, 0x00
    addi x7, x0, 0x00
    addi x8, x0, 0x00

    addi x1, x0, 0xEB                # preceding-instruction signature

    auipc x15, 0
    addi x15, x15, 8

fault_trigger:
    ebreak                            # breakpoint exception — mcause=3

    j resume

trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    csrr x12, mtval
    csrr x13, mstatus

    bne x11, x15, fail
    li x14, 3
    bne x10, x14, fail
    bne x12, x0, fail
    andi x14, x13, 0x8
    bne x14, x0, fail

    addi x8, x0, 1
    addi x11, x11, 4
    csrw mepc, x11
    mret

resume:
    li x14, 1
    bne x8, x14, fail
    li x14, 0xEB
    bne x1, x14, fail

    addi x6, x0, 0xEB
    addi x7, x0, 0x03
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
