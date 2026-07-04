// ============================================================================
// beq_not_taken_no_trap_test user.sv
//
// BEQ not-taken must not trigger misaligned exception.
// Per RISC-V spec, only a TAKEN branch checks target alignment.
//
// Checks:
//   x20 = PASS, x8 = 0 (no trap), x6 = 0xAA, x1 preserved
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;
    $display("\n========== beq_not_taken_no_trap_test Checks ==========");
    REG_CHECK(5'd20, 32'h0000_05A5);
    REG_CHECK(5'd8,  32'h0000_0000);    // trap must not fire
    REG_CHECK(5'd6,  32'h0000_00AA);
    REG_CHECK(5'd1,  32'h0000_005A);
    $display("========== beq_not_taken_no_trap_test PASSED ==========\n");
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
