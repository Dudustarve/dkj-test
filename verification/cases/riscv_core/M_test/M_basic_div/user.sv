// ============================================================================
// M_basic_div user.sv — Signed Division Verification
//
// Checks:
//   1. Positive / Positive Division (20 / 3  =  6)
//   2. Negative / Positive Division (-20 / 3 = -6)
//   3. Negative / Negative Division (-20 / -3 = 6)
//
// Description:
//   Validates the signed division logic (DIV instruction).
//   RISC-V mandates truncation towards zero.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_basic_div Checks ==========");

    // Test 1: 20 / 3 = 6
    // Expect: 0x00000006
    REG_CHECK(5'd3, 32'h0000_0006);

    // Test 2: -20 / 3 = -6
    // Expect: 0xFFFFFFFA (-6)
    REG_CHECK(5'd6, 32'hFFFF_FFFA);

    // Test 3: -20 / -3 = 6
    // Expect: 0x00000006
    REG_CHECK(5'd9, 32'h0000_0006);

    $display("========== M_basic_div Passed ==========\n");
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
