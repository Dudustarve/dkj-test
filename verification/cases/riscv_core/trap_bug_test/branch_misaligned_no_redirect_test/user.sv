// ============================================================================
// branch_misaligned_no_redirect_test — user.sv
//
// 【验证内容】
//   JALR 到 misaligned 目标地址必须触发 trap 而不是实际跳转。
//
// 【检查项】
//   1. x10 = 0              : mcause = Instruction Address Misaligned
//   2. x1  = 0x5A           : older 指令已退休
//   3. x6  = 0xAA           : resume 签名（mret 成功返回）
//   4. x20 = 0x5A5          : PASS
//   5. x12 (mtval) bit[1]=1 : 确认目标地址确实 misaligned
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== branch_misaligned_no_redirect_test Checks ==========");

    REG_CHECK(5'd10, 32'h0000_0000);    // mcause = 0 (inst addr misaligned)
    REG_CHECK(5'd1,  32'h0000_005A);    // older ADDI 退休
    REG_CHECK(5'd6,  32'h0000_00AA);    // resume 签名
    REG_CHECK(5'd20, 32'h0000_05A5);    // PASS

    // 检查 mtval(x12) 的 bit[1:0] == 2（misaligned 目标地址）
    if ((tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[12] & 32'h3) !== 32'h2) begin
        $display("* x12 (mtval) bit[1:0]: %h | EXP bit[1:0]=2 => FAIL!",
                 tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[12] & 32'h3);
        #1us;
        TEST_FAIL;
    end
    $display("* x12 (mtval): %h | bit[1:0]=2 => OK",
             tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[12]);

    $display("========== branch_misaligned_no_redirect_test PASSED ==========\n");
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
