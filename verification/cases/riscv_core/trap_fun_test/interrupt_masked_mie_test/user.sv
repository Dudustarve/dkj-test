// ============================================================================
// interrupt_masked_mie_test user.sv
//
// MIE=0 must mask the timer interrupt. Phase 1 keeps MIE=0
// with mtip asserted; Phase 2 enables MIE and expects trap.
//
// Checks:
//   phase 2 interrupt fired, dual-pass marker
// ============================================================================

// Drive mtip_i: assert after ready, then release once trap_fired=1
initial begin
    wait(`TB_DRAM.mem_array[10'd4] === 32'h0000_CAFE);
    repeat(5) @(posedge tbtop.U_CHIP_TOP.sys_clk);
    force tbtop.U_CHIP_TOP.mtip_i = 1'b1;

    // Release mtip_i once trap_fired=1, to prevent infinite re-entry after mret.
    // (mret restores MIE=1; if mtip_i is still high the CPU is immediately
    //  trapped again before it can execute the resume code that sets x20.)
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[8] === 32'h0000_0001);
    repeat(5) @(posedge tbtop.U_CHIP_TOP.sys_clk);
    release tbtop.U_CHIP_TOP.mtip_i;
end

// Check results
initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;
    $display("\n========== interrupt_masked_mie_test Checks ==========");
    REG_CHECK(5'd20, 32'h0000_05A5);
    REG_CHECK(5'd8,  32'h0000_0001);    // phase 2 interrupt fired
    REG_CHECK(5'd6,  32'h0000_00AA);
    REG_CHECK(5'd7,  32'h0000_0088);    // masked + unmasked dual-pass marker
    $display("========== interrupt_masked_mie_test PASSED ==========\n");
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
    #3000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
