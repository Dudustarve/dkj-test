// ============================================================================
// M_mul_to_store user.sv — M-Unit Result Forwarding to Store
//
// Checks:
//   1. Forwarding from MUL to SW
//   2. Forwarding from DIV to SW
//   3. Forwarding from REM to SW
//   4. Correctness of Load-Readback
//
// Description:
//   Validates that the store path correctly receives data produced by the
//   multiplication and division units, respecting implementation latency.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_mul_to_store Checks ==========");

    // Test 1: Load Back MUL Result (50)
    // Expect: 50 (0x32)
    REG_CHECK(5'd7, 32'h0000_0032);

    // Test 2: Load Back DIV Result (2)
    // Expect: 2
    REG_CHECK(5'd8, 32'h0000_0002);

    // Test 3: Load Back REM Result (1)
    // Expect: 1
    REG_CHECK(5'd9, 32'h0000_0001);

    $display("========== M_mul_to_store Passed ==========\n");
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
