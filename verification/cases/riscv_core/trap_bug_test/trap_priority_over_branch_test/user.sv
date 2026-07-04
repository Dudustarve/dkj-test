// ============================================================================
// trap_priority_over_branch_test — user.sv
//
// 【验证内容】
//   WB trap redirect 必须优先于 ID branch redirect。
//   如果 branch 错误地赢了，x20 会被设为 0xDEAD（在 branch_target 中）。
//
// 【检查项】
//   1. x10 = 6     : mcause = Store Address Misaligned
//   2. x1  = 0x5A  : older 签名
//   3. x6  = 0xAA  : resume 签名（走了 trap→handler→resume 路径）
//   4. x20 = 0x5A5 : PASS（没有走 branch_target 路径）
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== trap_priority_over_branch_test Checks ==========");

    REG_CHECK(5'd10, 32'h0000_0006);    // mcause = 6 (store misaligned)
    REG_CHECK(5'd1,  32'h0000_005A);    // older 签名
    REG_CHECK(5'd6,  32'h0000_00AA);    // resume 签名
    REG_CHECK(5'd20, 32'h0000_05A5);    // PASS

    $display("========== trap_priority_over_branch_test PASSED ==========\n");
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
