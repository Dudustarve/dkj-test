// ============================================================================
// M_basic_mulh user.sv — Signed High-Word Multiplication Verification
//
// Checks:
//   1. Positive * Positive High Word (Large Result)
//   2. Max Positive * Negative One High Word (Sign Extension Check)
//   3. Multiplication by Zero High Word
//
// Description:
//   Validates the MULH instruction (Signed * Signed -> High 32 bits).
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_basic_mulh Checks ==========");

    // Test 1: 0x12345678 * 0x10000000
    // Full Product: 0x01234567_80000000
    // Expect: 0x01234567
    REG_CHECK(5'd3, 32'h0123_4567);

    // Test 2: 0x7FFFFFFF * -1
    // Full Product: -2147483647 -> 0xFFFFFFFF_80000001
    // Expect: 0xFFFFFFFF
    REG_CHECK(5'd6, 32'hFFFF_FFFF);

    // Test 3: x1 * 0
    // Expect: 0x00000000
    REG_CHECK(5'd8, 32'h0000_0000);

    $display("========== M_basic_mulh Passed ==========\n");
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
