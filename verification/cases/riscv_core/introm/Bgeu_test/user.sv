// ============================================================================
// Bgeu_test user.sv — BGEU (unsigned >=) branch verification
//
// Key: 0xFFFFFFFF is largest unsigned, so BGEU(0xFFFFFFFF, 5) = taken.
//      This is the opposite of BGE where 0xFFFFFFFF = -1 < 5.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Bgeu_test Checks ==========");

    // Setup
    REG_CHECK(5'd1,  32'h0000_0005);    // x1 = 5
    REG_CHECK(5'd2,  32'h0000_0005);    // x2 = 5
    REG_CHECK(5'd3,  32'hFFFF_FFFF);    // x3 = max unsigned
    REG_CHECK(5'd4,  32'h0000_0001);    // x4 = 1

    // Test results
    REG_CHECK(5'd5,  32'h0000_0001);    // T1: BGEU taken (equal)
    REG_CHECK(5'd6,  32'h0000_0002);    // T2: BGEU taken (max >= 5)
    REG_CHECK(5'd7,  32'h0000_0003);    // T3: BGEU not-taken (1 < 5)
    REG_CHECK(5'd8,  32'h0000_0004);    // T4: BGEU not-taken (0 < 1)
    REG_CHECK(5'd9,  32'h0000_0005);    // T5: BGEU taken (0 >= 0)

    // Poison checks
    REG_CHECK(5'd10, 32'h0000_0000);    // T1 poison not executed
    REG_CHECK(5'd11, 32'h0000_0000);    // T2 poison not executed
    REG_CHECK(5'd12, 32'h0000_0000);    // T5 poison not executed

    $display("========== Bgeu_test Passed ==========\n");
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
