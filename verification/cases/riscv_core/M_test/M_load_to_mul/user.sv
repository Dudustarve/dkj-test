// ============================================================================
// M_load_to_mul user.sv — Load-Use Hazard into M-Unit
//
// Checks:
//   1. Correct loaded values in registers
//   2. Correct MUL result (dependent on Load)
//   3. Correct DIV result (dependent on MUL)
//
// Description:
//   Validates hazard detection and forwarding/stalling logic for Load followed
//   by M-extension instructions.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_load_to_mul Checks ==========");

    // Loaded Values
    REG_CHECK(5'd3, 32'h0000_0007);
    REG_CHECK(5'd4, 32'h0000_0009);

    // Test 1: Load -> MUL (63)
    // Expect: 0x0000003F
    REG_CHECK(5'd5, 32'h0000_003F);

    // Test 2: MUL -> DIV (9)
    // Expect: 0x00000009
    REG_CHECK(5'd6, 32'h0000_0009);

    $display("========== M_load_to_mul Passed ==========\n");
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
