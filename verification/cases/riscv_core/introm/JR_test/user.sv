// ============================================================================
// JR_test user.sv — JALR (jump-and-link register) verification
//
// Checks:
//   1. ra (x1) = JALR link address (JALR_PC + 4)
//   2. Poison writes did NOT execute
//   3. After forced conflict eviction in main.s, dirty data must sink to DRAM
// ============================================================================

initial begin
    // Wait for completion marker
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== JR_test Checks ==========");

    // Register checks
    REG_CHECK(5'd1,  32'h0000_001C);    // ra = JALR_PC(0x18)+4 = 0x1C
    REG_CHECK(5'd6,  32'h0123_4000);    // x6 unchanged
    REG_CHECK(5'd7,  32'h0876_5004);    // x7 unchanged
    REG_CHECK(5'd8,  32'hFFFF_FFFF);    // x8 poison value (not used to corrupt DRAM)

    // DRAM checks — after forced eviction/write-back in main.s,
    // final DRAM values must reflect only SW + SB (poison SW skipped)
    DRAM_CHECK(10'd0, 32'h0100_4000);   // SW(0x01234000) + SB byte2(0x00)
    DRAM_CHECK(10'd1, 32'h0476_5004);   // SW(0x08765004) + SB byte3(0x04)

    $display("========== JR_test Passed ==========\n");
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


