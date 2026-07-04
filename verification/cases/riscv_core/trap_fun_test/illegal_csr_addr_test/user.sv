// ============================================================================
// illegal_csr_addr_test user.sv
//
// Access to unimplemented CSR address 0xFFF triggers illegal
// instruction exception (mcause=2, mtval=full instruction word).
//
// Checks:
//   trap_fired, mcause=2, mtval=0xFFF02273, mepc
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;
    $display("\n========== illegal_csr_addr_test Checks ==========");
    REG_CHECK(5'd20, 32'h0000_05A5);
    REG_CHECK(5'd8,  32'h0000_0001);
    REG_CHECK(5'd10, 32'h0000_0002);    // mcause = 2
    REG_CHECK(5'd1,  32'h0000_005A);
    REG_CHECK(5'd6,  32'h0000_00AA);
    MEPC_CHECK;

    // mtval must be the full faulting instruction encoding 0xFFF02273 (csrrs x5, 0xFFF, x0)
    // Note: not the CSR address 0xFFF, but the full 32-bit instruction word
    if (tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[12] !== 32'hFFF0_2273) begin
        $display("* x12 (mtval): %h | EXP: 0xFFF02273 => FAIL!",
                 tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[12]);
        #1us;
        TEST_FAIL;
    end
    $display("* x12 (mtval): %h | EXP: 0xFFF02273 => OK",
             tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[12]);

    $display("========== illegal_csr_addr_test PASSED ==========\n");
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
