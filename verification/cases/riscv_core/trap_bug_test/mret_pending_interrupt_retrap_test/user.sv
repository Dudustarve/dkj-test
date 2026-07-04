// ============================================================================
// mret_pending_interrupt_retrap_test — user.sv
//
// 【验证方法】
//   1. 复位后立即拉高 mtip_i
//   2. 等待 x20==PASS（handler 被调用 2 次后正常返回）
//   3. 检查 x15=2 (trap_count), x10=0x80000007 (mcause)
//   4. 释放 mtip_i
//
// 【Bug 检测原理】
//   如果 MRET 后 mtip 仍 pending 但 re-trap 未发生，
//   x15 只会是 1 而非 2 → user.sv 检查 FAIL。
// ============================================================================

// ---- 中断注入: 复位后拉高 mtip_i ----
initial begin
    wait(tbtop.sys_rst_n === 1'b1);
    repeat(3) @(posedge tbtop.sys_clk);
    force tbtop.U_CHIP_TOP.mtip_i = 1'b1;
    $display("[INJECT] mtip_i asserted for re-trap test");
end

// ---- 结果检查 ----
initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    // 释放 mtip_i
    release tbtop.U_CHIP_TOP.mtip_i;
    $display("[INJECT] mtip_i released");

    $display("\n========== mret_pending_interrupt_retrap_test Checks ==========");

    // mcause = machine timer interrupt
    REG_CHECK(5'd10, 32'h8000_0007);
    // trap_count = 2（进入 handler 2 次）
    REG_CHECK(5'd15, 32'h0000_0002);
    // PASS 标志
    REG_CHECK(5'd20, 32'h0000_05A5);

    $display("========== mret_pending_interrupt_retrap_test PASSED ==========\n");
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
