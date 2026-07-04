// ============================================================================
// X0_deep_test user.sv — x0 hardwired-zero in complex pipeline scenarios
//
// Core bug: The forwarding network may accidentally create a forwarding path
//           when rd=x0. Even though the regfile ignores writes to x0, the
//           forwarding mux in the EX or MEM stage might still forward the
//           "result" before it reaches the regfile. If the forwarding logic
//           does not check rd!=0, downstream instructions see garbage.
//
// Checks:
//   T1: ALU write x0 → immediate read (no forward)
//   T2: double ALU write x0 → read (no forward)
//   T3: load write x0 → immediate read (no forward)
//   T4: x0 as branch operand after write attempt
//   T5: x0 as store data after write attempt
//   T6: x0 as store address base
//   T7: JAL rd=x0 → no link forwarded
//   T8: JALR rd=x0 → no link forwarded
//   T9: x0 in complex forwarding chain
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== X0_deep_test Checks ==========");

    // x0 must always be 0
    REG_CHECK(5'd0,  32'h0000_0000);

    // T1: ALU write x0 → forwarding
    REG_CHECK(5'd1,  32'h0000_0000);    // x1 = 0 (x0+x0)
    REG_CHECK(5'd2,  32'h0000_0001);    // x2 = 1 (x0+1)

    // T2: double write x0 → forwarding
    REG_CHECK(5'd3,  32'h0000_0000);    // x3 = 0

    // T3: load write x0 → forwarding
    REG_CHECK(5'd5,  32'h0000_0000);    // x5 = 0 (no load forward)
    REG_CHECK(5'd6,  32'h0000_0001);    // x6 = 1

    // T4: branch with x0 after write attempt
    REG_CHECK(5'd7,  32'h0000_0004);    // x7 = 4 (branch taken, landed)

    // T5: x0 as store data (must store 0)
    DRAM_CHECK(10'd1, 32'h0000_0000);   // DRAM[1] = 0

    // T6: x0 as store address base
    DRAM_CHECK(10'd2, 32'h0000_0033);   // DRAM[2] = 0x33 (addr=8, not 108)

    // T7: JAL rd=x0 → no link
    REG_CHECK(5'd9,  32'h0000_0000);    // x9 = 0

    // T8: JALR rd=x0 → no link
    REG_CHECK(5'd11, 32'h0000_0000);    // x11 = 0

    // T9: complex chain with x0
    REG_CHECK(5'd12, 32'h0000_000A);    // x12 = 10
    REG_CHECK(5'd13, 32'h0000_000A);    // x13 = 10
    REG_CHECK(5'd14, 32'h0000_000A);    // x14 = 10

    // Poison register
    REG_CHECK(5'd18, 32'h0000_0000);    // no poison

    // DRAM sentinel
    DRAM_CHECK(10'd10, 32'h0000_0000);  // T4 wrong-path suppressed

    $display("========== X0_deep_test Passed ==========\n");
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
