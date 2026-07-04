// ============================================================================
// M_basic_rem user.sv — Signed Remainder Verification
//
// Checks:
//   1. 20 % 3 = 2
//   2. -20 % 3 = -2
//   3. -20 % -3 = -2
//   4. 20 % -3 = 2
//
// Description:
//   Validates the signed remainder logic.
//   Verifies that result sign follows the Dividend.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_basic_rem Checks ==========");

    // Test 1: 20 % 3 = 2
    REG_CHECK(5'd3,  32'h0000_0002);

    // Test 2: -20 % 3 = -2 (0xFFFFFFFE)
    REG_CHECK(5'd6,  32'hFFFF_FFFE);

    // Test 3: -20 % -3 = -2
    REG_CHECK(5'd9,  32'hFFFF_FFFE);

    // Test 4: 20 % -3 = 2
    REG_CHECK(5'd10, 32'h0000_0002);

    $display("========== M_basic_rem Passed ==========\n");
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
