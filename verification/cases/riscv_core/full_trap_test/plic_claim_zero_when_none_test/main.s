.option norvc

# plic_claim_zero_when_none_test
# Goal:
# 1) Source1 becomes pending but is not eligible (priority <= threshold).
# 2) Reading claim/complete must return 0.
# 3) No MEI trap should occur.

.section .text
.global main

main:
    addi x21, x0, 0                  # trap_count
    addi x22, x0, 0
    addi x23, x0, 0
    addi x24, x0, 0
    addi x25, x0, 0                  # claim_id readback
    addi x26, x0, 0
    addi x27, x0, 0                  # poison
    addi x28, x0, 0                  # tb_ready
    addi x29, x0, 0                  # phase
    addi x30, x0, 0

    la   x31, trap_handler
    csrw mtvec, x31

    # source1 priority = 1
    li   x31, 0x0C000004
    li   x30, 1
    sw   x30, 0(x31)

    # enable source1
    li   x31, 0x0C002000
    li   x30, 0x2
    sw   x30, 0(x31)

    # threshold = 2 => source1 ineligible
    li   x31, 0x0C200000
    li   x30, 2
    sw   x30, 0(x31)

    # enable MEIE and global MIE
    li   x31, (1 << 11)
    csrs mie, x31
    li   x31, (1 << 3)
    csrs mstatus, x31

    addi x28, x0, 1                  # ask TB to assert source1

    li   x30, 80
wait_pending:
    addi x30, x30, -1
    bne  x30, x0, wait_pending

    # claim should return 0 when no eligible source
    li   x31, 0x0C200004
    lw   x25, 0(x31)

    bne  x25, x0, fail
    bne  x21, x0, fail               # no trap

    addi x30, x0, 0x13               # signature
    addi x20, x0, 0x5A5
done:
    j done

trap_handler:
    addi x21, x21, 1
    csrr x22, mcause
    li   x27, 0xD013                 # should never enter
    mret

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done
