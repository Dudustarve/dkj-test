.option norvc
.global main
main:

# ==============================================================
# float_test: RV32F comprehensive coverage test
# ==============================================================

    # Load initial values using integer registers then converting
    li   x1, 1073741824    # 2.0 (in IEEE 754: 0x40000000)
    li   x2, 1082130432    # 4.0 (0x40800000)
    li   x3, 1084227584    # 5.0 (0x40a00000)

    sw   x1, 0(x0)
    sw   x2, 4(x0)
    sw   x3, 8(x0)
    
    flw  f0, 0(x0)         # f0 = 2.0
    flw  f1, 4(x0)         # f1 = 4.0
    flw  f2, 8(x0)         # f2 = 5.0
    
    # Store back to see memory writes
    fsw  f2, 12(x0)
    lw   x4, 12(x0)        # x4 = 0x40a00000 (5.0) -> check x4

    # Basic Arithmetic
    fadd.s f3, f1, f0      # f3 = 4.0 + 2.0 = 6.0
    fsub.s f4, f1, f0      # f4 = 4.0 - 2.0 = 2.0
    fmul.s f5, f1, f0      # f5 = 4.0 * 2.0 = 8.0
    fdiv.s f6, f1, f0      # f6 = 4.0 / 2.0 = 2.0
    fsqrt.s f7, f1         # f7 = sqrt(4.0) = 2.0
    
    # Store results (conversions to integer for checking)
    fcvt.w.s x5, f3        # x5 = 6
    fcvt.w.s x6, f4        # x6 = 2
    fcvt.w.s x7, f5        # x7 = 8
    fcvt.w.s x8, f6        # x8 = 2
    fcvt.w.s x9, f7        # x9 = 2
    
    # fused multiply-add/sub
    fmadd.s  f8, f1, f0, f2   # f8 = 4.0 * 2.0 + 5.0 = 13.0
    fmsub.s  f9, f1, f0, f2   # f9 = 4.0 * 2.0 - 5.0 = 3.0
    fnmsub.s f10, f1, f0, f2  # f10 = - (4.0 * 2.0) + 5.0 = -3.0
    fnmadd.s f11, f1, f0, f2  # f11 = - (4.0 * 2.0) - 5.0 = -13.0
    
    fcvt.w.s x10, f8       # x10 = 13
    fcvt.w.s x11, f9       # x11 = 3
    fcvt.w.s x12, f10      # x12 = -3
    fcvt.w.s x13, f11      # x13 = -13

    # sign injection
    li   x14, 0xbf800000   # -1.0
    sw   x14, 16(x0)
    flw  f12, 16(x0)
    
    fsgnj.s f13, f1, f12   # copy sign from -1.0 to 4.0 -> -4.0
    fsgnjn.s f14, f1, f12  # flipped sign from -1.0 to 4.0 -> 4.0 (as f1 is pos, sign = ~(-)=pos)
    fsgnjx.s f15, f1, f12  # xor sign from -1.0 to 4.0 -> -4.0
    
    fcvt.w.s x14, f13      # x14 = -4
    fcvt.w.s x15, f14      # x15 = 4
    fcvt.w.s x16, f15      # x16 = -4

    # Min/Max
    fmin.s f16, f0, f1     # min(2.0, 4.0) = 2.0
    fmax.s f17, f0, f1     # max(2.0, 4.0) = 4.0
    fcvt.w.s x17, f16      # x17 = 2
    fcvt.w.s x18, f17      # x18 = 4
    
    # Comparisons
    feq.s x19, f1, f1      # x19 = 1
    flt.s x20, f0, f1      # x20 = 1
    fle.s x21, f1, f0      # x21 = 0
    feq.s x22, f0, f1      # x22 = 0
    
    # Class
    fclass.s x23, f0       # positive normal (bit 6) -> x23 = 64
    
    # Convert unsigned
    li x24, 10
    fcvt.s.wu f18, x24     # f18 = 10.0
    fcvt.wu.s x25, f18     # x25 = 10
    
    # Exceptions
    csrw fflags, x0
    li x26, 0x0
    sw x26, 20(x0)
    flw f19, 20(x0)        # f19 = 0.0
    fdiv.s f20, f1, f19    # divide by zero, sets DZ (bit 3) -> +inf
    csrr x26, fflags       # x26 = check flags (should have DZ)
    
    # End test marker
    li x30, 0x1F00
    
exit:
    j exit
