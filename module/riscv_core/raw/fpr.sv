`include "defines.v"

// =============================================================================
// Module: fpr
//
// Function:
//   Floating-point register file (f0-f31) for RV32F core.
//
// Design idea:
//   - Synchronous write, combinational read
//   - 3 read ports to support FMA (rs1/rs2/rs3)
//   - Same-cycle write-through on all read ports
//
// Responsibility:
//   - Store architectural FPR state
//   - Provide operands for FP decode/execute
// =============================================================================

module fpr (
    input  wire               clk,
    input  wire               rst,
    input  wire               we,
    input  wire [`RegAddrBus] waddr,
    input  wire [    `RegBus] wdata,
    input  wire               re1,
    input  wire [`RegAddrBus] raddr1,
    output reg  [    `RegBus] rdata1,
    input  wire               re2,
    input  wire [`RegAddrBus] raddr2,
    output reg  [    `RegBus] rdata2,
    input  wire               re3,
    input  wire [`RegAddrBus] raddr3,
    output reg  [    `RegBus] rdata3
);

    reg[`RegBus] regs[0:`RegNum-1];

    integer i;
    always @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < `RegNum; i = i + 1)
                regs[i] <= 32'b0;
        end else begin
            if (we) begin
                regs[waddr] <= wdata;
            end
        end
    end

    always @(*) begin
        if (rst || !re1) begin
            rdata1 = 32'b0;
        end else if (we && (raddr1 == waddr)) begin
            rdata1 = wdata;
        end else begin
            rdata1 = regs[raddr1];
        end
    end

    always @(*) begin
        if (rst || !re2) begin
            rdata2 = 32'b0;
        end else if (we && (raddr2 == waddr)) begin
            rdata2 = wdata;
        end else begin
            rdata2 = regs[raddr2];
        end
    end

    always @(*) begin
        if (rst || !re3) begin
            rdata3 = 32'b0;
        end else if (we && (raddr3 == waddr)) begin
            rdata3 = wdata;
        end else begin
            rdata3 = regs[raddr3];
        end
    end

endmodule
