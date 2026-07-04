// ============================================================================
// Bge_test user.sv — BGE (signed >=) branch verification
//
// Checks:
//   1. Taken paths reached (x5, x6, x8 set)
//   2. Not-taken fall-throughs executed (x7, x9 set)
//   3. Poison registers remain zero (x10, x11, x12)
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Bge_test Checks ==========");

    // Setup registers
    REG_CHECK(5'd1,  32'h0000_0005);    // x1 = 5
    REG_CHECK(5'd2,  32'h0000_0005);    // x2 = 5
    REG_CHECK(5'd3,  32'h0000_000A);    // x3 = 10
    REG_CHECK(5'd4,  32'hFFFF_FFFD);    // x4 = -3

    // Test results
    REG_CHECK(5'd5,  32'h0000_0001);    // T1: BGE taken (equal)
    REG_CHECK(5'd6,  32'h0000_0002);    // T2: BGE taken (greater)
    REG_CHECK(5'd7,  32'h0000_0003);    // T3: BGE not-taken (fall-through)
    REG_CHECK(5'd8,  32'h0000_0004);    // T4: BGE taken (pos >= neg)
    REG_CHECK(5'd9,  32'h0000_0005);    // T5: BGE not-taken (fall-through)

    // Poison checks (must remain 0)
    REG_CHECK(5'd10, 32'h0000_0000);    // T1 poison not executed
    REG_CHECK(5'd11, 32'h0000_0000);    // T2 poison not executed
    REG_CHECK(5'd12, 32'h0000_0000);    // T4 poison not executed

    $display("========== Bge_test Passed ==========\n");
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
    #1000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
