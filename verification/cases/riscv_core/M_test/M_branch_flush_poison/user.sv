// ============================================================================
// M_branch_flush_poison user.sv — Branch Shadow Flush Verification
//
// Checks:
//   1. Poison Register (x31) remains 0
//   2. Fallthrough instruction executed (x2 = 2)
//   3. Error Register (x30) remains 0
//
// Description:
//   Validates that instructions skipped by a taken conditional branch
//   do not commit results.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_branch_flush_poison Checks ==========");

    // Test 1: Check Poison (x31)
    // Should be 0. If DIV executed, it would be 10.
    REG_CHECK(5'd31, 32'h0000_0000);

    // Test 2: Check Fallthrough (x2)
    // Should be 2.
    REG_CHECK(5'd2,  32'h0000_0002);

    // Test 3: Check Error Path (x30)
    // Should be 0.
    REG_CHECK(5'd30, 32'h0000_0000);

    $display("========== M_branch_flush_poison Passed ==========\n");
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
