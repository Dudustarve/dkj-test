//============================================================================
// Module: axi_lite_sram_slave_wrapper
//
// 功能：AXI4-Lite slave wrapper，内部实例化工业风格 sim_sram_model
//       用于连接 AXI-Lite master bridge 做仿真验证
//
// 设计要点：
//   - 对外暴露标准 AXI4-Lite slave 五通道接口
//   - 对内实例化 sim_sram_model（csb/web/wmask/addr/din/dout 工业风格）
//   - SRAM 固定 1-cycle 读延迟：wrapper 自行管理读返回时序
//   - 写操作在 SRAM 上升沿完成，wrapper 下一拍给 BVALID
//   - 支持 AW/W 独立到达（不假设同拍）
//   - WSTRB(active-high) → wmask(active-low) 转换：sram_wmask = ~wstrb_latch
//   - single outstanding：一次只处理一笔读或一笔写事务
//   - 读写优先级：写优先（同拍读写同时到达时，优先接受写）
//   - 地址越界由 wrapper 检查，返回 SLVERR；合法地址返回 OKAY
//   - Verilog-2001，可综合/可仿真
//
// READY 握手策略（v2 — 全局单事务仲裁）：
//   - AWREADY / WREADY / ARREADY 均由组合逻辑根据当前状态导出
//   - 不在时序块里"看到 VALID 后才拉 READY"
//   - 只有 VALID && READY 同拍成立时才锁存数据并推进状态机
//
// 全局单端口仲裁策略（v2 新增）：
//   - 引入 global_idle = (wr_state == WR_IDLE) && (rd_state == RD_IDLE)
//   - 只有 global_idle 时才允许接收新事务（读或写）
//   - 写优先：当 global_idle 且 AWVALID 或 WVALID 有效时，ARREADY 强制为 0
//   - 一旦接受了写（即使只收到 AW 或 W 之一），读通道被阻塞直到写事务完成
//   - 一旦接受了读，写通道被阻塞直到读事务完成
//   - 因此 WR_ISSUE 和 RD_ISSUE 永远不会同拍出现
//   - 单端口 SRAM 每拍最多只服务一笔访问
//
// 地址转换：
//   - AXI byte address → SRAM word index
//   - word_index = axi_addr[2 +: SRAM_ADDR_WIDTH]
//   - 忽略最低 2 bit（byte offset within 32-bit word）
//============================================================================

