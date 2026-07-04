`include "defines.v"

`ifndef UART_CLK_FREQ_HZ
`define UART_CLK_FREQ_HZ 25000000
`endif

`ifndef UART_BAUD_RATE
`define UART_BAUD_RATE 115200
`endif

module axi_lite_uart #(
    parameter integer C_S_AXI_ADDR_WIDTH = 12,
    parameter integer C_S_AXI_DATA_WIDTH = 32
) (
    input  wire                               s_axi_aclk,
    input  wire                               s_axi_aresetn,

    input  wire [C_S_AXI_ADDR_WIDTH-1:0]      s_axi_awaddr,
    input  wire                               s_axi_awvalid,
    output reg                                s_axi_awready,
    input  wire [C_S_AXI_DATA_WIDTH-1:0]      s_axi_wdata,
    input  wire [C_S_AXI_DATA_WIDTH/8-1:0]    s_axi_wstrb,
    input  wire                               s_axi_wvalid,
    output reg                                s_axi_wready,
    output reg  [1:0]                         s_axi_bresp,
    output reg                                s_axi_bvalid,
    input  wire                               s_axi_bready,

    input  wire [C_S_AXI_ADDR_WIDTH-1:0]      s_axi_araddr,
    input  wire                               s_axi_arvalid,
    output reg                                s_axi_arready,
    output reg  [C_S_AXI_DATA_WIDTH-1:0]      s_axi_rdata,
    output reg  [1:0]                         s_axi_rresp,
    output reg                                s_axi_rvalid,
    input  wire                               s_axi_rready,

    output wire                               irq,
    input  wire                               uart_rx,
    output wire                               uart_tx
);

    localparam [1:0] AXI_RESP_OKAY = 2'b00;

    localparam [11:0] REG_TXDATA   = 12'h000;
    localparam [11:0] REG_RXDATA   = 12'h004;
    localparam [11:0] REG_CTRL     = 12'h008;
    localparam [11:0] REG_STATUS   = 12'h00C;
    localparam [11:0] REG_BAUDDIV  = 12'h010;
    localparam [11:0] REG_IRQ_EN   = 12'h014;
    localparam [11:0] REG_IRQ_STAT = 12'h018;

    localparam integer UART_BAUD_DIV_DEFAULT =
        (`UART_CLK_FREQ_HZ + (`UART_BAUD_RATE / 2)) / `UART_BAUD_RATE;

    localparam [1:0] TX_IDLE  = 2'd0;
    localparam [1:0] TX_START = 2'd1;
    localparam [1:0] TX_DATA  = 2'd2;
    localparam [1:0] TX_STOP  = 2'd3;

    localparam [1:0] RX_IDLE  = 2'd0;
    localparam [1:0] RX_START = 2'd1;
    localparam [1:0] RX_DATA  = 2'd2;
    localparam [1:0] RX_STOP  = 2'd3;

    reg [C_S_AXI_ADDR_WIDTH-1:0] awaddr_latched;
    reg [C_S_AXI_ADDR_WIDTH-1:0] araddr_latched;

    reg [31:0] reg_txdata;
    reg [31:0] reg_rxdata;
    reg [31:0] reg_ctrl;
    reg [31:0] reg_bauddiv;
    reg [31:0] reg_irq_en;

    reg irq_pending;
    reg rx_valid;
    reg rx_overrun;

    reg write_fire;

    reg [1:0] tx_state;
    reg [31:0] tx_baud_cnt;
    reg [7:0] tx_shift;
    reg [2:0] tx_bit_idx;
    reg tx_line;

    reg [1:0] rx_state;
    reg [31:0] rx_baud_cnt;
    reg [7:0] rx_shift;
    reg [2:0] rx_bit_idx;
    reg rx_sync_ff0;
    reg rx_sync_ff1;
    reg rx_prev;

    wire tx_busy = (tx_state != TX_IDLE);
    wire [31:0] baud_div_eff = (reg_bauddiv == 32'd0) ? 32'd1 : reg_bauddiv;
    wire [31:0] baud_div_half = (baud_div_eff >> 1);

    integer i;

    assign irq = irq_pending & reg_irq_en[0];
    assign uart_tx = tx_line;

    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_awready  <= 1'b0;
            s_axi_wready   <= 1'b0;
            awaddr_latched <= {C_S_AXI_ADDR_WIDTH{1'b0}};
            write_fire     <= 1'b0;
        end else begin
            s_axi_awready <= 1'b0;
            s_axi_wready  <= 1'b0;
            write_fire    <= 1'b0;

            // Allow accepting a new write when B channel is free or the current
            // response is consumed in this cycle.
            if ((!s_axi_bvalid || s_axi_bready) && s_axi_awvalid && s_axi_wvalid) begin
                s_axi_awready  <= 1'b1;
                s_axi_wready   <= 1'b1;
                awaddr_latched <= s_axi_awaddr;
                write_fire     <= 1'b1;
            end
        end
    end

    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_bvalid <= 1'b0;
            s_axi_bresp  <= AXI_RESP_OKAY;
        end else begin
            // Support consume-and-reissue in one cycle to avoid bvalid sticking high.
            if (((!s_axi_bvalid || s_axi_bready) && s_axi_awvalid && s_axi_wvalid)) begin
                s_axi_bvalid <= 1'b1;
                s_axi_bresp  <= AXI_RESP_OKAY;
            end else if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end
        end
    end

    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_arready  <= 1'b0;
            araddr_latched <= {C_S_AXI_ADDR_WIDTH{1'b0}};
        end else begin
            s_axi_arready <= 1'b0;

            // Allow back-to-back reads when current response is accepted.
            if ((!s_axi_rvalid || s_axi_rready) && s_axi_arvalid) begin
                s_axi_arready  <= 1'b1;
                araddr_latched <= s_axi_araddr;
            end
        end
    end

    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_rvalid <= 1'b0;
            s_axi_rresp  <= AXI_RESP_OKAY;
            s_axi_rdata  <= 32'd0;
        end else begin
            // Support consume-and-reissue in one cycle to avoid rvalid sticking high.
            if (((!s_axi_rvalid || s_axi_rready) && s_axi_arvalid)) begin
                s_axi_rvalid <= 1'b1;
                s_axi_rresp  <= AXI_RESP_OKAY;
                case (s_axi_araddr[11:0])
                    REG_TXDATA:   s_axi_rdata <= reg_txdata;
                    REG_RXDATA:   s_axi_rdata <= reg_rxdata;
                    REG_CTRL:     s_axi_rdata <= reg_ctrl;
                    REG_STATUS:   s_axi_rdata <= {28'd0, rx_overrun, tx_busy, rx_valid, tx_busy};
                    REG_BAUDDIV:  s_axi_rdata <= reg_bauddiv;
                    REG_IRQ_EN:   s_axi_rdata <= reg_irq_en;
                    REG_IRQ_STAT: s_axi_rdata <= {31'd0, irq_pending};
                    default:      s_axi_rdata <= 32'd0;
                endcase
            end else if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end
        end
    end

    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            reg_txdata   <= 32'd0;
            reg_rxdata   <= 32'd0;
            reg_ctrl     <= 32'd0;
            reg_bauddiv  <= UART_BAUD_DIV_DEFAULT;
            reg_irq_en   <= 32'd0;
            irq_pending  <= 1'b0;
            rx_valid     <= 1'b0;
            rx_overrun   <= 1'b0;

            tx_state     <= TX_IDLE;
            tx_baud_cnt  <= 32'd0;
            tx_shift     <= 8'd0;
            tx_bit_idx   <= 3'd0;
            tx_line      <= 1'b1;

            rx_state     <= RX_IDLE;
            rx_baud_cnt  <= 32'd0;
            rx_shift     <= 8'd0;
            rx_bit_idx   <= 3'd0;
            rx_sync_ff0  <= 1'b1;
            rx_sync_ff1  <= 1'b1;
            rx_prev      <= 1'b1;
        end else begin
            rx_sync_ff0 <= uart_rx;
            rx_sync_ff1 <= rx_sync_ff0;
            rx_prev <= rx_sync_ff1;

            if (write_fire) begin
                case (awaddr_latched[11:0])
                    REG_TXDATA: begin
                        for (i = 0; i < 4; i = i + 1) begin
                            if (s_axi_wstrb[i])
                                reg_txdata[i*8 +: 8] <= s_axi_wdata[i*8 +: 8];
                        end
                    end
                    REG_RXDATA: begin
                        if (s_axi_wstrb[0] && s_axi_wdata[0]) begin
                            rx_valid <= 1'b0;
                            rx_overrun <= 1'b0;
                        end
                    end
                    REG_CTRL: begin
                        for (i = 0; i < 4; i = i + 1) begin
                            if (s_axi_wstrb[i])
                                reg_ctrl[i*8 +: 8] <= s_axi_wdata[i*8 +: 8];
                        end
                    end
                    REG_BAUDDIV: begin
                        for (i = 0; i < 4; i = i + 1) begin
                            if (s_axi_wstrb[i])
                                reg_bauddiv[i*8 +: 8] <= s_axi_wdata[i*8 +: 8];
                        end
                    end
                    REG_IRQ_EN: begin
                        for (i = 0; i < 4; i = i + 1) begin
                            if (s_axi_wstrb[i])
                                reg_irq_en[i*8 +: 8] <= s_axi_wdata[i*8 +: 8];
                        end
                    end
                    REG_IRQ_STAT: begin
                        if (s_axi_wstrb[0] && s_axi_wdata[0])
                            irq_pending <= 1'b0;
                    end
                    default: begin
                    end
                endcase
            end

            if (reg_ctrl[2])
                irq_pending <= 1'b0;

            // TX state machine
            if (tx_state == TX_IDLE) begin
                if (write_fire && (awaddr_latched[11:0] == REG_TXDATA) && !tx_busy && reg_ctrl[0]) begin
                    tx_state <= TX_START;
                    tx_baud_cnt <= baud_div_eff - 32'd1;
                    tx_shift <= s_axi_wdata[7:0];
                    tx_bit_idx <= 3'd0;
                    tx_line <= 1'b0;
                end
            end else begin
                if (tx_baud_cnt != 32'd0) begin
                    tx_baud_cnt <= tx_baud_cnt - 32'd1;
                end else begin
                    case (tx_state)
                        TX_START: begin
                            tx_state <= TX_DATA;
                            tx_baud_cnt <= baud_div_eff - 32'd1;
                            tx_line <= tx_shift[0];
                            tx_shift <= {1'b0, tx_shift[7:1]};
                            tx_bit_idx <= 3'd0;
                        end
                        TX_DATA: begin
                            tx_baud_cnt <= baud_div_eff - 32'd1;
                            if (tx_bit_idx == 3'd7) begin
                                tx_state <= TX_STOP;
                                tx_line <= 1'b1;
                            end else begin
                                tx_bit_idx <= tx_bit_idx + 3'd1;
                                tx_line <= tx_shift[0];
                                tx_shift <= {1'b0, tx_shift[7:1]};
                            end
                        end
                        TX_STOP: begin
                            tx_state <= TX_IDLE;
                            tx_line <= 1'b1;
                            irq_pending <= 1'b1;
                        end
                        default: begin
                            tx_state <= TX_IDLE;
                            tx_line <= 1'b1;
                        end
                    endcase
                end
            end

            // RX state machine
            case (rx_state)
                RX_IDLE: begin
                    if (reg_ctrl[1] && rx_prev && !rx_sync_ff1) begin
                        rx_state <= RX_START;
                        rx_baud_cnt <= baud_div_half;
                        rx_bit_idx <= 3'd0;
                    end
                end
                RX_START: begin
                    if (rx_baud_cnt != 32'd0) begin
                        rx_baud_cnt <= rx_baud_cnt - 32'd1;
                    end else begin
                        if (!rx_sync_ff1) begin
                            rx_state <= RX_DATA;
                            rx_baud_cnt <= baud_div_eff - 32'd1;
                        end else begin
                            rx_state <= RX_IDLE;
                        end
                    end
                end
                RX_DATA: begin
                    if (rx_baud_cnt != 32'd0) begin
                        rx_baud_cnt <= rx_baud_cnt - 32'd1;
                    end else begin
                        rx_shift[rx_bit_idx] <= rx_sync_ff1;
                        rx_baud_cnt <= baud_div_eff - 32'd1;
                        if (rx_bit_idx == 3'd7) begin
                            rx_state <= RX_STOP;
                        end else begin
                            rx_bit_idx <= rx_bit_idx + 3'd1;
                        end
                    end
                end
                RX_STOP: begin
                    if (rx_baud_cnt != 32'd0) begin
                        rx_baud_cnt <= rx_baud_cnt - 32'd1;
                    end else begin
                        rx_state <= RX_IDLE;
                        if (rx_sync_ff1) begin
                            if (rx_valid)
                                rx_overrun <= 1'b1;
                            reg_rxdata[7:0] <= rx_shift;
                            rx_valid <= 1'b1;
                            irq_pending <= 1'b1;
                        end
                    end
                end
                default: begin
                    rx_state <= RX_IDLE;
                end
            endcase
        end
    end

endmodule
