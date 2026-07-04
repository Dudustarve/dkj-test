//============================================================================
// Module: cache_mem_to_axil_master_bridge_v3
//
// 功能：将 cache 的自定义 memory 接口桥接为 AXI4-Lite master 接口
//       （v3：在 v2 基础上修正 resp_error 可见性、mem_busy 自洽性、
//             事务完成同拍新请求的无缝接续）
//
// 设计要点：
//   - cache 侧 mem_rw_flag 是单拍脉冲，不保持；桥必须在看到非零值时立即锁存
//   - 单 outstanding 事务模型，不支持乱序/burst
//   - mem_done 为严格的 1-cycle 脉冲
//   - AXI 写通道 AW/W 独立握手，不假设同拍完成
//   - 1-entry pending request buffer：bridge 忙时不会丢失 cache 侧单拍请求
//   - resp_error 已作为 output 端口暴露，sticky 标志，仅 rst 清零
//   - mem_busy 改为组合逻辑导出：(state != ST_IDLE) || pending_req_valid
//   - 事务完成同拍若有新请求到达，通过 eff_pending 机制实现真正无缝接续
//   - 地址假定由上游 cache 给出，已按字对齐
//   - 数据宽度 32-bit，地址宽度 32-bit
//
// 相对于 v2 的修改点：
//   1. resp_error 升级为 output reg 端口，上游真正可读取
//   2. mem_busy 从手工维护的 reg 改为组合逻辑 wire
//   3. 引入 eff_pending（effective pending）组合信号，解决完成同拍新请求的边界问题
//   4. 删除未使用的 txn_completing_* 死代码
//============================================================================

