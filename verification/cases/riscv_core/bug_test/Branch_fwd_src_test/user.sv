// ============================================================================
// Branch_fwd_src_test user.sv — Branch operands from all forwarding sources
//
// Core bug: Branch comparison in ID stage must correctly select operand
//           source from regfile, EX forward, or MEM forward. If the mux
//           logic is wrong, the branch makes the wrong decision.
//
// Checks:
//   T1: rs1=regfile, rs2=EX → BEQ taken
//   T2: rs1=EX, rs2=regfile → BEQ taken
//   T3: rs1=MEM, rs2=EX → BEQ taken
//   T4: rs1=rs2=MEM → BEQ taken
//   T5: rs1=EX, rs2=regfile → BNE not-taken (fallthrough)
//   T6: double write + BLT (priority test)
//   T7: BGEU unsigned with forwarding
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;

    $display("\n========== Branch_fwd_src_test Checks ==========");

    // Landing indicators
    REG_CHECK(5'd4,  32'h0000_0001);    // T1 landed
    REG_CHECK(5'd6,  32'h0000_0002);    // T2 landed
    REG_CHECK(5'd9,  32'h0000_0003);    // T3 landed
    REG_CHECK(5'd11, 32'h0000_0004);    // T4 landed
    REG_CHECK(5'd13, 32'h0000_0005);    // T5 fallthrough
    REG_CHECK(5'd15, 32'h0000_0006);    // T6 landed (priority correct)

    // Forwarded values
    REG_CHECK(5'd14, 32'h0000_0005);    // x14 = 5 (newest write)
    REG_CHECK(5'd16, 32'hFFFF_FFFF);    // x16 = -1 (0xFFFFFFFF)

    // Poison register
    REG_CHECK(5'd18, 32'h0000_0000);    // no poison

    $display("========== Branch_fwd_src_test Passed ==========\n");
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
    #1000us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
