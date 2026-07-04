.option norvc

# plic_same_prio_tie_break_test
# Goal:
# 1) Verify same-priority tie-break behavior if RTL defines it.
# 2) Current RTL scans source id from low to high and only updates winner
#    on strictly higher priority, so equal-priority winner is lower source id.
# 3) Expect claim order: id1 then id2.

.section .text
.global main

main:
    addi x21, x0, 0                  # trap_count
    addi x22, x0, 0                  # mcause snapshot
    addi x23, x0, 0                  # mepc snapshot
    addi x24, x0, 0                  # mip snapshot
    addi x25, x0, 0                  # first claim id
    addi x26, x0, 0                  # second claim id
    addi x27, x0, 0                  # poison
    addi x28, x0, 0                  # tb_ready
    addi x29, x0, 0                  # phase marker
    addi x30, x0, 0

    la   x31, trap_handler
    csrw mtvec, x31

    # source1 priority = 4
    li   x31, 0x0C000004
    li   x30, 4
    sw   x30, 0(x31)

    # source2 priority = 4 (same priority)
    li   x31, 0x0C000008
    li   x30, 4
    sw   x30, 0(x31)

    # enable source1 and source2
    li   x31, 0x0C002000
    li   x30, 0x6
    sw   x30, 0(x31)

    # threshold = 0
    li   x31, 0x0C200000
    sw   x0, 0(x31)

    # enable MEIE and MIE
    li   x31, (1 << 11)
    csrs mie, x31
    li   x31, (1 << 3)
    csrs mstatus, x31

    addi x28, x0, 1                  # ask TB assert both source1/source2

wait_two:
    li   x31, 2
    blt  x21, x31, wait_two

check:
    li   x31, 1
    bne  x25, x31, fail
    li   x31, 2
    bne  x26, x31, fail

    addi x30, x0, 0x14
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
    lw   x30, 0(x31)                 # claim

    li   x24, 1
    beq  x21, x24, first_path
    li   x24, 2
    beq  x21, x24, second_path
    j trap_fail

first_path:
    addi x25, x30, 0
    addi x29, x0, 1                  # ask TB drop source1 only before first complete
    # Wait a few cycles to let ext_irq_i deassert pass through PLIC 2FF sync.
    li   x24, 8
wait_src1_drop_sync:
    addi x24, x24, -1
    bne  x24, x0, wait_src1_drop_sync
    sw   x25, 0(x31)                 # complete first (id=1)
    mret

second_path:
    addi x26, x30, 0
    addi x29, x0, 2                  # ask TB drop source2
    li   x24, 8
wait_src2_drop_sync:
    addi x24, x24, -1
    bne  x24, x0, wait_src2_drop_sync
    sw   x30, 0(x31)                 # complete second after source2 deassert sync
    mret

trap_fail:
    li   x27, 0xD014
    mret

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done
