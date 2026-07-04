// ============================================================================
// csr_read_only_variant_test user.sv
//
// CSRRS/CSRRC with rs1=x0 must be read-only (no CSR write).
// mstatus must remain unchanged after these operations.
//
// Checks:
//   CSRRS x0 reads old, CSRRC x0 reads old, mstatus unchanged
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;
    $display("\n========== csr_read_only_variant_test Checks ==========");
    REG_CHECK(5'd20, 32'h0000_05A5);
    REG_CHECK(5'd5,  32'h0000_1880);    // CSRRS x0: rd reads old value
    REG_CHECK(5'd6,  32'h0000_1880);    // CSRRC x0: rd reads old value
    REG_CHECK(5'd7,  32'h0000_1880);    // mstatus unchanged
    $display("========== csr_read_only_variant_test PASSED ==========\n");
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
