// ============================================================================
// M_mul_sign_corner user.sv — Multiplication Sign Integrity & Corner Cases
//
// Checks:
//   1. (-1 * -1) Low/High parts
//   2. (MinInt * -1) Low/High parts
//   3. (MaxPos * -1) Low/High parts
//   4. MULHSU signedness mixing results
//   5. MULHU unsigned max results
//
// Description:
//   Validates the arithmetic correctness of 64-bit products, specifically
//   signed/unsigned handling and upper 32-bit results.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_mul_sign_corner Checks ==========");

    // Test 1: -1 * -1
    // Expect Low: 1
    // Expect High: 0
    REG_CHECK(5'd4, 32'h0000_0001);
    REG_CHECK(5'd5, 32'h0000_0000);

    // Test 2: Min Int * -1
    // Exp Low: 0x80000000
    // Exp High: 0
    REG_CHECK(5'd6, 32'h8000_0000);
    REG_CHECK(5'd7, 32'h0000_0000);

    // Test 3: Max Pos * -1
    // Exp Low: 0x80000001
    // Exp High: 0xFFFFFFFF
    REG_CHECK(5'd8, 32'h8000_0001);
    REG_CHECK(5'd9, 32'hFFFF_FFFF);

    // Test 4: MULHSU Check
    // -1 * MaxPos => High: -1
    REG_CHECK(5'd10, 32'hFFFF_FFFF);

    // MaxPos * MaxUnsigned => High: 0x7FFFFFFE
    REG_CHECK(5'd11, 32'h7FFF_FFFE);

    // Test 5: MULHU Check
    // MaxUnsigned * MaxUnsigned => High: 0xFFFFFFFE
    REG_CHECK(5'd12, 32'hFFFF_FFFE);

    $display("========== M_mul_sign_corner Passed ==========\n");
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
    #100us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
