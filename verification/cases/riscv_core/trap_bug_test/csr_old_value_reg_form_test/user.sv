// ============================================================================
// csr_old_value_reg_form_test — user.sv
//
// 【验证目标】
//   CSRRW/CSRRS/CSRRC 的 rd 寄存器必须读回 CSR 的 *旧值*（old value）。
//   如果 RTL 错误地把 next-state 路由到 rd, 这些检查会抓到 bug。
//
// 【预期值推导】
//   mscratch 初始 = 0x1122_3344
//   CSRRW x6, mscratch, x5(0x5566_7788) → x6 = 0x1122_3344  mscratch→0x5566_7788
//   CSRRS x8, mscratch, x7(0x0000_0001) → x8 = 0x5566_7788  mscratch→0x5566_7789
//   CSRRC x10, mscratch, x9(0x0000_0001)→ x10= 0x5566_7789  mscratch→0x5566_7788
//   CSRR  x11, mscratch                 → x11= 0x5566_7788
// ============================================================================

initial begin
    // 等待汇编程序运行完成（x20=PASS 标志）
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== csr_old_value_reg_form_test Checks ==========");

    // 确认整体 PASS 标志
    REG_CHECK(5'd20, 32'h0000_05A5);

    // CSRRW: x6 = old mscratch（初始值 0x1122_3344）
    REG_CHECK(5'd6,  32'h1122_3344);

    // CSRRS: x8 = old mscratch（CSRRW 写入后的 0x5566_7788）
    REG_CHECK(5'd8,  32'h5566_7788);

    // CSRRC: x10 = old mscratch（CSRRS set 后的 0x5566_7789）
    REG_CHECK(5'd10, 32'h5566_7789);

    // 最终 mscratch 值: x11 = 0x5566_7788（CSRRC 清除 bit0）
    REG_CHECK(5'd11, 32'h5566_7788);

    $display("========== csr_old_value_reg_form_test PASSED ==========\n");
    TEST_PASS;
end

// ---- 通用寄存器检查 task ----
task REG_CHECK;
    input [4:0]  addr;
    input [31:0] edata;
    logic [31:0] rdata;

    rdata = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[addr];
    if (rdata !== edata) begin
        $display("* x%0d: got %08h | exp %08h => FAIL!", addr, rdata, edata);
        #1us;
        TEST_FAIL;
    end
    $display("* x%0d: got %08h | exp %08h => OK", addr, rdata, edata);
endtask

// ---- 超时保护 ----
initial begin
    #1000us;
    $display("\n----------------------------------------");
    $display(" Timeout Error !!!!");
    $display("----------------------------------------\n");
    TEST_FAIL;
end
