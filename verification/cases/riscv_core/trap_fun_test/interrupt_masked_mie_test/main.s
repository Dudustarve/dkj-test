.option norvc

# ==============================================================
# interrupt_masked_mie_test: MIE=0 must mask the timer interrupt
#
# Bug targets:
#   - Interrupt is still sampled when MIE=0 (masking ineffective)
#   - Interrupt still fires when mie.MTIE=0
#
# Test flow:
#   Phase 1: MIE=0, MTIE=1, mtip=1 — interrupt must NOT fire
#   Phase 2: Verify phase 1 produced no trap, then enable MIE — interrupt must fire
#
# This validates that the MIE masking mechanism actually works.
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000
    la x3, trap_handler
    csrw mtvec, x3

    addi x8, x0, 0x00                # trap_fired = 0
    addi x9, x0, 0x00                # phase (0=masked, 1=unmasked)

    # Phase 1: MTIE enabled but MIE=0 — interrupt must be globally masked
    li x4, 0x80
    csrs mie, x4                     # MTIE = 1
    # Note: do not write mstatus.MIE, keep MIE=0 (reset default)

    # Notify user.sv to assert mtip_i
    li x14, 0xCAFE
    sw x14, 16(x0)

    # Wait for a while (interrupt must not arrive)
    li x16, 200
masked_wait:
    addi x16, x16, -1
    bne x16, x0, masked_wait

    # Reaching here means the interrupt was correctly masked.
    # Now check: phase=0, trap_fired must be 0
    bne x8, x0, fail                 # if trap_fired != 0 => MIE masking failed

    # Mark phase 1 passed
    addi x6, x0, 0x11                # phase 1 pass marker

    # Phase 2: enable MIE — interrupt must fire immediately
    addi x9, x0, 1                   # phase = 1
    li x4, 0x8
    csrs mstatus, x4                 # MIE = 1 — interrupt should arrive

    # Wait for interrupt
    nop
    nop
    nop
    nop
    nop

    # If we reach here with trap_fired=0, interrupt never fired — fail
    li x14, 1
    bne x8, x14, fail

    j resume

trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    addi x8, x0, 1

    # Jump directly to resume
    la x14, resume
    csrw mepc, x14
    mret

resume:
    li x14, 1
    bne x8, x14, fail

    li x14, 0x11
    bne x6, x14, fail

    addi x6, x0, 0xAA
    addi x7, x0, 0x88                # masked + unmasked dual-pass marker
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