module cache_mem_to_axil_master_bridge_v3 (
    input              clk,
    input              rst,

    // ======== Cache 侧 memory 接口 ========
    // mem_rw_flag: 2'b01 = 读请求, 2'b10 = 写请求, 2'b00 = 无请求
    input      [1:0]   mem_rw_flag,
    input      [31:0]  mem_addr,
    output reg [31:0]  mem_read_data,
    input      [31:0]  mem_write_data,
    input      [3:0]   mem_write_mask,
    output             mem_busy,
    output reg         mem_done,

    // ======== 错误标志输出 ========
    // resp_error: sticky flag，检测到 RRESP/BRESP != OKAY 时置 1，仅 rst 清零
    output reg         resp_error,

    // ======== AXI4-Lite Master 接口 ========
    // Write address channel
    output reg [31:0]  M_AXI_AWADDR,
    output reg         M_AXI_AWVALID,
    input              M_AXI_AWREADY,
    // Write data channel
    output reg [31:0]  M_AXI_WDATA,
    output reg [3:0]   M_AXI_WSTRB,
    output reg         M_AXI_WVALID,
    input              M_AXI_WREADY,
    // Write response channel
    input      [1:0]   M_AXI_BRESP,
    input              M_AXI_BVALID,
    output reg         M_AXI_BREADY,
    // Read address channel
    output reg [31:0]  M_AXI_ARADDR,
    output reg         M_AXI_ARVALID,
    input              M_AXI_ARREADY,
    // Read data channel
    input      [31:0]  M_AXI_RDATA,
    input      [1:0]   M_AXI_RRESP,
    input              M_AXI_RVALID,
    output reg         M_AXI_RREADY
);

    // ==================================================================
    // 状态编码
    // ==================================================================
    localparam [2:0] ST_IDLE         = 3'd0; // 空闲，等待 cache 请求
    localparam [2:0] ST_RD_ADDR      = 3'd1; // 发送 ARVALID，等待 ARREADY
    localparam [2:0] ST_RD_DATA      = 3'd2; // 等待 RVALID，接收读数据
    localparam [2:0] ST_WR_ADDR_DATA = 3'd3; // 发送 AW+W，等待两者各自握手完成
    localparam [2:0] ST_WR_RESP      = 3'd4; // 等待 BVALID 写响应

    reg [2:0] state;

    // ==================================================================
    // Active request 寄存器：当前正在 AXI-Lite 上执行的事务
    // ==================================================================
    reg [1:0]  active_req_rw;    // 2'b01=读, 2'b10=写, 2'b00=无
    reg [31:0] active_req_addr;
    reg [31:0] active_req_wdata;
    reg [3:0]  active_req_wstrb;

    // ==================================================================
    // Pending request buffer（1-entry）：bridge 忙时暂存 cache 侧的下一笔请求
    // ==================================================================
    reg        pending_req_valid;
    reg [1:0]  pending_req_rw;
    reg [31:0] pending_req_addr;
    reg [31:0] pending_req_wdata;
    reg [3:0]  pending_req_wstrb;

    // ==================================================================
    // 写通道独立握手跟踪
    // AW 和 W 可能在不同周期分别被 slave 接受
    // ==================================================================
    reg aw_done;  // AW 通道已握手
    reg w_done;   // W  通道已握手

    // ==================================================================
    // mem_busy：组合逻辑导出
    //   - state != ST_IDLE  => 有 active 事务在飞
    //   - pending_req_valid => 有待处理的缓冲请求
    //   两者任一为真即视为 busy，语义自洽，不存在掉拍问题
    //
    // 注意：当 bridge 处于 ST_IDLE 且无 pending 时，
    //       如果本拍新到 mem_rw_flag 请求，mem_busy 仍为 0
    //       （该请求将在下一拍被状态机接纳后 busy 变 1）
    //       这是 cache-side 协议要求：cache 使用 !mem_busy 判定本拍
    //       请求是否被 bridge 接收（mem_req_fire）。
    // ==================================================================
    assign mem_busy = (state != ST_IDLE) || pending_req_valid;

    // ==================================================================
    // Effective pending 组合信号：
    //   解决"事务完成同拍恰好有新 cache 请求到达"的边界问题
    //
    //   new_req_this_cycle: 本拍 bridge 忙且 cache 发出了新请求且 pending 为空
    //   eff_pending_valid:  已有 pending  或  本拍新捕获的请求
    //   eff_pending_*:      对应的请求数据，优先使用已有 pending，否则用本拍 cache 输入
    //
    //   完成分支里改用 eff_pending_* 做决策，避免看到旧 pending_req_valid 而空一拍
    // ==================================================================
    wire new_req_this_cycle = (state != ST_IDLE) && (mem_rw_flag != 2'b00) && !pending_req_valid;

    wire        eff_pending_valid = pending_req_valid || new_req_this_cycle;
    wire [1:0]  eff_pending_rw    = pending_req_valid ? pending_req_rw    : mem_rw_flag;
    wire [31:0] eff_pending_addr  = pending_req_valid ? pending_req_addr  : mem_addr;
    wire [31:0] eff_pending_wdata = pending_req_valid ? pending_req_wdata : mem_write_data;
    wire [3:0]  eff_pending_wstrb = pending_req_valid ? pending_req_wstrb : mem_write_mask;

    // ==================================================================
    // 主时序逻辑：状态转移 + 请求锁存 + 输出寄存器 + buffer 管理
    // ==================================================================
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state             <= ST_IDLE;
            mem_done          <= 1'b0;
            mem_read_data     <= 32'd0;
            active_req_rw     <= 2'b00;
            active_req_addr   <= 32'd0;
            active_req_wdata  <= 32'd0;
            active_req_wstrb  <= 4'd0;
            pending_req_valid <= 1'b0;
            pending_req_rw    <= 2'b00;
            pending_req_addr  <= 32'd0;
            pending_req_wdata <= 32'd0;
            pending_req_wstrb <= 4'd0;
            aw_done           <= 1'b0;
            w_done            <= 1'b0;
            resp_error        <= 1'b0;
        end else begin
            // ----------------------------------------------------------
            // 默认每周期清除 done 脉冲，保证 mem_done 只高 1 拍
            // ----------------------------------------------------------
            mem_done <= 1'b0;

            // ----------------------------------------------------------
            // Pending request 捕获逻辑：
            //   bridge 忙（非 IDLE）且 cache 发出新请求，且 pending 为空时锁存
            //   注意：如果同拍完成分支也用到了这笔新请求（通过 eff_pending），
            //         完成分支中的 pending_req_valid <= 1'b0 会覆盖此处的赋值
            //         （Verilog NBA 同一信号最后一次赋值生效），不会产生冲突
            // ----------------------------------------------------------
            if (new_req_this_cycle) begin
                pending_req_valid <= 1'b1;
                pending_req_rw    <= mem_rw_flag;
                pending_req_addr  <= mem_addr;
                pending_req_wdata <= mem_write_data;
                pending_req_wstrb <= mem_write_mask;
            end

            case (state)
                // ======================================================
                // ST_IDLE：空闲态，检测并锁存 cache 侧请求
                //   优先处理 pending buffer 中的请求
                // ======================================================
                ST_IDLE: begin
                    if (pending_req_valid) begin
                        // pending 中有请求，转为 active 并启动
                        active_req_rw     <= pending_req_rw;
                        active_req_addr   <= pending_req_addr;
                        active_req_wdata  <= pending_req_wdata;
                        active_req_wstrb  <= pending_req_wstrb;
                        pending_req_valid <= 1'b0;
                        if (pending_req_rw == 2'b01) begin
                            state <= ST_RD_ADDR;
                        end else begin
                            aw_done <= 1'b0;
                            w_done  <= 1'b0;
                            state   <= ST_WR_ADDR_DATA;
                        end
                    end else if (mem_rw_flag == 2'b01) begin
                        // 读请求：支持 IDLE 零气泡发起。
                        // 本拍组合逻辑会直接拉高 ARVALID/ARADDR。
                        // 若同拍 AR 握手，且同拍响应也已有效，则本拍直接采样
                        // 响应并在下一拍给出 mem_done 脉冲。
                        active_req_rw   <= 2'b01;
                        active_req_addr <= mem_addr;
                        if (M_AXI_ARREADY) begin
                            if (M_AXI_RVALID) begin
                                mem_read_data <= M_AXI_RDATA;
                                mem_done      <= 1'b1;
                                active_req_rw <= 2'b00;
                                if (M_AXI_RRESP != 2'b00)
                                    resp_error <= 1'b1;
                                state <= ST_IDLE;
                            end else begin
                                state <= ST_RD_DATA;
                            end
                        end else begin
                            state <= ST_RD_ADDR;
                        end
                    end else if (mem_rw_flag == 2'b10) begin
                        // 写请求：支持 IDLE 零气泡发起。
                        // 本拍组合逻辑会直接拉高 AWVALID/WVALID。
                        // 若同拍 AW/W 握手，且同拍 BVALID 也已有效，则本拍
                        // 直接采样写响应并在下一拍给出 mem_done 脉冲。
                        active_req_rw    <= 2'b10;
                        active_req_addr  <= mem_addr;
                        active_req_wdata <= mem_write_data;
                        active_req_wstrb <= mem_write_mask;
                        aw_done          <= M_AXI_AWREADY;
                        w_done           <= M_AXI_WREADY;
                        if (M_AXI_AWREADY && M_AXI_WREADY) begin
                            if (M_AXI_BVALID) begin
                                mem_done      <= 1'b1;
                                active_req_rw <= 2'b00;
                                if (M_AXI_BRESP != 2'b00)
                                    resp_error <= 1'b1;
                                state <= ST_IDLE;
                            end else begin
                                state <= ST_WR_RESP;
                            end
                        end else begin
                            state <= ST_WR_ADDR_DATA;
                        end
                    end
                end

                // ======================================================
                // ST_RD_ADDR：持续驱动 ARVALID，直到 slave 返回 ARREADY
                // ======================================================
                ST_RD_ADDR: begin
                    if (M_AXI_ARREADY) begin
                        // AR 握手完成，进入等待读数据阶段
                        state <= ST_RD_DATA;
                    end
                    // 若 ARREADY 未到，保持当前状态，ARVALID 由组合逻辑持续驱动
                end

                // ======================================================
                // ST_RD_DATA：驱动 RREADY，等待 slave 返回 RVALID + RDATA
                // ======================================================
                ST_RD_DATA: begin
                    if (M_AXI_RVALID) begin
                        // 采样读数据，产生 1 拍 mem_done 脉冲
                        mem_read_data <= M_AXI_RDATA;
                        mem_done      <= 1'b1;
                        active_req_rw <= 2'b00;

                        // 检查 RRESP：非 OKAY(2'b00) 则置错误标志（sticky）
                        if (M_AXI_RRESP != 2'b00)
                            resp_error <= 1'b1;

                        // 事务完成，使用 eff_pending 决策下一步
                        // eff_pending_valid 同时考虑了已有 pending 和本拍新到的请求
                        if (eff_pending_valid) begin
                            active_req_rw     <= eff_pending_rw;
                            active_req_addr   <= eff_pending_addr;
                            active_req_wdata  <= eff_pending_wdata;
                            active_req_wstrb  <= eff_pending_wstrb;
                            pending_req_valid <= 1'b0; // 覆盖顶部捕获逻辑的赋值
                            if (eff_pending_rw == 2'b01) begin
                                state <= ST_RD_ADDR;
                            end else begin
                                aw_done <= 1'b0;
                                w_done  <= 1'b0;
                                state   <= ST_WR_ADDR_DATA;
                            end
                        end else begin
                            state <= ST_IDLE;
                        end
                    end
                end

                // ======================================================
                // ST_WR_ADDR_DATA：AW/W 通道独立握手
                //   - 不假设 AWREADY 和 WREADY 同拍到来
                //   - 用 aw_done/w_done 分别记录各通道是否已被接受
                // ======================================================
                ST_WR_ADDR_DATA: begin
                    // AW 通道握手
                    if (!aw_done && M_AXI_AWREADY)
                        aw_done <= 1'b1;

                    // W 通道握手
                    if (!w_done && M_AXI_WREADY)
                        w_done <= 1'b1;

                    // 两通道均已完成（含本拍刚完成的情况），进入写响应等待
                    if ((aw_done || M_AXI_AWREADY) && (w_done || M_AXI_WREADY))
                        state <= ST_WR_RESP;
                end

                // ======================================================
                // ST_WR_RESP：等待 slave 返回写响应 BVALID
                // ======================================================
                ST_WR_RESP: begin
                    if (M_AXI_BVALID) begin
                        // 写事务完成，产生 1 拍 mem_done 脉冲
                        mem_done      <= 1'b1;
                        active_req_rw <= 2'b00;

                        // 检查 BRESP：非 OKAY(2'b00) 则置错误标志（sticky）
                        if (M_AXI_BRESP != 2'b00)
                            resp_error <= 1'b1;

                        // 事务完成，使用 eff_pending 决策下一步
                        if (eff_pending_valid) begin
                            active_req_rw     <= eff_pending_rw;
                            active_req_addr   <= eff_pending_addr;
                            active_req_wdata  <= eff_pending_wdata;
                            active_req_wstrb  <= eff_pending_wstrb;
                            pending_req_valid <= 1'b0; // 覆盖顶部捕获逻辑的赋值
                            if (eff_pending_rw == 2'b01) begin
                                state <= ST_RD_ADDR;
                            end else begin
                                aw_done <= 1'b0;
                                w_done  <= 1'b0;
                                state   <= ST_WR_ADDR_DATA;
                            end
                        end else begin
                            state <= ST_IDLE;
                        end
                    end
                end

                // ======================================================
                // 兜底：非法状态恢复到 IDLE
                // ======================================================
                default: begin
                    state             <= ST_IDLE;
                    active_req_rw     <= 2'b00;
                    pending_req_valid <= 1'b0;
                end
            endcase
        end
    end

    // ==================================================================
    // 组合逻辑：根据 state 和 active request 寄存器驱动 AXI4-Lite 信号
    //
    // 重要：
    //   - 非 IDLE 保持阶段：信号由 active_req_* 驱动，保证 payload 稳定。
    //   - IDLE 且无 pending 时：允许 zero-bubble fast path，直接用
    //     cache 输入发起首拍握手，减少固定空泡。
    // ==================================================================
    always @(*) begin
        // 默认全部拉低
        M_AXI_ARADDR  = active_req_addr;
        M_AXI_ARVALID = 1'b0;
        M_AXI_RREADY  = 1'b0;

        M_AXI_AWADDR  = active_req_addr;
        M_AXI_AWVALID = 1'b0;
        M_AXI_WDATA   = active_req_wdata;
        M_AXI_WSTRB   = active_req_wstrb;
        M_AXI_WVALID  = 1'b0;
        M_AXI_BREADY  = 1'b0;

        // IDLE zero-bubble launch（仅在无 pending 时开启）
        if ((state == ST_IDLE) && !pending_req_valid) begin
            if (mem_rw_flag == 2'b01) begin
                M_AXI_ARADDR  = mem_addr;
                M_AXI_ARVALID = 1'b1;
                // 仅在 AR 同拍握手时拉高 RREADY，捕获最早可用响应。
                M_AXI_RREADY  = M_AXI_ARREADY;
            end else if (mem_rw_flag == 2'b10) begin
                M_AXI_AWADDR  = mem_addr;
                M_AXI_AWVALID = 1'b1;
                M_AXI_WDATA   = mem_write_data;
                M_AXI_WSTRB   = mem_write_mask;
                M_AXI_WVALID  = 1'b1;
                // 仅在 AW/W 同拍握手时拉高 BREADY，捕获最早可用响应。
                M_AXI_BREADY  = M_AXI_AWREADY && M_AXI_WREADY;
            end
        end

        case (state)
            // 读地址阶段：持续驱动 ARVALID 直到握手
            ST_RD_ADDR: begin
                M_AXI_ARVALID = 1'b1;
            end

            // 读数据阶段：驱动 RREADY 接收读数据
            ST_RD_DATA: begin
                M_AXI_RREADY = 1'b1;
            end

            // 写地址+数据阶段：未完成的通道保持 VALID
            ST_WR_ADDR_DATA: begin
                M_AXI_AWVALID = ~aw_done;
                M_AXI_WVALID  = ~w_done;
            end

            // 写响应阶段：驱动 BREADY 接收响应
            ST_WR_RESP: begin
                M_AXI_BREADY = 1'b1;
            end

            // ST_IDLE 和 default：所有 AXI 信号保持默认低电平
            default: begin
                // nothing
            end
        endcase
    end

    // ==================================================================
    // Assertions (simulation only)
    // ==================================================================
    // synopsys translate_off
    reg mem_done_d;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            mem_done_d <= 1'b0;
        end else begin
            if (mem_done && mem_done_d)
                $display("ASSERTION FAIL [cache_mem_to_axil_master_bridge_v3]: mem_done must be a 1-cycle pulse.");
            mem_done_d <= mem_done;
        end
    end
    // synopsys translate_on

endmodule
