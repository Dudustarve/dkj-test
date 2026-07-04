.option norvc

# external_interrupt_no_complete_no_reentry_test
# Goal:
# 1) Claim source1 once but do not complete.
# 2) Same source should not re-enter immediately after mret (busy protocol).

.section .text
.global main

main:
    addi x21, x0, 0
    addi x22, x0, 0
    addi x23, x0, 0
    addi x24, x0, 0
    addi x25, x0, 0
    addi x27, x0, 0
    addi x28, x0, 0
    addi x29, x0, 0

    la   x31, trap_handler
    csrw mtvec, x31

    li   x31, 0x0C000004             # source1 priority=3
    li   x30, 3
    sw   x30, 0(x31)

    li   x31, 0x0C002000             # enable source1
    li   x30, 0x2
    sw   x30, 0(x31)

    li   x31, 0x0C200000
    sw   x0, 0(x31)

    li   x31, (1 << 11)
    csrs mie, x31                    # MEIE
    li   x31, (1 << 3)
    csrs mstatus, x31                # MIE

    addi x28, x0, 1                  # ask TB assert source1 and keep high

wait_one:
    li   x31, 1
    beq  x21, x31, hold_window
    j    wait_one

hold_window:
    li   x30, 128
no_reentry_window:
    addi x30, x30, -1
    bne  x30, x0, no_reentry_window

    li   x31, 1
    bne  x21, x31, fail
    li   x31, 1
    bne  x25, x31, fail

    addi x20, x0, 0x5A5
done:
    j done

trap_handler:
    addi x21, x21, 1
    csrr x22, mcause

    li   x31, 0x8000000B
    bne  x22, x31, trap_fail

    li   x31, 0x0C200004
    lw   x25, 0(x31)                 # claim only
    addi x29, x0, 1
    # no complete by design
    mret

trap_fail:
    li   x27, 0xBAD9
    mret

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done
