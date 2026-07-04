// ============================================================================
// M_mem_mix user.sv — Mixed ALU, Memory, and M-Unit Operations
//
// Checks:
//   1. MUL Result (180)
//   2. DIV Result (30)
//   3. REM Result (0)
//   4. ALU Chain Results (Add, Xor, Or, And)
//   5. Memory Store/Load Loopback (37)
//
// Description:
//   Validates result correctness in a mixed instruction stream.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_mem_mix Checks ==========");

    // Test 1: MUL
    // Expect: 0xB4 (180)
    REG_CHECK(5'd5,  32'h0000_00B4);

    // Test 2: DIV
    // Expect: 0x1E (30)
    REG_CHECK(5'd6,  32'h0000_001E);

    // Test 3: REM
    // Expect: 0
    REG_CHECK(5'd7,  32'h0000_0000);

    // Test 4: ADDI result (30 + 5)
    // Expect: 0x23 (35)
    REG_CHECK(5'd8,  32'h0000_0023);

    // Test 5: XOR result (35 ^ 6)
    // Expect: 0x25 (37)
    REG_CHECK(5'd9,  32'h0000_0025);

    // Test 6: OR result (0 | 37)
    // Expect: 0x25 (37)
    REG_CHECK(5'd10, 32'h0000_0025);

    // Test 7: Memory Loadback result
    // Expect: 37
    REG_CHECK(5'd11, 32'h0000_0025);

    // Test 8: AND result (37 & 30)
    // Expect: 4
    REG_CHECK(5'd12, 32'h0000_0004);

    $display("========== M_mem_mix Passed ==========\n");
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
