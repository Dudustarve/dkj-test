
// ============================================================================
// Blt_test user.sv — BLT taken / not-taken / signed-negative verification
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Blt_test Checks ==========");

    // Setup registers
    REG_CHECK(5'd1,  32'h0004_0000);    // x1
    REG_CHECK(5'd2,  32'h0004_0000);    // x2
    REG_CHECK(5'd3,  32'h0005_0000);    // x3
    REG_CHECK(5'd4,  32'hFFFF_FFFF);    // x4 = -1

    // Test 1: BLT taken (x1 < x3) — poison1 skipped
    REG_CHECK(5'd10, 32'h0000_0000);    // x10 = 0 (poison1 not executed)
    REG_CHECK(5'd5,  32'h0000_0001);    // x5 = 1 (taken target)

    // Test 2: BLT not-taken (x1 == x2) — fall through
    REG_CHECK(5'd6,  32'h0000_0002);    // x6 = 2 (fall-through executed)
    REG_CHECK(5'd11, 32'h0000_0000);    // x11 = 0 (poison2 not executed)

    // Test 3: BLT taken with negative (x4=-1 < x1)
    REG_CHECK(5'd12, 32'h0000_0000);    // x12 = 0 (poison3 not executed)
    REG_CHECK(5'd7,  32'h0000_0003);    // x7 = 3 (negative BLT target)

    $display("========== Blt_test Passed ==========\n");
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

