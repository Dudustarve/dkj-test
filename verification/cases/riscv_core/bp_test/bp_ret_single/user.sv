// ============================================================================
// bp_ret_single user.sv — single-level call/ret prediction smoke test
//
// Checks:
//   1. x1  = caller return address
//   2. x5  = 3  (returned to caller 3 times)
//   3. x7  = 3  (function entered 3 times)
//   4. x10 = 0  (poison after RET never executed)
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== bp_ret_single Checks ==========");

    REG_CHECK(5'd1,  32'h0000_0014);
    REG_CHECK(5'd5,  32'h0000_0003);
    REG_CHECK(5'd6,  32'h0000_0003);
    REG_CHECK(5'd7,  32'h0000_0003);
    REG_CHECK(5'd10, 32'h0000_0000);

    $display("========== bp_ret_single Passed ==========\n");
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
