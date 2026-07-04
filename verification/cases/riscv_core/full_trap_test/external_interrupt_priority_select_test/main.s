.option norvc

# external_interrupt_priority_select_test
# Goal:
# 1) Two sources pending together.
# 2) First claim gets higher priority source.
# 3) Complete first, then serve second.
# Note: Current RTL supports 8 PLIC sources (id 1..8), so two-source test is supported.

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
    addi x28, x0, 0                  # tb_ready
    addi x29, x0, 0                  # phase marker

    la   x31, trap_handler
    csrw mtvec, x31

    li   x31, 0x0C000004             # source1 priority = 2
    li   x30, 2
    sw   x30, 0(x31)

    li   x31, 0x0C000008             # source2 priority = 5
    li   x30, 5
    sw   x30, 0(x31)

    li   x31, 0x0C002000             # enable source1 and source2
    li   x30, 0x6                    # bit1(id1) + bit2(id2)
    sw   x30, 0(x31)

    li   x31, 0x0C200000
    sw   x0, 0(x31)

    li   x31, (1 << 11)              # MEIE
    csrs mie, x31
    li   x31, (1 << 3)               # MIE
    csrs mstatus, x31

    addi x28, x0, 1                  # ask TB assert both source1/source2

wait_two:
    li   x31, 2
    blt  x21, x31, wait_two

check:
    li   x31, 2
    bne  x25, x31, fail              # first should be source2 (higher prio)
    li   x31, 1
    bne  x26, x31, fail              # second should be source1

    addi x20, x0, 0x5A5
done:
    j done

trap_handler:
    addi x21, x21, 1
    csrr x22, mcause

    li   x31, 0x8000000B
    bne  x22, x31, trap_fail

    li   x31, 0x0C200004
    lw   x30, 0(x31)                 # claim id

    li   x24, 1
    beq  x21, x24, save_first
    li   x24, 2
    beq  x21, x24, save_second
    j trap_fail

save_first:
    addi x25, x30, 0
    addi x29, x0, 1                  # notify TB: deassert source2
    li   x24, 8
wait_src2_drop_sync:
    addi x24, x24, -1
    bne  x24, x0, wait_src2_drop_sync
    sw   x30, 0(x31)                 # complete first after source2 deassert sync
    mret

save_second:
    addi x26, x30, 0
    addi x29, x0, 2                  # notify TB: deassert source1
    li   x24, 8
wait_src1_drop_sync:
    addi x24, x24, -1
    bne  x24, x0, wait_src1_drop_sync
    sw   x30, 0(x31)                 # complete second after source1 deassert sync
    mret

trap_fail:
    li   x27, 0xBAD8
    mret

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done
