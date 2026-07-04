.option norvc

# ==============================================================
# jalr_misaligned_test: JALR to unaligned target — exception expected
#
# Design note:
#   JALR target = (rs1 + imm) & 0xFFFFFFFE (bit[0] cleared)
#   For IALIGN=32, target[1:0] != 00 is unaligned.
#   Load 0x6 into x4; JALR computes target = (0x6 + 0) & ~1 = 0x6
#   0x6: [1:0] = 10 => unaligned => trap
#   mtval = 0x6 (target address after clearing bit[0])
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000
    la x3, trap_handler
    csrw mtvec, x3

    addi x6, x0, 0x00
    addi x8, x0, 0x00

    addi x1, x0, 0x5A

    # Load unaligned address 0x6 into x4
    # 0x6 = 0b...0110 => [1:0]=10 => 2-byte aligned but NOT 4-byte aligned
    addi x4, x0, 6

    auipc x15, 0
    addi x15, x15, 8

fault_trigger:
    # JALR x0, x4, 0 => target = (6 + 0) & ~1 = 6 => [1:0]=10 => unaligned
    jalr x0, x4, 0

    j resume

trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    csrr x12, mtval
    csrr x13, mstatus

    bne x11, x15, fail               # mepc = JALR instruction PC

    # mcause = 0
    bne x10, x0, fail

    # mtval = 0x6 (target address after clearing bit[0])
    addi x14, x0, 6
    bne x12, x14, fail

    addi x8, x0, 1
    addi x11, x11, 4
    csrw mepc, x11
    mret

resume:
    li x14, 1
    bne x8, x14, fail
    li x14, 0x5A
    bne x1, x14, fail

    addi x6, x0, 0xAA
    addi x7, x0, 0x00
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
