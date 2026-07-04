// ============================================================================
// M_basic_remu user.sv — Unsigned Remainder Verification
//
// Checks:
//   1. 20 % 3 = 2
//   2. MaxUInt % 5 = 0
//   3. MaxUInt % (MaxUInt-1) = 1
//
// Description:
//   Validates the unsigned remainder logic (REMU).
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_basic_remu Checks ==========");

    // Test 1: 20 % 3 = 2
    REG_CHECK(5'd3, 32'h0000_0002);

    // Test 2: MaxUInt % 5 = 0
    REG_CHECK(5'd6, 32'h0000_0000);

    // Test 3: MaxUInt % (MaxUInt-1) = 1
    REG_CHECK(5'd8, 32'h0000_0001);

    $display("========== M_basic_remu Passed ==========\n");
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
