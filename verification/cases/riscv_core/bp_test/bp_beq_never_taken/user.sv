// ============================================================================
// bp_beq_never_taken user.sv - same BEQ site repeatedly not-taken
//
// Checks:
//   1. x5  = 4  (loop iterations)
//   2. x10 = 4  (not-taken path executed every iteration)
//   3. x11 = 0  (taken-path poison never executed)
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== bp_beq_never_taken Checks ==========");

    REG_CHECK(5'd1,  32'h0000_0000);
    REG_CHECK(5'd2,  32'h0000_0001);
    REG_CHECK(5'd5,  32'h0000_0004);
    REG_CHECK(5'd6,  32'h0000_0004);
    REG_CHECK(5'd10, 32'h0000_0004);
    REG_CHECK(5'd11, 32'h0000_0000);

    $display("========== bp_beq_never_taken Passed ==========\n");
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