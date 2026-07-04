.option norvc

# software_interrupt_msie_mask_then_enable_test
# Goal:
# 1) msip pending while MSIE=0 must not trap.
# 2) Enabling MSIE later must allow MSI at retire boundary.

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

    li   x31, (1 << 3)               # MIE=1, but MSIE remains 0
    csrs mstatus, x31

    li   x31, 0x02000000
    li   x30, 1
    sw   x30, 0(x31)                 # msip pending

    addi x30, x21, 0                 # snapshot before enabling MSIE
    li   x31, 0
    bne  x30, x31, fail

    li   x31, (1 << 3)               # MSIE=1
    csrs mie, x31

wait_take:
    li   x31, 1
    beq  x21, x31, check_done
    j    wait_take

check_done:
    li   x31, 1
    bne  x30, x0, fail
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
    li   x27, 0xBAD2
    mret

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done
