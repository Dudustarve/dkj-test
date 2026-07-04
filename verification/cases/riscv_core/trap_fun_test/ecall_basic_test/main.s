.option norvc

# ==============================================================
# ecall_basic_test: ECALL (M-mode) exception verification
#
# Bug targets:
#   - ECALL does not trigger trap
#   - mepc written as PC+4 instead of the ECALL PC
#   - mcause incorrect (must be 11)
#   - mtval non-zero (ECALL must set mtval=0)
#   - Preceding instruction retires after trap instead of before
#   - mstatus.MIE not cleared at trap entry
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000
    la x3, trap_handler
    csrw mtvec, x3

    addi x6, x0, 0x00
    addi x7, x0, 0x00
    addi x8, x0, 0x00                # trap_fired = 0

    addi x1, x0, 0xEC                # preceding-instruction signature

    auipc x15, 0
    addi x15, x15, 8                 # x15 = fault_trigger PC

fault_trigger:
    ecall                             # M-mode ECALL — mcause=11

    j resume

trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    csrr x12, mtval
    csrr x13, mstatus

    bne x11, x15, fail               # mepc self-check

    li x14, 11
    bne x10, x14, fail               # mcause = 11

    bne x12, x0, fail                # mtval = 0

    andi x14, x13, 0x8
    bne x14, x0, fail                # MIE must be 0 at trap entry

    addi x8, x0, 1                   # trap_fired

    addi x11, x11, 4
    csrw mepc, x11
    mret

resume:
    li x14, 1
    bne x8, x14, fail

    li x14, 0xEC
    bne x1, x14, fail

    addi x6, x0, 0xEA                # signature A
    addi x7, x0, 0x11                # signature B (M-mode ecall)
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
