`include "defines.v"

`ifndef AXIL_M0_PROG_ADDR_START
`define AXIL_M0_PROG_ADDR_START 32'h0000_0000
`endif

`ifndef AXIL_M0_PROG_ADDR_END
`define AXIL_M0_PROG_ADDR_END 32'h0000_7FFF
`endif

`ifndef AXIL_S1_DRAM_ADDR_START
`define AXIL_S1_DRAM_ADDR_START 32'h0000_8000
`endif

`ifndef AXIL_S1_DRAM_ADDR_END
`define AXIL_S1_DRAM_ADDR_END 32'h0000_FFFF
`endif

`ifndef AXIL_S2_TIMER_ADDR_START
`define AXIL_S2_TIMER_ADDR_START 32'h0001_0000
`endif

`ifndef AXIL_S2_TIMER_ADDR_END
`define AXIL_S2_TIMER_ADDR_END 32'h0001_0FFF
`endif

`ifndef AXIL_S3_UART_ADDR_START
`define AXIL_S3_UART_ADDR_START 32'h0001_1000
`endif

`ifndef AXIL_S3_UART_ADDR_END
`define AXIL_S3_UART_ADDR_END 32'h0001_1FFF
`endif

`ifndef AXIL_S4_RSV_ADDR_START
`define AXIL_S4_RSV_ADDR_START 32'h0001_2000
`endif

