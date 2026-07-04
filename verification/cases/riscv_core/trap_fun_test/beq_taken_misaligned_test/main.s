.option norvc

# ==============================================================
# beq_taken_misaligned_test: BEQ taken to unaligned target — exception expected
#
# Design note:
#   Branch immediate bit[0]=0, so target is always even. IALIGN=32 requires 4B alignment.
#   Hand-encoded BEQ x4, x5, +2 => target = PC_beq + 2
#   target[1:0]=10 => unaligned => trap
#   Encoding of BEQ x4, x5, +2 = 0x00520163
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

    # Set BEQ condition: x4 == x5 — branch taken
    addi x4, x0, 1
    addi x5, x0, 1

    auipc x15, 0
    addi x15, x15, 8

fault_trigger:
    # BEQ x4, x5, +2: x4==x5 so always taken; jumps to PC+2 (unaligned)
    # B-type: {imm[12],imm[10:5],rs2,rs1,funct3,imm[4:1],imm[11],opcode}
    # offset=2: imm[12]=0, imm[11]=0, imm[10:5]=000000, imm[4:1]=0001
    # rs2=x5(00101), rs1=x4(00100), funct3=000(BEQ), opcode=1100011
    .word 0x00520163

    # After MRET the CPU resumes here
    j resume

trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    csrr x12, mtval
    csrr x13, mstatus

    bne x11, x15, fail

    # mcause = 0 (instruction address misaligned)
    bne x10, x0, fail

    # mtval = PC_beq + 2 (unaligned branch target)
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
    addi x7, x0, 0x00
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
