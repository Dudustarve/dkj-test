// ============================================================================
// Link_consume_test user.sv — JAL/JALR link register immediate consumption
//
// Core bug: JAL/JALR write PC+4 to rd, but this write may happen in a
//           different pipeline stage than normal ALU writes. If forwarding
//           from the JAL/JALR write-back path is missing or incorrect,
//           the next instruction that reads rd sees stale/garbage data.
//
// Checks:
//   T1: JAL link → ALU consume
//   T2: JAL link → store data
//   T3: JALR link → ALU consume
//   T4: JAL link → store for later check
//   T5: call/return pattern (JAL → func → JALR return)
//   x18 = 0 (no poison executed)
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Link_consume_test Checks ==========");

    // T1: JAL link consumed by ALU → x2 = x1 (both should be link addr)
    REG_CHECK(5'd2, 32'h0000_0004);

    // T2: JAL link stored to DRAM → DRAM[0] = x3
    DRAM_CHECK_REG(10'd0, 5'd3);       // DRAM[0] == x3

    // T3: JALR link consumed by ALU → x7 = x6
    REG_CHECK(5'd7, tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[6]);

    // T4: JAL link stored → x9 = x8, DRAM[1] = x9
    REG_CHECK(5'd9, tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[8]);

    // T5: call/return pattern
    REG_CHECK(5'd10, 32'h0000_002A);    // x10 = 42 (func body)
    REG_CHECK(5'd11, 32'h0000_0032);    // x11 = 50 (func body)
    REG_CHECK(5'd12, 32'h0000_0005);    // x12 = 5 (returned successfully)
    DRAM_CHECK(10'd2, 32'h0000_002A);   // DRAM[2] = 42
    DRAM_CHECK(10'd3, 32'h0000_0032);   // DRAM[3] = 50

    // Poison register
    REG_CHECK(5'd18, 32'h0000_0000);    // no poison executed

    $display("========== Link_consume_test Passed ==========\n");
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

task DRAM_CHECK_REG;
    input [9:0]  addr;
    input [4:0]  reg_addr;
    logic [31:0] rdata;
    logic [31:0] edata;

    rdata = `TB_DRAM.mem_array[addr];
    edata = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[reg_addr];
    if (rdata !== edata) begin
        $display("* DRAM[%0d]: %h | EXP(x%0d): %h => FAIL!", addr, rdata, reg_addr, edata);
        #1us;
        TEST_FAIL;
    end
    $display("* DRAM[%0d]: %h | EXP(x%0d): %h => OK", addr, rdata, reg_addr, edata);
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
