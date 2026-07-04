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
wire DRAM_CS = tbtop.U_CHIP_TOP.u_riscv_core.dmem_rw_flag[1:0] == 2'b10;
wire [3:0] DRAM_WE = tbtop.U_CHIP_TOP.u_riscv_core.dmem_write_mask[3:0];
wire [31:0] DRAM_WMASK = {{8{DRAM_WE[3]}}, {8{DRAM_WE[2]}}, {8{DRAM_WE[1]}}, {8{DRAM_WE[0]}}};
wire [31:0] DRAM_ADDR = tbtop.U_CHIP_TOP.u_riscv_core.dmem_addr[31:0];
wire [31:0] DRAM_WDATA = tbtop.U_CHIP_TOP.u_riscv_core.dmem_write_data[31:0] & DRAM_WMASK;

// 插桩检测
integer stubbing_value;
wire stubbing_trigger =
            (DRAM_ADDR == 32'hFFFF_FFF8)
            && (|DRAM_WE)
            && (DRAM_WDATA == stubbing_value);

task wait_fence(input integer value);
    stubbing_value = value; // 设置要检测的目标值
    wait(stubbing_trigger);  // 等待条件满足
    $display("Passing fence %h", value); // 检测到后的提示

    @(posedge tbtop.U_CHIP_TOP.u_riscv_core.u_wrap_dram.u_ram_8192_32.clk); // 等待两个时钟周期，确保不会重复触发
    #1;
    @(posedge tbtop.U_CHIP_TOP.u_riscv_core.u_wrap_dram.u_ram_8192_32.clk);
endtask


always @(posedge tbtop.U_CHIP_TOP.u_riscv_core.u_wrap_dram.u_ram_8192_32.clk) begin
    if (DRAM_ADDR == 32'hFFFF_FFFC && (|DRAM_WE)) begin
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
