// ============================================================================
// X0_test user.sv — x0 hardwired-to-zero verification
//
// Checks:
//   After every attempt to write x0 (ADDI, LUI, ADD, SUB, JAL, JALR, LW),
//   verify x0 reads as 0 via indirect check (add xN, x0, x0).
//   Poison registers x10/x11 must remain 0 (wrong-path not executed).
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== X0_test Checks ==========");

    // x0 itself must be 0
    REG_CHECK(5'd0,  32'h0000_0000);    // x0 hardwired

    // After each write attempt, xN = x0 + x0 should be 0
    REG_CHECK(5'd1,  32'h0000_0000);    // after ADDI x0
    REG_CHECK(5'd2,  32'h0000_0000);    // after LUI x0
    REG_CHECK(5'd3,  32'h0000_0000);    // after ADD x0
    REG_CHECK(5'd4,  32'h0000_0000);    // after JAL x0
    REG_CHECK(5'd5,  32'h0000_002A);    // x5 = 42 (helper, unchanged)
    REG_CHECK(5'd6,  32'h0000_0000);    // after LW x0
    REG_CHECK(5'd8,  32'h0000_0000);    // after JALR x0
    REG_CHECK(5'd9,  32'h0000_0000);    // after SUB x0

    // Poison checks (JAL/JALR paths)
    REG_CHECK(5'd10, 32'h0000_0000);    // JAL poison not executed
    REG_CHECK(5'd11, 32'h0000_0000);    // JALR poison not executed

    // DRAM check (SW should have written 42)
    DRAM_CHECK(10'd0, 32'h0000_002A);

    $display("========== X0_test Passed ==========\n");
    TEST_PASS;
end

task DRAM_CHECK;
    input [9:0]  addr;
    input [31:0] edata;
    logic [31:0] rdata;

    rdata = `TB_DRAM.mem_array[addr];
    if (rdata !== edata) begin
        $display("* DRAM[%0d]: %h | EXP: %h => FAIL!", addr, rdata, edata);
        #1us;
        TEST_FAIL;
    end
    $display("* DRAM[%0d]: %h | EXP: %h => OK", addr, rdata, edata);
endtask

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
