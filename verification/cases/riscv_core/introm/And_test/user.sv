// ============================================================================
// And_test user.sv — R-type AND instruction verification
//
// Fills the gap in R_test which tests all other R-type instructions
// (ADD/SUB/SLL/SLT/SLTU/XOR/SRL/SRA/OR) but omits AND.
//
// Checks:
//   AND identity (& 0xFFFFFFFF), AND zero, AND partial mask,
//   AND idempotent, AND complement, AND with forwarding
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== And_test Checks ==========");

    // Setup registers
    REG_CHECK(5'd1,  32'hFFFF_FFFF);    // x1 = all-ones
    REG_CHECK(5'd2,  32'h0000_0000);    // x2 = zero
    REG_CHECK(5'd3,  32'hFF00_F000);    // x3 = pattern
    REG_CHECK(5'd4,  32'h0000_00FF);    // x4 = 0xFF

    // Test 1: AND with all-ones = identity
    REG_CHECK(5'd5,  32'hFF00_F000);    // x3 & 0xFFFFFFFF = x3

    // Test 2: AND with zero = 0
    REG_CHECK(5'd6,  32'h0000_0000);    // x3 & 0 = 0

    // Test 3: AND partial mask (no overlap in low 8 bits)
    REG_CHECK(5'd7,  32'h0000_0000);    // 0xFF00F000 & 0xFF = 0

    // Test 4: AND idempotent
    REG_CHECK(5'd8,  32'hFF00_F000);    // x3 & x3 = x3

    // Test 5: AND with complement = 0
    REG_CHECK(5'd9,  32'hFFFF_FF00);    // NOT(0xFF)
    REG_CHECK(5'd10, 32'h0000_0000);    // 0xFF & 0xFFFFFF00 = 0

    // Test 6: AND selective bits
    REG_CHECK(5'd11, 32'h1234_5000);    // x11 = 0x12345000
    REG_CHECK(5'd13, 32'h1234_5000);    // 0x12345000 & 0xFFFFFFF0 = 0x12345000

    // Test 7: AND low byte extraction
    REG_CHECK(5'd16, 32'h0000_00FF);    // 0xFFFFFFFF & 0xFF = 0xFF

    // Test 8: AND with forwarded operands
    REG_CHECK(5'd17, 32'h0000_000F);    // x17 = 0x0F
    REG_CHECK(5'd18, 32'h0000_003C);    // x18 = 0x3C
    REG_CHECK(5'd19, 32'h0000_000C);    // 0x0F & 0x3C = 0x0C

    $display("========== And_test Passed ==========\n");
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
