// ============================================================================
// M_back_to_back_div user.sv — Back-to-Back Division Operations
//
// Checks:
//   1. First Division Result (100)
//   2. Second Division Result (Dependent on first) (10)
//   3. Remainder Result (Dependent on first) (0)
//   4. Third Division Result (Dependent on second) (100)
//
// Description:
//   Validates that the processor correctly handles a stream of multi-cycle
//   division instructions without dropping requests or corrupting data.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_back_to_back_div Checks ==========");

    // Test 1: 1000 / 10
    // Expect: 100 (0x64)
    REG_CHECK(5'd3, 32'h0000_0064);

    // Test 2: 100 / 10
    // Expect: 10 (0x0A)
    REG_CHECK(5'd4, 32'h0000_000A);

    // Test 3: 1000 % 100
    // Expect: 0
    REG_CHECK(5'd5, 32'h0000_0000);

    // Test 4: 1000 / 10
    // Expect: 100 (0x64)
    REG_CHECK(5'd6, 32'h0000_0064);

    $display("========== M_back_to_back_div Passed ==========\n");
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
