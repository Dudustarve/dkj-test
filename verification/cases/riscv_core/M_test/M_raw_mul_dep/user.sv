// ============================================================================
// M_raw_mul_dep user.sv — Read-After-Write Dependency on Multiplication
//
// Checks:
//   1. MUL Result (143)
//   2. ALU consuming MUL result (148)
//   3. MUL consuming ALU result (1628)
//   4. Final accumulation (1771)
//
// Description:
//   Validates the forwarding/stall logic for multiplication results involving
//   short dependency chains.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_raw_mul_dep Checks ==========");

    // Test 1: 11 * 13
    // Expect: 143 (0x8F)
    REG_CHECK(5'd3, 32'h0000_008F);

    // Test 2: 143 + 5
    // Expect: 148 (0x94)
    REG_CHECK(5'd4, 32'h0000_0094);

    // Test 3: 148 * 11
    // Expect: 1628 (0x65C)
    REG_CHECK(5'd5, 32'h0000_065C);

    // Test 4: 1628 + 143
    // Expect: 1771 (0x6EB)
    REG_CHECK(5'd6, 32'h0000_06EB);

    $display("========== M_raw_mul_dep Passed ==========\n");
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
