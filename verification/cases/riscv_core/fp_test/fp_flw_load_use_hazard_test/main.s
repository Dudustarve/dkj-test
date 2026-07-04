.option norvc
.global main
main:

# ==============================================================
# fp_flw_load_use_hazard_test: FLW load-use hazard coverage
# ==============================================================

    li      x1, 0x3F800000   # 1.0
    li      x2, 0x40000000   # 2.0
    li      x3, 0x40400000   # 3.0

    sw      x1, 0(x0)
    sw      x2, 4(x0)
    sw      x3, 8(x0)

    # Immediate use after FLW (classic load-use hazard)
    flw     f0, 0(x0)
    fadd.s  f1, f0, f0       # 2.0

    flw     f2, 4(x0)
    fmul.s  f3, f1, f2       # 4.0

    flw     f4, 8(x0)
    fadd.s  f5, f3, f4       # 7.0

    fsw     f5, 12(x0)
    lw      x10, 12(x0)      # 0x40E00000

    fcvt.w.s x11, f1
    fcvt.w.s x12, f3
    fcvt.w.s x13, f5

    # One more FLW-use pair for subtraction dependency
    flw     f6, 8(x0)
    fsub.s  f7, f6, f0       # 2.0
    fcvt.w.s x14, f7

    li      x30, 0xA200

exit:
    j exit
