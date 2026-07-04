// ============================================================================
// bp_ret_multi_callsite user.sv - one RET site, multiple caller addresses
//
// Checks:
//   1. x5  = 3  (returned to callsite A three times)
//   2. x6  = 3  (returned to callsite B three times)
//   3. x7  = 6  (callee entered six times)
//   4. x10/x11/x12 = 0 (all poison paths never executed)
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== bp_ret_multi_callsite Checks ==========");

    REG_CHECK(5'd5,  32'h0000_0003);
    REG_CHECK(5'd6,  32'h0000_0003);
    REG_CHECK(5'd7,  32'h0000_0006);
    REG_CHECK(5'd10, 32'h0000_0000);
    REG_CHECK(5'd11, 32'h0000_0000);
    REG_CHECK(5'd12, 32'h0000_0000);
    REG_CHECK(5'd13, 32'h0000_0003);
    REG_CHECK(5'd14, 32'h0000_0003);

    $display("========== bp_ret_multi_callsite Passed ==========\n");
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