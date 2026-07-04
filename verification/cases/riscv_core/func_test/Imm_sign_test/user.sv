// ============================================================================
// Imm_sign_test user.sv — Logical immediate sign extension verification
//
// Key bug: XORI/ORI/ANDI may zero-extend the 12-bit immediate instead of
// sign-extending it, producing wrong results with negative immediates.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Imm_sign_test Checks ==========");

    REG_CHECK(5'd1,  32'h0000_0055);    // setup: 0x55
    REG_CHECK(5'd2,  32'hFFFF_FFAA);    // XORI 0x55 ^ (-1) = ~0x55
    REG_CHECK(5'd3,  32'hFFFF_FF00);    // ORI  0 | (-256)
    REG_CHECK(5'd4,  32'hFFFF_FFFF);    // setup: -1
    REG_CHECK(5'd5,  32'hFFFF_FFF0);    // ANDI -1 & (-16)
    REG_CHECK(5'd6,  32'h0000_0055);    // XORI 0x55 ^ 0 = identity
    REG_CHECK(5'd7,  32'h1234_5000);    // setup: LUI
    REG_CHECK(5'd8,  32'hFFFF_FFFF);    // ORI  any | (-1) = all-ones
    REG_CHECK(5'd9,  32'h1234_5000);    // ANDI any & (-1) = identity
    REG_CHECK(5'd10, 32'h0000_07FF);    // ORI  0 | 0x7FF (positive imm)
    REG_CHECK(5'd11, 32'h0000_00FF);    // setup: 0xFF
    REG_CHECK(5'd12, 32'h0000_00FC);    // ANDI 0xFF & (-4)
    REG_CHECK(5'd13, 32'hFFFF_FFFF);    // setup: -1
    REG_CHECK(5'd14, 32'hFFFF_F800);    // XORI -1 ^ 0x7FF
    REG_CHECK(5'd15, 32'h0000_000F);    // setup: 0x0F
    REG_CHECK(5'd16, 32'hFFFF_FFFF);    // ORI  0x0F | (-16)
    REG_CHECK(5'd17, 32'h0000_00FF);    // ANDI 0xFFFFFFFF & 0xFF
    REG_CHECK(5'd18, 32'hFFFF_FF00);    // XORI 0xFF ^ (-1)

    $display("========== Imm_sign_test Passed ==========\n");
    TEST_PASS;
end

task REG_CHECK;
    input [4:0]  addr;
    input [31:0] edata;
    logic [31:0] rdata;

    rdata = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[addr];
    if (rdata !== edata) begin
        $display("* x%0d: %h | EXP: %h => FAIL!", addr, rdata, edata);
        #1us;
        TEST_FAIL;
    end
    $display("* x%0d: %h | EXP: %h => OK", addr, rdata, edata);
endtask

initial begin
    #1000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
