// ============================================================================
// M_basic_divu user.sv — Unsigned Division Verification
//
// Checks:
//   1. Small Unsigned Division (20 / 3 = 6)
//   2. Large Unsigned (Negative if Signed) / Small Positive
//   3. Min Int (as Unsigned) / Small Positive
//
// Description:
//   Validates the unsigned division logic (DIVU instruction).
//   Ensures the MSB is treated as magnitude, not sign.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_basic_divu Checks ==========");

    // Test 1: 20 / 3 = 6
    // Expect: 0x00000006
    REG_CHECK(5'd3, 32'h0000_0006);

    // Test 2: 0xFFFFFFF0 / 16 = 0x0FFFFFFF
    // Expect: 0x0FFFFFFF
    REG_CHECK(5'd6, 32'h0FFF_FFFF);

    // Test 3: 0x80000000 / 16 = 0x08000000
    // Expect: 0x08000000
    REG_CHECK(5'd8, 32'h0800_0000);

    $display("========== M_basic_divu Passed ==========\n");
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
