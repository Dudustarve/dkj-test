// ============================================================================
// timer_interrupt_basic_test user.sv
//
// Timer interrupt basic verification. External mtip_i driven by
// this testbench after CPU signals readiness via DRAM marker.
//
// Checks:
//   trap_fired, mcause=0x80000007, mtval=0, signatures
// ============================================================================

// Drive mtip_i
initial begin
    // Wait for assembly ready marker: DRAM[4] = 0xCAFE
    wait(`TB_DRAM.mem_array[10'd4] === 32'h0000_CAFE);
    // Wait a few cycles to let the NOP loop settle (sync pipeline needs >= 2 clocks)
    repeat(10) @(posedge tbtop.U_CHIP_TOP.sys_clk);

    // Assert mtip_i to trigger the timer interrupt
    force tbtop.U_CHIP_TOP.mtip_i = 1'b1;

    // Release after interrupt is handled (trap_fired=1)
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[8] === 32'h0000_0001);
    repeat(5) @(posedge tbtop.U_CHIP_TOP.sys_clk);
    release tbtop.U_CHIP_TOP.mtip_i;
end

// Check results
initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;
    $display("\n========== timer_interrupt_basic_test Checks ==========");
    REG_CHECK(5'd20, 32'h0000_05A5);
    REG_CHECK(5'd8,  32'h0000_0001);    // trap_fired
    REG_CHECK(5'd10, 32'h8000_0007);    // mcause = 0x80000007
    REG_CHECK(5'd12, 32'h0000_0000);    // mtval = 0
    REG_CHECK(5'd1,  32'h0000_005A);
    REG_CHECK(5'd6,  32'h0000_00AA);
    REG_CHECK(5'd7,  32'h0000_0007);
    $display("========== timer_interrupt_basic_test PASSED ==========\n");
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
