`include "defines.v"

module clint_local (
    input  wire        clk,
    input  wire        rst,
    input  wire        req_re_i,
    input  wire        req_we_i,
    input  wire [31:0] req_addr_i,
    input  wire [31:0] req_wdata_i,
    input  wire [3:0]  req_wstrb_i,
    output wire [31:0] rsp_rdata_o,
    output wire        rsp_busy_o,
    output wire        rsp_done_o,
    output wire        rsp_error_o,
    output wire        msip_o,
    output wire        mtip_o
);

    localparam [31:0] CLINT_MSIP_OFF      = 32'h0000;
    localparam [31:0] CLINT_MTIMECMP_LOFF = 32'h4000;
    localparam [31:0] CLINT_MTIMECMP_HOFF = 32'h4004;
    localparam [31:0] CLINT_MTIME_LOFF    = 32'hBFF8;
    localparam [31:0] CLINT_MTIME_HOFF    = 32'hBFFC;

    reg [31:0] msip_r;
    reg [63:0] mtime_r;
    reg [63:0] mtimecmp_r;

    reg        pending_r;
    reg [31:0] pending_rdata_r;
    reg        pending_error_r;

    wire req_valid = req_re_i || req_we_i;
    wire req_fire = req_valid && !pending_r;
    wire [31:0] req_off = req_addr_i - `CLINT_BASE;

    wire off_is_msip = (req_off == CLINT_MSIP_OFF);
    wire off_is_mtimecmp_lo = (req_off == CLINT_MTIMECMP_LOFF);
    wire off_is_mtimecmp_hi = (req_off == CLINT_MTIMECMP_HOFF);
    wire off_is_mtime_lo = (req_off == CLINT_MTIME_LOFF);
    wire off_is_mtime_hi = (req_off == CLINT_MTIME_HOFF);
    wire req_legal_off = off_is_msip || off_is_mtimecmp_lo || off_is_mtimecmp_hi || off_is_mtime_lo || off_is_mtime_hi;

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

    assign msip_o = msip_r[0];
    assign mtip_o = (mtime_r >= mtimecmp_r);

    assign rsp_rdata_o = pending_rdata_r;
    assign rsp_busy_o = pending_r;
    assign rsp_done_o = pending_r;
    assign rsp_error_o = pending_r && pending_error_r;

    always @(posedge clk) begin
        if (rst) begin
            msip_r <= 32'b0;
            mtime_r <= 64'b0;
            mtimecmp_r <= 64'hFFFF_FFFF_FFFF_FFFF;
            pending_r <= 1'b0;
            pending_rdata_r <= 32'b0;
            pending_error_r <= 1'b0;
        end else begin
            if (pending_r) begin
                pending_r <= 1'b0;
            end

            if (!(req_fire && req_we_i && (off_is_mtime_lo || off_is_mtime_hi))) begin
                mtime_r <= mtime_r + 64'd1;
            end

            if (req_fire) begin
                pending_r <= 1'b1;
                pending_error_r <= 1'b0;
                pending_rdata_r <= 32'b0;

                if (!req_legal_off) begin
                    pending_error_r <= 1'b1;
                end else begin
                    if (req_re_i) begin
                        if (off_is_msip) pending_rdata_r <= {31'b0, msip_r[0]};
                        if (off_is_mtimecmp_lo) pending_rdata_r <= mtimecmp_r[31:0];
                        if (off_is_mtimecmp_hi) pending_rdata_r <= mtimecmp_r[63:32];
                        if (off_is_mtime_lo) pending_rdata_r <= mtime_r[31:0];
                        if (off_is_mtime_hi) pending_rdata_r <= mtime_r[63:32];
                    end

                    if (req_we_i) begin
                        if (off_is_msip) begin
                            if (req_wstrb_i[0]) begin
                                msip_r[0] <= req_wdata_i[0];
                            end
                        end
                        if (off_is_mtimecmp_lo) begin
                            mtimecmp_r[31:0] <= merge_wstrb(mtimecmp_r[31:0], req_wdata_i, req_wstrb_i);
                        end
                        if (off_is_mtimecmp_hi) begin
                            mtimecmp_r[63:32] <= merge_wstrb(mtimecmp_r[63:32], req_wdata_i, req_wstrb_i);
                        end
                        if (off_is_mtime_lo) begin
                            mtime_r[31:0] <= merge_wstrb(mtime_r[31:0], req_wdata_i, req_wstrb_i);
                        end
                        if (off_is_mtime_hi) begin
                            mtime_r[63:32] <= merge_wstrb(mtime_r[63:32], req_wdata_i, req_wstrb_i);
                        end
                    end
                end
            end
        end
    end

endmodule
