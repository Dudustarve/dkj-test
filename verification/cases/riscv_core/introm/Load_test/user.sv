
// ============================================================================
// Load_test user.sv — comprehensive load/store verification
//
// Strategy:  wait for a completion marker (x20 == 0x5A5),
//            then directly read DRAM & regfile to verify.
//            No cycle-by-cycle event synchronization needed.
// ============================================================================

// ---------------------------------------------------------------
// Main test sequence
// ---------------------------------------------------------------
initial begin
    // Wait for all instructions to retire (marker: addi x20, x0, 0x5A5)
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;   // small settle time

    $display("\n========== DRAM Content Checks ==========\n");
    // Final DRAM state after 5×SW + 3×SB + 2×SH
    DRAM_CHECK(10'd0, 32'h00ff_1414);   // SW then SB byte1
    DRAM_CHECK(10'd1, 32'h0014_f014);   // SW then SB byte2
    DRAM_CHECK(10'd2, 32'h14ff_f014);   // SW then SB byte3
    DRAM_CHECK(10'd3, 32'h00ff_f014);   // SW then SH half0 (unchanged)
    DRAM_CHECK(10'd4, 32'hf014_f014);   // SW then SH half1

    $display("\n========== Register File Checks ==========\n");
    // Original loads
    REG_CHECK(5'd6,  32'h00ff_1414);    // LW   addr[1:0]=00
    REG_CHECK(5'd7,  32'hffff_f014);    // LH   addr[1:0]=00, sign-ext
    REG_CHECK(5'd8,  32'hffff_ffff);    // LB   addr[1:0]=10, sign-ext (0xFF)
    REG_CHECK(5'd9,  32'h0000_f014);    // LHU  addr[1:0]=00, zero-ext
    REG_CHECK(5'd10, 32'h0000_00ff);    // LBU  addr[1:0]=10, zero-ext

    // New: LH/LHU high halfword (addr[1:0]=10) — validates sign-ext fix
    REG_CHECK(5'd11, 32'hffff_f014);    // LH   high half, sign-ext (0xF014)
    REG_CHECK(5'd12, 32'h0000_f014);    // LHU  high half, zero-ext (0xF014)

    // New: LB/LBU byte offset 1
    REG_CHECK(5'd13, 32'hffff_fff0);    // LB   byte1, sign-ext (0xF0)
    REG_CHECK(5'd14, 32'h0000_00f0);    // LBU  byte1, zero-ext (0xF0)

    // New: LB byte offset 3
    REG_CHECK(5'd15, 32'h0000_0014);    // LB   byte3, sign-ext (0x14)

    // New: LBU byte offset 0
    REG_CHECK(5'd16, 32'h0000_0014);    // LBU  byte0, zero-ext (0x14)

    // New: LH high halfword with positive sign bit
    REG_CHECK(5'd17, 32'h0000_14ff);    // LH   high half, positive (0x14FF)

    $display("\n========== All Checks Passed ==========\n");
    TEST_PASS;
end

// ---------------------------------------------------------------
// Direct DRAM content check — no timing dependency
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
// Direct register file check — no timing dependency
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
    #100us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end

