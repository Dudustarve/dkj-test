// ============================================================================
// consecutive_exception_test user.sv
//
// Two consecutive exceptions (ECALL then EBREAK) handled correctly.
// Verifies CSR state is properly overwritten between traps.
//
// Checks:
//   trap_count=2, first mcause=11, second mcause=3
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;
    $display("\n========== consecutive_exception_test Checks ==========");
    REG_CHECK(5'd20, 32'h0000_05A5);
    REG_CHECK(5'd8,  32'h0000_0002);    // trap_count = 2
    REG_CHECK(5'd9,  32'h0000_000B);    // first mcause = 11 (ecall)
    REG_CHECK(5'd10, 32'h0000_0003);    // second mcause = 3 (ebreak)
    REG_CHECK(5'd6,  32'h0000_00AA);
    REG_CHECK(5'd7,  32'h0000_00CC);
    $display("========== consecutive_exception_test PASSED ==========\n");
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
