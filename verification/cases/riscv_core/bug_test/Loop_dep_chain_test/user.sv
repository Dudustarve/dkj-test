// ============================================================================
// Loop_dep_chain_test user.sv — Dependency chains inside loops
//
// Core bug: Loops stress the pipeline differently than straight-line code:
//   - Backward branch flush every iteration
//   - Forwarding paths exercised repeatedly
//   - Load-use stalls in tight loops
//   - Accumulator chains require correct forwarding across iterations
//
// Checks:
//   T1: Array store loop → DRAM[0..4] = {10,11,12,13,14}
//   T2: Accumulator with load → sum = 60
//   T3: Fibonacci → fib(7)=13, fib(8)=21
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Loop_dep_chain_test Checks ==========");

    // T1: Array store loop
    DRAM_CHECK(10'd0, 32'h0000_000A);   // DRAM[0] = 10
    DRAM_CHECK(10'd1, 32'h0000_000B);   // DRAM[1] = 11
    DRAM_CHECK(10'd2, 32'h0000_000C);   // DRAM[2] = 12
    DRAM_CHECK(10'd3, 32'h0000_000D);   // DRAM[3] = 13
    DRAM_CHECK(10'd4, 32'h0000_000E);   // DRAM[4] = 14

    // Loop 1 final state
    REG_CHECK(5'd1,  32'h0000_0005);    // x1 = 5 (i = limit)
    REG_CHECK(5'd3,  32'h0000_0014);    // x3 = 20 (addr = 5*4)

    // T2: Accumulator sum = 10+11+12+13+14 = 60
    REG_CHECK(5'd5,  32'h0000_003C);    // x5 = 60
    DRAM_CHECK(10'd5, 32'h0000_003C);   // DRAM[5] = 60

    // T3: Fibonacci
    REG_CHECK(5'd10, 32'h0000_000D);    // x10 = 13 (fib(7))
    REG_CHECK(5'd11, 32'h0000_0015);    // x11 = 21 (fib(8))
    DRAM_CHECK(10'd6, 32'h0000_000D);   // DRAM[6] = 13
    DRAM_CHECK(10'd7, 32'h0000_0015);   // DRAM[7] = 21

    $display("========== Loop_dep_chain_test Passed ==========\n");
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
