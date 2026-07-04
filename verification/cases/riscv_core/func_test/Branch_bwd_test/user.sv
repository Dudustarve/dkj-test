// ============================================================================
// Branch_bwd_test user.sv — Backward branch (loop) verification
//
// Checks:
//   1. Simple count-up loop: final counter = 5
//   2. Accumulator loop: sum 1+2+3+4 = 10
//   3. Forward/backward branch mix: counter = 3
//   4. All results stored to DRAM correctly
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Branch_bwd_test Checks ==========");

    // Test 1: count-up loop
    REG_CHECK(5'd1,  32'h0000_0005);    // x1 = 5 (loop counter)
    REG_CHECK(5'd2,  32'h0000_0005);    // x2 = 5 (limit)
    DRAM_CHECK(10'd0, 32'h0000_0005);   // DRAM[0] = 5

    // Test 2: accumulator loop
    REG_CHECK(5'd3,  32'h0000_000A);    // x3 = 10 (1+2+3+4)
    REG_CHECK(5'd4,  32'h0000_0004);    // x4 = 4  (counter)
    REG_CHECK(5'd5,  32'h0000_0004);    // x5 = 4  (limit)
    DRAM_CHECK(10'd1, 32'h0000_000A);   // DRAM[1] = 10

    // Test 3: forward/backward mix
    REG_CHECK(5'd6,  32'h0000_0003);    // x6 = 3 (exit at 3)
    REG_CHECK(5'd7,  32'h0000_0003);    // x7 = 3 (exit condition)
    DRAM_CHECK(10'd2, 32'h0000_0003);   // DRAM[2] = 3

    $display("========== Branch_bwd_test Passed ==========\n");
    TEST_PASS;
end

task DRAM_CHECK;
    input [9:0]  addr;
    input [31:0] edata;
    logic [31:0] rdata;

    rdata = `TB_DRAM.mem_array[addr];
    if (rdata !== edata) begin
        $display("* DRAM[%0d]: %h | EXP: %h => FAIL!", addr, rdata, edata);
        #1us;
        TEST_FAIL;
    end
    $display("* DRAM[%0d]: %h | EXP: %h => OK", addr, rdata, edata);
endtask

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
