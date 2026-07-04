// ============================================================================
// bp_ret_nested user.sv — nested call/ret RAS ordering smoke test
//
// Checks:
//   1. x1  = main's caller return address
//   2. x5  = 2  (returned to main twice)
//   3. x7  = 2  (func1 entered twice)
//   4. x8  = 2  (func2 entered twice)
//   5. x10/x11 = 0 (outer/inner RET poison never executed)
//   6. x15 = saved outer RA, x16 = returns from func2 to func1
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== bp_ret_nested Checks ==========");

    REG_CHECK(5'd1,  32'h0000_0024);
    REG_CHECK(5'd5,  32'h0000_0002);
    REG_CHECK(5'd6,  32'h0000_0002);
    REG_CHECK(5'd7,  32'h0000_0002);
    REG_CHECK(5'd8,  32'h0000_0002);
    REG_CHECK(5'd10, 32'h0000_0000);
    REG_CHECK(5'd11, 32'h0000_0000);
    REG_CHECK(5'd15, 32'h0000_0024);
    REG_CHECK(5'd16, 32'h0000_0002);

    $display("========== bp_ret_nested Passed ==========\n");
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
    #100us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
