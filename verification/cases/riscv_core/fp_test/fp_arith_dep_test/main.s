.option norvc
.global main
main:

# ==============================================================
# fp_arith_dep_test: floating-point RAW dependency chain test
# ==============================================================

    li      x1, 1
    li      x2, 2
    li      x3, 3
    li      x4, 4

    fcvt.s.w f0, x1          # 1.0
    fcvt.s.w f1, x2          # 2.0
    fcvt.s.w f2, x3          # 3.0
    fcvt.s.w f3, x4          # 4.0

    # RAW chain across add/mul/sub/div
    fadd.s   f4, f0, f1      # 3.0
    fmul.s   f5, f4, f2      # 9.0
    fsub.s   f6, f5, f3      # 5.0
    fdiv.s   f7, f6, f1      # 2.5

    # Additional dependency chain through FMA class ops
    fmadd.s  f8, f4, f1, f0  # 3*2+1 = 7.0
    fmsub.s  f9, f8, f0, f1  # 7*1-2 = 5.0

    fcvt.w.s x10, f4
    fcvt.w.s x11, f5
    fcvt.w.s x12, f6
    fcvt.w.s x13, f7
    fcvt.w.s x14, f8
    fcvt.w.s x15, f9

    li      x30, 0xA100

exit:
    j exit
