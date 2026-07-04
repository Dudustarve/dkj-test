// ============================================================================
// csr_serializing_frontend_block_test — user.sv
//
// 【验证方法】
//   (A) 寄存器值检查: x5=1, x6=2, x7=3, x12=4, x8=0x1234
//   (B) RTL 信号监测: 当 CSR 指令处于 EX/MEM/WB 阶段（serializing=1）时，
//       front_end_hold 必须保持为 1。如果 front_end_hold 在 CSR
//       指令尚未退休时降为 0，说明序列化机制失效 → BUG。
//
// 【监测方式】
//   监测 ex_serializing/mem_serializing/wb_serializing 信号，
//   当任一为 1 时检查 front_end_hold 是否也为 1。
// ============================================================================

// ---- (B) front_end_hold 监测 ----
reg serializing_check_active;

initial begin
    serializing_check_active = 1'b0;
    wait(tbtop.sys_rst_n === 1'b1);
    @(posedge tbtop.sys_clk);
    serializing_check_active = 1'b1;
end

always @(posedge tbtop.sys_clk) begin
    if (serializing_check_active) begin
        // 当 EX/MEM/WB 阶段中存在 serializing 指令时
        if ((tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.ex_serializing  && 
             tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.ex_valid) ||
            (tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.mem_serializing && 
             tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.mem_valid) ||
            (tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.wb_serializing  && 
             tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.wb_valid)) begin
            // front_end_hold 必须为 1
            if (tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.front_end_hold !== 1'b1) begin
                $display("[MONITOR] BUG: serializing instruction active but front_end_hold=0!");
                $display("[MONITOR] ex_ser=%0b mem_ser=%0b wb_ser=%0b",
                    tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.ex_serializing,
                    tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.mem_serializing,
                    tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.wb_serializing);
                #100ns;
                TEST_FAIL;
            end
        end
    end
end

// ---- (A) 寄存器值检查 ----
initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;
    serializing_check_active = 1'b0;    // 停止监测

    $display("\n========== csr_serializing_frontend_block_test Checks ==========");

    // 后续指令正确执行
    REG_CHECK(5'd5,  32'h0000_0001);
    REG_CHECK(5'd6,  32'h0000_0002);
    REG_CHECK(5'd7,  32'h0000_0003);
    REG_CHECK(5'd12, 32'h0000_0004);
    // mscratch 读回值
    REG_CHECK(5'd8,  32'h0000_1234);
    // PASS 标志
    REG_CHECK(5'd20, 32'h0000_05A5);

    $display("========== csr_serializing_frontend_block_test PASSED ==========\n");
    TEST_PASS;
end

// ---- 通用寄存器检查 task ----
task REG_CHECK;
    input [4:0]  addr;
    input [31:0] edata;
    logic [31:0] rdata;

    rdata = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[addr];
    if (rdata !== edata) begin
        $display("* x%0d: got %08h | exp %08h => FAIL!", addr, rdata, edata);
        #1us;
        TEST_FAIL;
    end
    $display("* x%0d: got %08h | exp %08h => OK", addr, rdata, edata);
endtask

// ---- 超时保护 ----
initial begin
    #1000us;
    $display("\n----------------------------------------");
    $display(" Timeout Error !!!!");
    $display("----------------------------------------\n");
    TEST_FAIL;
end
