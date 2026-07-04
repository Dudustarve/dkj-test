// ============================================================================
// Auipc_test user.sv — AUIPC PC-relative address verification
//
// Checks:
//   1. AUIPC at different PCs with imm=0 yields exact PC
//   2. AUIPC with non-zero immediate adds (imm << 12) + PC
//   3. AUIPC + ADDI constructs correct 32-bit address
//   4. AUIPC + JALR position-independent jump works
//   5. AUIPC with 0xFFFFF immediate (wraps around)
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Auipc_test Checks ==========");

    // AUIPC with imm=0 at various PC values
    REG_CHECK(5'd1,  32'h0000_0000);    // AUIPC @0x00, imm=0 → 0
    REG_CHECK(5'd2,  32'h0000_0004);    // AUIPC @0x04, imm=0 → 4

    // AUIPC with non-zero immediate
    REG_CHECK(5'd3,  32'h0000_1008);    // AUIPC @0x08, imm=1 → 0x1008

    // PC difference
    REG_CHECK(5'd4,  32'h0000_0004);    // x2 - x1 = 4

    // AUIPC + ADDI
    REG_CHECK(5'd5,  32'h0000_0020);    // 0x10 + 0x10 = 0x20

    // LUI vs AUIPC
    REG_CHECK(5'd6,  32'h0000_1000);    // LUI 1 = 0x1000
    REG_CHECK(5'd7,  32'h0000_101C);    // AUIPC @0x1C, imm=1 → 0x101C

    // AUIPC with max immediate (wraps)
    REG_CHECK(5'd8,  32'hFFFF_F020);    // AUIPC @0x20 + 0xFFFFF000

    // DRAM verification
    DRAM_CHECK(10'd0, 32'h0000_0000);   // DRAM[0] = x1 = 0
    DRAM_CHECK(10'd1, 32'h0000_0004);   // DRAM[1] = x2 = 4
    DRAM_CHECK(10'd2, 32'h0000_0004);   // DRAM[2] = x4 = 4

    // AUIPC + JALR
    REG_CHECK(5'd10, 32'h0000_0001);    // x10 = 1 (reached target)
    REG_CHECK(5'd19, 32'h0000_0000);    // poison not executed

    $display("========== Auipc_test Passed ==========\n");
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
