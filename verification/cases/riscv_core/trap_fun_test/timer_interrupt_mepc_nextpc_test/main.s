.option norvc

# ==============================================================
# timer_interrupt_mepc_nextpc_test: verify interrupt mepc = wb_next_pc
#
# Bug targets:
#   - Interrupt mepc is written with wb_pc (current retiring PC) instead of
#      wb_next_pc (the next PC to execute)
#   - Execution resume point is incorrect after interrupt
#
# Key difference:
#   Synchronous exception: mepc = faulting instruction PC (wb_pc)
#   Asynchronous interrupt: mepc = next pending PC (wb_next_pc = post_retire_pc)
#
# Verification method:
#   Execute an ADDI sequence in the interrupt sampling window, then record
#   which instruction was last retired. Use mepc to determine when the
#   interrupt was sampled. mepc pointing to a NOP PC indicates wb_pc (BUG);
#   mepc pointing beyond the NOP indicates wb_next_pc (correct).
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000
    la x3, trap_handler
    csrw mtvec, x3

    addi x6, x0, 0x00
    addi x8, x0, 0x00

    # Enable interrupts
    li x4, 0x80
    csrs mie, x4
    li x4, 0x8
    csrs mstatus, x4

    # Write ready marker to DRAM
    li x14, 0xCAFE
    sw x14, 16(x0)

    # Instruction sequence; interrupt will be sampled after one of these retires
    addi x1, x0, 0x01
    addi x16, x0, 0x02
    addi x17, x0, 0x03

wait_loop:
    nop
    nop
    nop
    j wait_loop

trap_handler:
    csrr x10, mcause
    csrr x11, mepc                    # mepc must be wb_next_pc (not wb_pc)
    csrr x12, mtval

    lui x14, 0x80000
    addi x14, x14, 7
    bne x10, x14, fail

    addi x8, x0, 1

    # Jump directly to resume (MRET will not return to wait_loop)
    la x14, resume
    csrw mepc, x14
    mret

resume:
    li x14, 1
    bne x8, x14, fail

    addi x6, x0, 0xAA
    addi x7, x0, 0x07
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
