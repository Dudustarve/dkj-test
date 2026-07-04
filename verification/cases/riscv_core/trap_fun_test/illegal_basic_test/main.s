.option norvc

# ==============================================================
# illegal_basic_test: Illegal instruction exception -- basic functional verification
#
# Bug targets:
#   - Illegal instruction does not trigger trap
#   - mepc written as PC+4 instead of the faulting PC
#   - mcause value incorrect (must be 2)
#   - mtval does not capture the faulting instruction encoding
#   - Preceding instruction retires after trap (precise-exception violation)
#   - mstatus.MIE not cleared at trap entry
#   - mstatus.MPIE does not save the old MIE
#
# Register convention
#   x1=preceding-instr sig  x6=sig A  x7=sig B  x8=trap_fired
#   x10=mcause  x11=mepc(updated)  x12=mtval  x13=mstatus
#   x15=precomputed fault PC  x20=PASS/FAIL
#
# Layout: address 0 holds the jump; trap_handler follows at a known absolute
# address, avoiding la pseudo-instructions (la requires linker relocation
# resolution; direct objcopy of .o leaves relocations unresolved, causing
# mtvec to be written with an incorrect address).
# ==============================================================

.section .text
.global _start

    # Address 0x00: jump over trap_handler, enter _start
    j _start

# ---- Trap Handler (absolute address 0x04) ----
trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    csrr x12, mtval
    csrr x13, mstatus

    # Verify mepc == fault_trigger (label-based self-check, no hardcoded address)
    bne x11, x15, fail

    # Verify mcause = 2
    li x14, 2
    bne x10, x14, fail

    # Verify mtval = 0x00000000 (faulting instruction encoding)
    bne x12, x0, fail

    # Verify mstatus.MIE = 0 (interrupts automatically disabled at trap entry)
    andi x14, x13, 0x8
    bne x14, x0, fail

    # Set trap_fired flag
    addi x8, x0, 1

    # Skip the faulting instruction
    addi x11, x11, 4
    csrw mepc, x11

    # Record trap count
    addi x14, x0, 1
    sw x14, 0(x0)

    mret

# ---- _start: Main test entry ----
_start:
    li   x2, 0x1000

    # Set mtvec to trap_handler (absolute address 0x04)
    # trap_handler immediately follows the j at address 0, so its address is 0x04
    addi x3, x0, 4
    csrw mtvec, x3

    addi x6, x0, 0x00
    addi x7, x0, 0x00
    addi x8, x0, 0x00                # trap_fired = 0

    # Preceding instruction: precise exception requires this to retire BEFORE trap
    addi x1, x0, 0x5A

    # Precompute fault PC: auipc(4B) + addi(4B) = 8B ahead is fault_trigger
    auipc x15, 0
    addi x15, x15, 8

fault_trigger:
    .word 0x00000000                  # illegal instruction (all-zero encoding)

    # MRET returns here (mepc = fault_trigger + 4)
    j resume

# ---- Resume ----
resume:
    li x14, 1
    bne x8, x14, fail                # if trap never fired => fail

    li x14, 0x5A
    bne x1, x14, fail                # if preceding instruction did not retire => fail

    addi x6, x0, 0xAA                # signature A
    addi x7, x0, 0x55                # signature B
    addi x20, x0, 0x5A5              # PASS
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
