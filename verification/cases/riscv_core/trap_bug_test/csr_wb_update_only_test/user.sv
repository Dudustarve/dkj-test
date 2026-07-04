// ============================================================================
// csr_wb_update_only_test — user.sv
//
// 【验证方法】
//   双重验证:
//   (A) 寄存器值检查: x6=0 (旧值), x7=0x5A5A (新值), x20=PASS
//   (B) RTL 信号监测: 在整个仿真期间持续监测 mscratch_r, 
//       每当 mscratch_r 变化时，wb_csr_we_i 必须为 1 且写地址为 mscratch(0x340)。
//       若 mscratch_r 在非 WB commit 周期发生变化，说明 CSR 被提前更新 → BUG。
//
// 【预期值】
//   mscratch 初始=0 → CSRRW 写 0x5A5A → mscratch_r=0x5A5A
//   x6 = 0 (旧值), x7 = 0x5A5A (读回确认)
// ============================================================================

// ---- (B) RTL 信号监测: mscratch_r 只能在 wb_csr_we_i 时变化 ----
// 关键: mscratch_r 在 posedge 更新 (非阻塞赋值), 但导致更新的 wb_csr_we_i
// 是上一个周期的组合值。所以需要延迟一拍: 先保存 wb_csr_we_i/addr,
// 下一个 posedge 检查 mscratch_r 是否变化以及保存的信号是否匹配。
reg [31:0] prev_mscratch;
reg        prev_wb_csr_we;
reg [11:0] prev_wb_csr_addr;
reg        monitor_active;

initial begin
    monitor_active = 1'b0;
    prev_wb_csr_we = 1'b0;
    prev_wb_csr_addr = 12'b0;
    // 等待复位释放
    wait(tbtop.sys_rst_n === 1'b1);
    @(posedge tbtop.sys_clk);
    prev_mscratch  = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.csr_file0.mscratch_r;
    monitor_active = 1'b1;
end

always @(posedge tbtop.sys_clk) begin
    if (monitor_active) begin
        // 检测 mscratch_r 是否发生了变化
        if (tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.csr_file0.mscratch_r !== prev_mscratch) begin
            // mscratch_r 变了 → 检查 *上一周期* 的 wb_csr_we_i 和 addr
            if (!(prev_wb_csr_we === 1'b1 && prev_wb_csr_addr === 12'h340)) begin
                $display("[MONITOR] BUG: mscratch_r changed from %08h to %08h WITHOUT wb_csr_we_i!",
                         prev_mscratch,
                         tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.csr_file0.mscratch_r);
                $display("[MONITOR] prev_wb_csr_we_i=%0b, prev_wb_csr_addr_i=%03h",
                         prev_wb_csr_we, prev_wb_csr_addr);
                #100ns;
                TEST_FAIL;
            end else begin
                $display("[MONITOR] mscratch_r update %08h -> %08h at WB commit: OK",
                         prev_mscratch,
                         tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.csr_file0.mscratch_r);
            end
        end
        // 保存本周期的信号供下一周期检查
        prev_mscratch  = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.csr_file0.mscratch_r;
        prev_wb_csr_we = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.csr_file0.wb_csr_we_i;
        prev_wb_csr_addr = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.csr_file0.wb_csr_addr_i;
    end
end

// ---- (A) 寄存器值检查 ----
initial begin
    wait(tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[20] == 32'h0000_05A5);
    #1ns;
    // 关闭监测（防止后续 exit 循环中误报）
    monitor_active = 1'b0;

    $display("\n========== csr_wb_update_only_test Checks ==========");

    // x6 = CSRRW 旧值 (mscratch 初始为 0)
    REG_CHECK(5'd6,  32'h0000_0000);
    // x7 = CSRR 读回 (mscratch 已更新为 0x5A5A)
    REG_CHECK(5'd7,  32'h0000_5A5A);
    // PASS 标志
    REG_CHECK(5'd20, 32'h0000_05A5);

    $display("========== csr_wb_update_only_test PASSED ==========\n");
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
