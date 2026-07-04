// ============================================================================
// csr_basic_rw_test user.sv
//
// CSR read/write basic functionality: CSRRW, CSRRS, CSRRC,
// CSRRWI, CSRRSI, CSRRCI using mscratch register.
//
// Checks:
//   rd reads old value for each CSR op, DRAM stores match
// ============================================================================

initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] === 32'h0000_05A5);
    #1ns;
    $display("\n========== csr_basic_rw_test Checks ==========");

    // Test 1: CSRRW rd reads old value (initial mscratch=0)
    REG_CHECK(5'd3,  32'h0000_0000);
    // Test 2: CSRRS rd reads old value (mscratch=0x1234)
    REG_CHECK(5'd5,  32'h0000_1234);
    // Test 3: CSRRC rd reads old value (mscratch=0x12FF)
    REG_CHECK(5'd7,  32'h0000_12FF);
    // Test 4: CSRRWI rd reads old value (mscratch=0x120F)
    REG_CHECK(5'd8,  32'h0000_120F);
    // Test 5: CSRRSI rd reads old value (mscratch=0x5)
    REG_CHECK(5'd9,  32'h0000_0005);
    // Test 6: CSRRCI rd reads old value (mscratch=0x7)
    REG_CHECK(5'd10, 32'h0000_0007);
    // Final mscratch value
    REG_CHECK(5'd11, 32'h0000_0005);

    // DRAM verification
    DRAM_CHECK(10'd0, 32'h0000_0000);
    DRAM_CHECK(10'd1, 32'h0000_1234);
    DRAM_CHECK(10'd2, 32'h0000_12FF);
    DRAM_CHECK(10'd3, 32'h0000_0005);

    $display("========== csr_basic_rw_test PASSED ==========\n");
    TEST_PASS;
end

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
