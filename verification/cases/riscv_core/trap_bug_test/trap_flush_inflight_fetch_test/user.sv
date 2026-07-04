// ============================================================================
// trap_flush_inflight_fetch_test — user.sv
//
// 【验证内容】
//   MEM 阶段 misaligned 异常产生的 new_exc_flush 必须冲刷 IF/ID/EX
//   中的 younger 指令，错误路径指令不应执行。
//
// 【检查项】
//   1. x10 = 4     : mcause = Load Address Misaligned
//   2. x7  = 0     : younger 指令被 flush，未执行
//   3. x8  = 0     : younger 指令被 flush，未执行
//   4. x9  = 0     : younger 指令被 flush，未执行
//   5. x6  = 0xAA  : resume 签名
//   6. x20 = 0x5A5 : PASS
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== trap_flush_inflight_fetch_test Checks ==========");

    REG_CHECK(5'd10, 32'h0000_0004);    // mcause = 4 (load misaligned)
    REG_CHECK(5'd7,  32'h0000_0000);    // flush: 未执行
    REG_CHECK(5'd8,  32'h0000_0000);    // flush: 未执行
    REG_CHECK(5'd9,  32'h0000_0000);    // flush: 未执行
    REG_CHECK(5'd1,  32'h0000_005A);    // older 签名
    REG_CHECK(5'd6,  32'h0000_00AA);    // resume 签名
    REG_CHECK(5'd20, 32'h0000_05A5);    // PASS

    $display("========== trap_flush_inflight_fetch_test PASSED ==========\n");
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
