// ============================================================================
// Itype_test user.sv — I-type ALU instruction verification
//
// Checks:
//   ADDI boundaries, SLTI/SLTIU signed/unsigned, XORI/ORI/ANDI sign-ext,
//   SLLI/SRLI/SRAI shift boundaries (0 and 31)
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Itype_test Checks ==========");

    // ADDI boundaries
    REG_CHECK(5'd1,  32'h0000_07FF);    // 2047 (max positive 12-bit)
    REG_CHECK(5'd2,  32'hFFFF_F800);    // -2048 (min negative 12-bit)
    REG_CHECK(5'd3,  32'hFFFF_FFFF);    // -1
    REG_CHECK(5'd4,  32'h0000_0800);    // 2048 (2047 + 1)

    // SLTI
    REG_CHECK(5'd5,  32'h0000_0001);    // -1 < 0 => 1
    REG_CHECK(5'd6,  32'h0000_0000);    // 2047 not < -1 => 0
    REG_CHECK(5'd7,  32'h0000_0001);    // 0 < 1 => 1

    // SLTIU
    REG_CHECK(5'd8,  32'h0000_0000);    // 0xFFFFFFFF not < 1 unsigned => 0
    REG_CHECK(5'd9,  32'h0000_0001);    // 0 < 0xFFFFFFFF unsigned => 1

    // XORI/ORI/ANDI with sign-extended immediates
    REG_CHECK(5'd10, 32'hFFFF_F800);    // 0x7FF ^ 0xFFFFFFFF
    REG_CHECK(5'd11, 32'hFFFF_FF00);    // 0 | 0xFFFFFF00
    REG_CHECK(5'd12, 32'h0000_07FF);    // 0xFFFFFFFF & 0x7FF
    REG_CHECK(5'd13, 32'hFFFF_FFF0);    // 0xFFFFFFFF & 0xFFFFFFF0

    // SLLI/SRLI/SRAI shift boundaries
    REG_CHECK(5'd14, 32'h0000_0001);    // setup: 1
    REG_CHECK(5'd15, 32'h8000_0000);    // 1 << 31
    REG_CHECK(5'd16, 32'h0000_0001);    // 0x80000000 >> 31 logical
    REG_CHECK(5'd17, 32'hFFFF_FFFF);    // 0x80000000 >>> 31 arithmetic
    REG_CHECK(5'd18, 32'h0000_0001);    // 1 << 0 = 1
    REG_CHECK(5'd19, 32'hFFFF_FFFF);    // -1 >>> 16 = -1

    $display("========== Itype_test Passed ==========\n");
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
    #1000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
