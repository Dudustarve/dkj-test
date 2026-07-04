// ============================================================================
// Stall_flush_coexist_test user.sv — Load-use stall + branch flush timing
//
// Core bug: When a load-use stall and a branch flush need to happen
//           simultaneously, the pipeline's priority logic must handle
//           both correctly. Common bugs:
//   - Flush cancels the stall → load data not ready → garbage
//   - Stall delays the flush → wrong-path instruction commits
//   - Both signals fight → pipeline deadlock or corruption
//
// Checks:
//   T1: load → BEQ taken (stall+flush)
//   T2: load → BNE not-taken (stall only)
//   T3: load → BLT taken with negative
//   T4: two loads → branch
//   T5: load → ALU → branch
//   Sentinels DRAM[10-12] must remain 0
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Stall_flush_coexist_test Checks ==========");

    // Landing indicators
    REG_CHECK(5'd4,  32'h0000_0001);    // T1 landed
    REG_CHECK(5'd6,  32'h0000_0002);    // T2 fallthrough correct
    REG_CHECK(5'd9,  32'h0000_0003);    // T3 landed
    REG_CHECK(5'd12, 32'h0000_0004);    // T4 landed
    REG_CHECK(5'd14, 32'h0000_0005);    // T5 landed

    // Load values
    REG_CHECK(5'd3,  32'h0000_0064);    // x3  = 100
    REG_CHECK(5'd5,  32'h0000_0064);    // x5  = 100
    REG_CHECK(5'd8,  32'hFFFF_FFCE);    // x8  = -50 (0xFFFFFFCE)
    REG_CHECK(5'd13, 32'h0000_00C8);    // x13 = 200 (100+100)

    // Poison sentinels
    DRAM_CHECK(10'd10, 32'h0000_0000);  // T1 wrong-path suppressed
    DRAM_CHECK(10'd11, 32'h0000_0000);  // T2 poison not taken
    DRAM_CHECK(10'd12, 32'h0000_0000);  // T3 wrong-path suppressed

    // Poison register
    REG_CHECK(5'd18, 32'h0000_0000);    // no poison executed

    $display("========== Stall_flush_coexist_test Passed ==========\n");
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
