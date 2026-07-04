// ============================================================================
// M_div_under_branch_pressure user.sv — Divider and Branch Interaction
//
// Checks:
//   1. Poison DIV (skipped by branch) did not write specific result
//   2. Accumulator (x3) holds sum of divisions from loop
//   3. Loop Counter (x4) finished at 0
//   4. Dividend Iterator (x6) finished at correct val
//
// Description:
//   Validates that the divider operates correctly in a loop with frequent
//   control flow changes.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_div_under_branch_pressure Checks ==========");

    // Test 1: Poison Logic (x31)
    // Should stay 0. If flush failed, Div-By-Zero writes -1 (0xFFFFFFFF).
    REG_CHECK(5'd31, 32'h0000_0000);

    // Test 2: Accumulator (x3)
    // Sum = 20 + 22 + 24 + 26 = 92 (0x5C)
    REG_CHECK(5'd3,  32'h0000_005C);

    // Test 3: Loop Counter (x4)
    // Should be 0
    REG_CHECK(5'd4,  32'h0000_0000);

    // Test 4: Final Dividend (x6)
    // Started 100, +10 four times = 140 (0x8C)
    REG_CHECK(5'd6,  32'h0000_008C);

    $display("========== M_div_under_branch_pressure Passed ==========\n");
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
