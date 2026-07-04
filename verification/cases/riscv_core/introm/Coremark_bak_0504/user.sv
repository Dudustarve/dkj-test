initial begin
    $timeformat(-6, 3, " us", 10); // 设置时间显示格式为微秒
end

// 定义IRAM DRAM的初始化文件
defparam tbtop.U_CHIP_TOP.u_riscv_core.u_wrap_iram.INIT_FILE = "main_i.verilog";
defparam tbtop.U_CHIP_TOP.u_riscv_core.u_wrap_dram.INIT_FILE = "main_d.verilog";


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
localparam [31:0] DEBUG_STUB_ADDR = 32'h0000_0FF8;
localparam [31:0] DEBUG_PUTC_ADDR = 32'h0000_0FFC;

wire CPU_STORE = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.mem_req_rwe[1];
wire [3:0] CPU_WE = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.mem_req_sel[3:0];
wire [31:0] CPU_WMASK = {{8{CPU_WE[3]}}, {8{CPU_WE[2]}}, {8{CPU_WE[1]}}, {8{CPU_WE[0]}}};
wire [31:0] CPU_ADDR = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.mem_req_addr[31:0];
wire [31:0] CPU_WDATA = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.mem_req_wdata[31:0] & CPU_WMASK;

// 插桩检测
integer stubbing_value;
wire stubbing_trigger =
            CPU_STORE
            && (CPU_ADDR == DEBUG_STUB_ADDR)
            && (|CPU_WE)
            && (CPU_WDATA == stubbing_value);

task wait_fence(input integer value);
    stubbing_value = value; // 设置要检测的目标值
    wait(stubbing_trigger);  // 等待条件满足
    $display("Passing fence %h", value); // 检测到后的提示

    @(posedge tbtop.U_CHIP_TOP.u_riscv_core.u_wrap_dram.u_ram_8192_32.clk); // 等待两个时钟周期，确保不会重复触发
    #1;
    @(posedge tbtop.U_CHIP_TOP.u_riscv_core.u_wrap_dram.u_ram_8192_32.clk);
endtask


always @(posedge tbtop.U_CHIP_TOP.u_riscv_core.u_wrap_dram.u_ram_8192_32.clk) begin
    if (CPU_STORE && (CPU_ADDR == DEBUG_PUTC_ADDR) && (|CPU_WE)) begin
        $write("%c", CPU_WDATA[7:0]);   // 处理printf输出
    end
    if (stubbing_trigger) begin
        // 处理插桩检测机制
        $display("Stubbing value %h detected at time %t", stubbing_value, $time);
    end
end

// test pass condition
initial begin
    wait_fence(32'hDEADBEEF);
    wait_fence(32'hDEADBEEF);

    TEST_PASS;
end

// 超时检测
initial begin
    #1s;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end
