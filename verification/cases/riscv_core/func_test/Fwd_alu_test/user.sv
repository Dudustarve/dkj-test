// ============================================================================
// Fwd_alu_test user.sv — ALU forwarding path verification
//
// Checks:
//   - Back-to-back ALU dependency (EX→ID forwarding)
//   - 1-gap ALU dependency (MEM→ID forwarding)
//   - Long forwarding chain
//   - Both operands forwarded simultaneously
//   - ALU → Store data/address forwarding
//   - ALU → Branch condition forwarding
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Fwd_alu_test Checks ==========");

    // Test 1: back-to-back
    REG_CHECK(5'd1,  32'h0000_000A);    // x1 = 10
    REG_CHECK(5'd2,  32'h0000_001E);    // x2 = 30 (10+20)

    // Test 2: 1-gap
    REG_CHECK(5'd3,  32'h0000_0007);    // x3 = 7
    REG_CHECK(5'd4,  32'h0000_000E);    // x4 = 14 (7+7)

    // Test 3: dependency chain
    REG_CHECK(5'd5,  32'h0000_0001);    // x5 = 1
    REG_CHECK(5'd6,  32'h0000_0002);    // x6 = 2
    REG_CHECK(5'd7,  32'h0000_0004);    // x7 = 4
    REG_CHECK(5'd8,  32'h0000_0008);    // x8 = 8
    REG_CHECK(5'd9,  32'h0000_0010);    // x9 = 16

    // Test 4: both operands forwarded
    REG_CHECK(5'd10, 32'h0000_0064);    // x10 = 100
    REG_CHECK(5'd11, 32'h0000_00C8);    // x11 = 200
    REG_CHECK(5'd12, 32'h0000_012C);    // x12 = 300

    // Test 5: ALU → store data
    REG_CHECK(5'd13, 32'h0000_005A);    // x13 = 0x5A
    DRAM_CHECK(10'd0, 32'h0000_005A);   // DRAM[0] = 0x5A

    // Test 6: ALU → store address
    REG_CHECK(5'd14, 32'h0000_0004);    // x14 = 4
    REG_CHECK(5'd15, 32'h0000_007B);    // x15 = 0x7B
    DRAM_CHECK(10'd1, 32'h0000_007B);   // DRAM[1] = 0x7B

    // Test 7: ALU → branch
    REG_CHECK(5'd16, 32'h0000_002A);    // x16 = 42
    REG_CHECK(5'd17, 32'h0000_002A);    // x17 = 42
    REG_CHECK(5'd18, 32'h0000_0000);    // poison not executed

    $display("========== Fwd_alu_test Passed ==========\n");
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
