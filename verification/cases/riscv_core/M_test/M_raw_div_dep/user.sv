// ============================================================================
// M_raw_div_dep user.sv — Read-After-Write Dependency on Division
//
// Checks:
//   1. DIV Result (14)
//   2. ALU Result dependent on DIV (15)
//   3. REM Result (2)
//   4. ALU Result dependent on REM (17)
//   5. Delayed Use Result (16)
//
// Description:
//   Validates that the pipeline correctly stalls dependent instructions
//   waiting for the multi-cycle division unit to finish.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_raw_div_dep Checks ==========");

    // Test 1: DIV result
    // Expect: 14 (0x0E)
    REG_CHECK(5'd3, 32'h0000_000E);

    // Test 2: Dependent Add (14 + 1)
    // Expect: 15 (0x0F)
    REG_CHECK(5'd4, 32'h0000_000F);

    // Test 3: REM result
    // Expect: 2
    REG_CHECK(5'd5, 32'h0000_0002);

    // Test 4: Dependent Add (2 + 15)
    // Expect: 17 (0x11)
    REG_CHECK(5'd6, 32'h0000_0011);

    // Test 5: Delayed dependent add (14 + 2)
    // Expect: 16 (0x10)
    REG_CHECK(5'd8, 32'h0000_0010);

    $display("========== M_raw_div_dep Passed ==========\n");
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
