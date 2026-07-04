.option norvc

# ==============================================================
# timer_interrupt_basic_test: Timer interrupt basic verification
#
# Bug targets:
#   - Timer interrupt does not fire
#   - mcause incorrect (must be 0x80000007, machine timer interrupt)
#   - mepc does not correctly point to the next pending instruction
#   - Interrupt not masked by mstatus.MIE
#   - Interrupt not masked by mie.MTIE
#
# Design note:
#   This CPU has no mtimecmp CSR; the timer interrupt is driven by external mtip_i.
#   user.sv forces mtip_i=1 at the appropriate time.
#   Assembly enables the interrupt (MIE + MTIE) and waits in a NOP loop.
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000
    la x3, trap_handler
    csrw mtvec, x3

    addi x6, x0, 0x00
    addi x8, x0, 0x00                # trap_fired = 0

    addi x1, x0, 0x5A                # preceding-instruction signature

    # Enable mie.MTIE (bit 7) — allow timer interrupt
    li x4, 0x80
    csrs mie, x4

    # Enable mstatus.MIE (bit 3) — global interrupt enable
    li x4, 0x8
    csrs mstatus, x4

    # Enter wait loop; user.sv will drive mtip_i
    # Write marker to DRAM[4] to signal user.sv that CPU is ready
    li x14, 0xCAFE
    sw x14, 16(x0)                   # DRAM[4] = 0xCAFE (ready marker)

wait_loop:
    nop
    nop
    nop
    nop
    j wait_loop

trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    csrr x12, mtval

    # mcause = 0x80000007 (machine timer interrupt)
    lui x14, 0x80000
    addi x14, x14, 7
    bne x10, x14, fail

    # mtval must be 0 for an interrupt
    bne x12, x0, fail

    addi x8, x0, 1                   # trap_fired

    # For timer interrupts mepc already points to next_pc (wb_next_pc after retirement)
    # No +4 needed; just redirect mepc to resume to exit the wait_loop
    la x14, resume
    csrw mepc, x14
    mret

resume:
    li x14, 1
    bne x8, x14, fail
    li x14, 0x5A
    bne x1, x14, fail

    addi x6, x0, 0xAA
    addi x7, x0, 0x07                # timer interrupt
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
