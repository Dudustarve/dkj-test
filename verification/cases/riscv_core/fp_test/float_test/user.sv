// ============================================================================
// float_test user.sv — RV32F all instructions coverage test
// ============================================================================

/*
always @(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.pc) begin
    $display("Time: %0t | PC updated to: %h", $time, tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.pc);
end
*/

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[30] == 32'h0000_1F00);
    #1ns;

    $display("\n========== float_test Checks ==========");

    REG_CHECK(5'd4, 32'h40A0_0000);  // FSW checks

    REG_CHECK(5'd5, 32'd6);  // FADD
    REG_CHECK(5'd6, 32'd2);  // FSUB
    REG_CHECK(5'd7, 32'd8);  // FMUL
    REG_CHECK(5'd8, 32'd2);  // FDIV
    REG_CHECK(5'd9, 32'd2);  // FSQRT
    
    REG_CHECK(5'd10, 32'd13);  // FMADD
    REG_CHECK(5'd11, 32'd3);   // FMSUB
    REG_CHECK(5'd12, 32'hFFFF_FFFD);  // FNMSUB (-3)
    REG_CHECK(5'd13, 32'hFFFF_FFF3);  // FNMADD (-13)
    
    REG_CHECK(5'd14, 32'hFFFF_FFFC);  // FSGNJ (-4)
    REG_CHECK(5'd15, 32'd4);          // FSGNJN (4)
    REG_CHECK(5'd16, 32'hFFFF_FFFC);  // FSGNJX (-4)
    
    REG_CHECK(5'd17, 32'd2);  // FMIN
    REG_CHECK(5'd18, 32'd4);  // FMAX

    REG_CHECK(5'd19, 32'd1);  // FEQ
    REG_CHECK(5'd20, 32'd1);  // FLT
    REG_CHECK(5'd21, 32'd0);  // FLE
    REG_CHECK(5'd22, 32'd0);  // FEQ (false)
    
    REG_CHECK(5'd23, 32'h0000_0040);  // FCLASS: positive normal (bit 6)

    REG_CHECK(5'd25, 32'd10);  // FCVT.WU.S
    
    // Exception flags check
    REG_MASK_CHECK(5'd26, 32'h0000_0008);  // DZ flag

    $display("========== float_test Passed ==========\n");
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
    input [31:0] edata;
    logic [31:0] rdata;
    rdata = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[addr];
    if ((rdata & edata) == 0) begin
        $display("* MASK x%0d: %h | EXP: %h => FAIL!", addr, rdata, edata);
        #1us;
        TEST_FAIL;
    end
endtask