// ============================================================================
// M_div_overflow user.sv — Division Overflow Detection
//
// Checks:
//   1. Overflow Division Result (MinInt)
//   2. Overflow Remainder Result (0)
//   3. Normal Division by -1 (-7)
//   4. Normal Remainder by -1 (0)
//
// Description:
//   Validates correct handling of the edge case where division result overflows
//   the 32-bit signed range (only possible with MinInt / -1).
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_div_overflow Checks ==========");

    // Test 1: MinInt / -1 = MinInt (Overflow)
    REG_CHECK(5'd3, 32'h8000_0000);

    // Test 2: MinInt % -1 = 0
    REG_CHECK(5'd4, 32'h0000_0000);
    
    // Test 3: 7 / -1 = -7
    REG_CHECK(5'd6, 32'hFFFF_FFF9);

    // Test 4: 7 % -1 = 0
    REG_CHECK(5'd7, 32'h0000_0000);

    $display("========== M_div_overflow Passed ==========\n");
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
