initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[28] == 32'h0000_0001);
    repeat(4) @(posedge tbtop.sys_clk);

    force tbtop.U_CHIP_TOP.u_riscv_core.ext_irq_i = 8'b0000_0011;   // source1+source2

    // after first service, drop higher-priority source2
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[29] == 32'h0000_0001);
    force tbtop.U_CHIP_TOP.u_riscv_core.ext_irq_i = 8'b0000_0001;   // keep source1 only

    // after second service, drop source1
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[29] == 32'h0000_0002);
    release tbtop.U_CHIP_TOP.u_riscv_core.ext_irq_i;
end

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== external_interrupt_priority_select_test Checks ==========");
    REG_CHECK(5'd21, 32'h0000_0002);    // two traps served
    REG_CHECK(5'd25, 32'h0000_0002);    // first claim id = source2
    REG_CHECK(5'd26, 32'h0000_0001);    // second claim id = source1
    REG_CHECK(5'd27, 32'h0000_0000);    // poison
    REG_CHECK(5'd20, 32'h0000_05A5);    // completion
    $display("========== external_interrupt_priority_select_test PASSED ==========\n");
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
