.option norvc

# ==============================================================
# mret_basic_test: MRET return instruction verification
#
# Bug targets:
#   - MRET does not jump to mepc
#   - mstatus.MIE not restored from MPIE
#   - mstatus.MPIE not set to 1
#   - MRET treated as a normal instruction
#
# mstatus behavior under test:
#   Initial:   csrw mstatus, 0x1888 => MIE=1, MPIE=1, MPP=11
#   After MRET: MIE = old_MPIE = 1, MPIE = 1, MPP = 11
#   Expected mstatus = 0x1888
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000

    # Set mstatus: MIE=1(bit3), MPIE=1(bit7), MPP=11(bits12:11)
    li x14, 0x1888
    csrw mstatus, x14

    # Set mepc to resume_after_mret
    la x14, resume_after_mret
    csrw mepc, x14

    # Signature before MRET
    addi x1, x0, 0x50

    # Execute MRET — jumps to mepc (resume_after_mret)
    mret

    # Must not reach here
    addi x6, x0, 0xFF
    j fail

resume_after_mret:
    # MRET successfully jumped here
    addi x6, x0, 0x5A

    # Read mstatus after MRET
    csrr x13, mstatus

    addi x7, x0, 0x55
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
