initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== clint_mtimecmp_rv32_safe_update_test Checks ==========");

    REG_CHECK(5'd21, 32'h0000_0001);    // exactly one MTI
    REG_CHECK(5'd22, 32'h8000_0007);    // machine timer interrupt
    REG_CHECK(5'd27, 32'h0000_0000);    // no poison / no fail
    REG_CHECK(5'd29, 32'h0000_0002);    // reached armed phase
    REG_CHECK(5'd30, 32'h0000_0017);    // signature
    REG_CHECK(5'd20, 32'h0000_05A5);    // completion

    $display("========== clint_mtimecmp_rv32_safe_update_test PASSED ==========\n");
    TEST_PASS;
end

task REG_CHECK;
    input [4:0]  addr;
    input [31:0] edata;
    logic [31:0] rdata;
begin
    rdata = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[addr];
    if (rdata !== edata) begin
        $display("* x%0d: got %08h | exp %08h => FAIL!", addr, rdata, edata);
        #1us;
        TEST_FAIL;
    end
    $display("* x%0d: got %08h | exp %08h => OK", addr, rdata, edata);
end
endtask

initial begin
    #100us;
    $display("\n----------------------------------------");
    $display(" Timeout Error !!!!");
  

    $display("----------------------------------------\n");
    TEST_FAIL;
end
