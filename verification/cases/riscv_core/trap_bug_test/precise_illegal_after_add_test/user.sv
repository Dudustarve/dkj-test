// ============================================================================
// precise_illegal_after_add_test — user.sv
//
// 【验证内容】
//   精确异常核心语义：older ADDI 指令必须在非法指令 trap 前完成退休。
//
// 【检查项】
//   1. x1  = 0x5A  : 两条 older ADDI 都已退休（0x55+5=0x5A）
//   2. x10 = 2     : mcause = illegal instruction
//   3. x12 = 0xFFFFFFFF : mtval = 非法指令编码
//   4. x6  = 0xAA  : mret 成功返回到 resume
//   5. x20 = 0x5A5 : 测试 PASS
//
// 【不硬编码 mepc 的原因】
//   la 伪指令可能展开为 lui+addi（8字节）或 auipc+addi（8字节），
//   因此非法指令的绝对 PC 地址取决于链接结果，不宜硬编码。
//   改用 mtval 来间接验证 trap 确实由该非法指令触发。
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== precise_illegal_after_add_test Checks ==========");

    // 核心：older 指令的 GPR 写回必须在 trap 前完成
    REG_CHECK(5'd1,  32'h0000_005A);    // 两条 ADDI 退休: 0x55+5=0x5A
    REG_CHECK(5'd10, 32'h0000_0002);    // mcause = 2 (illegal instruction)
    REG_CHECK(5'd12, 32'hFFFF_FFFF);    // mtval = 非法指令编码 0xFFFFFFFF
    REG_CHECK(5'd6,  32'h0000_00AA);    // resume 到达签名
    REG_CHECK(5'd20, 32'h0000_05A5);    // PASS

    $display("========== precise_illegal_after_add_test PASSED ==========\n");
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
