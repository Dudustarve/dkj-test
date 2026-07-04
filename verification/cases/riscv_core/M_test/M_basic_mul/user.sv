// ============================================================================
// M_basic_mul user.sv — Basic MUL Instruction Verification
//
// Checks:
//   1. Positive number multiplication correctness (7 * 9 = 63)
//   2. Mixed sign multiplication (Negative * Positive) correctness (-3 * 7 = -21)
//   3. Zero operand multiplication results in zero (0 * 7 = 0)
//
// Description:
//   Verifies the MUL instruction results against expected 32-bit hex values.
//   Includes positive, negative (2's complement), and zero scenarios.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_basic_mul Checks ==========");

    // Test 1: Positive * Positive
    // Expect: 0x0000003F (63)
    REG_CHECK(5'd3, 32'h0000_003F);

    // Test 2: Negative * Positive
    // Expect: 0xFFFFFFEB (-21 in 2's complement)
    REG_CHECK(5'd6, 32'hFFFF_FFEB);

    // Test 3: Multiply by Zero
    // Expect: 0x00000000 (0)
    REG_CHECK(5'd8, 32'h0000_0000);

    $display("========== M_basic_mul Passed ==========\n");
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
