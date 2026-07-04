// ============================================================================
// Wrong_path_store_test user.sv — Verify wrong-path stores are suppressed
//
// Core bug: After a taken branch or jump, the instruction(s) already in the
//           pipeline (wrong path) must be flushed. If a wrong-path SW/SB
//           is NOT suppressed, it will corrupt DRAM sentinels.
//
// Checks:
//   T1: BEQ taken  → DRAM[10] must remain 0
//   T2: BNE taken  → DRAM[11] must remain 0
//   T3: JAL        → DRAM[12] must remain 0
//   T4: JALR       → DRAM[13] must remain 0
//   T5: BLT taken  → DRAM[14] must remain 0
//   T6: BEQ taken  → x20 must not be prematurely set (checked implicitly by
//       the fact that further checks run and all sentinels are clean)
//   x18 must remain 0 (multiple poison attempts)
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Wrong_path_store_test Checks ==========");

    // Landing indicators
    REG_CHECK(5'd4,  32'h0000_0001);    // T1 landed
    REG_CHECK(5'd7,  32'h0000_0002);    // T2 landed
    REG_CHECK(5'd8,  32'h0000_0003);    // T3 landed
    REG_CHECK(5'd10, 32'h0000_0004);    // T4 landed
    REG_CHECK(5'd13, 32'h0000_0005);    // T5 landed
    REG_CHECK(5'd16, 32'h0000_0006);    // T6 landed

    // DRAM sentinel checks — ALL must remain 0
    DRAM_CHECK(10'd10, 32'h0000_0000);  // T1: BEQ wrong-path SW suppressed
    DRAM_CHECK(10'd11, 32'h0000_0000);  // T2: BNE wrong-path SW suppressed
    DRAM_CHECK(10'd12, 32'h0000_0000);  // T3: JAL wrong-path SW suppressed
    DRAM_CHECK(10'd13, 32'h0000_0000);  // T4: JALR wrong-path SW suppressed
    DRAM_CHECK(10'd14, 32'h0000_0000);  // T5: BLT wrong-path SB suppressed

    // Poison register must remain 0
    REG_CHECK(5'd18, 32'h0000_0000);    // no wrong-path reg write escaped

    $display("========== Wrong_path_store_test Passed ==========\n");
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
