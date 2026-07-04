// ============================================================================
// interrupt_post_enable_mie_test — user.sv
//
// 【验证方法】
//   1. 复位后立即拉高 mtip_i（模拟 timer 中断 pending）
//   2. 汇编在 MIE=0 期间完成初始化，然后开启 MIE
//   3. 等待 x20==PASS，检查 x10=mcause, x15=trap_fired
//   4. 释放 mtip_i
//
// 【预期值】
//   x10 = 0x8000_0007 (machine timer interrupt)
//   x15 = 1           (handler 被执行)
//   x20 = 0x5A5       (PASS)
// ============================================================================

// ---- 中断注入: 复位后立即拉高 mtip_i ----
initial begin
    // 等待复位释放
    wait(tbtop.sys_rst_n === 1'b1);
    // 稍等几个周期让复位稳定
    repeat(3) @(posedge tbtop.sys_clk);
    // 拉高 mtip_i — 在 MIE=0 期间不会触发中断
    force tbtop.U_CHIP_TOP.mtip_i = 1'b1;
    $display("[INJECT] mtip_i asserted (MIE still 0, won't trap yet)");
end

// ---- 结果检查 ----
initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    // 释放 mtip_i
    release tbtop.U_CHIP_TOP.mtip_i;
    $display("[INJECT] mtip_i released");

    $display("\n========== interrupt_post_enable_mie_test Checks ==========");

    // mcause = machine timer interrupt
    REG_CHECK(5'd10, 32'h8000_0007);
    // trap_fired = 1
    REG_CHECK(5'd15, 32'h0000_0001);
    // PASS 标志
    REG_CHECK(5'd20, 32'h0000_05A5);

    $display("========== interrupt_post_enable_mie_test PASSED ==========\n");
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
    #2000us;
    $display("\n----------------------------------------");
    $display(" Timeout Error !!!!");
    $display("----------------------------------------\n");
    TEST_FAIL;
end
