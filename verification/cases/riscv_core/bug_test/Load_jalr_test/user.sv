// ============================================================================
// Load_jalr_test user.sv — Load result as JALR base address
//
// Core bug: JALR base register comes from a load, requiring a stall cycle.
//           If the stall is missing or the forwarded value is wrong, JALR
//           jumps to a garbage address.
//
// Checks:
//   T1: load → immediate JALR (tightest load-use + JALR)
//   T2: load → 1-gap → JALR
//   T3: load → ALU → JALR chain
//   T4: load → JALR with rd=x0
//   Poison DRAM[10-13] must remain 0
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Load_jalr_test Checks ==========");

    // Landing indicators
    REG_CHECK(5'd4,  32'h0000_0001);    // T1 landed
    REG_CHECK(5'd8,  32'h0000_0002);    // T2 landed
    REG_CHECK(5'd12, 32'h0000_0003);    // T3 landed
    REG_CHECK(5'd15, 32'h0000_0004);    // T4 landed

    // Poison register must remain 0
    REG_CHECK(5'd18, 32'h0000_0000);    // no wrong-path poison

    // Poison DRAM sentinels must remain 0
    DRAM_CHECK(10'd10, 32'h0000_0000);  // T1 wrong-path suppressed
    DRAM_CHECK(10'd11, 32'h0000_0000);  // T2 wrong-path suppressed
    DRAM_CHECK(10'd12, 32'h0000_0000);  // T3 wrong-path suppressed
    DRAM_CHECK(10'd13, 32'h0000_0000);  // T4 wrong-path suppressed

    $display("========== Load_jalr_test Passed ==========\n");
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
