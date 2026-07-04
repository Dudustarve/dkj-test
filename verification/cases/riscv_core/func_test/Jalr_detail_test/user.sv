// ============================================================================
// Jalr_detail_test user.sv — JALR advanced verification
//
// Checks:
//   1. JALR bit0 clearing: odd target → bit0 forced to 0
//   2. JALR base from immediately prior ALU (forwarding to JALR)
//   3. JALR with negative immediate offset
//   4. Link addresses (PC+4) correct for all three JALRs
//   5. Poison registers remain 0 (wrong-path not executed)
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Jalr_detail_test Checks ==========");

    // Test 1: JALR bit0 clearing
    REG_CHECK(5'd2,  32'h0000_000C);    // x2 = link addr = 0x08+4 = 0x0C
    REG_CHECK(5'd3,  32'h0000_0001);    // x3 = 1 (landed at 0x14)

    // Test 2: JALR base forwarded from prior ALU
    REG_CHECK(5'd5,  32'h0000_0024);    // x5 = link addr = 0x20+4 = 0x24
    REG_CHECK(5'd6,  32'h0000_0002);    // x6 = 2 (landed at 0x28)

    // Test 3: JALR with negative immediate
    REG_CHECK(5'd8,  32'h0000_0038);    // x8 = link addr = 0x34+4 = 0x38
    REG_CHECK(5'd9,  32'h0000_0003);    // x9 = 3 (landed at 0x3C)

    // Poison checks (ALL must remain 0)
    REG_CHECK(5'd10, 32'h0000_0000);    // T1 poison not executed
    REG_CHECK(5'd11, 32'h0000_0000);    // T2 poison not executed
    REG_CHECK(5'd12, 32'h0000_0000);    // T3 poison not executed

    $display("========== Jalr_detail_test Passed ==========\n");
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
