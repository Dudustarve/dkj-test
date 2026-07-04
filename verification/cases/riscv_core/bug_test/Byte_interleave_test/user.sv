// ============================================================================
// Byte_interleave_test user.sv — Interleaved byte/half writes verification
//
// Core bug: When writing individual bytes/halves to the same word address,
//           the byte lane mask must be correct. If SB to byte1 accidentally
//           clears byte0, or SH to half1 corrupts half0, the final LW
//           will return an incorrect composite value.
//
// Checks:
//   T1: 4×SB to build 0xDEADBEEF, then LW / LB / LBU verify
//   T2: 2×SH to build 0x12345678, then LW / LH / LHU verify
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Byte_interleave_test Checks ==========");

    // T1: 4×SB → LW
    DRAM_CHECK(10'd0, 32'hDEAD_BEEF);   // DRAM[0] = 0xDEADBEEF
    REG_CHECK(5'd6,   32'hDEAD_BEEF);   // x6 = LW result

    // T1: individual byte reads
    REG_CHECK(5'd7,   32'hFFFF_FFEF);   // LB  byte0 sign-ext
    REG_CHECK(5'd8,   32'h0000_00EF);   // LBU byte0 zero-ext
    REG_CHECK(5'd9,   32'hFFFF_FFBE);   // LB  byte1 sign-ext
    REG_CHECK(5'd10,  32'h0000_00BE);   // LBU byte1 zero-ext
    REG_CHECK(5'd11,  32'hFFFF_FFAD);   // LB  byte2 sign-ext
    REG_CHECK(5'd12,  32'h0000_00AD);   // LBU byte2 zero-ext
    REG_CHECK(5'd13,  32'hFFFF_FFDE);   // LB  byte3 sign-ext
    REG_CHECK(5'd14,  32'h0000_00DE);   // LBU byte3 zero-ext

    // T2: 2×SH → LW
    DRAM_CHECK(10'd1, 32'h1234_5678);   // DRAM[1] = 0x12345678
    REG_CHECK(5'd17,  32'h1234_5678);   // x17 = LW result

    // T2: half reads
    REG_CHECK(5'd15,  32'h0000_5678);   // LH  half0 (0x5678, positive)
    REG_CHECK(5'd16,  32'h0000_1234);   // LHU half1 (0x1234)

    $display("========== Byte_interleave_test Passed ==========\n");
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
