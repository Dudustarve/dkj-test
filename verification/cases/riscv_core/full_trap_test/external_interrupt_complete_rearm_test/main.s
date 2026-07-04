.option norvc

# external_interrupt_complete_rearm_test
# Goal:
# 1) Same source triggers first MEI, claim+complete.
# 2) Source re-asserted later triggers second MEI.

.section .text
.global main

main:
    addi x21, x0, 0                  # trap_count
    addi x22, x0, 0
    addi x23, x0, 0
    addi x24, x0, 0
    addi x25, x0, 0                  # first claim id
    addi x26, x0, 0                  # second claim id
    addi x27, x0, 0                  # poison
    addi x28, x0, 0                  # tb ready
    addi x29, x0, 0                  # phase

    la   x31, trap_handler
    csrw mtvec, x31

    li   x31, 0x0C000004
    li   x30, 3
    sw   x30, 0(x31)

    li   x31, 0x0C002000
    li   x30, 0x2
    sw   x30, 0(x31)

    li   x31, 0x0C200000
    sw   x0, 0(x31)

    li   x31, (1 << 11)
    csrs mie, x31
    li   x31, (1 << 3)
    csrs mstatus, x31

    addi x28, x0, 1                  # TB inject first pulse

wait_first:
    li   x31, 1
    blt  x21, x31, wait_first

start_second:
    addi x29, x0, 2                  # TB inject second pulse

wait_second:
    li   x31, 2
    blt  x21, x31, wait_second

check:
    li   x31, 1
    bne  x25, x31, fail
    li   x31, 1
    bne  x26, x31, fail

    addi x20, x0, 0x5A5
done:
    j done

trap_handler:
    addi x21, x21, 1
    csrr x22, mcause

    li   x31, 0x8000000B
    bne  x22, x31, trap_fail

    li   x31, 0x0C200004
    lw   x30, 0(x31)

    li   x24, 1
    beq  x21, x24, first_path
    li   x24, 2
    beq  x21, x24, second_path
    j    trap_fail

first_path:
    addi x25, x30, 0
    addi x29, x0, 1                  # TB can drop first pulse
    li   x24, 8
wait_first_drop_sync:
    addi x24, x24, -1
    bne  x24, x0, wait_first_drop_sync
    sw   x30, 0(x31)                 # complete first after source deassert sync
    mret

second_path:
    addi x26, x30, 0
    addi x29, x0, 3                  # TB can drop second pulse
    li   x24, 8
wait_second_drop_sync:
    addi x24, x24, -1
    bne  x24, x0, wait_second_drop_sync
    sw   x30, 0(x31)                 # complete second after source deassert sync
    mret

trap_fail:
    li   x27, 0xBADA
    mret

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done
