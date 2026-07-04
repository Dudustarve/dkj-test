.option norvc

# software_interrupt_basic_test
# Goal:
# 1) CLINT msip write-1 triggers MSI.
# 2) Handler clears msip and returns.
# 3) No repeated re-trap.

.section .text
.global main

main:
    addi x21, x0, 0                  # trap_count
    addi x22, x0, 0                  # mcause snapshot
    addi x23, x0, 0                  # mepc snapshot
    addi x24, x0, 0                  # mip snapshot
    addi x25, x0, 0
    addi x27, x0, 0                  # poison
    addi x28, x0, 0
    addi x29, x0, 0
    addi x30, x0, 0

    la   x31, trap_handler
    csrw mtvec, x31

    li   x31, (1 << 3)               # MSIE
    csrs mie, x31
    li   x31, (1 << 3)               # MIE
    csrs mstatus, x31

    li   x31, 0x02000000             # CLINT_BASE
    li   x30, 1
    sw   x30, 0(x31)                 # msip = 1

wait_msi:
    li   x30, 1
    beq  x21, x30, post_wait
    j    wait_msi

post_wait:
    addi x30, x0, 0x11
    nop
    nop
    nop
    li   x31, 1
    bne  x21, x31, fail

    addi x20, x0, 0x5A5
done:
    j done

trap_handler:
    addi x21, x21, 1
    csrr x22, mcause
    csrr x23, mepc
    csrr x24, mip

    li   x31, 0x80000003
    bne  x22, x31, trap_fail

    li   x31, 0x02000000
    lw   x30, 0(x31)
    andi x30, x30, -2
    sw   x30, 0(x31)                 # clear msip bit0 only
    mret

trap_fail:
    li   x27, 0xBAD1
    mret

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done
