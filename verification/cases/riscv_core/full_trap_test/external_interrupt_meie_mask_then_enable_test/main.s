.option norvc

# external_interrupt_meie_mask_then_enable_test
# Goal:
# 1) External source pending while MEIE=0 must not trap.
# 2) Enable MEIE later and trap once with correct claim ID.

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
    addi x30, x0, 0

    la   x31, trap_handler
    csrw mtvec, x31

    li   x31, 0x0C000004             # prio source1
    li   x30, 3
    sw   x30, 0(x31)

    li   x31, 0x0C002000             # enable source1
    li   x30, 0x2
    sw   x30, 0(x31)

    li   x31, 0x0C200000             # threshold=0
    sw   x0, 0(x31)

    li   x31, (1 << 3)               # MIE=1, MEIE still 0
    csrs mstatus, x31

    addi x28, x0, 1                  # TB can assert source1 now

    li   x30, 64
mask_window:
    addi x30, x30, -1
    bne  x30, x0, mask_window

    # CRITICAL CHECK: Before enabling MEIE, ensure NO trap has occurred yet.
    # If x21 is not 0 here, it means the hardware ignored the mask!
    bne  x21, x0, fail

    addi x30, x21, 0                 # snapshot during masked interval (should be 0)

    li   x31, (1 << 11)              # MEIE=1
    csrs mie, x31

wait_take:
    li   x31, 1
    blt  x21, x31, wait_take

check:
    bne  x30, x0, fail
    li   x31, 1
    bne  x25, x31, fail

    addi x20, x0, 0x5A5
done:
    j done

trap_handler:
    addi x21, x21, 1
    csrr x22, mcause
    csrr x23, mepc
    csrr x24, mip

    li   x31, 0x8000000B
    bne  x22, x31, trap_fail

    li   x31, 0x0C200004
    lw   x25, 0(x31)                 # claim
    addi x29, x0, 1
    li   x24, 8
wait_src1_drop_sync:
    addi x24, x24, -1
    bne  x24, x0, wait_src1_drop_sync
    sw   x25, 0(x31)                 # complete after source deassert sync
    mret

trap_fail:
    li   x27, 0xBAD6
    mret

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done
