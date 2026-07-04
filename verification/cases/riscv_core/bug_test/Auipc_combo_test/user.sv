// ============================================================================
// Auipc_combo_test user.sv — AUIPC + PC-relative combinations
//
// Core bug: AUIPC uses the PC of itself (not PC+4 or any other PC).
//           If the pipeline uses the wrong PC stage, the upper immediate
//           will be added to the wrong base and all PC-relative addressing
//           (function calls, global data access) will be wrong.
//
// Note: The exact PC values depend on the instruction sequence. We verify:
//   - Relative relationships between AUIPCs (difference = 4 per insn)
//   - AUIPC forwarding to next instruction
//   - AUIPC + JALR landing correctness
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Auipc_combo_test Checks ==========");

    // T1: AUIPC at addr 0x00
    REG_CHECK(5'd1,  32'h0000_0000);    // x1 = 0x00
    REG_CHECK(5'd2,  32'h0000_0000);    // x2 = 0

    // T2: AUIPC at addr 0x08
    REG_CHECK(5'd3,  32'h0000_0008);    // x3 = 0x08
    REG_CHECK(5'd4,  32'h0000_0008);    // x4 = 8

    // T3: AUIPC + upper immediate
    REG_CHECK(5'd5,  32'h0000_1010);    // x5 = 0x10 + 0x1000 = 0x1010

    // T4: AUIPC forwarded to ALU
    REG_CHECK(5'd6,  32'h0000_0018);    // x6 = 0x18
    REG_CHECK(5'd7,  32'h0000_001C);    // x7 = 0x1C (0x18+4)

    // T5: AUIPC forwarded
    REG_CHECK(5'd9,  32'h0000_0024);    // x9 = 0x24
    REG_CHECK(5'd10, 32'h0000_0024);    // x10 = x9 forwarded

    // T6: Two consecutive AUIPCs, difference = 4
    REG_CHECK(5'd13, 32'h0000_0004);    // x13 = x12 - x11 = 4
    DRAM_CHECK(10'd2, 32'h0000_0004);   // DRAM[2] = 4

    // T7: AUIPC + JALR landing
    REG_CHECK(5'd16, 32'h0000_0007);    // x16 = 7 (T7 landed)

    // Poison register
    REG_CHECK(5'd18, 32'h0000_0000);    // no poison

    // DRAM stores
    DRAM_CHECK(10'd0, 32'h0000_0000);   // DRAM[0] = x1 = 0
    DRAM_CHECK(10'd1, 32'h0000_0008);   // DRAM[1] = x3 = 0x08

    $display("========== Auipc_combo_test Passed ==========\n");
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
