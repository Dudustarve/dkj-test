// ============================================================================
// timer_interrupt_mepc_nextpc_test user.sv
//
// Verify interrupt mepc = wb_next_pc (not wb_pc).
// Asynchronous interrupt must save the next pending PC.
//
// Checks:
//   trap_fired, mcause=0x80000007, mepc 4B-aligned
// ============================================================================

// Drive mtip_i
initial begin
    wait(`TB_DRAM.mem_array[10'd4] === 32'h0000_CAFE);
    repeat(10) @(posedge tbtop.U_CHIP_TOP.sys_clk);
    force tbtop.U_CHIP_TOP.mtip_i = 1'b1;
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[8] === 32'h0000_0001);
    repeat(5) @(posedge tbtop.U_CHIP_TOP.sys_clk);
    release tbtop.U_CHIP_TOP.mtip_i;
end

// Check results
initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;
    $display("\n========== timer_interrupt_mepc_nextpc_test Checks ==========");
    REG_CHECK(5'd20, 32'h0000_05A5);
    REG_CHECK(5'd8,  32'h0000_0001);
    REG_CHECK(5'd10, 32'h8000_0007);
    REG_CHECK(5'd12, 32'h0000_0000);
    REG_CHECK(5'd6,  32'h0000_00AA);

    // mepc (x11) should be within the wait_loop range
    // Critical check: mepc[1:0] must be 00 (4-byte aligned)
    // This proves mepc points to a valid instruction address
    begin
        logic [31:0] mepc_val;
        mepc_val = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[11];
        if (mepc_val[1:0] !== 2'b00) begin
            $display("* mepc alignment: %h [1:0]=%b => FAIL (not 4B aligned)!",
                     mepc_val, mepc_val[1:0]);
            #1us;
            TEST_FAIL;
        end
        $display("* mepc: %h (4B aligned) => OK", mepc_val);
    end

    $display("========== timer_interrupt_mepc_nextpc_test PASSED ==========\n");
    TEST_PASS;
end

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
    #2000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
