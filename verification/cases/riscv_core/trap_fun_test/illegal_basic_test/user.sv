// ============================================================================
// illegal_basic_test user.sv
//
// Illegal instruction exception verification (mcause=2).
// All-zero encoding triggers trap; mtval=0, mepc = faulting PC.
//
// Checks:
//   trap_fired, mcause=2, mtval=0, mepc, DRAM trap count,
//   preceding instruction retired, signatures
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;

    $display("\n========== illegal_basic_test Checks ==========");

    // Test 1: end-to-end PASS marker
    REG_CHECK(5'd20, 32'h0000_05A5);

    // Test 2: trap actually fired
    REG_CHECK(5'd8,  32'h0000_0001);

    // Test 3: mcause = 2 (illegal instruction)
    REG_CHECK(5'd10, 32'h0000_0002);

    // Test 4: mtval = 0 (all-zero instruction encoding)
    REG_CHECK(5'd12, 32'h0000_0000);

    // Test 5: preceding instruction retired before trap
    REG_CHECK(5'd1,  32'h0000_005A);

    // Test 6: post-resume signatures
    REG_CHECK(5'd6,  32'h0000_00AA);
    REG_CHECK(5'd7,  32'h0000_0055);

    // Test 7: mepc = fault_PC + 4 (handler advanced mepc)
    MEPC_CHECK;

    // Test 8: DRAM trap count = 1
    DRAM_CHECK(10'd0, 32'h0000_0001);

    // Informational: mstatus captured inside handler
    // MPIE may be 0 since MIE was not explicitly enabled before trap
    $display("* x13 (mstatus in handler): %h",
             tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[13]);

    $display("========== illegal_basic_test PASSED ==========\n");
    TEST_PASS;
end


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
