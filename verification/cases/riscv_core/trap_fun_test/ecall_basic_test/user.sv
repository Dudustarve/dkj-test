// ============================================================================
// ecall_basic_test user.sv
//
// ECALL (M-mode) exception verification (mcause=11).
// mepc must point to the ECALL instruction, mtval must be 0.
//
// Checks:
//   trap_fired, mcause=11, mtval=0, mepc, MIE cleared at entry
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;
    $display("\n========== ecall_basic_test Checks ==========");
    REG_CHECK(5'd20, 32'h0000_05A5);
    REG_CHECK(5'd8,  32'h0000_0001);    // trap_fired
    REG_CHECK(5'd10, 32'h0000_000B);    // mcause = 11
    REG_CHECK(5'd12, 32'h0000_0000);    // mtval = 0
    REG_CHECK(5'd1,  32'h0000_00EC);    // preceding instruction retired
    REG_CHECK(5'd6,  32'h0000_00EA);
    REG_CHECK(5'd7,  32'h0000_0011);
    MEPC_CHECK;
    $display("========== ecall_basic_test PASSED ==========\n");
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
