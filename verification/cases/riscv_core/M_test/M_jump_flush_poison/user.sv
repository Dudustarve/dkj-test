// ============================================================================
// M_jump_flush_poison user.sv — Pipeline Flush Verification with Jump
//
// Checks:
//   1. Registers written by skipped instructions (x31, x30, x29) remain 0
//   2. Memory written by skipped instructions (addr 20, 24) remains 0
//   3. Control flow correctly lands at targets (x5, x7 set to markers)
//
// Description:
//   Verifies that instructions in the shadow of a JAL or JALR are correctly
//   flushed from the pipeline and do not commit results to RegFile or Data Memory.
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== M_jump_flush_poison Checks ==========");

    // Test 1: Poison Logic (JAL Shadow)
    // Verify x31 was NOT written by the skipped MUL instruction
    REG_CHECK(5'd31, 32'h0000_0000);    // Skipped MUL result

    // Test 2: Poison Logic (JALR Shadow)
    // Verify x30 was NOT written by the skipped DIV instruction
    REG_CHECK(5'd30, 32'h0000_0000);    // Skipped DIV result
    // Verify x29 was NOT written by the skipped REM instruction
    REG_CHECK(5'd29, 32'h0000_0000);    // Skipped REM result

    // Test 3: Control Flow Markers
    // Verify we executed the code at the jump target
    REG_CHECK(5'd5,  32'h0000_0022);    // Reached jal_target
    REG_CHECK(5'd7,  32'h0000_0033);    // Reached after_jalr

    // Test 4: Memory Store Verification (Poison)
    // Verify stores in the jump shadow did not happen
    DRAM_CHECK(10'd5, 32'h0000_0000);   // Address 20 (skipped sw)
    DRAM_CHECK(10'd6, 32'h0000_0000);   // Address 24 (skipped sw)

    $display("========== M_jump_flush_poison Passed ==========\n");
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
    #100us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
