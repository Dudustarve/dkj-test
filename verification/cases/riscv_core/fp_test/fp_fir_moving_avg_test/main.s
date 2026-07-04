.option norvc
.global main
main:

# ==============================================================
# fp_fir_moving_avg_test: 4-tap moving-average FIR on 16 samples
# Algorithm background: digital signal denoise / smoothing pipeline
# ============================================================== 

    # Constants: coeff=0.25, scale_back=4.0
    li      x1, 0x3E800000
    li      x2, 0x40800000
    sw      x1, 0(x0)
    sw      x2, 4(x0)
    flw     f30, 0(x0)
    flw     f31, 4(x0)

    # Input signal x[n] = 1..16, stored at 0x100
    li      x3, 1
    li      x4, 17
    li      x5, 0x100
init_signal:
    sw      x3, 0(x5)
    addi    x3, x3, 1
    addi    x5, x5, 4
    blt     x3, x4, init_signal

    # n = 3..15 -> 13 outputs
    li      x10, 0            # checksum of scaled outputs
    li      x11, 0            # first scaled output
    li      x12, 0            # last scaled output
    li      x20, 3
    li      x21, 16

fir_n_loop:
    fcvt.s.w f0, x0           # acc = 0.0
    li      x22, 0            # k = 0

fir_k_loop:
    sub     x23, x20, x22     # idx = n-k
    slli    x24, x23, 2
    li      x25, 0x100
    add     x24, x24, x25
    lw      x26, 0(x24)

    fcvt.s.w f1, x26
    fmul.s  f2, f1, f30       # x[idx] * 0.25
    fadd.s  f0, f0, f2

    addi    x22, x22, 1
    li      x27, 4
    blt     x22, x27, fir_k_loop

    # scale by 4.0 so checks become deterministic integer windows
    fmul.s  f3, f0, f31
    fcvt.w.s x28, f3

    add     x10, x10, x28

    li      x29, 3
    beq     x20, x29, save_first
fir_after_first:
    li      x29, 15
    beq     x20, x29, save_last
fir_after_last:
    addi    x20, x20, 1
    blt     x20, x21, fir_n_loop

    li      x30, 0xA400

exit:
    j       exit

save_first:
    add     x11, x28, x0
    j       fir_after_first

save_last:
    add     x12, x28, x0
    j       fir_after_last
