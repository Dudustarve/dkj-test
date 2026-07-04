// ============================================================================
// mstatus_mpie_zero_mret_test user.sv
//
// MRET with MPIE=0 must restore MIE=0 (not force MIE=1).
// Verifies MRET correctly uses MPIE to restore MIE.
//
// Checks:
//   MRET jump succeeded, mstatus.MIE=0, mstatus.MPIE=1
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;
    $display("\n========== mstatus_mpie_zero_mret_test Checks ==========");
    REG_CHECK(5'd20, 32'h0000_05A5);
    REG_CHECK(5'd6,  32'h0000_005A);    // MRET jump succeeded
    REG_CHECK(5'd7,  32'h0000_0055);
    REG_CHECK(5'd1,  32'h0000_0050);

    // mstatus verification: MIE=0, MPIE=1, MPP=11 => 0x1880
    begin
        logic [31:0] mstatus_val;
        mstatus_val = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[13];
        if (mstatus_val[3]) begin
            $display("* mstatus.MIE: 1 | EXP: 0 => FAIL! (MPIE=0 should restore MIE=0)");
            #1us;
            TEST_FAIL;
        end
        $display("* mstatus.MIE: 0 => OK");
        if (!mstatus_val[7]) begin
            $display("* mstatus.MPIE: 0 | EXP: 1 => FAIL! (MRET should set MPIE=1)");
            #1us;
            TEST_FAIL;
        end
        $display("* mstatus.MPIE: 1 => OK");
        $display("* x13 (mstatus): %h => OK", mstatus_val);
    end

    $display("========== mstatus_mpie_zero_mret_test PASSED ==========\n");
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
