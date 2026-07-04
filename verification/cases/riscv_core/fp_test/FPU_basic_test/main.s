.option norvc
.global main
main:

# ==============================================================
# FPU_basic_test: RV32F arithmetic/compare/convert/exception tests
# ==============================================================

    li   x1, 1
    li   x2, 2
    li   x3, 3

    fcvt.s.w  f0, x1          # f0 = 1.0
    fcvt.s.w  f1, x2          # f1 = 2.0
    fcvt.s.w  f2, x3          # f2 = 3.0

    fadd.s    f3, f0, f1      # 3.0
    fmul.s    f4, f1, f2      # 6.0
    fdiv.s    f5, f2, f2      # 1.0

    fcvt.w.s  x10, f3
    fcvt.w.s  x11, f4
    fcvt.w.s  x12, f5

    feq.s     x13, f0, f0     # 1
    flt.s     x14, f0, f1     # 1
    fle.s     x15, f1, f0     # 0

    fmin.s    f6, f0, f1
    fmax.s    f7, f0, f1
    fcvt.w.s  x16, f6
    fcvt.w.s  x17, f7

    li        x4, -2
    fcvt.s.w  f8, x4          # -2.0
    fsgnj.s   f9, f0, f8      # -1.0
    fcvt.w.s  x18, f9

    fclass.s  x19, f0

    fmadd.s   f10, f0, f1, f2 # 1*2+3 = 5.0
    fcvt.w.s  x21, f10

    # Exception: divide by zero
    csrw      fflags, x0
    fcvt.s.w  f11, x0         # 0.0
    fdiv.s    f12, f0, f11    # 1/0 -> +inf, DZ
    csrr      x22, fflags

    # Exception: overflow (large multiply)
    csrw      fflags, x0
    li        x5, 0x7f400000
    sw        x5, 0(x0)
    flw       f13, 0(x0)
    fmul.s    f13, f13, f13
    csrr      x23, fflags

    # Exception: underflow (repeated divide)
    csrw      fflags, x0
    fcvt.s.w  f14, x1         # 1.0
    fcvt.s.w  f15, x5         # large
    li        x6, 0
    li        x7, 10
underflow_loop:
    fdiv.s    f14, f14, f15
    addi      x6, x6, 1
    blt       x6, x7, underflow_loop
    csrr      x24, fflags
    fclass.s  x25, f14

    li        x20, 0x0F00

exit:
