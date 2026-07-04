// ============================================================================
// M_write_x0 user.sv — Suppression of Writes to Zero Register
//
// Checks:
//   1. x0 is physically 0 (though this is hard to check directly via regs array usually, we rely on effects)
//   2. x3 (reading x0 after MUL) is 7
//   3. x4 (reading x0 after DIV) is 6
//   4. x5 (copy of x0) is 0
//
// Description:
//   Validates that the M-Extension unit correctly handles the x0 destination
//   hardwiring requirements.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_write_x0 Checks ==========");

    // Address 0 check (usually index 0 of array)
    REG_CHECK(5'd0, 32'h0000_0000);

    // Test 2: Result of 'add x3, x0, x1' immediate after 'mul x0...'
    // If mul forwarded 42 into x0 place, x3 would be 49. It must be 7.
    REG_CHECK(5'd3, 32'h0000_0007);

    // Test 3: Result of 'add x4, x0, x2' immediately after 'div x0...'
    // If div forwarded 1 into x0 place, x4 would be 7. It must be 6.
    REG_CHECK(5'd4, 32'h0000_0006);

    // Test 4: Explicit copy of x0
    REG_CHECK(5'd5, 32'h0000_0000);

    $display("========== M_write_x0 Passed ==========\n");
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
