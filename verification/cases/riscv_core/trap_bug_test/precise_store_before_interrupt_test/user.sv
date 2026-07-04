// ============================================================================
// precise_store_before_interrupt_test — user.sv
//
// 【验证内容】
//   older store 的内存写入不能被后续 timer interrupt 吞掉。
//
// 【检查项】
//   1. DRAM[0] = 0xDEAD_BEEF : store 副作用已写入
//   2. x12 = 0xDEAD_BEEF     : handler 中 load 回来的值
//   3. x10 = 0x8000_0007     : mcause = timer interrupt
//   4. x7  = 0xAA            : resume 到达签名
//   5. x20 = 0x5A5           : PASS
//
// 【mtip_i 注入方式】
//   等 DRAM[4] = 0xCAFE（CPU ready 标记），然后 force mtip_i=1。
//   handler 执行后等 trap_fired(x8)=1 再 release。
// ============================================================================

// mtip_i 驱动逻辑
initial begin
    // 等待 CPU 写入 ready 标记
    wait(`TB_DRAM.mem_array[10'd4] === 32'h0000_CAFE);
    repeat(10) @(posedge tbtop.U_CHIP_TOP.sys_clk);

    // 注入 timer 中断
    force tbtop.U_CHIP_TOP.mtip_i = 1'b1;

    // 等 handler 设置 trap_fired(x8)=1 后释放
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[8] == 32'h0000_0001);
    repeat(5) @(posedge tbtop.U_CHIP_TOP.sys_clk);
    release tbtop.U_CHIP_TOP.mtip_i;
end

// 结果检查
initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== precise_store_before_interrupt_test Checks ==========");

    REG_CHECK(5'd10, 32'h8000_0007);    // mcause = timer interrupt
    REG_CHECK(5'd12, 32'hDEAD_BEEF);    // handler load 验证
    REG_CHECK(5'd7,  32'h0000_00AA);    // resume 签名
    REG_CHECK(5'd20, 32'h0000_05A5);    // PASS

    // 直接检查 DRAM 硬件内容
    DRAM_CHECK(0, 32'hDEAD_BEEF);

    $display("========== precise_store_before_interrupt_test PASSED ==========\n");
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

task DRAM_CHECK;
    input [31:0] word_addr;
    input [31:0] edata;
    logic [31:0] rdata;

    rdata = `TB_DRAM.mem_array[word_addr];
    if (rdata !== edata) begin
        $display("* DRAM[%0d]: %h | EXP: %h => FAIL!", word_addr, rdata, edata);
        #1us;
        TEST_FAIL;
    end
    $display("* DRAM[%0d]: %h | EXP: %h => OK", word_addr, rdata, edata);
endtask

initial begin
    #2000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
