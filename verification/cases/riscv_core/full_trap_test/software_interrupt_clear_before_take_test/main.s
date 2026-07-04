.option norvc

# software_interrupt_clear_before_take_test
# Goal:
# 1) msip set then cleared before take interrupt.
# 2) No stale pending interrupt should be taken.

.section .text
.global main

main:
    addi x21, x0, 0
    addi x22, x0, 0
    addi x23, x0, 0
    addi x24, x0, 0
    addi x27, x0, 0
    addi x28, x0, 0
    addi x29, x0, 0
    addi x30, x0, 0

    la   x31, trap_handler
    csrw mtvec, x31

    li   x31, 0x02000000
    li   x30, 1
    sw   x30, 0(x31)                 # msip = 1
    lw   x30, 0(x31)
    andi x30, x30, -2
    sw   x30, 0(x31)                 # clear bit0 before interrupt enable

    li   x31, (1 << 3)               # MSIE
    csrs mie, x31
    li   x31, (1 << 3)               # MIE
    csrs mstatus, x31

    li   x30, 64
no_trap_window:
    addi x30, x30, -1
    bne  x30, x0, no_trap_window

    bne  x21, x0, fail
    addi x20, x0, 0x5A5
done:
    j done

trap_handler:
    addi x21, x21, 1
    csrr x22, mcause
    csrr x23, mepc
    csrr x24, mip
    li   x27, 0xBAD3
    mret

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done
