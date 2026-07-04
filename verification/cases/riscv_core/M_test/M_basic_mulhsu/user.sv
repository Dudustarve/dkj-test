// ============================================================================
// M_basic_mulhsu user.sv — Signed * Unsigned High Multiplication
//
// Checks:
//   1. -1 * 2 => High: -1
//   2. 1 * MaxUInt => High: 0
//   3. -1 * MaxUInt => High: -2
//
// Description:
//   Validates MULHSU instruction.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_basic_mulhsu Checks ==========");

    // Test 1: -1 * 2
    // High part of 0xFFFFFFFFFFFFFFFE is 0xFFFFFFFF
    REG_CHECK(5'd3, 32'hFFFF_FFFF);

    // Test 2: 1 * MaxUInt
    // High part of 0x00000000FFFFFFFF is 0
    REG_CHECK(5'd6, 32'h0000_0000);

    // Test 3: -1 * MaxUInt
    // High part of 0xFFFFFFFE00000001 is 0xFFFFFFFE
    REG_CHECK(5'd7, 32'hFFFF_FFFF);

    $display("========== M_basic_mulhsu Passed ==========\n");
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
    #100us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
