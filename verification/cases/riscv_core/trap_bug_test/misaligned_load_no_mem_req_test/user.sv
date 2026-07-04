// ============================================================================
// misaligned_load_no_mem_req_test — user.sv
//
// 【验证内容】
//   misaligned load 必须 trap 且不向内存发出读请求。
//
// 【检查项】
//   1. x10 = 4              : mcause = Load Address Misaligned
//   2. x12 = 1              : mtval = misaligned 有效地址
//   3. x5  = 0              : load 目标寄存器未被修改
//   4. DRAM[0] = 0xA5A5A5A5 : sentinel 值未被意外修改
//   5. x6  = 0xAA           : resume 签名
//   6. x20 = 0x5A5          : PASS
//
// 【修正说明】
//   原 user.sv 使用了不存在的 dram_i.mem 层次路径。
//   正确路径为 `TB_DRAM.mem_array[word_addr]。
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== misaligned_load_no_mem_req_test Checks ==========");

    REG_CHECK(5'd10, 32'h0000_0004);    // mcause = 4
    REG_CHECK(5'd12, 32'h0000_0001);    // mtval = 1 (misaligned addr)
    REG_CHECK(5'd5,  32'h0000_0000);    // x5 未被 load 修改
    REG_CHECK(5'd1,  32'h0000_005A);    // older 指令已退休
    REG_CHECK(5'd6,  32'h0000_00AA);    // resume 签名
    REG_CHECK(5'd20, 32'h0000_05A5);    // PASS

    // DRAM[0] sentinel 值未被意外修改
    DRAM_CHECK(0, 32'hA5A5_A5A5);

    $display("========== misaligned_load_no_mem_req_test PASSED ==========\n");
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
