`include "defines.v"

// =============================================================================
// Module: csr_fp
//
// Function:
//   Floating-point CSR file for RV32F (fflags/frm/fcsr).
//
// Notes:
//   - fflags are sticky and ORed with new exception flags.
//   - CSR writes are applied first, then exception OR to avoid losing flags.
// =============================================================================

module csr_fp (
    input  wire        clk,
    input  wire        rst,
    input  wire [11:0] raddr_i,
    output reg  [31:0] rdata_o,
    output reg         raddr_legal_o,
    input  wire        wb_csr_we_i,
    input  wire [11:0] wb_csr_addr_i,
    input  wire [31:0] wb_csr_wdata_i,
    input  wire        fflags_we_i,
    input  wire [4:0]  fflags_set_i,
    output wire [2:0]  frm_o,
    output wire [4:0]  fflags_o
);

    reg [4:0] fflags_r;
    reg [2:0] frm_r;
    reg [4:0] fflags_n;
    reg [2:0] frm_n;

    assign frm_o = frm_r;
    assign fflags_o = fflags_r;

    always @(*) begin
        rdata_o = 32'b0;
        raddr_legal_o = 1'b1;
        case (raddr_i)
            12'h001: rdata_o = {27'b0, fflags_r};
            12'h002: rdata_o = {29'b0, frm_r};
            12'h003: rdata_o = {24'b0, frm_r, fflags_r};
            default: begin
                rdata_o = 32'b0;
                raddr_legal_o = 1'b0;
            end
        endcase
    end

    always @(posedge clk) begin
        if (rst) begin
            fflags_r <= 5'b0;
            frm_r <= 3'b0;
        end else begin
            fflags_n = fflags_r;
            frm_n = frm_r;

            if (wb_csr_we_i) begin
                case (wb_csr_addr_i)
                    12'h001: fflags_n = wb_csr_wdata_i[4:0];
                    12'h002: frm_n = wb_csr_wdata_i[2:0];
                    12'h003: begin
                        frm_n = wb_csr_wdata_i[7:5];
                        fflags_n = wb_csr_wdata_i[4:0];
                    end
                    default: begin
                    end
                endcase
            end

            // Step 2: OR in new exception flags after CSR writes.
            if (fflags_we_i)
                fflags_n = fflags_n | fflags_set_i;

            fflags_r <= fflags_n;
            frm_r <= frm_n;
        end
    end

endmodule
