// ============================================================================
// S_test user.sv — SW / SB / SH store verification
//
// Checks final DRAM state after all stores complete.
// Covers: SW full word, SB all 4 byte positions, SH both halfword positions.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== S_test DRAM Checks ==========");

    // x5 = 0x00FFF014, x5[7:0]=0x14, x5[15:0]=0xF014
    // After SW(all) + SB(byte0/1/2/3) + SH(half0/half1):
    DRAM_CHECK(10'd0, 32'h00FF_F014);   // SW + SB byte0 (0x14 overwrites 0x14, unchanged)
    DRAM_CHECK(10'd1, 32'h00FF_1414);   // SW + SB byte1 <- 0x14
    DRAM_CHECK(10'd2, 32'h0014_F014);   // SW + SB byte2 <- 0x14
    DRAM_CHECK(10'd3, 32'h14FF_F014);   // SW + SB byte3 <- 0x14
    DRAM_CHECK(10'd4, 32'h00FF_F014);   // SW + SH half0 (0xF014 overwrites 0xF014, unchanged)
    DRAM_CHECK(10'd5, 32'hF014_F014);   // SW + SH half1 <- 0xF014

    $display("========== S_test Passed ==========\n");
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

initial begin
    #100us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end

