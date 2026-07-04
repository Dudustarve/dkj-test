.option norvc

# plic_prio_zero_no_notify_test
# Goal:
# 1) External source is enabled and pending, but priority=0.
# 2) PLIC must not notify MEI.
# 3) Main flow completes without entering trap handler.

.section .text
.global main

main:
    addi x21, x0, 0                  # trap_count
    addi x22, x0, 0                  # mcause snapshot
    addi x23, x0, 0                  # mepc snapshot
    addi x24, x0, 0                  # mip snapshot
    addi x25, x0, 0                  # extra1
    addi x26, x0, 0                  # extra2
    addi x27, x0, 0                  # poison
    addi x28, x0, 0                  # tb_ready
    addi x29, x0, 0                  # phase
    addi x30, x0, 0                  # signature

    la   x31, trap_handler
    csrw mtvec, x31

    # source1 priority = 0
    li   x31, 0x0C000004
    sw   x0, 0(x31)

    # enable source1 (id=1 => bit1)
    li   x31, 0x0C002000
    li   x30, 0x2
    sw   x30, 0(x31)

    # threshold = 0
    li   x31, 0x0C200000
    sw   x0, 0(x31)

    # enable MEIE and global MIE
    li   x31, (1 << 11)
    csrs mie, x31
    li   x31, (1 << 3)
    csrs mstatus, x31

    addi x28, x0, 1                  # ask TB to assert source1

    li   x30, 160
wait_window:
    addi x30, x30, -1
    bne  x30, x0, wait_window

    # must not take trap
    bne  x21, x0, fail
    addi x30, x0, 0x12               # main-flow signature

    addi x20, x0, 0x5A5
done:
    j done

trap_handler:
    addi x21, x21, 1
    csrr x22, mcause
    csrr x23, mepc
    csrr x24, mip
    li   x27, 0xD012                 # should never enter
    mret

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done
