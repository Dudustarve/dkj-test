.option norvc

# simultaneous_mei_msi_mti_priority_test
# Goal:
# 1) MEI/MSI/MTI all pending.
# 2) Service order must be MEI -> MSI -> MTI.

.section .text
.global main

main:
    addi x21, x0, 0                  # trap_count
    addi x22, x0, 0                  # cause #1
    addi x23, x0, 0                  # cause #2
    addi x24, x0, 0                  # cause #3
    addi x25, x0, 0                  # claim_id
    addi x27, x0, 0                  # poison
    addi x28, x0, 0                  # tb_ready
    addi x29, x0, 0                  # phase

    la   x31, trap_handler
    csrw mtvec, x31

    # PLIC source1 setup for MEI
    li   x31, 0x0C000004
    li   x30, 3
    sw   x30, 0(x31)

    li   x31, 0x0C002000
    li   x30, 0x2
    sw   x30, 0(x31)

    li   x31, 0x0C200000
    sw   x0, 0(x31)

    # Prepare MTI pending by setting mtimecmp=0
    li   x31, 0x02004000
    sw   x0, 0(x31)
    li   x31, 0x02004004
    sw   x0, 0(x31)

    # Prepare MSI pending
    li   x31, 0x02000000
    li   x30, 1
    sw   x30, 0(x31)

    # Ask TB to assert external source1 for MEI pending
    addi x28, x0, 1

    # Enable all local interrupt classes
    li   x31, ((1 << 3) | (1 << 7) | (1 << 11))
    csrs mie, x31
    li   x31, (1 << 3)
    csrs mstatus, x31

wait_three:
    li   x31, 3
    beq  x21, x31, check
    j    wait_three

check:
    li   x31, 0x8000000B
    bne  x22, x31, fail
    li   x31, 0x80000003
    bne  x23, x31, fail
    li   x31, 0x80000007
    bne  x24, x31, fail

    addi x20, x0, 0x5A5
done:
    j done

trap_handler:
    addi x21, x21, 1
    csrr x30, mcause

    li   x31, 1
    beq  x21, x31, save1
    li   x31, 2
    beq  x21, x31, save2
    li   x31, 3
    beq  x21, x31, save3
    j    trap_fail

save1:
    addi x22, x30, 0
    # expected MEI first
    li   x31, 0x8000000B
    bne  x30, x31, trap_fail

    li   x31, 0x0C200004
    lw   x25, 0(x31)                 # claim
    sw   x25, 0(x31)                 # complete
    li   x31, (1 << 11)
    csrc mie, x31                    # block extra MEI re-pend noise
    addi x29, x0, 1                  # TB can deassert external source
    mret

save2:
    addi x23, x30, 0
    # expected MSI second
    li   x31, 0x80000003
    bne  x30, x31, trap_fail

    li   x31, 0x02000000
    lw   x30, 0(x31)
    andi x30, x30, -2
    sw   x30, 0(x31)                 # clear msip bit0 only
    mret

save3:
    addi x24, x30, 0
    # expected MTI third
    li   x31, 0x80000007
    bne  x30, x31, trap_fail

    # push mtimecmp far future to clear MTI pending
    li   x31, 0x02004004
    li   x30, -1
    sw   x30, 0(x31)
    li   x31, 0x02004000
    sw   x30, 0(x31)
    mret

trap_fail:
    li   x27, 0xBADB
    mret

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done
