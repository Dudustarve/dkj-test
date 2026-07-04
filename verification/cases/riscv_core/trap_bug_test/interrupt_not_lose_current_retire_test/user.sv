// ============================================================================
// interrupt_not_lose_current_retire_test — user.sv
//
// 【验证方法】
//   1. 等待 DRAM[4]=0xCAFE（汇编准备好，MIE 已开启）
//   2. 立即拉高 mtip_i 注入 timer 中断
//   3. 等待 x20==PASS，检查关键寄存器值是否都保留
//   4. 释放 mtip_i
//
// 【Bug 检测原理】
//   如果中断导致 WB 阶段的指令 retire 被覆盖（GPR 写入丢失），
//   则 x1/x6/x7/x8 中的某个值会不正确 → REG_CHECK FAIL。
//
// 【预期值】
//   x1  = 0x5A  (addi x1, x0, 0x5A)
//   x6  = 0xBB  (addi x6, x0, 0xBB)
//   x7  = 0xCC  (addi x7, x0, 0xCC)
//   x8  = 0xDD  (addi x8, x0, 0xDD)
//   x10 = 0x80000007 (mcause = timer interrupt)
//   x15 = 1  (trap_fired)
//   x20 = 0x5A5 (PASS)
// ============================================================================

// ---- 中断注入: 等 DRAM 标记后拉高 mtip_i ----
initial begin
    // 等待 DRAM[4] = 0xCAFE (汇编已完成初始化)
    wait(`TB_DRAM.mem_array[10'd4] === 32'h0000_CAFE);
    // 拉高 mtip_i
    force tbtop.U_CHIP_TOP.mtip_i = 1'b1;
    $display("[INJECT] mtip_i asserted after DRAM ready marker");
end

// ---- 结果检查 ----
initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    // 释放 mtip_i
    release tbtop.U_CHIP_TOP.mtip_i;
    $display("[INJECT] mtip_i released");

    $display("\n========== interrupt_not_lose_current_retire_test Checks ==========");

    // 关键寄存器写入未丢失
    REG_CHECK(5'd1,  32'h0000_005A);    // addi x1, x0, 0x5A
    REG_CHECK(5'd6,  32'h0000_00BB);    // addi x6, x0, 0xBB
    REG_CHECK(5'd7,  32'h0000_00CC);    // addi x7, x0, 0xCC
    REG_CHECK(5'd8,  32'h0000_00DD);    // addi x8, x0, 0xDD

    // mcause = timer interrupt
    REG_CHECK(5'd10, 32'h8000_0007);
    // trap_fired = 1
    REG_CHECK(5'd15, 32'h0000_0001);
    // PASS 标志
    REG_CHECK(5'd20, 32'h0000_05A5);

    $display("========== interrupt_not_lose_current_retire_test PASSED ==========\n");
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
