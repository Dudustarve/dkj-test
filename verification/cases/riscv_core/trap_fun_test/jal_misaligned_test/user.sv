// ============================================================================
// jal_misaligned_test user.sv
//
// JAL to unaligned target exception verification (mcause=0).
// Hand-encoded JAL x0,+2 => target = PC+2 (2-byte aligned).
//
// Checks:
//   trap_fired, mcause=0, mepc, mtval = fault_PC+2
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;
    $display("\n========== jal_misaligned_test Checks ==========");
    REG_CHECK(5'd20, 32'h0000_05A5);
    REG_CHECK(5'd8,  32'h0000_0001);
    REG_CHECK(5'd10, 32'h0000_0000);    // mcause = 0 (inst addr misaligned)
    REG_CHECK(5'd1,  32'h0000_005A);
    REG_CHECK(5'd6,  32'h0000_00AA);
    MEPC_CHECK;

    // mtval = fault_PC + 2 (i.e. x15 + 2)
    MTVAL_MISALIGNED_CHECK;

    $display("========== jal_misaligned_test PASSED ==========\n");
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

task MTVAL_MISALIGNED_CHECK;
    logic [31:0] mtval_val, fault_pc;
    mtval_val = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[12];
    fault_pc  = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[15];
    if (mtval_val !== fault_pc + 32'd2) begin
        $display("* mtval: %h | EXP: x15+2=%h => FAIL!", mtval_val, fault_pc + 32'd2);
        #1us;
        TEST_FAIL;
    end
    $display("* mtval: %h == x15(%h)+2 => OK", mtval_val, fault_pc);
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
