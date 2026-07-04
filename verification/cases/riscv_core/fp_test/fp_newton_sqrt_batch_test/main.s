.option norvc
.global main
main:

# ==============================================================
# fp_newton_sqrt_batch_test: batch sqrt by Newton iteration
# Algorithm background: numerical method for physics/graphics kernels
# ============================================================== 

    # Constants: 0.5
    li      x1, 0x3F000000
    sw      x1, 0(x0)
    flw     f31, 0(x0)

    # Input batch: [4, 16, 64, 100] at 0x400
    li      x2, 4
    sw      x2, 0x400(x0)
    li      x2, 16
    sw      x2, 0x404(x0)
    li      x2, 64
    sw      x2, 0x408(x0)
    li      x2, 100
    sw      x2, 0x40C(x0)

    li      x10, 0            # sum of roots
    li      x11, 0            # sum of reconstructed squares
    li      x12, 0            # last root

    li      x20, 0            # idx 0..3
    li      x21, 4

nr_batch_loop:
    slli    x22, x20, 2
    li      x23, 0x400
    add     x22, x22, x23
    lw      x24, 0(x22)

    fcvt.s.w f0, x24          # a
    fadd.s  f1, f0, f0
    fmul.s  f1, f1, f31       # x = a (copy by *0.5*2)

    li      x25, 0            # iter counter
    li      x26, 6

nr_iter_loop:
    fdiv.s  f2, f0, f1        # a / x
    fadd.s  f2, f2, f1        # x + a/x
    fmul.s  f1, f2, f31       # 0.5 * (x + a/x)

    addi    x25, x25, 1
    blt     x25, x26, nr_iter_loop

    fcvt.w.s x27, f1          # root
    add     x10, x10, x27

    fmul.s  f3, f1, f1
    fcvt.w.s x28, f3          # reconstructed a
    add     x11, x11, x28

    li      x29, 3
    bne     x20, x29, nr_skip_last
    add     x12, x27, x0
nr_skip_last:

    addi    x20, x20, 1
    blt     x20, x21, nr_batch_loop

    li      x30, 0xA600

exit:
    j       exit
