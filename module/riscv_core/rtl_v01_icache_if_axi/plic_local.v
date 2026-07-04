`include "defines.v"

module plic_local #(
    parameter integer NUM_SRC = `PLIC_NUM_SRC,
    parameter integer PRIO_WIDTH = `PLIC_PRIO_WIDTH
) (
    input  wire                   clk,
    input  wire                   rst,
    input  wire [NUM_SRC-1:0]     ext_irq_i,
    input  wire                   req_re_i,
    input  wire                   req_we_i,
    input  wire [31:0]            req_addr_i,
    input  wire [31:0]            req_wdata_i,
    input  wire [3:0]             req_wstrb_i,
    output wire [31:0]            rsp_rdata_o,
    output wire                   rsp_busy_o,
    output wire                   rsp_done_o,
    output wire                   rsp_error_o,
    output wire                   meip_o
);

    localparam [31:0] PLIC_PENDING_OFF   = 32'h0000_1000;
    localparam [31:0] PLIC_ENABLE_OFF    = 32'h0000_2000;
    localparam [31:0] PLIC_THRESHOLD_OFF = 32'h0020_0000;
    localparam [31:0] PLIC_CLAIM_OFF     = 32'h0020_0004;

    reg [NUM_SRC-1:0] ext_irq_sync_ff1;
    reg [NUM_SRC-1:0] ext_irq_sync_ff2;

    reg [PRIO_WIDTH-1:0] prio_r [1:NUM_SRC];
    reg [NUM_SRC:1] ip_r;
    reg [NUM_SRC:1] busy_r;
    reg [NUM_SRC:1] enable_r;
    reg [PRIO_WIDTH-1:0] threshold_r;

    reg pending_r;
    reg [31:0] pending_rdata_r;
    reg pending_error_r;

    wire req_valid = req_re_i || req_we_i;
    wire req_fire = req_valid && !pending_r;
    wire [31:0] req_off = req_addr_i - `PLIC_BASE;

    integer i;
    reg [31:0] best_notify_id;
    reg [PRIO_WIDTH-1:0] best_notify_prio;
    reg [31:0] best_claim_id;
    reg [PRIO_WIDTH-1:0] best_claim_prio;

    reg [NUM_SRC:1] ip_n;
    reg [NUM_SRC:1] busy_n;
    reg [NUM_SRC:1] enable_n;
    reg [PRIO_WIDTH-1:0] prio_n [1:NUM_SRC];
    reg [PRIO_WIDTH-1:0] threshold_n;

    reg [31:0] wr_merged;
    reg [31:0] rd_data;
    reg rd_error;

    function [31:0] merge_wstrb;
        input [31:0] old_v;
        input [31:0] new_v;
        input [3:0]  strb;
        begin
            merge_wstrb = old_v;
            if (strb[0]) merge_wstrb[7:0] = new_v[7:0];
            if (strb[1]) merge_wstrb[15:8] = new_v[15:8];
            if (strb[2]) merge_wstrb[23:16] = new_v[23:16];
            if (strb[3]) merge_wstrb[31:24] = new_v[31:24];
        end
    endfunction

    always @(*) begin
        best_notify_id = 32'b0;
        best_notify_prio = {PRIO_WIDTH{1'b0}};
        best_claim_id = 32'b0;
        best_claim_prio = {PRIO_WIDTH{1'b0}};

        for (i = 1; i <= NUM_SRC; i = i + 1) begin
            if (ip_r[i] && enable_r[i] && (prio_r[i] != {PRIO_WIDTH{1'b0}}) && (prio_r[i] > threshold_r)) begin
                if ((prio_r[i] > best_claim_prio) ||
                    ((prio_r[i] == best_claim_prio) && (best_claim_id == 0))) begin
                    best_claim_prio = prio_r[i];
                    best_claim_id = i;
                end
            end

            if (ip_r[i] && enable_r[i] && (prio_r[i] != {PRIO_WIDTH{1'b0}}) && (prio_r[i] > threshold_r)) begin
                if ((prio_r[i] > best_notify_prio) ||
                    ((prio_r[i] == best_notify_prio) && (best_notify_id == 0))) begin
                    best_notify_prio = prio_r[i];
                    best_notify_id = i;
                end
            end
        end
    end

    assign meip_o = (best_notify_id != 0);

    always @(*) begin
        ip_n = ip_r;
        busy_n = busy_r;
        enable_n = enable_r;
        threshold_n = threshold_r;
        for (i = 1; i <= NUM_SRC; i = i + 1) begin
            prio_n[i] = prio_r[i];
        end

        rd_data = 32'b0;
        rd_error = 1'b0;

        if (req_fire) begin
            if (req_off == PLIC_PENDING_OFF) begin
                for (i = 1; i <= NUM_SRC; i = i + 1) begin
                    rd_data[i] = ip_r[i];
                end
            end else if (req_off == PLIC_ENABLE_OFF) begin
                for (i = 1; i <= NUM_SRC; i = i + 1) begin
                    rd_data[i] = enable_r[i];
                end
                if (req_we_i) begin
                    wr_merged = merge_wstrb(rd_data, req_wdata_i, req_wstrb_i);
                    for (i = 1; i <= NUM_SRC; i = i + 1) begin
                        enable_n[i] = wr_merged[i];
                    end
                end
            end else if (req_off == PLIC_THRESHOLD_OFF) begin
                rd_data = threshold_r;
                if (req_we_i) begin
                    wr_merged = merge_wstrb(rd_data, req_wdata_i, req_wstrb_i);
                    threshold_n = wr_merged[PRIO_WIDTH-1:0];
                end
            end else if (req_off == PLIC_CLAIM_OFF) begin
                rd_data = best_claim_id;
                if (req_re_i && (best_claim_id != 0)) begin
                    ip_n[best_claim_id] = 1'b0;
                    busy_n[best_claim_id] = 1'b1;
                end
                if (req_we_i) begin
                    wr_merged = merge_wstrb(32'b0, req_wdata_i, req_wstrb_i);
                    if ((wr_merged >= 1) && (wr_merged <= NUM_SRC)) begin
                        busy_n[wr_merged] = 1'b0;
                    end
                end
            end else if ((req_off[31:12] == 20'h0) && (req_off[11:2] >= 10'd1) && (req_off[11:2] <= NUM_SRC)) begin
                rd_data = prio_r[req_off[11:2]];
                if (req_we_i) begin
                    wr_merged = merge_wstrb(rd_data, req_wdata_i, req_wstrb_i);
                    prio_n[req_off[11:2]] = wr_merged[PRIO_WIDTH-1:0];
                end
            end else begin
                rd_error = 1'b1;
            end
        end

        for (i = 1; i <= NUM_SRC; i = i + 1) begin
            if (ext_irq_sync_ff2[i-1] && !ip_n[i] && !busy_n[i]) begin
                ip_n[i] = 1'b1;
            end
        end
    end

    assign rsp_rdata_o = pending_rdata_r;
    assign rsp_busy_o = pending_r;
    assign rsp_done_o = pending_r;
    assign rsp_error_o = pending_r && pending_error_r;

    always @(posedge clk) begin
        if (rst) begin
            ext_irq_sync_ff1 <= {NUM_SRC{1'b0}};
            ext_irq_sync_ff2 <= {NUM_SRC{1'b0}};
            ip_r <= {NUM_SRC{1'b0}};
            busy_r <= {NUM_SRC{1'b0}};
            enable_r <= {NUM_SRC{1'b0}};
            threshold_r <= {PRIO_WIDTH{1'b0}};
            pending_r <= 1'b0;
            pending_rdata_r <= 32'b0;
            pending_error_r <= 1'b0;
            for (i = 1; i <= NUM_SRC; i = i + 1) begin
                prio_r[i] <= {PRIO_WIDTH{1'b0}};
            end
        end else begin
            ext_irq_sync_ff1 <= ext_irq_i;
            ext_irq_sync_ff2 <= ext_irq_sync_ff1;

            ip_r <= ip_n;
            busy_r <= busy_n;
            enable_r <= enable_n;
            threshold_r <= threshold_n;
            for (i = 1; i <= NUM_SRC; i = i + 1) begin
                prio_r[i] <= prio_n[i];
            end

            if (pending_r) begin
                pending_r <= 1'b0;
            end

            if (req_fire) begin
                pending_r <= 1'b1;
                pending_rdata_r <= req_re_i ? rd_data : 32'b0;
                pending_error_r <= rd_error;
            end
        end
    end

endmodule
