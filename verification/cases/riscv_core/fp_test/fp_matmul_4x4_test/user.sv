// ============================================================================
// fp_matmul_4x4_test user.sv
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[30] == 32'h0000_A500);
    #1ns;

    $display("\n========== fp_matmul_4x4_test Checks ==========");

    REG_CHECK(5'd10, 32'd544);  // total sum of C elements
    REG_CHECK(5'd11, 32'd42);   // C[2][1]
    REG_CHECK(5'd12, 32'd58);   // C[3][3]

    $display("========== fp_matmul_4x4_test Passed ==========\n");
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
