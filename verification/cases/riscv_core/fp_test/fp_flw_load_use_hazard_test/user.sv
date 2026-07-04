// ============================================================================
// fp_flw_load_use_hazard_test user.sv
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[30] == 32'h0000_A200);
    #1ns;

    $display("\n========== fp_flw_load_use_hazard_test Checks ==========");

    REG_CHECK(5'd10, 32'h40E0_0000);
    REG_CHECK(5'd11, 32'd2);
    REG_CHECK(5'd12, 32'd4);
    REG_CHECK(5'd13, 32'd7);
    REG_CHECK(5'd14, 32'd2);

    $display("========== fp_flw_load_use_hazard_test Passed ==========\n");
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
    #2000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
