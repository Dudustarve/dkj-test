.option norvc
.global main
main:

# ==============================================================
# fp_matmul_4x4_test: 4x4 matrix multiplication (C=A*B)
# Algorithm background: linear algebra kernel / ML primitive
# ============================================================== 

    # Build A (1..16) at 0x200
    li      x1, 1
    li      x2, 17
    li      x3, 0x200
init_A:
    sw      x1, 0(x3)
    addi    x1, x1, 1
    addi    x3, x3, 4
    blt     x1, x2, init_A

    # Build B (all ones, 4x4) at 0x300
    li      x4, 1
    li      x5, 16
    li      x6, 0x300
init_B:
    sw      x4, 0(x6)
    addi    x5, x5, -1
    addi    x6, x6, 4
    bne     x5, x0, init_B

    li      x10, 0            # checksum of C all elements
    li      x11, 0            # capture C[2][1]
    li      x12, 0            # capture C[3][3]

    li      x20, 0            # i
mm_i_loop:
    li      x21, 0            # j
mm_j_loop:
    fcvt.s.w f0, x0           # acc = 0.0
    li      x22, 0            # k

mm_k_loop:
    # A index = i*4 + k
    li      x23, 4
    mul     x24, x20, x23
    add     x24, x24, x22
    slli    x24, x24, 2
    li      x25, 0x200
    add     x24, x24, x25
    lw      x26, 0(x24)

    # B index = k*4 + j
    mul     x27, x22, x23
    add     x27, x27, x21
    slli    x27, x27, 2
    li      x28, 0x300
    add     x27, x27, x28
    lw      x29, 0(x27)

    fcvt.s.w f1, x26
    fcvt.s.w f2, x29
    fmul.s  f3, f1, f2
    fadd.s  f0, f0, f3

    addi    x22, x22, 1
    li      x23, 4
    blt     x22, x23, mm_k_loop

    fcvt.w.s x7, f0
    add     x10, x10, x7

    li      x8, 2
    bne     x20, x8, mm_skip_c21
    li      x9, 1
    bne     x21, x9, mm_skip_c21
    add     x11, x7, x0
mm_skip_c21:

    li      x8, 3
    bne     x20, x8, mm_skip_c33
    li      x9, 3
    bne     x21, x9, mm_skip_c33
    add     x12, x7, x0
mm_skip_c33:

    addi    x21, x21, 1
    li      x8, 4
    blt     x21, x8, mm_j_loop

    addi    x20, x20, 1
    blt     x20, x8, mm_i_loop

    li      x30, 0xA500

exit:
    j       exit
