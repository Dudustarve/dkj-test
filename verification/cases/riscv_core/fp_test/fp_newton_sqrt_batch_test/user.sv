// ============================================================================
// fp_newton_sqrt_batch_test user.sv
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[30] == 32'h0000_A600);
    #1ns;

    $display("\n========== fp_newton_sqrt_batch_test Checks ==========");

    REG_CHECK(5'd10, 32'd24);   // 2 + 4 + 8 + 10
    REG_CHECK(5'd11, 32'd184);  // 4 + 16 + 64 + 100
    REG_CHECK(5'd12, 32'd10);   // sqrt(100)

    $display("========== fp_newton_sqrt_batch_test Passed ==========\n");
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

initial begin
    #3000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
