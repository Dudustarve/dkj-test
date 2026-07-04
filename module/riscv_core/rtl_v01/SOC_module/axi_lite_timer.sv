module axi_lite_timer #(
    parameter integer C_S_AXI_ADDR_WIDTH = 8,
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

    output wire                               irq
);

    // AXI response: always OKAY because illegal addresses are handled as RAZ/WI.
    localparam [1:0] AXI_RESP_OKAY = 2'b00;

    // Register offsets (byte addressing).
    localparam [7:0] REG_ID        = 8'h00;
    localparam [7:0] REG_VERSION   = 8'h04;
    localparam [7:0] REG_CTRL      = 8'h08;
    localparam [7:0] REG_STATUS    = 8'h0C;
    localparam [7:0] REG_LOAD      = 8'h10;
    localparam [7:0] REG_COMPARE   = 8'h14;
    localparam [7:0] REG_COUNTER   = 8'h18;
    localparam [7:0] REG_PRESCALER = 8'h1C;
    localparam [7:0] REG_IRQ_EN    = 8'h20;
    localparam [7:0] REG_IRQ_STAT  = 8'h24;

    // Identification constants help software probe peripherals safely.
    localparam [31:0] TIMER_ID_CONST      = 32'h5449_4D52; // "TIMR"
    localparam [31:0] TIMER_VERSION_CONST = 32'h0001_0000; // v1.0.0

    // Control register bit assignment.
    localparam integer CTRL_EN_BIT          = 0;
    localparam integer CTRL_AUTO_RELOAD_BIT = 1;
    localparam integer CTRL_ONE_SHOT_BIT    = 2;
    localparam integer CTRL_PRESCALE_EN_BIT = 3;
    localparam integer CTRL_LOAD_NOW_BIT    = 4; // W1P
    localparam integer CTRL_CLEAR_IRQ_BIT   = 5; // W1P

    // Status register bit assignment.
    localparam integer STAT_RUNNING_BIT   = 0; // RO
    localparam integer STAT_IRQ_PEND_BIT  = 1; // RW1C
    localparam integer STAT_MATCH_EVT_BIT = 2; // RW1C

    reg [C_S_AXI_ADDR_WIDTH-1:0] awaddr_latched;
    reg [C_S_AXI_ADDR_WIDTH-1:0] araddr_latched;

    // Main timer configuration/state registers.
    reg [31:0] reg_ctrl;
    reg [31:0] reg_load;
    reg [31:0] reg_compare;
    reg [31:0] reg_counter;
    reg [31:0] reg_prescaler;
    reg [31:0] reg_irq_en;

    // Sticky status flags are separated from configuration for robust SW/HW ownership.
    reg irq_pending;
    reg match_event;
    reg [31:0] prescale_count;

    reg write_fire;

    reg ctrl_load_now_pulse;
    reg ctrl_clear_irq_pulse;

    integer i;

    // Level interrupt is preferred in many SoCs to avoid pulse loss across clock domains.
    assign irq = irq_pending & reg_irq_en[0];

    // -------------------------
    // AXI write address/data handshake
    // -------------------------
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_awready <= 1'b0;
            s_axi_wready  <= 1'b0;
            awaddr_latched <= {C_S_AXI_ADDR_WIDTH{1'b0}};
            write_fire <= 1'b0;
        end else begin
            write_fire <= 1'b0;
            s_axi_awready <= 1'b0;
            s_axi_wready  <= 1'b0;

            // Accept write when response channel is free, or when current response
            // is being accepted in this cycle (allows back-to-back writes).
            if ((!s_axi_bvalid || s_axi_bready) && s_axi_awvalid && s_axi_wvalid) begin
                s_axi_awready <= 1'b1;
                s_axi_wready  <= 1'b1;
                awaddr_latched <= s_axi_awaddr;
                write_fire <= 1'b1;
            end
        end
    end

    // Write response channel.
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_bvalid <= 1'b0;
            s_axi_bresp  <= AXI_RESP_OKAY;
        end else begin
            // Keep bvalid asserted while a response is outstanding, but allow
            // same-cycle clear/reissue to avoid sticking high on short bready pulses.
            if (((!s_axi_bvalid || s_axi_bready) && s_axi_awvalid && s_axi_wvalid)) begin
                s_axi_bvalid <= 1'b1;
                s_axi_bresp  <= AXI_RESP_OKAY;
            end else if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end
        end
    end

    // -------------------------
    // AXI read address/data handshake
    // -------------------------
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_arready <= 1'b0;
            araddr_latched <= {C_S_AXI_ADDR_WIDTH{1'b0}};
        end else begin
            s_axi_arready <= 1'b0;

            // Single outstanding read keeps logic compact and timing-friendly.
            // Accept next read when channel is free or current beat is accepted.
            if ((!s_axi_rvalid || s_axi_rready) && s_axi_arvalid) begin
                s_axi_arready <= 1'b1;
                araddr_latched <= s_axi_araddr;
            end
        end
    end

    // Read data channel.
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_rvalid <= 1'b0;
            s_axi_rresp  <= AXI_RESP_OKAY;
            s_axi_rdata  <= {C_S_AXI_DATA_WIDTH{1'b0}};
        end else begin
            // Allow same-cycle consume/reissue to support back-to-back reads.
            if (((!s_axi_rvalid || s_axi_rready) && s_axi_arvalid)) begin
                s_axi_rvalid <= 1'b1;
                s_axi_rresp  <= AXI_RESP_OKAY;

                case (s_axi_araddr[7:0])
                    REG_ID: begin
                        s_axi_rdata <= TIMER_ID_CONST;
                    end
                    REG_VERSION: begin
                        s_axi_rdata <= TIMER_VERSION_CONST;
                    end
                    REG_CTRL: begin
                        s_axi_rdata <= reg_ctrl;
                    end
                    REG_STATUS: begin
                        s_axi_rdata <= {
                            29'd0,
                            match_event,
                            irq_pending,
                            reg_ctrl[CTRL_EN_BIT]
                        };
                    end
                    REG_LOAD: begin
                        s_axi_rdata <= reg_load;
                    end
                    REG_COMPARE: begin
                        s_axi_rdata <= reg_compare;
                    end
                    REG_COUNTER: begin
                        s_axi_rdata <= reg_counter;
                    end
                    REG_PRESCALER: begin
                        s_axi_rdata <= reg_prescaler;
                    end
                    REG_IRQ_EN: begin
                        s_axi_rdata <= reg_irq_en;
                    end
                    REG_IRQ_STAT: begin
                        s_axi_rdata <= {30'd0, match_event, irq_pending};
                    end
                    default: begin
                        // RAZ: unknown offsets read as zero to keep SW deterministic.
                        s_axi_rdata <= 32'd0;
                    end
                endcase
            end else if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end
        end
    end

    // -------------------------
    // Register write decode and timer datapath
    // -------------------------
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            reg_ctrl       <= 32'd0;
            reg_load       <= 32'd0;
            reg_compare    <= 32'd100;
            reg_counter    <= 32'd0;
            reg_prescaler  <= 32'd0;
            reg_irq_en     <= 32'd0;
            irq_pending    <= 1'b0;
            match_event    <= 1'b0;
            prescale_count <= 32'd0;
            ctrl_load_now_pulse  <= 1'b0;
            ctrl_clear_irq_pulse <= 1'b0;
        end else begin
            ctrl_load_now_pulse  <= 1'b0;
            ctrl_clear_irq_pulse <= 1'b0;

            // Handle AXI writes first so software commands are applied in the same cycle.
            if (write_fire) begin
                case (awaddr_latched[7:0])
                    REG_CTRL: begin
                        // All defined control bits are in byte0; reserved bits are ignored.
                        if (s_axi_wstrb[0]) begin
                            // Persistent control fields.
                            reg_ctrl[CTRL_EN_BIT]          <= s_axi_wdata[CTRL_EN_BIT];
                            reg_ctrl[CTRL_AUTO_RELOAD_BIT] <= s_axi_wdata[CTRL_AUTO_RELOAD_BIT];
                            reg_ctrl[CTRL_ONE_SHOT_BIT]    <= s_axi_wdata[CTRL_ONE_SHOT_BIT];
                            reg_ctrl[CTRL_PRESCALE_EN_BIT] <= s_axi_wdata[CTRL_PRESCALE_EN_BIT];

                            // W1P command bits are consumed as pulses and read as 0.
                            if (s_axi_wdata[CTRL_LOAD_NOW_BIT]) begin
                                ctrl_load_now_pulse <= 1'b1;
                            end
                            if (s_axi_wdata[CTRL_CLEAR_IRQ_BIT]) begin
                                ctrl_clear_irq_pulse <= 1'b1;
                            end
                        end
                    end
                    REG_STATUS: begin
                        // RW1C for sticky event bits.
                        if (s_axi_wstrb[0]) begin
                            if (s_axi_wdata[STAT_IRQ_PEND_BIT]) begin
                                irq_pending <= 1'b0;
                            end
                            if (s_axi_wdata[STAT_MATCH_EVT_BIT]) begin
                                match_event <= 1'b0;
                            end
                        end
                    end
                    REG_LOAD: begin
                        for (i = 0; i < 4; i = i + 1) begin
                            if (s_axi_wstrb[i]) begin
                                reg_load[i*8 +: 8] <= s_axi_wdata[i*8 +: 8];
                            end
                        end
                    end
                    REG_COMPARE: begin
                        for (i = 0; i < 4; i = i + 1) begin
                            if (s_axi_wstrb[i]) begin
                                reg_compare[i*8 +: 8] <= s_axi_wdata[i*8 +: 8];
                            end
                        end
                    end
                    REG_COUNTER: begin
                        for (i = 0; i < 4; i = i + 1) begin
                            if (s_axi_wstrb[i]) begin
                                reg_counter[i*8 +: 8] <= s_axi_wdata[i*8 +: 8];
                            end
                        end
                    end
                    REG_PRESCALER: begin
                        for (i = 0; i < 4; i = i + 1) begin
                            if (s_axi_wstrb[i]) begin
                                reg_prescaler[i*8 +: 8] <= s_axi_wdata[i*8 +: 8];
                            end
                        end
                    end
                    REG_IRQ_EN: begin
                        for (i = 0; i < 4; i = i + 1) begin
                            if (s_axi_wstrb[i]) begin
                                reg_irq_en[i*8 +: 8] <= s_axi_wdata[i*8 +: 8];
                            end
                        end
                    end
                    REG_IRQ_STAT: begin
                        // Mirror clear path for software compatibility.
                        if (s_axi_wstrb[0]) begin
                            if (s_axi_wdata[0]) begin
                                irq_pending <= 1'b0;
                            end
                            if (s_axi_wdata[1]) begin
                                match_event <= 1'b0;
                            end
                        end
                    end
                    default: begin
                        // WI: unknown offsets ignore writes.
                    end
                endcase
            end

            // Software pulse command: reload counter from load value.
            if (ctrl_load_now_pulse) begin
                reg_counter    <= reg_load;
                prescale_count <= 32'd0;
            end

            // Software pulse command: clear IRQ pending flag.
            if (ctrl_clear_irq_pulse) begin
                irq_pending <= 1'b0;
            end

            // Timer counting logic.
            if (reg_ctrl[CTRL_EN_BIT]) begin
                if (reg_ctrl[CTRL_PRESCALE_EN_BIT]) begin
                    if (prescale_count >= reg_prescaler) begin
                        prescale_count <= 32'd0;

                        if (reg_counter == reg_compare) begin
                            match_event <= 1'b1;
                            irq_pending <= 1'b1;

                            if (reg_ctrl[CTRL_AUTO_RELOAD_BIT]) begin
                                reg_counter <= reg_load;
                            end else if (reg_ctrl[CTRL_ONE_SHOT_BIT]) begin
                                reg_ctrl[CTRL_EN_BIT] <= 1'b0;
                            end else begin
                                reg_counter <= reg_counter + 32'd1;
                            end
                        end else begin
                            reg_counter <= reg_counter + 32'd1;
                        end
                    end else begin
                        prescale_count <= prescale_count + 32'd1;
                    end
                end else begin
                    // No prescaler: tick every clock for highest resolution.
                    if (reg_counter == reg_compare) begin
                        match_event <= 1'b1;
                        irq_pending <= 1'b1;

                        if (reg_ctrl[CTRL_AUTO_RELOAD_BIT]) begin
                            reg_counter <= reg_load;
                        end else if (reg_ctrl[CTRL_ONE_SHOT_BIT]) begin
                            reg_ctrl[CTRL_EN_BIT] <= 1'b0;
                        end else begin
                            reg_counter <= reg_counter + 32'd1;
                        end
                    end else begin
                        reg_counter <= reg_counter + 32'd1;
                    end
                end
            end
        end
    end

endmodule
