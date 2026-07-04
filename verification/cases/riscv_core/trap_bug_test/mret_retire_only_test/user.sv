// ============================================================================
// mret_retire_only_test — user.sv
//
// 【验证内容】
//   MRET 只在 WB 退休，older 指令先完成，mstatus 正确恢复。
//
// 【检查项】
//   1. x1  = 0x5A  : handler 中的 older ADDI 都退休
//   2. x10 = 11    : mcause = ecall (trap 正确进入)
//   3. x6  = 0xAA  : resume 签名
//   4. x15 = 0x8   : MIE 被 MRET 恢复为 1
//   5. x20 = 0x5A5 : PASS
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== mret_retire_only_test Checks ==========");

    REG_CHECK(5'd1,  32'h0000_005A);    // older ADDI 都退休
    REG_CHECK(5'd10, 32'h0000_000B);    // mcause = 11 (ecall)
    REG_CHECK(5'd6,  32'h0000_00AA);    // resume 签名
    REG_CHECK(5'd15, 32'h0000_0008);    // mstatus.MIE 恢复为 1
    REG_CHECK(5'd20, 32'h0000_05A5);    // PASS

    $display("========== mret_retire_only_test PASSED ==========\n");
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
