// ============================================================================
// Store_load_hazard_test user.sv — Store → Load same address verification
//
// Core bug: In a simple pipeline without store buffer, a store must complete
//           to memory before a subsequent load to the same address can read
//           the new value. If the pipeline lacks proper stalling or hazard
//           detection, the load returns stale (pre-store) data.
//
// Checks:
//   T1: SW → immediate LW
//   T2: SW → 1-gap → LW
//   T3: SB → immediate LB/LBU
//   T4: SH → immediate LH/LHU
//   T5: SW + SB overwrite → LW
//   T6: SW + SH overwrite → LW
//   T7: double SW same addr → LW
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Store_load_hazard_test Checks ==========");

    // T1: SW → immediate LW
    REG_CHECK(5'd2,  32'h0000_0123);    // x2 = 0x123
    DRAM_CHECK(10'd0, 32'h0000_0123);   // DRAM[0] = 0x123

    // T2: SW → 1-gap → LW
    REG_CHECK(5'd4,  32'h0000_0456);    // x4 = 0x456
    DRAM_CHECK(10'd1, 32'h0000_0456);   // DRAM[1] = 0x456

    // T3: SB → immediate LB/LBU
    REG_CHECK(5'd6,  32'h0000_007F);    // x6 = 0x7F (LB sign-ext, positive)
    REG_CHECK(5'd7,  32'h0000_007F);    // x7 = 0x7F (LBU zero-ext)

    // T4: SH → immediate LH/LHU
    REG_CHECK(5'd9,  32'hFFFF_F123);    // x9  = 0xFFFFF123 (LH sign-ext)
    REG_CHECK(5'd10, 32'h0000_F123);    // x10 = 0xF123     (LHU zero-ext)

    // T5: SW + SB overwrite byte1 → LW
    REG_CHECK(5'd13, 32'hABCD_FF78);    // x13 = 0xABCDFF78
    DRAM_CHECK(10'd4, 32'hABCD_FF78);   // DRAM[4]

    // T6: SW + SH overwrite high half → LW
    REG_CHECK(5'd15, 32'h0055_E078);    // x15 = 0x0055E078
    DRAM_CHECK(10'd5, 32'h0055_E078);   // DRAM[5]

    // T7: double SW → LW (second value wins)
    REG_CHECK(5'd16, 32'h0000_00DE);    // x16 = 222
    DRAM_CHECK(10'd6, 32'h0000_00DE);   // DRAM[6] = 222

    $display("========== Store_load_hazard_test Passed ==========\n");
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
