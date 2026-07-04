initial begin
    $timeformat(-6, 3, " us", 10);
end

// Print register state every 10ms, matching Matrix_Mult debug style.
integer i;
initial begin
    forever begin
        #10ms;
        $display("\n----------------------------------------\n");
        $display("current time: %t", $time);
        for (i = 0; i < 16; i = i+1) begin
            $display("reg%2d\t:%h", i,
                tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.regfile0.regs[i]
            );
        end
        $display("\n----------------------------------------\n\n");
    end
end

localparam [31:0] DEBUG_STUB_ADDR = 32'hFFFF_FFF8;
localparam [31:0] DEBUG_PUTC_ADDR = 32'hFFFF_FFFC;

localparam [31:0] STUB_START = 32'h1111_1111;
localparam [31:0] STUB_PASS  = 32'h2222_2222;
localparam [31:0] STUB_FAIL  = 32'h3333_3333;

wire CPU_STORE = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.mem_req_rwe[1];
wire [3:0] CPU_WE = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.mem_req_sel[3:0];
wire [31:0] CPU_WMASK = {{8{CPU_WE[3]}}, {8{CPU_WE[2]}}, {8{CPU_WE[1]}}, {8{CPU_WE[0]}}};
wire [31:0] CPU_ADDR = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.mem_req_addr[31:0];
wire [31:0] CPU_WDATA = tbtop.U_CHIP_TOP.u_riscv_core.u_riscv_cpu.mem_req_wdata[31:0] & CPU_WMASK;


wire CLK_ = tbtop.U_CHIP_TOP.u_riscv_core.sys_clk;
wire WE = tbtop.U_CHIP_TOP.u_riscv_core.cpu_mmio_we == 1'b1;
wire [3:0] WSTRB = tbtop.U_CHIP_TOP.u_riscv_core.cpu_mmio_wstrb[3:0];
wire [31:0] IO_WMASK = {{8{WSTRB[3]}}, {8{WSTRB[2]}}, {8{WSTRB[1]}}, {8{WSTRB[0]}}};
wire [31:0] IO_ADDR = tbtop.U_CHIP_TOP.u_riscv_core.cpu_mmio_addr[31:0];
wire [31:0] IO_WDATA = tbtop.U_CHIP_TOP.u_riscv_core.cpu_mmio_wdata[31:0] & IO_WMASK;

reg test_started;
reg test_done;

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

always @(posedge display_trigger) begin
    #1 $write("%c", IO_WDATA);
end

always @(posedge stubbing_trigger) begin
    #1 $display("Stubbing value %h detected at time %t", stubbing_value, $time);
end

/*

initial begin
    test_started = 1'b0;
    test_done = 1'b0;
end

always @(posedge CLK_) begin
    if (WE && (IO_ADDR == DEBUG_PUTC_ADDR) && (|WSTRB)) begin
        $write("%c", IO_WDATA[7:0]);
    end

    if (WE && (IO_ADDR == DEBUG_STUB_ADDR) && (|WSTRB)) begin
        case (IO_WDATA)
            STUB_START: begin
                if (!test_started) begin
                    test_started = 1'b1;
                    $display("FIR_Filter_Test start stub detected at time %t", $time);
                end
            end
            STUB_PASS: begin
                if (!test_done) begin
                    test_done = 1'b1;
                    $display("FIR_Filter_Test pass stub detected at time %t", $time);
                    TEST_PASS;
                end
            end
            STUB_FAIL: begin
                if (!test_done) begin
                    test_done = 1'b1;
                    $display("FIR_Filter_Test fail stub detected at time %t", $time);
                    TEST_FAIL;
                end
            end
            default: begin
                $display("Unknown FIR_Filter_Test stub value %h at time %t", IO_WDATA, $time);
            end
        endcase
    end
end
*/

// test pass condition
initial begin
    wait_fence(STUB_START);
    wait_fence(STUB_PASS);

    TEST_PASS;
end


initial begin
    #500us;
    $display("\n----------------------------------------\n");
    $display("\t Timeout Error !!!!\n");
    TEST_FAIL;
end


