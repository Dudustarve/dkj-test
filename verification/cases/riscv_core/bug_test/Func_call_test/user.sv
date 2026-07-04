// ============================================================================
// Func_call_test user.sv — Function call/return with stack verification
//
// Core bug: Nested call/return pattern stresses:
//   - JAL link forwarding to JALR return
//   - Stack SW/LW for register save/restore
//   - Load-use hazard in restore → ALU use
//   - SP (x2) properly restored after nested calls
//
// Call chain: main → func_a(10,20) → func_b(10) → return 30
//             func_a returns 10+20+30 = 60
//
// Checks:
//   x10 = 60 (final result)
//   SP  = 0x100 (restored)
//   x18 = 0 (no poison)
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Func_call_test Checks ==========");

    // Final result
    REG_CHECK(5'd10, 32'h0000_003C);    // x10 = 60 (func_a result)
    DRAM_CHECK(10'd0, 32'h0000_003C);   // DRAM[0] = 60

    // Stack pointer restored
    REG_CHECK(5'd2,  32'h0000_0100);    // SP = 0x100
    DRAM_CHECK(10'd1, 32'h0000_0100);   // DRAM[1] = SP = 0x100

    // Intermediate values from func_b
    REG_CHECK(5'd15, 32'h0000_001E);    // x15 = 30 (func_b result saved)
    REG_CHECK(5'd16, 32'h0000_0014);    // x16 = 20 (a0*2 in func_b)

    // Poison register
    REG_CHECK(5'd18, 32'h0000_0000);    // no wrong-path executed

    $display("========== Func_call_test Passed ==========\n");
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
