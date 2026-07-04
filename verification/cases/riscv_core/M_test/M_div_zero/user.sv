// ============================================================================
// M_div_zero user.sv — Division by Zero Verification
//
// Checks:
//   1. DIV by zero returns -1 (0xFFFFFFFF) per Spec
//   2. DIVU by zero returns max value (0xFFFFFFFF) per Spec
//   3. REM by zero returns the dividend (123) per Spec
//   4. REMU by zero returns the dividend (0x80000001) per Spec
//
// Description:
//   Ensures the divider state machine handles the zero-divisor case correctly
//   by returning the specific values mandated by the RISC-V ISA manual, without
//   hanging or trapping.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_div_zero Checks ==========");

    // Test 1: DIV / 0 -> -1
    // 0xFFFFFFFF
    REG_CHECK(5'd3, 32'hFFFF_FFFF);

    // Test 2: DIVU / 0 -> Max Unsigned
    // 0xFFFFFFFF
    REG_CHECK(5'd4, 32'hFFFF_FFFF);

    // Test 3: REM % 0 -> Dividend (Small positive)
    // 0x0000007B (123)
    REG_CHECK(5'd5, 32'h0000_007B);

    // Test 4: REMU % 0 -> Dividend (Large unsigned)
    // 0x80000001
    REG_CHECK(5'd7, 32'h8000_0001);

    $display("========== M_div_zero Passed ==========\n");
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
