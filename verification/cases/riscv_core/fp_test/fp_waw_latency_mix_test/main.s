.option norvc
.global main
main:

# ==============================================================
# fp_waw_latency_mix_test: WAW and mixed-latency FP writeback test
# ==============================================================

    li      x1, 8
    li      x2, 2
    li      x3, 5

    fcvt.s.w f0, x1          # 8.0
    fcvt.s.w f1, x2          # 2.0
    fcvt.s.w f2, x3          # 5.0

    # Same destination, mixed operation latency and dependencies
    fdiv.s   f10, f0, f1     # 4.0
    fadd.s   f10, f10, f1    # 6.0
    fmul.s   f10, f10, f1    # 12.0
    fsub.s   f10, f10, f2    # 7.0
    fcvt.w.s x10, f10

    # WAW overwrite without dependency: final writer should win
    fmul.s   f11, f0, f1     # 16.0
    fadd.s   f11, f2, f1     # 7.0
    fcvt.w.s x11, f11

    # Exception flag should be sticky even after destination overwrite
    csrw     fflags, x0
    fcvt.s.w f12, x0         # 0.0
    fdiv.s   f13, f0, f12    # divide by zero -> DZ
    fadd.s   f13, f1, f1     # overwrite f13 with 4.0
    fcvt.w.s x12, f13
    csrr     x13, fflags

    li       x30, 0xA300

exit:
    j exit
