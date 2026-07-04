.option norvc

# ==============================================================
# jal_misaligned_test: JAL to unaligned target -- exception expected
#
# Bug targets:
#   - JAL to unaligned address does not trigger trap
#   - mepc written incorrectly (must be the JAL instruction PC)
#   - mtval does not capture the erroneous target address
#   - mcause incorrect (must be 0, instruction address misaligned)
#
# Design note:
#   JAL immediate bit[0] is always 0, so target is always even.
#   For IALIGN=32, target[1]=1 (2-byte aligned but not 4-byte aligned) is unaligned.
#   Hand-encoded JAL x0, +2 => target = PC_jal + 2, target[1:0]=10 => unaligned.
#   Encoding of JAL x0, +2 = 0x0020006F
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000
    la x3, trap_handler
    csrw mtvec, x3

    addi x6, x0, 0x00
    addi x8, x0, 0x00

    addi x1, x0, 0x5A                # preceding-instruction signature

    auipc x15, 0
    addi x15, x15, 8                 # x15 = fault_trigger PC

fault_trigger:
    # JAL x0, offset=+2 => target = PC + 2 (2-byte aligned, not 4-byte aligned)
    # Encoding: imm[20|10:1|11|19:12] | rd | opcode
    #   offset=2 => imm[20:1]=0000...001, imm[0]=0 (implicit)
    #   {0, 0000000001, 0, 00000000, 00000, 1101111} = 0x0020006F
    .word 0x0020006F

    # After MRET the CPU resumes here
    j resume

trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    csrr x12, mtval
    csrr x13, mstatus

    bne x11, x15, fail               # mepc = JAL instruction PC

    # mcause = 0 (instruction address misaligned)
    bne x10, x0, fail

    # mtval = erroneous target address = PC_jal + 2
    # Since x15 = PC_jal, mtval must equal x15 + 2
    addi x14, x15, 2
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
    addi x7, x0, 0x00                # mcause = 0
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
