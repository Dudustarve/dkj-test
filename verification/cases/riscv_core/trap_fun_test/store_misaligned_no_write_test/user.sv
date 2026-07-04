// ============================================================================
// store_misaligned_no_write_test user.sv
//
// Misaligned SW must not write memory. Verifies that the store
// side-effect is fully suppressed when exception occurs.
//
// Checks:
//   trap_fired, mcause=6, memory unchanged, mepc
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;
    $display("\n========== store_misaligned_no_write_test Checks ==========");
    REG_CHECK(5'd20, 32'h0000_05A5);
    REG_CHECK(5'd8,  32'h0000_0001);    // trap_fired
    REG_CHECK(5'd10, 32'h0000_0006);    // mcause = 6
    REG_CHECK(5'd6,  32'h0000_00AA);
    REG_CHECK(5'd7,  32'h0000_00DD);

    // Critical: check memory content (x16 = DRAM[0x100])
    REG_CHECK(5'd16, 32'h0000_1234);    // memory value unchanged

    // Also read directly from DRAM to verify
    DRAM_CHECK_ADDR(10'd64, 32'h0000_1234);  // 0x100 / 4 = 64

    MEPC_CHECK;
    $display("========== store_misaligned_no_write_test PASSED ==========\n");
    TEST_PASS;
end

task DRAM_CHECK_ADDR;
    input [9:0]  addr;
    input [31:0] edata;
    logic [31:0] rdata;
    rdata = `TB_DRAM.mem_array[addr];
    if (rdata !== edata) begin
        $display("* DRAM[%0d]: %h | EXP: %h => FAIL! (store side-effect leaked!)", addr, rdata, edata);
        #1us;
        TEST_FAIL;
    end
    $display("* DRAM[%0d]: %h | EXP: %h => OK (memory not modified)", addr, rdata, edata);
endtask

task MEPC_CHECK;
    logic [31:0] mepc_val, fault_pc;
    mepc_val = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[11];
    fault_pc = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[15];
    if (mepc_val !== fault_pc + 32'd4) begin
        $display("* mepc: x11=%h, x15=%h, EXP x11==x15+4 => FAIL!", mepc_val, fault_pc);
        #1us;
        TEST_FAIL;
    end
    $display("* mepc: x11=%h == x15(%h)+4 => OK", mepc_val, fault_pc);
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
