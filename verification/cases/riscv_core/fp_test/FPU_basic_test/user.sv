// ============================================================================
// FPU_basic_test user.sv — RV32F arithmetic/compare/convert/exception checks
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_0F00);
    #1ns;

    $display("\n========== FPU_basic_test Checks ==========");

    REG_CHECK(5'd10, 32'h0000_0003);  // 1.0 + 2.0
    REG_CHECK(5'd11, 32'h0000_0006);  // 2.0 * 3.0
    REG_CHECK(5'd12, 32'h0000_0001);  // 3.0 / 3.0

    REG_CHECK(5'd13, 32'h0000_0001);  // FEQ
    REG_CHECK(5'd14, 32'h0000_0001);  // FLT
    REG_CHECK(5'd15, 32'h0000_0000);  // FLE

    REG_CHECK(5'd16, 32'h0000_0001);  // FMIN
    REG_CHECK(5'd17, 32'h0000_0002);  // FMAX

    REG_CHECK(5'd18, 32'hFFFF_FFFF);  // FSGNJ -> -1

    REG_CHECK(5'd19, 32'h0000_0040);  // FCLASS: positive normal (bit 6)

    REG_CHECK(5'd21, 32'h0000_0005);  // FMADD

    // Exception flags
    REG_MASK_CHECK(5'd22, 32'h0000_0008);  // DZ
    REG_MASK_CHECK(5'd23, 32'h0000_0004);  // OF
    REG_MASK_CHECK(5'd24, 32'h0000_0002);  // UF

    // Denormal/zero check (accept subnormal or zero)
    REG_MASK_CHECK(5'd25, 32'h0000_0030);

    $display("========== FPU_basic_test Passed ==========\n");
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
    $display("* x%0d: %h | MASK: %h => OK", addr, rdata, mask);
endtask

initial begin
    #2000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
