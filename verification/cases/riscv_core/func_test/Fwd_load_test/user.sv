// ============================================================================
// Fwd_load_test user.sv — Load-use hazard verification
//
// Checks:
//   - Load → ALU (immediate and 1-gap)
//   - Load → Store data
//   - Load → Branch comparison
//   - Two loads → combined use
//   - Load → ALU chain
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Fwd_load_test Checks ==========");

    // Setup
    REG_CHECK(5'd1,  32'h0000_0064);    // x1 = 100
    REG_CHECK(5'd2,  32'h0000_00C8);    // x2 = 200

    // Test 1: Load → immediate ALU
    REG_CHECK(5'd3,  32'h0000_0064);    // x3 = 100 (loaded)
    REG_CHECK(5'd4,  32'h0000_0096);    // x4 = 150 (100+50)

    // Test 2: Load → 1-gap ALU
    REG_CHECK(5'd5,  32'h0000_00C8);    // x5 = 200 (loaded)
    REG_CHECK(5'd6,  32'h0000_0190);    // x6 = 400 (200+200)

    // Test 3: Load → store data
    REG_CHECK(5'd7,  32'h0000_0064);    // x7 = 100 (loaded)
    DRAM_CHECK(10'd2, 32'h0000_0064);   // DRAM[2] = 100

    // Test 4: Load → branch
    REG_CHECK(5'd8,  32'h0000_0064);    // x8 = 100
    REG_CHECK(5'd9,  32'h0000_0064);    // x9 = 100 (loaded)
    REG_CHECK(5'd10, 32'h0000_0001);    // x10 = 1 (branch taken)
    REG_CHECK(5'd18, 32'h0000_0000);    // poison not executed

    // Test 5: Load → next ALU
    REG_CHECK(5'd11, 32'h0000_00C8);    // x11 = 200
    REG_CHECK(5'd12, 32'h0000_00C9);    // x12 = 201

    // Test 6: Two loads → use both
    REG_CHECK(5'd13, 32'h0000_0064);    // x13 = 100
    REG_CHECK(5'd14, 32'h0000_00C8);    // x14 = 200
    REG_CHECK(5'd15, 32'h0000_012C);    // x15 = 300

    // Test 7: Load → add chain
    REG_CHECK(5'd16, 32'h0000_0064);    // x16 = 100
    REG_CHECK(5'd17, 32'h0000_00C8);    // x17 = 200

    $display("========== Fwd_load_test Passed ==========\n");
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
