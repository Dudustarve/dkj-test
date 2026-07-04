// ============================================================================
// fp_fir_moving_avg_test user.sv
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[30] == 32'h0000_A400);
    #1ns;

    $display("\n========== fp_fir_moving_avg_test Checks ==========");

    REG_CHECK(5'd10, 32'd442);  // sum of scaled FIR outputs
    REG_CHECK(5'd11, 32'd10);   // first window: 1+2+3+4
    REG_CHECK(5'd12, 32'd58);   // last window: 13+14+15+16

    $display("========== fp_fir_moving_avg_test Passed ==========\n");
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
    #2500us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
