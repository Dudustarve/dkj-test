// ============================================================================
// M_back_to_back_mul user.sv — Back-to-Back Multiplication Operations
//
// Checks:
//   1. x3 = 12
//   2. x4 = 48
//   3. x5 = 144
//   4. x6 = 20736
//
// Description:
//   Validates correct execution and data forwarding for a chain of
//   dependent multiplication instructions.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_back_to_back_mul Checks ==========");

    // Test 1: 3 * 4
    // Expect: 12 (0x0C)
    REG_CHECK(5'd3, 32'h0000_000C);

    // Test 2: 12 * 4
    // Expect: 48 (0x30)
    REG_CHECK(5'd4, 32'h0000_0030);

    // Test 3: 48 * 3
    // Expect: 144 (0x90)
    REG_CHECK(5'd5, 32'h0000_0090);

    // Test 4: 144 * 144
    // Expect: 20736 (0x5100)
    REG_CHECK(5'd6, 32'h0000_5100);

    $display("========== M_back_to_back_mul Passed ==========\n");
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
