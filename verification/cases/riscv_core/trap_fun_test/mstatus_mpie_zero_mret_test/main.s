.option norvc

# ==============================================================
# mstatus_mpie_zero_mret_test: MRET with MPIE=0 must keep MIE=0
#
# Bug targets:
#   - MRET does not use MPIE value to restore MIE
#   - MRET always sets MIE to 1 (ignores MPIE=0 case)
#
# RISC-V Spec:
#   MRET: MIE = old_MPIE, MPIE = 1
#   If MIE=0 at trap entry (MPIE saves 0), MRET must set MIE=0
#
# Test flow:
#   - csrw mstatus: MIE=0, MPIE=0, MPP=11 => mstatus = 0x1800
#   - Manually set mepc
#   - MRET => MIE = old_MPIE = 0, MPIE = 1
#   - Verify mstatus: MIE=0, MPIE=1 => 0x1880
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000

    # Set mstatus: MIE=0, MPIE=0, MPP=11
    li x14, 0x1800
    csrw mstatus, x14

    la x14, resume_after_mret
    csrw mepc, x14

    addi x1, x0, 0x50

    mret

    # Must not reach here
    addi x6, x0, 0xFF
    j fail

resume_after_mret:
    addi x6, x0, 0x5A

    # Read mstatus: expect MIE=0(bit3), MPIE=1(bit7), MPP=11(bits12:11) = 0x1880
    csrr x13, mstatus

    # Verify MIE is 0
    andi x14, x13, 0x8
    bne x14, x0, fail                # MIE must be 0

    # Verify MPIE is 1
    andi x14, x13, 0x80
    beq x14, x0, fail                # MPIE must be 1

    addi x7, x0, 0x55
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
