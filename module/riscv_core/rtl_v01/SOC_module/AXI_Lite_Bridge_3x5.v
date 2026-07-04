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

module AXI_Lite_Bridge_3x5(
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

    // AXI-Lite master 2 (mmio interface)
    input      [31:0]                   M2_AXI_AWADDR,
    input                               M2_AXI_AWVALID,
    output reg                          M2_AXI_AWREADY,
    input      [31:0]                   M2_AXI_WDATA,
    input      [3:0]                    M2_AXI_WSTRB,
    input                               M2_AXI_WVALID,
    output reg                          M2_AXI_WREADY,
    output reg [1:0]                    M2_AXI_BRESP,
    output reg                          M2_AXI_BVALID,
    input                               M2_AXI_BREADY,
    input      [31:0]                   M2_AXI_ARADDR,
    input                               M2_AXI_ARVALID,
    output reg                          M2_AXI_ARREADY,
    output reg [31:0]                   M2_AXI_RDATA,
    output reg [1:0]                    M2_AXI_RRESP,
    output reg                          M2_AXI_RVALID,
    input                               M2_AXI_RREADY,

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

    wire m0_wr_legal = (M0_AXI_AWADDR >= `AXIL_M0_PROG_ADDR_START) &&
                       (M0_AXI_AWADDR <= `AXIL_M0_PROG_ADDR_END);
    wire m0_rd_legal = (M0_AXI_ARADDR >= `AXIL_M0_PROG_ADDR_START) &&
                       (M0_AXI_ARADDR <= `AXIL_M0_PROG_ADDR_END);

    wire m1_wr_legal = (M1_AXI_AWADDR >= `AXIL_S1_DRAM_ADDR_START) &&
                       (M1_AXI_AWADDR <= `AXIL_S1_DRAM_ADDR_END);
    wire m1_rd_legal = (M1_AXI_ARADDR >= `AXIL_S1_DRAM_ADDR_START) &&
                       (M1_AXI_ARADDR <= `AXIL_S1_DRAM_ADDR_END);

    wire m2_wr_hit_s2 = (M2_AXI_AWADDR >= `AXIL_S2_TIMER_ADDR_START) &&
                        (M2_AXI_AWADDR <= `AXIL_S2_TIMER_ADDR_END);
    wire m2_wr_hit_s3 = (M2_AXI_AWADDR >= `AXIL_S3_UART_ADDR_START) &&
                        (M2_AXI_AWADDR <= `AXIL_S3_UART_ADDR_END);
    wire m2_wr_hit_s4 = (M2_AXI_AWADDR >= `AXIL_S4_RSV_ADDR_START) &&
                        (M2_AXI_AWADDR <= `AXIL_S4_RSV_ADDR_END);
    wire m2_wr_legal = m2_wr_hit_s2 || m2_wr_hit_s3 || m2_wr_hit_s4;

    wire m2_rd_hit_s2 = (M2_AXI_ARADDR >= `AXIL_S2_TIMER_ADDR_START) &&
                        (M2_AXI_ARADDR <= `AXIL_S2_TIMER_ADDR_END);
    wire m2_rd_hit_s3 = (M2_AXI_ARADDR >= `AXIL_S3_UART_ADDR_START) &&
                        (M2_AXI_ARADDR <= `AXIL_S3_UART_ADDR_END);
    wire m2_rd_hit_s4 = (M2_AXI_ARADDR >= `AXIL_S4_RSV_ADDR_START) &&
                        (M2_AXI_ARADDR <= `AXIL_S4_RSV_ADDR_END);
    wire m2_rd_legal = m2_rd_hit_s2 || m2_rd_hit_s3 || m2_rd_hit_s4;

    wire [31:0] m2_wr_saddr = m2_wr_hit_s2 ? (M2_AXI_AWADDR - `AXIL_S2_TIMER_ADDR_START) :
                              (m2_wr_hit_s3 ? (M2_AXI_AWADDR - `AXIL_S3_UART_ADDR_START) :
                              (m2_wr_hit_s4 ? (M2_AXI_AWADDR - `AXIL_S4_RSV_ADDR_START) : 32'd0));

    wire [31:0] m2_rd_saddr = m2_rd_hit_s2 ? (M2_AXI_ARADDR - `AXIL_S2_TIMER_ADDR_START) :
                              (m2_rd_hit_s3 ? (M2_AXI_ARADDR - `AXIL_S3_UART_ADDR_START) :
                              (m2_rd_hit_s4 ? (M2_AXI_ARADDR - `AXIL_S4_RSV_ADDR_START) : 32'd0));

    // -------------------------
    // Channel 0: M0 <-> S0 (direct)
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

        M0_AXI_AWREADY = 1'b0;
        M0_AXI_WREADY  = 1'b0;
        M0_AXI_BRESP   = AXI_RESP_OKAY;
        M0_AXI_BVALID  = 1'b0;
        M0_AXI_ARREADY = 1'b0;
        M0_AXI_RDATA   = 32'd0;
        M0_AXI_RRESP   = AXI_RESP_OKAY;
        M0_AXI_RVALID  = 1'b0;

        if (rst_n) begin
            if (m0_wr_legal) begin
                S0_AXI_AWADDR  = M0_AXI_AWADDR;
                S0_AXI_AWVALID = M0_AXI_AWVALID;
                S0_AXI_WDATA   = M0_AXI_WDATA;
                S0_AXI_WSTRB   = M0_AXI_WSTRB;
                S0_AXI_WVALID  = M0_AXI_WVALID;
                M0_AXI_AWREADY = S0_AXI_AWREADY;
                M0_AXI_WREADY  = S0_AXI_WREADY;
                M0_AXI_BRESP   = S0_AXI_BRESP;
                M0_AXI_BVALID  = S0_AXI_BVALID;
                S0_AXI_BREADY  = M0_AXI_BREADY;
            end else if (M0_AXI_AWVALID && M0_AXI_WVALID) begin
                M0_AXI_AWREADY = 1'b1;
                M0_AXI_WREADY  = 1'b1;
                M0_AXI_BRESP   = AXI_RESP_DECERR;
                M0_AXI_BVALID  = 1'b1;
            end

            if (m0_rd_legal) begin
                S0_AXI_ARADDR  = M0_AXI_ARADDR;
                S0_AXI_ARVALID = M0_AXI_ARVALID;
                M0_AXI_ARREADY = S0_AXI_ARREADY;
                M0_AXI_RDATA   = S0_AXI_RDATA;
                M0_AXI_RRESP   = S0_AXI_RRESP;
                M0_AXI_RVALID  = S0_AXI_RVALID;
                S0_AXI_RREADY  = M0_AXI_RREADY;
            end else if (M0_AXI_ARVALID) begin
                M0_AXI_ARREADY = 1'b1;
                M0_AXI_RDATA   = 32'd0;
                M0_AXI_RRESP   = AXI_RESP_DECERR;
                M0_AXI_RVALID  = 1'b1;
            end
        end
    end

    // -------------------------
    // Channel 1: M1 <-> S1 (direct)
    // -------------------------
    always @(*) begin
        S1_AXI_AWADDR  = 32'd0;
        S1_AXI_AWVALID = 1'b0;
        S1_AXI_WDATA   = 32'd0;
        S1_AXI_WSTRB   = 4'd0;
        S1_AXI_WVALID  = 1'b0;
        S1_AXI_BREADY  = 1'b0;
        S1_AXI_ARADDR  = 32'd0;
        S1_AXI_ARVALID = 1'b0;
        S1_AXI_RREADY  = 1'b0;

        M1_AXI_AWREADY = 1'b0;
        M1_AXI_WREADY  = 1'b0;
        M1_AXI_BRESP   = AXI_RESP_OKAY;
        M1_AXI_BVALID  = 1'b0;
        M1_AXI_ARREADY = 1'b0;
        M1_AXI_RDATA   = 32'd0;
        M1_AXI_RRESP   = AXI_RESP_OKAY;
        M1_AXI_RVALID  = 1'b0;

        if (rst_n) begin
            if (m1_wr_legal) begin
                S1_AXI_AWADDR  = M1_AXI_AWADDR - `AXIL_S1_DRAM_ADDR_START;
                S1_AXI_AWVALID = M1_AXI_AWVALID;
                S1_AXI_WDATA   = M1_AXI_WDATA;
                S1_AXI_WSTRB   = M1_AXI_WSTRB;
                S1_AXI_WVALID  = M1_AXI_WVALID;
                M1_AXI_AWREADY = S1_AXI_AWREADY;
                M1_AXI_WREADY  = S1_AXI_WREADY;
                M1_AXI_BRESP   = S1_AXI_BRESP;
                M1_AXI_BVALID  = S1_AXI_BVALID;
                S1_AXI_BREADY  = M1_AXI_BREADY;
            end else if (M1_AXI_AWVALID && M1_AXI_WVALID) begin
                M1_AXI_AWREADY = 1'b1;
                M1_AXI_WREADY  = 1'b1;
                M1_AXI_BRESP   = AXI_RESP_DECERR;
                M1_AXI_BVALID  = 1'b1;
            end

            if (m1_rd_legal) begin
                S1_AXI_ARADDR  = M1_AXI_ARADDR - `AXIL_S1_DRAM_ADDR_START;
                S1_AXI_ARVALID = M1_AXI_ARVALID;
                M1_AXI_ARREADY = S1_AXI_ARREADY;
                M1_AXI_RDATA   = S1_AXI_RDATA;
                M1_AXI_RRESP   = S1_AXI_RRESP;
                M1_AXI_RVALID  = S1_AXI_RVALID;
                S1_AXI_RREADY  = M1_AXI_RREADY;
            end else if (M1_AXI_ARVALID) begin
                M1_AXI_ARREADY = 1'b1;
                M1_AXI_RDATA   = 32'd0;
                M1_AXI_RRESP   = AXI_RESP_DECERR;
                M1_AXI_RVALID  = 1'b1;
            end
        end
    end

    // -------------------------
    // Channel 2: M2 <-> S2/S3/S4 (decode)
    // -------------------------
    always @(*) begin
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

        M2_AXI_AWREADY = 1'b0;
        M2_AXI_WREADY  = 1'b0;
        M2_AXI_BRESP   = AXI_RESP_OKAY;
        M2_AXI_BVALID  = 1'b0;
        M2_AXI_ARREADY = 1'b0;
        M2_AXI_RDATA   = 32'd0;
        M2_AXI_RRESP   = AXI_RESP_OKAY;
        M2_AXI_RVALID  = 1'b0;

        if (rst_n) begin
            if (m2_wr_legal) begin
                if (m2_wr_hit_s2) begin
                    S2_AXI_AWADDR  = m2_wr_saddr;
                    S2_AXI_AWVALID = M2_AXI_AWVALID;
                    S2_AXI_WDATA   = M2_AXI_WDATA;
                    S2_AXI_WSTRB   = M2_AXI_WSTRB;
                    S2_AXI_WVALID  = M2_AXI_WVALID;
                    M2_AXI_AWREADY = S2_AXI_AWREADY;
                    M2_AXI_WREADY  = S2_AXI_WREADY;
                    M2_AXI_BRESP   = S2_AXI_BRESP;
                    M2_AXI_BVALID  = S2_AXI_BVALID;
                    S2_AXI_BREADY  = M2_AXI_BREADY;
                end else if (m2_wr_hit_s3) begin
                    S3_AXI_AWADDR  = m2_wr_saddr;
                    S3_AXI_AWVALID = M2_AXI_AWVALID;
                    S3_AXI_WDATA   = M2_AXI_WDATA;
                    S3_AXI_WSTRB   = M2_AXI_WSTRB;
                    S3_AXI_WVALID  = M2_AXI_WVALID;
                    M2_AXI_AWREADY = S3_AXI_AWREADY;
                    M2_AXI_WREADY  = S3_AXI_WREADY;
                    M2_AXI_BRESP   = S3_AXI_BRESP;
                    M2_AXI_BVALID  = S3_AXI_BVALID;
                    S3_AXI_BREADY  = M2_AXI_BREADY;
                end else if (m2_wr_hit_s4) begin
                    S4_AXI_AWADDR  = m2_wr_saddr;
                    S4_AXI_AWVALID = M2_AXI_AWVALID;
                    S4_AXI_WDATA   = M2_AXI_WDATA;
                    S4_AXI_WSTRB   = M2_AXI_WSTRB;
                    S4_AXI_WVALID  = M2_AXI_WVALID;
                    M2_AXI_AWREADY = S4_AXI_AWREADY;
                    M2_AXI_WREADY  = S4_AXI_WREADY;
                    M2_AXI_BRESP   = S4_AXI_BRESP;
                    M2_AXI_BVALID  = S4_AXI_BVALID;
                    S4_AXI_BREADY  = M2_AXI_BREADY;
                end
            end else if (M2_AXI_AWVALID && M2_AXI_WVALID) begin
                M2_AXI_AWREADY = 1'b1;
                M2_AXI_WREADY  = 1'b1;
                M2_AXI_BRESP   = AXI_RESP_DECERR;
                M2_AXI_BVALID  = 1'b1;
            end

            if (m2_rd_legal) begin
                if (m2_rd_hit_s2) begin
                    S2_AXI_ARADDR  = m2_rd_saddr;
                    S2_AXI_ARVALID = M2_AXI_ARVALID;
                    M2_AXI_ARREADY = S2_AXI_ARREADY;
                    M2_AXI_RDATA   = S2_AXI_RDATA;
                    M2_AXI_RRESP   = S2_AXI_RRESP;
                    M2_AXI_RVALID  = S2_AXI_RVALID;
                    S2_AXI_RREADY  = M2_AXI_RREADY;
                end else if (m2_rd_hit_s3) begin
                    S3_AXI_ARADDR  = m2_rd_saddr;
                    S3_AXI_ARVALID = M2_AXI_ARVALID;
                    M2_AXI_ARREADY = S3_AXI_ARREADY;
                    M2_AXI_RDATA   = S3_AXI_RDATA;
                    M2_AXI_RRESP   = S3_AXI_RRESP;
                    M2_AXI_RVALID  = S3_AXI_RVALID;
                    S3_AXI_RREADY  = M2_AXI_RREADY;
                end else if (m2_rd_hit_s4) begin
                    S4_AXI_ARADDR  = m2_rd_saddr;
                    S4_AXI_ARVALID = M2_AXI_ARVALID;
                    M2_AXI_ARREADY = S4_AXI_ARREADY;
                    M2_AXI_RDATA   = S4_AXI_RDATA;
                    M2_AXI_RRESP   = S4_AXI_RRESP;
                    M2_AXI_RVALID  = S4_AXI_RVALID;
                    S4_AXI_RREADY  = M2_AXI_RREADY;
                end
            end else if (M2_AXI_ARVALID) begin
                M2_AXI_ARREADY = 1'b1;
                M2_AXI_RDATA   = 32'd0;
                M2_AXI_RRESP   = AXI_RESP_DECERR;
                M2_AXI_RVALID  = 1'b1;
            end
        end
    end

endmodule
