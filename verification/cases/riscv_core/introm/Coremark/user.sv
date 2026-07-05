initial begin
    $timeformat(-6, 3, " us", 10); // 设置时间显示格式为微秒
end


// 每隔10ms打印寄存器状态
integer i;
initial begin
    forever begin
        #10ms;
        $display("\n----------------------------------------\n");
        $display("current time: %t", $time);
        for (i = 0; i < 16; i = i+1) begin
            $display("reg%2d\t:%h",i, 
                tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[i]
            );
        end
        $display("\n----------------------------------------\n\n");
    end
end

// 线网声明
// Debug instrumentation is based on CPU-side store intent, not dcache lower
// memory writeback visibility. This keeps printf/stub deterministic for
// write-back + write-allocate dcache.
localparam [31:0] DEBUG_STUB_ADDR = 32'hFFFF_FFF8;
localparam [31:0] DEBUG_PUTC_ADDR = 32'hFFFF_FFFC;

// 线网声明
wire CLK_ = tbtop.U_CHIP_TOP.u_riscv_core.sys_clk;
wire WE = tbtop.U_CHIP_TOP.u_riscv_core.cpu_mmio_we == 1'b1;
wire [3:0] WSTRB = tbtop.U_CHIP_TOP.u_riscv_core.cpu_mmio_wstrb[3:0];
wire [31:0] IO_WMASK = {{8{WSTRB[3]}}, {8{WSTRB[2]}}, {8{WSTRB[1]}}, {8{WSTRB[0]}}};
wire [31:0] IO_ADDR = tbtop.U_CHIP_TOP.u_riscv_core.cpu_mmio_addr[31:0];
wire [31:0] IO_WDATA = tbtop.U_CHIP_TOP.u_riscv_core.cpu_mmio_wdata[31:0] & IO_WMASK;

// 插桩检测
integer stubbing_value;
wire stubbing_trigger =
            (IO_ADDR == DEBUG_STUB_ADDR)
            && (|WE)
            && (IO_WDATA == stubbing_value);

wire display_trigger =
            (IO_ADDR == DEBUG_PUTC_ADDR)
            && (|WE);

task wait_fence(input integer value);
    stubbing_value = value; // 设置要检测的目标值
    wait(stubbing_trigger);  // 等待条件满足
    $display("Passing fence %h", value); // 检测到后的提示

    repeat (3) begin
        @(posedge CLK_); // 等待3个时钟周期，确保不会重复触发
        #1;
    end
endtask
`ifdef SIM_PERF
task dump_perf;
begin
    $display("\n\n========== PERF DUMP AT %t ==========", $time);
    tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.perf_dump();
    tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.stage_if0.perf_dump();
    $display("=====================================\n\n");
end
endtask
`endif
always @(posedge display_trigger) begin
    #1 $write("%c", IO_WDATA);
end

always @(posedge stubbing_trigger) begin
    #1 $display("Stubbing value %h detected at time %t", stubbing_value, $time);
end
/*
always @(posedge CLK_) begin
    if (DRAM_ADDR == DEBUG_PUTC_ADDR && (|DRAM_WE)) begin
        $write("%c", DRAM_WDATA);   // 处理printf输出
        // 需要让cpu知道已经接收到数据了，否则可能会一直等待
        force tbtop.U_CHIP_TOP.u_riscv_core.dmem_done = 1'b1;
    end else if (stubbing_trigger) begin
        // 处理插桩检测机制
        $display("Stubbing value %h detected at time %t", stubbing_value, $time);
        force tbtop.U_CHIP_TOP.u_riscv_core.dmem_done = 1'b1;
    end else begin
        release tbtop.U_CHIP_TOP.u_riscv_core.dmem_done;
    end
end*/

// test pass condition
initial begin
    wait_fence(32'hDEADBEEF);
    wait_fence(32'hDEADBEEF);
`ifdef SIM_PERF
    dump_perf();
`endif
    TEST_PASS;
end

// 超时检测
initial begin
    #100ms;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    `ifdef SIM_PERF
    dump_perf();
    `endif
    TEST_FAIL;
end
