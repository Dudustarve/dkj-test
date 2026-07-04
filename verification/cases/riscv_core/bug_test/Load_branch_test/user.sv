// ============================================================================
// Load_branch_test user.sv — Load result consumed by branch
//
// Core bug: Branch instruction takes its rs1/rs2 comparison operands from
//           a load result that may not have arrived yet (load-use stall
//           missing) or uses a stale forwarded value.
//
// Checks:
//   T1: load → BEQ (rs1 from load)
//   T2: load → BNE (rs2 from load)
//   T3: load → BLT (signed)
//   T4: load → BGE (not taken, fallthrough correct)
//   T5: two loads → BEQ (both operands from loads)
//   T6: load → ALU → branch chain
//   T7: load → 1-gap → branch
//   Poison DRAM[10-13] must remain 0
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Load_branch_test Checks ==========");

    // Landing indicators
    REG_CHECK(5'd5,  32'h0000_0001);    // T1 landed
    REG_CHECK(5'd7,  32'h0000_0002);    // T2 landed
    REG_CHECK(5'd9,  32'h0000_0003);    // T3 landed
    REG_CHECK(5'd11, 32'h0000_0004);    // T4 fallthrough correct
    REG_CHECK(5'd14, 32'h0000_0005);    // T5 landed
    REG_CHECK(5'd16, 32'h0000_0006);    // T6 landed

    // Load values correct
    REG_CHECK(5'd4,  32'h0000_0064);    // x4  = 100 (loaded)
    REG_CHECK(5'd6,  32'h0000_00C8);    // x6  = 200 (loaded)
    REG_CHECK(5'd8,  32'h0000_0032);    // x8  = 50  (loaded)
    REG_CHECK(5'd15, 32'h0000_0064);    // x15 = 100 (50+50)

    // DRAM results stored correctly
    DRAM_CHECK(10'd3, 32'h0000_0001);   // DRAM[3] = 1 (T1 result)
    DRAM_CHECK(10'd4, 32'h0000_0002);   // DRAM[4] = 2 (T2 result)
    DRAM_CHECK(10'd5, 32'h0000_0003);   // DRAM[5] = 3 (T3 result)

    // Poison DRAM sentinels must remain 0
    DRAM_CHECK(10'd10, 32'h0000_0000);  // T1 wrong-path store suppressed
    DRAM_CHECK(10'd11, 32'h0000_0000);  // T2 wrong-path store suppressed
    DRAM_CHECK(10'd12, 32'h0000_0000);  // T3 wrong-path store suppressed
    DRAM_CHECK(10'd13, 32'h0000_0000);  // T4 poison store suppressed

    // Poison register
    REG_CHECK(5'd18, 32'h0000_0000);    // no wrong-path poison executed

    $display("========== Load_branch_test Passed ==========\n");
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
