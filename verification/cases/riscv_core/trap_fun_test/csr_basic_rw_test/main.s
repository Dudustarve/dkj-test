.option norvc

# ==============================================================
# csr_basic_rw_test: CSR read/write basic functionality
#
# Bug targets:
#   - CSRRW/CSRRS/CSRRC write incorrect values
#   - rd reads the new value instead of the old value
#   - CSR is updated before WB (must only commit at WB)
#   - Immediate variants (CSRRWI/CSRRSI/CSRRCI) do not work
# ==============================================================

.section .text
.global _start

_start:
    li   x2, 0x1000

    # ---- Test 1: CSRRW write new, read old ----
    li x1, 0x1234
    csrrw x3, mscratch, x1           # x3 = old(0), mscratch = 0x1234

    # ---- Test 2: CSRRS set bits ----
    li x4, 0x00FF
    csrrs x5, mscratch, x4           # x5 = old(0x1234), mscratch |= 0xFF = 0x12FF

    # ---- Test 3: CSRRC clear bits ----
    li x6, 0x00F0
    csrrc x7, mscratch, x6           # x7 = old(0x12FF), mscratch &= ~0xF0 = 0x120F

    # ---- Test 4: CSRRWI immediate write ----
    csrrwi x8, mscratch, 0x5         # x8 = old(0x120F), mscratch = 0x5

    # ---- Test 5: CSRRSI immediate set bits ----
    csrrsi x9, mscratch, 0x3         # x9 = old(0x5), mscratch |= 0x3 = 0x7

    # ---- Test 6: CSRRCI immediate clear bits ----
    csrrci x10, mscratch, 0x2        # x10 = old(0x7), mscratch &= ~0x2 = 0x5

    # Read final value
    csrr x11, mscratch               # x11 = 0x5

    # Store results to DRAM for verification
    sw x3, 0(x0)
    sw x5, 4(x0)
    sw x7, 8(x0)
    sw x11, 12(x0)

    addi x20, x0, 0x5A5

exit:
    nop
    j exit
