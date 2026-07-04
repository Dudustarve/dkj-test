// ============================================================================
// dcache_wb_system_test user.sv
//
// Style:
//   - preload DRAM before CPU run
//   - wait completion marker x20 == 0x5A5
//   - REG_CHECK + DRAM_CHECK for architectural correctness
// ============================================================================

// ---------------------------------------------------------------
// DRAM preload (deterministic, no X-propagation dependency)
// ---------------------------------------------------------------
integer line_addr;
integer w;
integer idx;
initial begin
    // Fill conflict region lines with deterministic pattern first.
    for (line_addr = 32'h400; line_addr <= 32'hE80; line_addr = line_addr + 32'h80) begin
        for (w = 0; w < 8; w = w + 1) begin
            idx = (line_addr >> 2) + w;
            `TB_DRAM.mem_array[idx] = (32'h5A5A_0000 ^ line_addr) + w;
        end
    end

    // Key golden preload words (required by test design)
    `TB_DRAM.mem_array[10'h103] = 32'hA1B2_C3D4; // 0x40C
    `TB_DRAM.mem_array[10'h106] = 32'h1357_9BDF; // 0x418

    `TB_DRAM.mem_array[10'h140] = 32'h1122_3344; // 0x500
    `TB_DRAM.mem_array[10'h160] = 32'h5566_7788; // 0x580

    `TB_DRAM.mem_array[10'h180] = 32'h0000_0000; // 0x600
    `TB_DRAM.mem_array[10'h181] = 32'h0000_0000; // 0x604

    `TB_DRAM.mem_array[10'h1A0] = 32'hDEAD_BEEF; // 0x680
end

// ---------------------------------------------------------------
// Main check flow
// ---------------------------------------------------------------
initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== dcache_wb_system_test Checks ==========");

    // Register checks (architectural visibility)
    REG_CHECK(5'd1 , 32'hA1B2_C3D4);
    REG_CHECK(5'd2 , 32'h1357_9BDF);
    REG_CHECK(5'd4 , 32'h1234_5678);
    REG_CHECK(5'd5 , 32'h1122_3344);
    REG_CHECK(5'd7 , 32'h1122_AA44);
    REG_CHECK(5'd9 , 32'h1234_7788);
    REG_CHECK(5'd13, 32'hDEAD_BEEF);

    // DRAM checks (final writeback / non-pollution)
    DRAM_CHECK(10'h180, 32'h1111_2222);
    DRAM_CHECK(10'h181, 32'h3333_4444);
    DRAM_CHECK(10'h1A0, 32'hDEAD_BEEF);

    // Optional preload sanity checks
    DRAM_CHECK(10'h103, 32'hA1B2_C3D4);
    DRAM_CHECK(10'h106, 32'h1357_9BDF);

    $display("========== dcache_wb_system_test Passed ==========\n");
    TEST_PASS;
end

// ---------------------------------------------------------------
// DRAM checker
// ---------------------------------------------------------------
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

// ---------------------------------------------------------------
// Register checker
// ---------------------------------------------------------------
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

// ---------------------------------------------------------------
// Timeout watchdog
// ---------------------------------------------------------------
initial begin
    #1000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
