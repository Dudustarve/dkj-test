// nested_interrupt_test user.sv
//
// Sequence:
// 1) wait x28=1 -> assert mtip_i to trigger first-level MTI
// 2) wait x29=1 -> release mtip_i
// 3) wait x29=2 -> assert ext_irq source1 for nested MEI
// 4) wait x29=3 -> release ext_irq source1 immediately
//
// Key fix:
// - Do NOT hold ext_irq high for extra cycles after SW requests release.
// - SW second-level handler now waits for mip.MEIP to drop before complete.
//   This user.sv should cooperate by releasing source1 promptly.

initial begin
    // ----------------------------------------------------------
    // Step 1: wait for software ready, then assert MTI
    // ----------------------------------------------------------
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[28] == 32'h0000_0001);
    repeat(4) @(posedge tbtop.sys_clk);
    force tbtop.U_CHIP_TOP.mtip_i = 1'b1;

    // ----------------------------------------------------------
    // Step 2: first-level handler entered, then release MTI
    // ----------------------------------------------------------
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[29] == 32'h0000_0001);
    @(posedge tbtop.sys_clk);
    release tbtop.U_CHIP_TOP.mtip_i;

    // ----------------------------------------------------------
    // Step 3: SW enabled nested interrupts, assert nested external IRQ
    // ----------------------------------------------------------
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[29] == 32'h0000_0002);
    @(posedge tbtop.sys_clk);
    force tbtop.U_CHIP_TOP.u_riscv_core.ext_irq_i = 8'b0000_0001;

    // ----------------------------------------------------------
    // Step 4: second-level handler asks us to release source1
    // Release promptly; do NOT wait extra 2 cycles here.
    // ----------------------------------------------------------
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[29] == 32'h0000_0003);
    release tbtop.U_CHIP_TOP.u_riscv_core.ext_irq_i;
end

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== nested_interrupt_test Checks ==========");

    REG_CHECK(5'd21, 32'h0000_0002);    // exactly two traps
    REG_CHECK(5'd22, 32'h8000_0007);    // first = MTI
    REG_CHECK(5'd23, 32'h8000_000B);    // second = MEI
    REG_CHECK(5'd26, 32'h0000_0001);    // claim id = source1
    REG_CHECK(5'd27, 32'h0000_0000);    // poison must stay clean
    REG_CHECK(5'd29, 32'h0000_0003);    // reached release phase
    REG_CHECK(5'd30, 32'h0000_0016);    // signature
    REG_CHECK(5'd20, 32'h0000_05A5);    // completion

    $display("========== nested_interrupt_test PASSED ==========\n");
    TEST_PASS;
end

task REG_CHECK;
    input [4:0]  addr;
    input [31:0] edata;
    logic [31:0] rdata;
begin
    rdata = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[addr];
    if (rdata !== edata) begin
        $display("* x%0d: got %08h | exp %08h => FAIL!", addr, rdata, edata);
        #1us;
        TEST_FAIL;
    end
    $display("* x%0d: got %08h | exp %08h => OK", addr, rdata, edata);
end
endtask

initial begin
    #100us;
    $display("\n----------------------------------------");
    $display(" Timeout Error !!!!");
    $display("----------------------------------------\n");
    TEST_FAIL;
end