module axi_lite_sram_slave_wrapper #(
    parameter DATA_WIDTH     = 32,      // 数据宽度（bit）
    parameter ADDR_WIDTH     = 32,      // AXI 地址宽度（bit）
    parameter MEM_WORDS      = 1024,    // SRAM 深度（word 数）
    parameter INIT_FILE      = ""       // SRAM 初始化文件
) (
    input              clk,
    input              rst,

    // ======== AXI4-Lite Slave 接口 ========
    // Write address channel
    input      [ADDR_WIDTH-1:0] S_AXI_AWADDR,
    input                       S_AXI_AWVALID,
    output                      S_AXI_AWREADY,

    // Write data channel
    input      [DATA_WIDTH-1:0] S_AXI_WDATA,
    input      [3:0]            S_AXI_WSTRB,
    input                       S_AXI_WVALID,
    output                      S_AXI_WREADY,

    // Write response channel
    output reg [1:0]            S_AXI_BRESP,
    output reg                  S_AXI_BVALID,
    input                       S_AXI_BREADY,

    // Read address channel
    input      [ADDR_WIDTH-1:0] S_AXI_ARADDR,
    input                       S_AXI_ARVALID,
    output                      S_AXI_ARREADY,

    // Read data channel
    output reg [DATA_WIDTH-1:0] S_AXI_RDATA,
    output reg [1:0]            S_AXI_RRESP,
    output reg                  S_AXI_RVALID,
    input                       S_AXI_RREADY
);

    // ==================================================================
    // 地址转换常量
    // ==================================================================
    localparam ADDR_LSB = 2;
    localparam SRAM_ADDR_WIDTH = ADDR_WIDTH - ADDR_LSB;

    // ==================================================================
    // AXI 响应编码
    // ==================================================================
    localparam [1:0] RESP_OKAY   = 2'b00;
    localparam [1:0] RESP_SLVERR = 2'b10;

    // ==================================================================
    // SRAM 接口信号
    // ==================================================================
    reg                          sram_csb;   // active-low chip select
    reg                          sram_web;   // active-low write enable
    reg  [3:0]                   sram_wmask; // active-low byte write mask
    reg  [SRAM_ADDR_WIDTH-1:0]  sram_addr;  // word index
    reg  [DATA_WIDTH-1:0]        sram_din;   // 写数据
    wire [DATA_WIDTH-1:0]        sram_dout;  // 读数据（固定隔 1 拍有效）

    // ==================================================================
    // 实例化 sim_sram_model（工业风格接口）
    // ==================================================================
    sim_sram_model #(
        .DATA_WIDTH (DATA_WIDTH),
        .ADDR_WIDTH (SRAM_ADDR_WIDTH),
        .MEM_WORDS  (MEM_WORDS),
        .INIT_FILE  (INIT_FILE)
    ) u_ram_8192_32 (
        .clk   (clk),
        .rst   (rst),
        .csb   (sram_csb),
        .web   (sram_web),
        .wmask (sram_wmask),
        .addr  (sram_addr),
        .din   (sram_din),
        .dout  (sram_dout)
    );

    // ==================================================================
    // 写通道状态机编码
    //
    // 流程：
    //   WR_IDLE → 接收 AW 和/或 W（可独立到达）
    //     → AW 和 W 都到了 → WR_ISSUE
    //     → 只到 AW → WR_HAVE_ADDR（等 W）
    //     → 只到 W → WR_HAVE_DATA（等 AW）
    //   WR_HAVE_ADDR → 等 W → WR_ISSUE
    //   WR_HAVE_DATA → 等 AW → WR_ISSUE
    //   WR_ISSUE → 驱动 SRAM 写一拍 → WR_RESP
    //   WR_RESP  → 输出 BVALID，等 BREADY 握手 → WR_IDLE
    //
    // 写优先：同拍读写同时到达时，写先被接收
    // ==================================================================
    localparam [2:0] WR_IDLE      = 3'd0;
    localparam [2:0] WR_HAVE_ADDR = 3'd1;  // 已收到 AW，等 W
    localparam [2:0] WR_HAVE_DATA = 3'd2;  // 已收到 W，等 AW
    localparam [2:0] WR_ISSUE     = 3'd3;  // 地址和数据齐备，驱动 SRAM 写
    localparam [2:0] WR_RESP      = 3'd4;  // 输出 BVALID

    reg [2:0] wr_state;

    // 写通道锁存寄存器
    reg [ADDR_WIDTH-1:0] wr_addr_latch;
    reg [DATA_WIDTH-1:0] wr_data_latch;
    reg [3:0]            wr_strb_latch;

    // 写地址越界检测
    wire [SRAM_ADDR_WIDTH-1:0] wr_word_index = wr_addr_latch[ADDR_LSB +: SRAM_ADDR_WIDTH];
    wire wr_addr_oob = (wr_word_index >= MEM_WORDS);

    // ==================================================================
    // 读通道状态机编码
    //
    // 流程：
    //   RD_IDLE → 接收 ARVALID，锁存地址 → RD_ISSUE
    //   RD_ISSUE → 驱动 SRAM 读一拍 → RD_WAIT_DATA
    //   RD_WAIT_DATA → 下一拍 SRAM dout 有效，采样并给 RVALID → RD_RESP
    //   RD_RESP → 等 RREADY 握手 → RD_IDLE
    // ==================================================================
    localparam [2:0] RD_IDLE      = 3'd0;
    localparam [2:0] RD_ISSUE     = 3'd1;  // 驱动 SRAM csb/web/addr
    localparam [2:0] RD_WAIT_DATA = 3'd2;  // 等待 SRAM dout（固定 1 拍后有效）
    localparam [2:0] RD_RESP      = 3'd3;  // 输出 RVALID

    reg [2:0] rd_state;

    // 读通道锁存寄存器
    reg [ADDR_WIDTH-1:0] rd_addr_latch;

    // 读地址越界检测
    wire [SRAM_ADDR_WIDTH-1:0] rd_word_index = rd_addr_latch[ADDR_LSB +: SRAM_ADDR_WIDTH];
    wire rd_addr_oob = (rd_word_index >= MEM_WORDS);

    // 读越界标志锁存（在 ISSUE 阶段记住，WAIT_DATA 阶段使用）
    reg rd_oob_latch;

    // ==================================================================
    // 全局单事务仲裁信号
    //
    // global_idle：两个状态机都在 IDLE，没有任何挂起的事务
    //   是接收新事务的前提条件
    //
    // 不变量（由 READY 逻辑保证）：
    //   - 一旦 wr_state 离开 WR_IDLE，rd_state 必然停留在 RD_IDLE
    //   - 一旦 rd_state 离开 RD_IDLE，wr_state 必然停留在 WR_IDLE
    //   - 因此 WR_ISSUE 和 RD_ISSUE 永远不会同时出现
    // ==================================================================
    wire global_idle = (wr_state == WR_IDLE) && (rd_state == RD_IDLE);

    // ==================================================================
    // READY 信号：由组合逻辑根据当前状态导出
    //
    // AWREADY：
    //   - global_idle 时可接受 AW（发起新写事务）
    //   - WR_HAVE_DATA 时可接受 AW（写数据已收到，等写地址补齐）
    //     （此时 rd_state 必然为 RD_IDLE，由不变量保证）
    //
    // WREADY：
    //   - global_idle 时可接受 W（发起新写事务）
    //   - WR_HAVE_ADDR 时可接受 W（写地址已收到，等写数据补齐）
    //     （此时 rd_state 必然为 RD_IDLE，由不变量保证）
    //
    // ARREADY：
    //   - global_idle 时可接受 AR
    //   - 写优先：如果同拍有任何写通道 VALID（AWVALID 或 WVALID），
    //     则 ARREADY=0，强制让写先被接收
    //   - 这保证了 ar_handshake 和 aw/w_handshake 不会同拍成立
    // ==================================================================
    assign S_AXI_AWREADY = global_idle || (wr_state == WR_HAVE_DATA);
    assign S_AXI_WREADY  = global_idle || (wr_state == WR_HAVE_ADDR);
    assign S_AXI_ARREADY = global_idle && !(S_AXI_AWVALID || S_AXI_WVALID);

    // AW/W/AR 握手成立信号（组合）
    wire aw_handshake = S_AXI_AWVALID && S_AXI_AWREADY;
    wire w_handshake  = S_AXI_WVALID  && S_AXI_WREADY;
    wire ar_handshake = S_AXI_ARVALID && S_AXI_ARREADY;

    // ==================================================================
    // SRAM 驱动（组合逻辑）
    //
    // 默认：csb=1（未选中），web=1（读模式），wmask=全1（屏蔽写）
    //
    // 写通道 WR_ISSUE 时：csb=0, web=0, 驱动 addr/din/wmask
    //   wmask = ~wr_strb_latch（WSTRB active-high → wmask active-low 转换）
    //
    // 读通道 RD_ISSUE 时：csb=0, web=1, 驱动 addr
    //
    // 由不变量保证 WR_ISSUE 和 RD_ISSUE 不会同时出现
    // if-else 优先级仅为防御性编码（写优先），正常工作中不会触发
    // ==================================================================
    always @(*) begin
        // 默认：未选中
        sram_csb   = 1'b1;
        sram_web   = 1'b1;
        sram_wmask = 4'b1111;
        sram_addr  = {SRAM_ADDR_WIDTH{1'b0}};
        sram_din   = {DATA_WIDTH{1'b0}};

        if (wr_state == WR_ISSUE && !wr_addr_oob) begin
            // 写访问：csb=0, web=0
            sram_csb   = 1'b0;
            sram_web   = 1'b0;
            sram_wmask = ~wr_strb_latch;  // WSTRB(active-high) → wmask(active-low)
            sram_addr  = wr_word_index;
            sram_din   = wr_data_latch;
        end else if (rd_state == RD_ISSUE && !rd_addr_oob) begin
            // 读访问：csb=0, web=1
            sram_csb   = 1'b0;
            sram_web   = 1'b1;
            sram_addr  = rd_word_index;
        end
    end

    // ==================================================================
    // 写通道状态机（时序逻辑）
    //
    // 锁存动作严格绑定到 VALID && READY 握手信号：
    //   - aw_handshake 成立时锁存 AWADDR
    //   - w_handshake  成立时锁存 WDATA/WSTRB
    // ==================================================================
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            wr_state      <= WR_IDLE;
            wr_addr_latch <= {ADDR_WIDTH{1'b0}};
            wr_data_latch <= {DATA_WIDTH{1'b0}};
            wr_strb_latch <= 4'b0000;
            S_AXI_BVALID  <= 1'b0;
            S_AXI_BRESP   <= RESP_OKAY;
        end else begin
            case (wr_state)
                // --------------------------------------------------
                // WR_IDLE：等待 AW 和/或 W 到达
                //   AWREADY 和 WREADY 在 global_idle 时为 1
                //   AW/W 可独立到达，也可同拍到达
                // --------------------------------------------------
                WR_IDLE: begin
                    // 锁存 AW（如果握手成立）
                    if (aw_handshake)
                        wr_addr_latch <= S_AXI_AWADDR;
                    // 锁存 W（如果握手成立）
                    if (w_handshake) begin
                        wr_data_latch <= S_AXI_WDATA;
                        wr_strb_latch <= S_AXI_WSTRB;
                    end

                    // 状态转移
                    if (aw_handshake && w_handshake)
                        wr_state <= WR_ISSUE;       // AW+W 同拍到齐
                    else if (aw_handshake)
                        wr_state <= WR_HAVE_ADDR;   // 只有 AW
                    else if (w_handshake)
                        wr_state <= WR_HAVE_DATA;   // 只有 W
                end

                // --------------------------------------------------
                // WR_HAVE_ADDR：已收到 AW，等待 W
                //   WREADY 由组合逻辑在本状态为 1
                // --------------------------------------------------
                WR_HAVE_ADDR: begin
                    if (w_handshake) begin
                        wr_data_latch <= S_AXI_WDATA;
                        wr_strb_latch <= S_AXI_WSTRB;
                        wr_state      <= WR_ISSUE;
                    end
                end

                // --------------------------------------------------
                // WR_HAVE_DATA：已收到 W，等待 AW
                //   AWREADY 由组合逻辑在本状态为 1
                // --------------------------------------------------
                WR_HAVE_DATA: begin
                    if (aw_handshake) begin
                        wr_addr_latch <= S_AXI_AWADDR;
                        wr_state      <= WR_ISSUE;
                    end
                end

                // --------------------------------------------------
                // WR_ISSUE：向 SRAM 发起写（组合逻辑驱动 csb/web/addr/din/wmask）
                //   本拍 SRAM 上升沿完成写入
                //   下一拍进入 WR_RESP 输出 BVALID
                // --------------------------------------------------
                WR_ISSUE: begin
                    S_AXI_BVALID <= 1'b1;
                    S_AXI_BRESP  <= wr_addr_oob ? RESP_SLVERR : RESP_OKAY;
                    wr_state     <= WR_RESP;
                end

                // --------------------------------------------------
                // WR_RESP：输出 BVALID，等待 BREADY 握手完成
                // --------------------------------------------------
                WR_RESP: begin
                    if (S_AXI_BREADY) begin
                        S_AXI_BVALID <= 1'b0;
                        wr_state     <= WR_IDLE;
                    end
                end

                default: begin
                    wr_state <= WR_IDLE;
                end
            endcase
        end
    end

    // ==================================================================
    // 读通道状态机（时序逻辑）
    //
    // 时序说明：
    //   Cycle N   : RD_IDLE，ARREADY=1 → ARVALID && ARREADY 握手成立
    //               锁存 ARADDR → 进入 RD_ISSUE
    //   Cycle N+1 : RD_ISSUE → 组合逻辑驱动 csb=0,web=1,addr
    //               SRAM 在本拍上升沿采样 → 进入 RD_WAIT_DATA
    //   Cycle N+2 : RD_WAIT_DATA → SRAM dout 有效 → 采样 dout
    //               输出 RVALID/RDATA/RRESP → 进入 RD_RESP
    //   Cycle N+2+: RD_RESP → 等 RREADY 握手 → RD_IDLE
    //
    // 注意：从 AR 握手到 RVALID 共 2 拍延迟（1 拍 ISSUE + 1 拍 SRAM 读延迟）
    //       这是因为 SRAM 本身固定 1-cycle 读延迟
    //
    // 锁存动作严格绑定到 ar_handshake (ARVALID && ARREADY)
    // ==================================================================
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            rd_state      <= RD_IDLE;
            rd_addr_latch <= {ADDR_WIDTH{1'b0}};
            rd_oob_latch  <= 1'b0;
            S_AXI_RVALID  <= 1'b0;
            S_AXI_RDATA   <= {DATA_WIDTH{1'b0}};
            S_AXI_RRESP   <= RESP_OKAY;
        end else begin
            case (rd_state)
                // --------------------------------------------------
                // RD_IDLE：等待 ARVALID
                //   ARREADY 在 global_idle 且无写 VALID 时为 1
                //   只有 ar_handshake 成立时才锁存地址并推进状态
                // --------------------------------------------------
                RD_IDLE: begin
                    if (ar_handshake) begin
                        rd_addr_latch <= S_AXI_ARADDR;
                        rd_state      <= RD_ISSUE;
                    end
                end

                // --------------------------------------------------
                // RD_ISSUE：驱动 SRAM 读请求（csb=0, web=1, addr）
                //   组合逻辑在本拍驱动 SRAM 输入
                //   SRAM 在本拍上升沿采样，下一拍 dout 输出
                //   同时锁存越界标志
                // --------------------------------------------------
                RD_ISSUE: begin
                    rd_oob_latch <= rd_addr_oob;
                    rd_state     <= RD_WAIT_DATA;
                end

                // --------------------------------------------------
                // RD_WAIT_DATA：SRAM dout 在本拍有效
                //   采样 dout，输出 RVALID/RDATA/RRESP
                // --------------------------------------------------
                RD_WAIT_DATA: begin
                    S_AXI_RVALID <= 1'b1;
                    S_AXI_RDATA  <= rd_oob_latch ? {DATA_WIDTH{1'b0}} : sram_dout;
                    S_AXI_RRESP  <= rd_oob_latch ? RESP_SLVERR : RESP_OKAY;
                    rd_state     <= RD_RESP;
                end

                // --------------------------------------------------
                // RD_RESP：输出 RVALID，等待 RREADY 握手
                // --------------------------------------------------
                RD_RESP: begin
                    if (S_AXI_RREADY) begin
                        S_AXI_RVALID <= 1'b0;
                        rd_state     <= RD_IDLE;
                    end
                end

                default: begin
                    rd_state <= RD_IDLE;
                end
            endcase
        end
    end

endmodule
