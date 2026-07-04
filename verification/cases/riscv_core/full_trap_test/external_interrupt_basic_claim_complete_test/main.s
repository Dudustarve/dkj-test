.option norvc

# external_interrupt_basic_claim_complete_test
# Goal:
# 1) Source1 -> PLIC -> MEI path works.
# 2) Handler claims expected ID and completes it.
# 3) Main flow continues after mret.

.section .text
.global main

main:
    addi x21, x0, 0
    addi x22, x0, 0
    addi x23, x0, 0
    addi x24, x0, 0
    addi x25, x0, 0                  # claim_id
    addi x27, x0, 0                  # poison
    addi x28, x0, 0                  # tb_ready
    addi x29, x0, 0                  # phase
    addi x30, x0, 0

    la   x31, trap_handler
    csrw mtvec, x31

    # PLIC config from RTL:
    # base=0x0C000000, prio(id)=base+4*id, enable=+0x2000,
    # threshold=+0x200000, claim/complete=+0x200004
    li   x31, 0x0C000004             # source1 priority
    li   x30, 3
    sw   x30, 0(x31)

    li   x31, 0x0C002000             # enable bits
    li   x30, 0x2                    # bit1 -> source1 id=1
    sw   x30, 0(x31)

    li   x31, 0x0C200000             # threshold
    sw   x0, 0(x31)

    li   x31, (1 << 11)              # MEIE
    csrs mie, x31
    li   x31, (1 << 3)               # MIE
    csrs mstatus, x31

    addi x28, x0, 1                  # let TB assert ext_irq source1

wait_mei:
    li   x31, 1
    blt  x21, x31, wait_mei

check:
    li   x31, 1
    bne  x25, x31, fail
    li   x30, 0x55
    addi x30, x30, 1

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

    li   x31, 0x0C200004             # claim
    lw   x25, 0(x31)

    li   x30, 1
    bne  x25, x30, trap_fail

    addi x29, x0, 1                  # notify TB to deassert source
    li   x24, 8
wait_src1_drop_sync:
    addi x24, x24, -1
    bne  x24, x0, wait_src1_drop_sync
    sw   x25, 0(x31)                 # complete after source deassert sync
    mret

trap_fail:
    li   x27, 0xBAD5
    mret

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done
