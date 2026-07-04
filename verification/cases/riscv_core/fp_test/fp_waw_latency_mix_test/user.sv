// ============================================================================
// fp_waw_latency_mix_test user.sv
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[30] == 32'h0000_A300);
    #1ns;

    $display("\n========== fp_waw_latency_mix_test Checks ==========");

    REG_CHECK(5'd10, 32'd7);
    REG_CHECK(5'd11, 32'd7);
    REG_CHECK(5'd12, 32'd4);
    REG_MASK_CHECK(5'd13, 32'h0000_0008);  // DZ sticky

    $display("========== fp_waw_latency_mix_test Passed ==========\n");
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
endtask

task REG_MASK_CHECK;
    input [4:0]  addr;
    input [31:0] mask;
    logic [31:0] rdata;

    rdata = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[addr];
    if ((rdata & mask) == 32'b0) begin
        $display("* x%0d: %h | MASK: %h => FAIL!", addr, rdata, mask);
        #1us;
        TEST_FAIL;
    end
endtask

initial begin
    #2000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
