// ============================================================================
// M_mix_mul_div user.sv — Mixed MUL/DIV Operation Chain
//
// Checks:
//   1. Initial MUL result (729)
//   2. DIV result using MUL result (81)
//   3. REM result using MUL result (0)
//   4. Second MUL result using DIV result (729)
//   5. Final DIVU result (9)
//
// Description:
//   Validates that the processor can handle a dependency chain jumping
//   between Multiplication and Division units.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_mix_mul_div Checks ==========");

    // Test 1: 81 * 9
    // Expect: 729 (0x2D9)
    REG_CHECK(5'd3, 32'h0000_02D9);

    // Test 2: 729 / 9
    // Expect: 81 (0x51)
    REG_CHECK(5'd4, 32'h0000_0051);

    // Test 3: 729 % 9
    // Expect: 0
    REG_CHECK(5'd5, 32'h0000_0000);

    // Test 4: 81 * 9
    // Expect: 729 (0x2D9)
    REG_CHECK(5'd6, 32'h0000_02D9);

    // Test 5: 729 / 81
    // Expect: 9
    REG_CHECK(5'd7, 32'h0000_0009);

    $display("========== M_mix_mul_div Passed ==========\n");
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
