// ============================================================================
// Fwd_priority_test user.sv — Forwarding source priority verification
//
// Core bug: When two consecutive instructions write the same register,
//           the EX-stage value (newest) must be forwarded, not the MEM-stage
//           value (older). If priority is reversed, all downstream consumers
//           see stale data.
//
// Checks:
//   T1: double write → ALU (EX wins)
//   T2: double write → both operands
//   T3: triple write → ALU
//   T4: double write → branch
//   T5: double write → store data
//   T6: double write → store address
//   T7: double write → 1-gap MEM forward
//   T8: EX rs1 + MEM rs2 simultaneously
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Fwd_priority_test Checks ==========");

    // T1: double write → ALU
    REG_CHECK(5'd1,  32'h0000_0014);    // x1  = 20 (final write)
    REG_CHECK(5'd2,  32'h0000_0014);    // x2  = 20 (forwarded newest)

    // T2: double write → both operands
    REG_CHECK(5'd3,  32'h0000_0022);    // x3  = 0x22 (final write)
    REG_CHECK(5'd4,  32'h0000_0044);    // x4  = 0x44 (0x22+0x22)

    // T3: triple write → consume
    REG_CHECK(5'd5,  32'h0000_0003);    // x5  = 3 (final write)
    REG_CHECK(5'd6,  32'h0000_0003);    // x6  = 3 (forwarded newest)

    // T4: double write → branch
    REG_CHECK(5'd7,  32'h0000_00C8);    // x7  = 200
    REG_CHECK(5'd8,  32'h0000_00C8);    // x8  = 200
    REG_CHECK(5'd9,  32'h0000_0001);    // x9  = 1 (branch was taken)
    REG_CHECK(5'd18, 32'h0000_0000);    // x18 = 0 (poison not executed)

    // T5: double write → store data
    REG_CHECK(5'd10, 32'h0000_00BB);    // x10 = 0xBB
    DRAM_CHECK(10'd0, 32'h0000_00BB);   // DRAM[0] = 0xBB

    // T6: double write → store address
    REG_CHECK(5'd11, 32'h0000_0004);    // x11 = 4
    REG_CHECK(5'd12, 32'h0000_0055);    // x12 = 0x55
    DRAM_CHECK(10'd1, 32'h0000_0055);   // DRAM[1] = 0x55

    // T7: 1-gap MEM forward after double write
    REG_CHECK(5'd13, 32'h0000_0020);    // x13 = 0x20
    REG_CHECK(5'd14, 32'h0000_0020);    // x14 = 0x20

    // T8: EX rs1 + MEM rs2
    REG_CHECK(5'd15, 32'h0000_0032);    // x15 = 50
    REG_CHECK(5'd16, 32'h0000_0064);    // x16 = 100
    REG_CHECK(5'd17, 32'h0000_0096);    // x17 = 150

    $display("========== Fwd_priority_test Passed ==========\n");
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
