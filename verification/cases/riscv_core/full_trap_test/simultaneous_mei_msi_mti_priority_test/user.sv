initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[28] == 32'h0000_0001);
    repeat(4) @(posedge tbtop.sys_clk);
    force tbtop.U_CHIP_TOP.u_riscv_core.ext_irq_i = 8'b0000_0001;

    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[29] == 32'h0000_0001);
    repeat(2) @(posedge tbtop.sys_clk);
    release tbtop.U_CHIP_TOP.u_riscv_core.ext_irq_i;
end

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== simultaneous_mei_msi_mti_priority_test Checks ==========");
    REG_CHECK(5'd21, 32'h0000_0003);    // three traps
    REG_CHECK(5'd22, 32'h8000_000B);    // 1st: MEI
    REG_CHECK(5'd23, 32'h8000_0003);    // 2nd: MSI
    REG_CHECK(5'd24, 32'h8000_0007);    // 3rd: MTI
    REG_CHECK(5'd25, 32'h0000_0001);    // claimed source1 on MEI
    REG_CHECK(5'd27, 32'h0000_0000);    // poison
    REG_CHECK(5'd20, 32'h0000_05A5);    // completion
    $display("========== simultaneous_mei_msi_mti_priority_test PASSED ==========\n");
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
