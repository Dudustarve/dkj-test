.option norvc

# ==============================================================
# illegal_csr_addr_test: Access to unimplemented CSR address — illegal instruction exception
#
# Bug targets:
#   - Accessing a non-existent CSR does not trigger trap
#   - mcause incorrect (must be 2, illegal instruction)
#   - mtval does not contain the faulting instruction encoding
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

    auipc x15, 0
    addi x15, x15, 8

fault_trigger:
    # Access CSR address 0xFFF (unimplemented) — triggers illegal instruction exception
    # csrr x5, 0xFFF encodes as CSRRS x5, 0xFFF, x0 = 0xFFF02273
    .word 0xFFF02273

    j resume

trap_handler:
    csrr x10, mcause
    csrr x11, mepc
    csrr x12, mtval
    csrr x13, mstatus

    bne x11, x15, fail

    li x14, 2
    bne x10, x14, fail               # mcause = 2 (illegal instruction)

    # mtval must be the full faulting instruction encoding 0xFFF02273
    # Use LUI+ADDI to load the 32-bit immediate for comparison
    lui x14, 0xFFF02                  # x14 = 0xFFF02000
    addi x14, x14, 0x273             # x14 = 0xFFF02273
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
    addi x7, x0, 0x02
    addi x20, x0, 0x5A5
    j exit

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
