.option norvc

# ==============================================================
# csr_read_only_variant_test: CSRRS/CSRRC with rs1=x0
#
# Read-only CSR access variant: rs1=x0 means no write to CSR.
# mstatus must remain unchanged after CSRRS x0 and CSRRC x0.
#
# Bug targets:
#   - CSRRS with rs1=x0 still writes CSR
#   - CSRRC with rs1=x0 still writes CSR
#   - rd does not read old CSR value
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000
    la x3, trap_handler
    csrw mtvec, x3

    # Write known value to mstatus: MPIE=1(bit7), MPP=11(12:11) = 0x1880 (MIE=0)
    li x4, 0x1880
    csrw mstatus, x4

    addi x1, x0, 0x5A

    # CSRRS with rs1=x0: read-only, must not modify mstatus
    csrrs x5, mstatus, x0
    # CSRRC with rs1=x0: read-only, must not modify mstatus
    csrrc x6, mstatus, x0

    # Read again to verify mstatus is unchanged
    csrr x7, mstatus
    li x14, 0x1880
    bne x7, x14, fail

    addi x20, x0, 0x5A5
    j exit

trap_handler:
    # Must not reach here — read-only CSR op incorrectly triggered trap
    j fail

fail:
    li   x20, 0xDEAD
    j exit

exit:
    nop
    j exit
