// ============================================================================
// M_basic_mulhu user.sv — Unsigned High Multiplication
//
// Checks:
//   1. MaxUInt * MaxUInt => High: FFFFFFFE
//   2. MaxUInt * 2 => High: 00000001
//
// Description:
//   Validates MULHU instruction.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_basic_mulhu Checks ==========");

    // Test 1: MaxUInt * MaxUInt
    REG_CHECK(5'd2, 32'hFFFF_FFFE);

    // Test 2: MaxUInt * 2
    REG_CHECK(5'd4, 32'h0000_0001);

    $display("========== M_basic_mulhu Passed ==========\n");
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