`ifndef AXIL_S4_RSV_ADDR_END
`define AXIL_S4_RSV_ADDR_END 32'h0001_2FFF
`endif

module AXI_Lite_Bridge_2x5(
    input                               clk,
    input                               rst_n,

    // AXI-Lite master 0 (program interface)
    input      [31:0]                   M0_AXI_AWADDR,
    input                               M0_AXI_AWVALID,
    output reg                          M0_AXI_AWREADY,
    input      [31:0]                   M0_AXI_WDATA,
    input      [3:0]                    M0_AXI_WSTRB,
    input                               M0_AXI_WVALID,
    output reg                          M0_AXI_WREADY,
    output reg [1:0]                    M0_AXI_BRESP,
    output reg                          M0_AXI_BVALID,
    input                               M0_AXI_BREADY,
    input      [31:0]                   M0_AXI_ARADDR,
    input                               M0_AXI_ARVALID,
    output reg                          M0_AXI_ARREADY,
    output reg [31:0]                   M0_AXI_RDATA,
    output reg [1:0]                    M0_AXI_RRESP,
    output reg                          M0_AXI_RVALID,
    input                               M0_AXI_RREADY,

    // AXI-Lite master 1 (data interface)
    input      [31:0]                   M1_AXI_AWADDR,
    input                               M1_AXI_AWVALID,
    output reg                          M1_AXI_AWREADY,
    input      [31:0]                   M1_AXI_WDATA,
    input      [3:0]                    M1_AXI_WSTRB,
    input                               M1_AXI_WVALID,
    output reg                          M1_AXI_WREADY,
    output reg [1:0]                    M1_AXI_BRESP,
    output reg                          M1_AXI_BVALID,
    input                               M1_AXI_BREADY,
    input      [31:0]                   M1_AXI_ARADDR,
    input                               M1_AXI_ARVALID,
    output reg                          M1_AXI_ARREADY,
    output reg [31:0]                   M1_AXI_RDATA,
    output reg [1:0]                    M1_AXI_RRESP,
    output reg                          M1_AXI_RVALID,
    input                               M1_AXI_RREADY,

    // AXI-Lite slave 0 (instruction memory)
    output reg [31:0]                   S0_AXI_AWADDR,
    output reg                          S0_AXI_AWVALID,
    input                               S0_AXI_AWREADY,
    output reg [31:0]                   S0_AXI_WDATA,
    output reg [3:0]                    S0_AXI_WSTRB,
    output reg                          S0_AXI_WVALID,
    input                               S0_AXI_WREADY,
    input      [1:0]                    S0_AXI_BRESP,
    input                               S0_AXI_BVALID,
    output reg                          S0_AXI_BREADY,
    output reg [31:0]                   S0_AXI_ARADDR,
    output reg                          S0_AXI_ARVALID,
    input                               S0_AXI_ARREADY,
    input      [31:0]                   S0_AXI_RDATA,
    input      [1:0]                    S0_AXI_RRESP,
    input                               S0_AXI_RVALID,
    output reg                          S0_AXI_RREADY,

    // AXI-Lite slave 1 (data memory)
    output reg [31:0]                   S1_AXI_AWADDR,
    output reg                          S1_AXI_AWVALID,
    input                               S1_AXI_AWREADY,
    output reg [31:0]                   S1_AXI_WDATA,
    output reg [3:0]                    S1_AXI_WSTRB,
    output reg                          S1_AXI_WVALID,
    input                               S1_AXI_WREADY,
    input      [1:0]                    S1_AXI_BRESP,
    input                               S1_AXI_BVALID,
    output reg                          S1_AXI_BREADY,
    output reg [31:0]                   S1_AXI_ARADDR,
    output reg                          S1_AXI_ARVALID,
    input                               S1_AXI_ARREADY,
    input      [31:0]                   S1_AXI_RDATA,
    input      [1:0]                    S1_AXI_RRESP,
    input                               S1_AXI_RVALID,
    output reg                          S1_AXI_RREADY,

    // AXI-Lite slave 2 (timer)
    output reg [31:0]                   S2_AXI_AWADDR,
    output reg                          S2_AXI_AWVALID,
    input                               S2_AXI_AWREADY,
    output reg [31:0]                   S2_AXI_WDATA,
    output reg [3:0]                    S2_AXI_WSTRB,
    output reg                          S2_AXI_WVALID,
    input                               S2_AXI_WREADY,
    input      [1:0]                    S2_AXI_BRESP,
    input                               S2_AXI_BVALID,
    output reg                          S2_AXI_BREADY,
    output reg [31:0]                   S2_AXI_ARADDR,
    output reg                          S2_AXI_ARVALID,
    input                               S2_AXI_ARREADY,
    input      [31:0]                   S2_AXI_RDATA,
    input      [1:0]                    S2_AXI_RRESP,
    input                               S2_AXI_RVALID,
    output reg                          S2_AXI_RREADY,

    // AXI-Lite slave 3 (uart)
    output reg [31:0]                   S3_AXI_AWADDR,
    output reg                          S3_AXI_AWVALID,
    input                               S3_AXI_AWREADY,
    output reg [31:0]                   S3_AXI_WDATA,
    output reg [3:0]                    S3_AXI_WSTRB,
    output reg                          S3_AXI_WVALID,
    input                               S3_AXI_WREADY,
    input      [1:0]                    S3_AXI_BRESP,
    input                               S3_AXI_BVALID,
    output reg                          S3_AXI_BREADY,
    output reg [31:0]                   S3_AXI_ARADDR,
    output reg                          S3_AXI_ARVALID,
    input                               S3_AXI_ARREADY,
    input      [31:0]                   S3_AXI_RDATA,
    input      [1:0]                    S3_AXI_RRESP,
    input                               S3_AXI_RVALID,
    output reg                          S3_AXI_RREADY,

    // AXI-Lite slave 4 (reserved for future extension)
    output reg [31:0]                   S4_AXI_AWADDR,
    output reg                          S4_AXI_AWVALID,
    input                               S4_AXI_AWREADY,
    output reg [31:0]                   S4_AXI_WDATA,
    output reg [3:0]                    S4_AXI_WSTRB,
    output reg                          S4_AXI_WVALID,
    input                               S4_AXI_WREADY,
    input      [1:0]                    S4_AXI_BRESP,
    input                               S4_AXI_BVALID,
    output reg                          S4_AXI_BREADY,
    output reg [31:0]                   S4_AXI_ARADDR,
    output reg                          S4_AXI_ARVALID,
    input                               S4_AXI_ARREADY,
    input      [31:0]                   S4_AXI_RDATA,
    input      [1:0]                    S4_AXI_RRESP,
    input                               S4_AXI_RVALID,
    output reg                          S4_AXI_RREADY
);

    localparam [1:0] AXI_RESP_OKAY   = 2'b00;
    localparam [1:0] AXI_RESP_DECERR = 2'b11;

    // -------------------------
    // Address decode
    // -------------------------
    reg        m0_wr_legal;
    reg [2:0]  m0_wr_sid;
    reg [31:0] m0_wr_saddr;
    reg        m1_wr_legal;
    reg [2:0]  m1_wr_sid;
    reg [31:0] m1_wr_saddr;

    reg        m0_rd_legal;
    reg [2:0]  m0_rd_sid;
    reg [31:0] m0_rd_saddr;
    reg        m1_rd_legal;
    reg [2:0]  m1_rd_sid;
    reg [31:0] m1_rd_saddr;

    always @(*) begin
        m0_wr_legal = 1'b0;
        m0_wr_sid   = 3'd0;
        m0_wr_saddr = 32'd0;
        if (M0_AXI_AWADDR >= `AXIL_M0_PROG_ADDR_START && M0_AXI_AWADDR <= `AXIL_M0_PROG_ADDR_END) begin
            m0_wr_legal = 1'b1;
            m0_wr_sid   = 3'd0;
            m0_wr_saddr = M0_AXI_AWADDR;
        end
    end

    always @(*) begin
        m1_wr_legal = 1'b0;
        m1_wr_sid   = 3'd0;
        m1_wr_saddr = 32'd0;
        if ((M1_AXI_AWADDR >= `AXIL_S1_DRAM_ADDR_START) && (M1_AXI_AWADDR <= `AXIL_S1_DRAM_ADDR_END)) begin
            m1_wr_legal = 1'b1;
            m1_wr_sid   = 3'd1;
            m1_wr_saddr = M1_AXI_AWADDR - `AXIL_S1_DRAM_ADDR_START;
        end else if ((M1_AXI_AWADDR >= `AXIL_S2_TIMER_ADDR_START) && (M1_AXI_AWADDR <= `AXIL_S2_TIMER_ADDR_END)) begin
            m1_wr_legal = 1'b1;
            m1_wr_sid   = 3'd2;
            m1_wr_saddr = M1_AXI_AWADDR - `AXIL_S2_TIMER_ADDR_START;
        end else if ((M1_AXI_AWADDR >= `AXIL_S3_UART_ADDR_START) && (M1_AXI_AWADDR <= `AXIL_S3_UART_ADDR_END)) begin
            m1_wr_legal = 1'b1;
            m1_wr_sid   = 3'd3;
            m1_wr_saddr = M1_AXI_AWADDR - `AXIL_S3_UART_ADDR_START;
        end else if ((M1_AXI_AWADDR >= `AXIL_S4_RSV_ADDR_START) && (M1_AXI_AWADDR <= `AXIL_S4_RSV_ADDR_END)) begin
            m1_wr_legal = 1'b1;
            m1_wr_sid   = 3'd4;
            m1_wr_saddr = M1_AXI_AWADDR - `AXIL_S4_RSV_ADDR_START;
        end
    end

    always @(*) begin
        m0_rd_legal = 1'b0;
        m0_rd_sid   = 3'd0;
        m0_rd_saddr = 32'd0;
        if (M0_AXI_ARADDR >= `AXIL_M0_PROG_ADDR_START && M0_AXI_ARADDR <= `AXIL_M0_PROG_ADDR_END) begin
            m0_rd_legal = 1'b1;
            m0_rd_sid   = 3'd0;
            m0_rd_saddr = M0_AXI_ARADDR;
        end
    end

    always @(*) begin
        m1_rd_legal = 1'b0;
        m1_rd_sid   = 3'd0;
        m1_rd_saddr = 32'd0;
        if ((M1_AXI_ARADDR >= `AXIL_S1_DRAM_ADDR_START) && (M1_AXI_ARADDR <= `AXIL_S1_DRAM_ADDR_END)) begin
            m1_rd_legal = 1'b1;
            m1_rd_sid   = 3'd1;
            m1_rd_saddr = M1_AXI_ARADDR - `AXIL_S1_DRAM_ADDR_START;
        end else if ((M1_AXI_ARADDR >= `AXIL_S2_TIMER_ADDR_START) && (M1_AXI_ARADDR <= `AXIL_S2_TIMER_ADDR_END)) begin
            m1_rd_legal = 1'b1;
            m1_rd_sid   = 3'd2;
            m1_rd_saddr = M1_AXI_ARADDR - `AXIL_S2_TIMER_ADDR_START;
        end else if ((M1_AXI_ARADDR >= `AXIL_S3_UART_ADDR_START) && (M1_AXI_ARADDR <= `AXIL_S3_UART_ADDR_END)) begin
            m1_rd_legal = 1'b1;
            m1_rd_sid   = 3'd3;
            m1_rd_saddr = M1_AXI_ARADDR - `AXIL_S3_UART_ADDR_START;
        end else if ((M1_AXI_ARADDR >= `AXIL_S4_RSV_ADDR_START) && (M1_AXI_ARADDR <= `AXIL_S4_RSV_ADDR_END)) begin
            m1_rd_legal = 1'b1;
            m1_rd_sid   = 3'd4;
            m1_rd_saddr = M1_AXI_ARADDR - `AXIL_S4_RSV_ADDR_START;
        end
    end

    // -------------------------
    // Write/read arbitration
    // -------------------------
    wire m0_wr_req = M0_AXI_AWVALID && M0_AXI_WVALID;
    wire m1_wr_req = M1_AXI_AWVALID && M1_AXI_WVALID;
    wire m0_rd_req = M0_AXI_ARVALID;
    wire m1_rd_req = M1_AXI_ARVALID;

    reg rr_wr;
    reg rr_rd;

    reg wr_grant_m0;
    reg wr_grant_m1;
    reg rd_grant_m0;
    reg rd_grant_m1;

    always @(*) begin
        wr_grant_m0 = 1'b0;
        wr_grant_m1 = 1'b0;
        if (m0_wr_req && !m1_wr_req) begin
            wr_grant_m0 = 1'b1;
        end else if (!m0_wr_req && m1_wr_req) begin
            wr_grant_m1 = 1'b1;
        end else if (m0_wr_req && m1_wr_req) begin
            if (rr_wr) begin
                wr_grant_m1 = 1'b1;
            end else begin
                wr_grant_m0 = 1'b1;
            end
        end
    end

    always @(*) begin
        rd_grant_m0 = 1'b0;
        rd_grant_m1 = 1'b0;
        if (m0_rd_req && !m1_rd_req) begin
            rd_grant_m0 = 1'b1;
        end else if (!m0_rd_req && m1_rd_req) begin
            rd_grant_m1 = 1'b1;
        end else if (m0_rd_req && m1_rd_req) begin
            if (rr_rd) begin
                rd_grant_m1 = 1'b1;
            end else begin
                rd_grant_m0 = 1'b1;
            end
        end
    end

    // -------------------------
    // Write channel state
    // -------------------------
    reg        wr_busy;
    reg        wr_owner; // 0: M0, 1: M1
    reg [2:0]  wr_sid;

    reg        m0_bpend_v;
    reg [1:0]  m0_bpend_r;
    reg        m1_bpend_v;
    reg [1:0]  m1_bpend_r;

    reg        rd_busy;
    reg        rd_owner; // 0: M0, 1: M1
    reg [2:0]  rd_sid;

    reg        m0_rpend_v;
    reg [1:0]  m0_rpend_r;
    reg [31:0] m0_rpend_d;
    reg        m1_rpend_v;
    reg [1:0]  m1_rpend_r;
    reg [31:0] m1_rpend_d;

    wire wr_sel_legal = wr_grant_m0 ? m0_wr_legal : m1_wr_legal;
    wire [2:0] wr_sel_sid = wr_grant_m0 ? m0_wr_sid : m1_wr_sid;

    reg wr_sel_slv_ready;
    always @(*) begin
        wr_sel_slv_ready = 1'b0;
        case (wr_sel_sid)
            3'd0: wr_sel_slv_ready = S0_AXI_AWREADY && S0_AXI_WREADY;
            3'd1: wr_sel_slv_ready = S1_AXI_AWREADY && S1_AXI_WREADY;
            3'd2: wr_sel_slv_ready = S2_AXI_AWREADY && S2_AXI_WREADY;
            3'd3: wr_sel_slv_ready = S3_AXI_AWREADY && S3_AXI_WREADY;
            3'd4: wr_sel_slv_ready = S4_AXI_AWREADY && S4_AXI_WREADY;
            default: wr_sel_slv_ready = 1'b0;
        endcase
    end

    wire wr_owner_pend_full = wr_owner ? m1_bpend_v : m0_bpend_v;
    wire wr_complete_now;
    wire wr_slot_available = (!wr_busy) || wr_complete_now;

    wire wr_accept_legal = wr_slot_available && (wr_grant_m0 || wr_grant_m1) && wr_sel_legal && wr_sel_slv_ready;
    wire wr_accept_illegal = wr_slot_available && (wr_grant_m0 || wr_grant_m1) && (!wr_sel_legal);

    wire rd_sel_legal = rd_grant_m0 ? m0_rd_legal : m1_rd_legal;
    wire [2:0] rd_sel_sid = rd_grant_m0 ? m0_rd_sid : m1_rd_sid;

    reg rd_sel_slv_ready;
    always @(*) begin
        rd_sel_slv_ready = 1'b0;
        case (rd_sel_sid)
            3'd0: rd_sel_slv_ready = S0_AXI_ARREADY;
            3'd1: rd_sel_slv_ready = S1_AXI_ARREADY;
            3'd2: rd_sel_slv_ready = S2_AXI_ARREADY;
            3'd3: rd_sel_slv_ready = S3_AXI_ARREADY;
            3'd4: rd_sel_slv_ready = S4_AXI_ARREADY;
            default: rd_sel_slv_ready = 1'b0;
        endcase
    end

    wire rd_owner_pend_full = rd_owner ? m1_rpend_v : m0_rpend_v;
    wire rd_complete_now;
    wire rd_slot_available = (!rd_busy) || rd_complete_now;

    wire rd_accept_legal = rd_slot_available && (rd_grant_m0 || rd_grant_m1) && rd_sel_legal && rd_sel_slv_ready;
    wire rd_accept_illegal = rd_slot_available && (rd_grant_m0 || rd_grant_m1) && (!rd_sel_legal);

    reg [1:0]  wr_rsp_bresp;
    reg        wr_rsp_bvalid;
    reg [31:0] rd_rsp_rdata;
    reg [1:0]  rd_rsp_rresp;
    reg        rd_rsp_rvalid;

    always @(*) begin
        wr_rsp_bvalid = 1'b0;
        wr_rsp_bresp  = AXI_RESP_OKAY;
        case (wr_sid)
            3'd0: begin wr_rsp_bvalid = S0_AXI_BVALID; wr_rsp_bresp = S0_AXI_BRESP; end
            3'd1: begin wr_rsp_bvalid = S1_AXI_BVALID; wr_rsp_bresp = S1_AXI_BRESP; end
            3'd2: begin wr_rsp_bvalid = S2_AXI_BVALID; wr_rsp_bresp = S2_AXI_BRESP; end
            3'd3: begin wr_rsp_bvalid = S3_AXI_BVALID; wr_rsp_bresp = S3_AXI_BRESP; end
            3'd4: begin wr_rsp_bvalid = S4_AXI_BVALID; wr_rsp_bresp = S4_AXI_BRESP; end
            default: begin wr_rsp_bvalid = 1'b0; wr_rsp_bresp = AXI_RESP_OKAY; end
        endcase
    end

    always @(*) begin
        rd_rsp_rvalid = 1'b0;
        rd_rsp_rresp  = AXI_RESP_OKAY;
        rd_rsp_rdata  = 32'd0;
        case (rd_sid)
            3'd0: begin rd_rsp_rvalid = S0_AXI_RVALID; rd_rsp_rresp = S0_AXI_RRESP; rd_rsp_rdata = S0_AXI_RDATA; end
            3'd1: begin rd_rsp_rvalid = S1_AXI_RVALID; rd_rsp_rresp = S1_AXI_RRESP; rd_rsp_rdata = S1_AXI_RDATA; end
            3'd2: begin rd_rsp_rvalid = S2_AXI_RVALID; rd_rsp_rresp = S2_AXI_RRESP; rd_rsp_rdata = S2_AXI_RDATA; end
            3'd3: begin rd_rsp_rvalid = S3_AXI_RVALID; rd_rsp_rresp = S3_AXI_RRESP; rd_rsp_rdata = S3_AXI_RDATA; end
            3'd4: begin rd_rsp_rvalid = S4_AXI_RVALID; rd_rsp_rresp = S4_AXI_RRESP; rd_rsp_rdata = S4_AXI_RDATA; end
            default: begin rd_rsp_rvalid = 1'b0; rd_rsp_rresp = AXI_RESP_OKAY; rd_rsp_rdata = 32'd0; end
        endcase
    end

    assign wr_complete_now = wr_busy && wr_rsp_bvalid && !wr_owner_pend_full;
    assign rd_complete_now = rd_busy && rd_rsp_rvalid && !rd_owner_pend_full;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rr_wr     <= 1'b0;
            rr_rd     <= 1'b0;
            wr_busy   <= 1'b0;
            wr_owner  <= 1'b0;
            wr_sid    <= 3'd0;
            m0_bpend_v <= 1'b0;
            m0_bpend_r <= AXI_RESP_OKAY;
            m1_bpend_v <= 1'b0;
            m1_bpend_r <= AXI_RESP_OKAY;
            rd_busy   <= 1'b0;
            rd_owner  <= 1'b0;
            rd_sid    <= 3'd0;
            m0_rpend_v <= 1'b0;
            m0_rpend_r <= AXI_RESP_OKAY;
            m0_rpend_d <= 32'd0;
            m1_rpend_v <= 1'b0;
            m1_rpend_r <= AXI_RESP_OKAY;
            m1_rpend_d <= 32'd0;
        end else begin
            if (m0_bpend_v && M0_AXI_BREADY)
                m0_bpend_v <= 1'b0;
            if (m1_bpend_v && M1_AXI_BREADY)
                m1_bpend_v <= 1'b0;
            if (m0_rpend_v && M0_AXI_RREADY)
                m0_rpend_v <= 1'b0;
            if (m1_rpend_v && M1_AXI_RREADY)
                m1_rpend_v <= 1'b0;

            if (wr_accept_legal) begin
                if (wr_complete_now && !wr_owner && !M0_AXI_BREADY) begin
                    m0_bpend_v <= 1'b1;
                    m0_bpend_r <= wr_rsp_bresp;
                end else if (wr_complete_now && wr_owner && !M1_AXI_BREADY) begin
                    m1_bpend_v <= 1'b1;
                    m1_bpend_r <= wr_rsp_bresp;
                end
                wr_busy  <= 1'b1;
                wr_owner <= wr_grant_m1;
                wr_sid   <= wr_sel_sid;
                rr_wr    <= ~wr_grant_m1;
            end else if (wr_accept_illegal) begin
                if (wr_complete_now && !wr_owner && !M0_AXI_BREADY) begin
                    m0_bpend_v <= 1'b1;
                    m0_bpend_r <= wr_rsp_bresp;
                end else if (wr_complete_now && wr_owner && !M1_AXI_BREADY) begin
                    m1_bpend_v <= 1'b1;
                    m1_bpend_r <= wr_rsp_bresp;
                end
                if (wr_grant_m0) begin
                    m0_bpend_v <= 1'b1;
                    m0_bpend_r <= AXI_RESP_DECERR;
                end else begin
                    m1_bpend_v <= 1'b1;
                    m1_bpend_r <= AXI_RESP_DECERR;
                end
                if (wr_complete_now)
                    wr_busy <= 1'b0;
                rr_wr <= ~wr_grant_m1;
            end else if (wr_complete_now) begin
                if (!wr_owner && !M0_AXI_BREADY) begin
                    m0_bpend_v <= 1'b1;
                    m0_bpend_r <= wr_rsp_bresp;
                end else if (wr_owner && !M1_AXI_BREADY) begin
                    m1_bpend_v <= 1'b1;
                    m1_bpend_r <= wr_rsp_bresp;
                end
                wr_busy <= 1'b0;
            end

            if (rd_accept_legal) begin
                if (rd_complete_now && !rd_owner && !M0_AXI_RREADY) begin
                    m0_rpend_v <= 1'b1;
                    m0_rpend_r <= rd_rsp_rresp;
                    m0_rpend_d <= rd_rsp_rdata;
                end else if (rd_complete_now && rd_owner && !M1_AXI_RREADY) begin
                    m1_rpend_v <= 1'b1;
                    m1_rpend_r <= rd_rsp_rresp;
                    m1_rpend_d <= rd_rsp_rdata;
                end
                rd_busy  <= 1'b1;
                rd_owner <= rd_grant_m1;
                rd_sid   <= rd_sel_sid;
                rr_rd    <= ~rd_grant_m1;
            end else if (rd_accept_illegal) begin
                if (rd_complete_now && !rd_owner && !M0_AXI_RREADY) begin
                    m0_rpend_v <= 1'b1;
                    m0_rpend_r <= rd_rsp_rresp;
                    m0_rpend_d <= rd_rsp_rdata;
                end else if (rd_complete_now && rd_owner && !M1_AXI_RREADY) begin
                    m1_rpend_v <= 1'b1;
                    m1_rpend_r <= rd_rsp_rresp;
                    m1_rpend_d <= rd_rsp_rdata;
                end
                if (rd_grant_m0) begin
                    m0_rpend_v <= 1'b1;
                    m0_rpend_r <= AXI_RESP_DECERR;
                    m0_rpend_d <= 32'd0;
                end else begin
                    m1_rpend_v <= 1'b1;
                    m1_rpend_r <= AXI_RESP_DECERR;
                    m1_rpend_d <= 32'd0;
                end
                if (rd_complete_now)
                    rd_busy <= 1'b0;
                rr_rd <= ~rd_grant_m1;
            end else if (rd_complete_now) begin
                if (!rd_owner && !M0_AXI_RREADY) begin
                    m0_rpend_v <= 1'b1;
                    m0_rpend_r <= rd_rsp_rresp;
                    m0_rpend_d <= rd_rsp_rdata;
                end else if (rd_owner && !M1_AXI_RREADY) begin
                    m1_rpend_v <= 1'b1;
                    m1_rpend_r <= rd_rsp_rresp;
                    m1_rpend_d <= rd_rsp_rdata;
                end
                rd_busy <= 1'b0;
            end
        end
    end

    // -------------------------
    // Master-side outputs
    // -------------------------
    always @(*) begin
        M0_AXI_AWREADY = 1'b0;
        M0_AXI_WREADY  = 1'b0;
        M1_AXI_AWREADY = 1'b0;
        M1_AXI_WREADY  = 1'b0;
        M0_AXI_ARREADY = 1'b0;
        M1_AXI_ARREADY = 1'b0;

        if (wr_slot_available && wr_grant_m0) begin
            if (m0_wr_legal) begin
                M0_AXI_AWREADY = wr_sel_slv_ready;
                M0_AXI_WREADY  = wr_sel_slv_ready;
            end else begin
                M0_AXI_AWREADY = 1'b1;
                M0_AXI_WREADY  = 1'b1;
            end
        end
        if (wr_slot_available && wr_grant_m1) begin
            if (m1_wr_legal) begin
                M1_AXI_AWREADY = wr_sel_slv_ready;
                M1_AXI_WREADY  = wr_sel_slv_ready;
            end else begin
                M1_AXI_AWREADY = 1'b1;
                M1_AXI_WREADY  = 1'b1;
            end
        end

        if (rd_slot_available && rd_grant_m0) begin
            if (m0_rd_legal)
                M0_AXI_ARREADY = rd_sel_slv_ready;
            else
                M0_AXI_ARREADY = 1'b1;
        end
        if (rd_slot_available && rd_grant_m1) begin
            if (m1_rd_legal)
                M1_AXI_ARREADY = rd_sel_slv_ready;
            else
                M1_AXI_ARREADY = 1'b1;
        end
    end

    always @(*) begin
        M0_AXI_BVALID = m0_bpend_v;
        M0_AXI_BRESP  = m0_bpend_r;
        M1_AXI_BVALID = m1_bpend_v;
        M1_AXI_BRESP  = m1_bpend_r;

        if (wr_busy && !wr_owner && !m0_bpend_v) begin
            M0_AXI_BVALID = wr_rsp_bvalid;
            M0_AXI_BRESP  = wr_rsp_bresp;
        end
        if (wr_busy && wr_owner && !m1_bpend_v) begin
            M1_AXI_BVALID = wr_rsp_bvalid;
            M1_AXI_BRESP  = wr_rsp_bresp;
        end
    end

    always @(*) begin
        M0_AXI_RVALID = m0_rpend_v;
        M0_AXI_RRESP  = m0_rpend_r;
        M0_AXI_RDATA  = m0_rpend_d;
        M1_AXI_RVALID = m1_rpend_v;
        M1_AXI_RRESP  = m1_rpend_r;
        M1_AXI_RDATA  = m1_rpend_d;

        if (rd_busy && !rd_owner && !m0_rpend_v) begin
            M0_AXI_RVALID = rd_rsp_rvalid;
            M0_AXI_RRESP  = rd_rsp_rresp;
            M0_AXI_RDATA  = rd_rsp_rdata;
        end
        if (rd_busy && rd_owner && !m1_rpend_v) begin
            M1_AXI_RVALID = rd_rsp_rvalid;
            M1_AXI_RRESP  = rd_rsp_rresp;
            M1_AXI_RDATA  = rd_rsp_rdata;
        end
    end

    // -------------------------
    // Slave-side outputs
    // -------------------------
    always @(*) begin
        S0_AXI_AWADDR  = 32'd0;
        S0_AXI_AWVALID = 1'b0;
        S0_AXI_WDATA   = 32'd0;
        S0_AXI_WSTRB   = 4'd0;
        S0_AXI_WVALID  = 1'b0;
        S0_AXI_BREADY  = 1'b0;
        S0_AXI_ARADDR  = 32'd0;
        S0_AXI_ARVALID = 1'b0;
        S0_AXI_RREADY  = 1'b0;

        S1_AXI_AWADDR  = 32'd0;
        S1_AXI_AWVALID = 1'b0;
        S1_AXI_WDATA   = 32'd0;
        S1_AXI_WSTRB   = 4'd0;
        S1_AXI_WVALID  = 1'b0;
        S1_AXI_BREADY  = 1'b0;
        S1_AXI_ARADDR  = 32'd0;
        S1_AXI_ARVALID = 1'b0;
        S1_AXI_RREADY  = 1'b0;

        S2_AXI_AWADDR  = 32'd0;
        S2_AXI_AWVALID = 1'b0;
        S2_AXI_WDATA   = 32'd0;
        S2_AXI_WSTRB   = 4'd0;
        S2_AXI_WVALID  = 1'b0;
        S2_AXI_BREADY  = 1'b0;
        S2_AXI_ARADDR  = 32'd0;
        S2_AXI_ARVALID = 1'b0;
        S2_AXI_RREADY  = 1'b0;

        S3_AXI_AWADDR  = 32'd0;
        S3_AXI_AWVALID = 1'b0;
        S3_AXI_WDATA   = 32'd0;
        S3_AXI_WSTRB   = 4'd0;
        S3_AXI_WVALID  = 1'b0;
        S3_AXI_BREADY  = 1'b0;
        S3_AXI_ARADDR  = 32'd0;
        S3_AXI_ARVALID = 1'b0;
        S3_AXI_RREADY  = 1'b0;

        S4_AXI_AWADDR  = 32'd0;
        S4_AXI_AWVALID = 1'b0;
        S4_AXI_WDATA   = 32'd0;
        S4_AXI_WSTRB   = 4'd0;
        S4_AXI_WVALID  = 1'b0;
        S4_AXI_BREADY  = 1'b0;
        S4_AXI_ARADDR  = 32'd0;
        S4_AXI_ARVALID = 1'b0;
        S4_AXI_RREADY  = 1'b0;

        // New write command to slave
        if (wr_slot_available && wr_grant_m0 && m0_wr_legal) begin
            case (m0_wr_sid)
                3'd0: begin
                    S0_AXI_AWADDR  = m0_wr_saddr;
                    S0_AXI_AWVALID = 1'b1;
                    S0_AXI_WDATA   = M0_AXI_WDATA;
                    S0_AXI_WSTRB   = M0_AXI_WSTRB;
                    S0_AXI_WVALID  = 1'b1;
                end
                3'd1: begin
                    S1_AXI_AWADDR  = m0_wr_saddr;
                    S1_AXI_AWVALID = 1'b1;
                    S1_AXI_WDATA   = M0_AXI_WDATA;
                    S1_AXI_WSTRB   = M0_AXI_WSTRB;
                    S1_AXI_WVALID  = 1'b1;
                end
                3'd2: begin
                    S2_AXI_AWADDR  = m0_wr_saddr;
                    S2_AXI_AWVALID = 1'b1;
                    S2_AXI_WDATA   = M0_AXI_WDATA;
                    S2_AXI_WSTRB   = M0_AXI_WSTRB;
                    S2_AXI_WVALID  = 1'b1;
                end
                3'd3: begin
                    S3_AXI_AWADDR  = m0_wr_saddr;
                    S3_AXI_AWVALID = 1'b1;
                    S3_AXI_WDATA   = M0_AXI_WDATA;
                    S3_AXI_WSTRB   = M0_AXI_WSTRB;
                    S3_AXI_WVALID  = 1'b1;
                end
                3'd4: begin
                    S4_AXI_AWADDR  = m0_wr_saddr;
                    S4_AXI_AWVALID = 1'b1;
                    S4_AXI_WDATA   = M0_AXI_WDATA;
                    S4_AXI_WSTRB   = M0_AXI_WSTRB;
                    S4_AXI_WVALID  = 1'b1;
                end
                default: begin
                end
            endcase
        end else if (wr_slot_available && wr_grant_m1 && m1_wr_legal) begin
            case (m1_wr_sid)
                3'd0: begin
                    S0_AXI_AWADDR  = m1_wr_saddr;
                    S0_AXI_AWVALID = 1'b1;
                    S0_AXI_WDATA   = M1_AXI_WDATA;
                    S0_AXI_WSTRB   = M1_AXI_WSTRB;
                    S0_AXI_WVALID  = 1'b1;
                end
                3'd1: begin
                    S1_AXI_AWADDR  = m1_wr_saddr;
                    S1_AXI_AWVALID = 1'b1;
                    S1_AXI_WDATA   = M1_AXI_WDATA;
                    S1_AXI_WSTRB   = M1_AXI_WSTRB;
                    S1_AXI_WVALID  = 1'b1;
                end
                3'd2: begin
                    S2_AXI_AWADDR  = m1_wr_saddr;
                    S2_AXI_AWVALID = 1'b1;
                    S2_AXI_WDATA   = M1_AXI_WDATA;
                    S2_AXI_WSTRB   = M1_AXI_WSTRB;
                    S2_AXI_WVALID  = 1'b1;
                end
                3'd3: begin
                    S3_AXI_AWADDR  = m1_wr_saddr;
                    S3_AXI_AWVALID = 1'b1;
                    S3_AXI_WDATA   = M1_AXI_WDATA;
                    S3_AXI_WSTRB   = M1_AXI_WSTRB;
                    S3_AXI_WVALID  = 1'b1;
                end
                3'd4: begin
                    S4_AXI_AWADDR  = m1_wr_saddr;
                    S4_AXI_AWVALID = 1'b1;
                    S4_AXI_WDATA   = M1_AXI_WDATA;
                    S4_AXI_WSTRB   = M1_AXI_WSTRB;
                    S4_AXI_WVALID  = 1'b1;
                end
                default: begin
                end
            endcase
        end

        // Write response back-pressure from owner
        if (wr_busy) begin
            case (wr_sid)
                3'd0: S0_AXI_BREADY = !wr_owner_pend_full;
                3'd1: S1_AXI_BREADY = !wr_owner_pend_full;
                3'd2: S2_AXI_BREADY = !wr_owner_pend_full;
                3'd3: S3_AXI_BREADY = !wr_owner_pend_full;
                3'd4: S4_AXI_BREADY = !wr_owner_pend_full;
                default: begin
                end
            endcase
        end

        // New read command to slave
        if (rd_slot_available && rd_grant_m0 && m0_rd_legal) begin
            case (m0_rd_sid)
                3'd0: begin
                    S0_AXI_ARADDR  = m0_rd_saddr;
                    S0_AXI_ARVALID = 1'b1;
                end
                3'd1: begin
                    S1_AXI_ARADDR  = m0_rd_saddr;
                    S1_AXI_ARVALID = 1'b1;
                end
                3'd2: begin
                    S2_AXI_ARADDR  = m0_rd_saddr;
                    S2_AXI_ARVALID = 1'b1;
                end
                3'd3: begin
                    S3_AXI_ARADDR  = m0_rd_saddr;
                    S3_AXI_ARVALID = 1'b1;
                end
                3'd4: begin
                    S4_AXI_ARADDR  = m0_rd_saddr;
                    S4_AXI_ARVALID = 1'b1;
                end
                default: begin
                end
            endcase
        end else if (rd_slot_available && rd_grant_m1 && m1_rd_legal) begin
            case (m1_rd_sid)
                3'd0: begin
                    S0_AXI_ARADDR  = m1_rd_saddr;
                    S0_AXI_ARVALID = 1'b1;
                end
                3'd1: begin
                    S1_AXI_ARADDR  = m1_rd_saddr;
                    S1_AXI_ARVALID = 1'b1;
                end
                3'd2: begin
                    S2_AXI_ARADDR  = m1_rd_saddr;
                    S2_AXI_ARVALID = 1'b1;
                end
                3'd3: begin
                    S3_AXI_ARADDR  = m1_rd_saddr;
                    S3_AXI_ARVALID = 1'b1;
                end
                3'd4: begin
                    S4_AXI_ARADDR  = m1_rd_saddr;
                    S4_AXI_ARVALID = 1'b1;
                end
                default: begin
                end
            endcase
        end

        // Read response back-pressure from owner
        if (rd_busy) begin
            case (rd_sid)
                3'd0: S0_AXI_RREADY = !rd_owner_pend_full;
                3'd1: S1_AXI_RREADY = !rd_owner_pend_full;
                3'd2: S2_AXI_RREADY = !rd_owner_pend_full;
                3'd3: S3_AXI_RREADY = !rd_owner_pend_full;
                3'd4: S4_AXI_RREADY = !rd_owner_pend_full;
                default: begin
                end
            endcase
        end
    end

endmodule
