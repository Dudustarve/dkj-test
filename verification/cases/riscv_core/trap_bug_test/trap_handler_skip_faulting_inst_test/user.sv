// ============================================================================
// trap_handler_skip_faulting_inst_test — user.sv
//
// 【验证方法】
//   等待 x20==PASS，检查：
//   1. x10 = 3 (mcause = breakpoint/EBREAK)
//   2. x1  = 0x5A (older instruction 正常 commit)
//   3. x6  = 0xAA (MRET 返回到 EBREAK 的下一条, 非 EBREAK 本身)
//   4. x15 = 1 (handler 只进入 1 次, 非无限循环)
//
// 【Bug 检测】
//   - 若 MRET 返回到 EBREAK → 无限 trap → 超时 FAIL
//   - 若 mepc 保存错误 → MRET 到错误位置 → x6 != 0xAA → FAIL
//   - 若 csrw mepc 未 commit → MRET 到原 EBREAK → 无限 trap
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== trap_handler_skip_faulting_inst_test Checks ==========");

    // mcause = 3 (EBREAK / breakpoint)
    REG_CHECK(5'd10, 32'h0000_0003);
    // older instruction committed
    REG_CHECK(5'd1,  32'h0000_005A);
    // post-handler instruction executed (MRET returned to correct PC)
    REG_CHECK(5'd6,  32'h0000_00AA);
    // handler entered exactly once
    REG_CHECK(5'd15, 32'h0000_0001);
    // PASS 标志
    REG_CHECK(5'd20, 32'h0000_05A5);

    $display("========== trap_handler_skip_faulting_inst_test PASSED ==========\n");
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
