// ============================================================================
// precise_store_before_exception_test — user.sv
//
// 【验证内容】
//   older store 的内存写入必须在 younger 非法指令 trap 之前完成。
//
// 【检查项】
//   1. DRAM[0] = 0xBEEF1234 : store 副作用已写入内存
//   2. x12 = 0xBEEF1234     : handler 中 load 回来的值
//   3. x10 = 2              : mcause = illegal instruction
//   4. x7  = 0xAA           : resume 到达签名
//   5. x20 = 0x5A5          : PASS
//
// 【修正说明】
//   原 user.sv 使用了 dram_i.mem[0] 这个不存在的路径。
//   正确路径是 `TB_DRAM.mem_array[word_addr]（通过 AXI-Lite SRAM wrapper）。
//   sw x6, 0(x0) 写入 byte 地址 0x0，对应 DRAM word 地址 0。
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== precise_store_before_exception_test Checks ==========");

    REG_CHECK(5'd10, 32'h0000_0002);    // mcause = 2 (illegal instruction)
    REG_CHECK(5'd12, 32'hBEEF_1234);    // handler 中 load 验证 store 完成
    REG_CHECK(5'd7,  32'h0000_00AA);    // resume 签名
    REG_CHECK(5'd20, 32'h0000_05A5);    // PASS

    // 直接检查 DRAM 硬件内容：byte 地址 0 = word 地址 0
    DRAM_CHECK(0, 32'hBEEF_1234);

    $display("========== precise_store_before_exception_test PASSED ==========\n");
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
    #1000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
