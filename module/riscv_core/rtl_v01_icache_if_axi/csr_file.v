`include "defines.v"

// =============================================================================
// Module: csr_file
//
// Function:
//   Minimal M-mode CSR storage and trap-state update engine.
//
// Design idea:
//   Keep CSR behavior minimal but architecturally correct for this scope:
//   direct mtvec, M-mode only, WB-driven CSR write, trap/MRET state machine.
//
// Responsibility:
//   - Provide CSR read interface for ID decode
//   - Accept WB CSR writes
//   - Perform trap entry and MRET state transitions for mstatus/mepc/mcause
// =============================================================================

module csr_file (
    input  wire        clk,
    input  wire        rst,
    input  wire        msip_i,
    input  wire        mtip_i,
    input  wire        meip_i,

    input  wire [11:0] raddr_i,
    output reg  [31:0] rdata_o,
    output reg         raddr_legal_o,

    input  wire        wb_csr_we_i,
    input  wire [11:0] wb_csr_addr_i,
    input  wire [31:0] wb_csr_wdata_i,

    input  wire        trap_enter_i,
    input  wire [31:0] trap_mepc_i,
    input  wire [31:0] trap_mcause_i,
    input  wire [31:0] trap_mtval_i,

    input  wire        mret_i,

    output wire [31:0] mtvec_o,
    output wire [31:0] mepc_o,
    output wire        mstatus_mie_o,
    output wire        mstatus_mpie_o,
    output wire        mie_msie_o,
    output wire        mie_mtie_o,
    output wire        mie_meie_o,
    output wire        mip_msip_o,
    output wire        mip_mtip_o,
    output wire        mip_meip_o
);

    // Minimal M-mode CSR set.
    // Unimplemented fields are read as zero and writes are ignored,
    // matching a simple WARL-style behavior for this project scope.

    reg [31:0] mstatus_r;
    reg [31:0] mie_r;
    reg [31:0] mtvec_r;
    reg [31:0] mscratch_r;
    reg [31:0] mepc_r;
    reg [31:0] mcause_r;
    reg [31:0] mtval_r;

    reg [31:0] mstatus_n;
    reg [31:0] mie_n;
    reg [31:0] mtvec_n;
    reg [31:0] mscratch_n;
    reg [31:0] mepc_n;
    reg [31:0] mcause_n;
    reg [31:0] mtval_n;

    // mip is external-only in this implementation.
    // Software cannot write mip here.
    wire [31:0] mip_w = {20'b0, meip_i, 3'b0, mtip_i, 3'b0, msip_i, 3'b0};

    // Direct mode only: low bits forced to 0.
    assign mtvec_o = {mtvec_r[31:2], 2'b00};
    assign mepc_o = {mepc_r[31:2], 2'b00};
    assign mstatus_mie_o = mstatus_r[3];
    assign mstatus_mpie_o = mstatus_r[7];
    assign mie_msie_o = mie_r[`MIP_MSIP_BIT];
    assign mie_mtie_o = mie_r[7];
    assign mie_meie_o = mie_r[`MIP_MEIP_BIT];
    assign mip_msip_o = msip_i;
    assign mip_mtip_o = mtip_i;
    assign mip_meip_o = meip_i;

    // Combinational CSR read path used by ID decode.
    // Illegal address is reported so ID can raise illegal-instruction trap.
    always @(*) begin
        rdata_o = 32'b0;
        raddr_legal_o = 1'b1;
        // Branch set: implemented CSR address decode.
        case (raddr_i)
            // mstatus (RV32): only expose MPP[12:11], MPIE[7], MIE[3].
            // Other bits are hard-wired to 0 in this minimal M-mode design.
            12'h300: rdata_o = {
                19'b0,          // [31:13] unimplemented
                mstatus_r[12:11], // [12:11] MPP
                3'b0,           // [10:8]  unimplemented
                mstatus_r[7],   // [7]     MPIE
                3'b0,           // [6:4]   unimplemented
                mstatus_r[3],   // [3]     MIE
                3'b0            // [2:0]   unimplemented
            };
            12'h304: rdata_o = {20'b0, mie_r[11], 3'b0, mie_r[7], 3'b0, mie_r[3], 3'b0};
            12'h305: rdata_o = {mtvec_r[31:2], 2'b00};
            12'h340: rdata_o = mscratch_r;
            12'h341: rdata_o = {mepc_r[31:2], 2'b00};
            12'h342: rdata_o = mcause_r;
            12'h343: rdata_o = mtval_r;
            12'h344: rdata_o = mip_w;
            12'h301: rdata_o = 32'h4000_1120; // RV32IMF
            12'hF11: rdata_o = 32'h0000_0000; // mvendorid
            12'hF12: rdata_o = 32'h0000_0000; // marchid
            12'hF13: rdata_o = 32'h0000_0000; // mimpid
            12'hF14: rdata_o = 32'h0000_0000; // mhartid
            default: begin
                // Unimplemented CSR address is considered illegal access.
                rdata_o = 32'b0;
                raddr_legal_o = 1'b0;
            end
        endcase
    end

    always @(posedge clk) begin
        // Branch 1: reset to deterministic machine-mode baseline.
        if (rst) begin
            mstatus_r <= 32'h0000_1800;
            mie_r <= 32'b0;
            mtvec_r <= 32'b0;
            mscratch_r <= 32'b0;
            mepc_r <= 32'b0;
            mcause_r <= 32'b0;
            mtval_r <= 32'b0;
        end else begin
            mstatus_n  = mstatus_r;
            mie_n      = mie_r;
            mtvec_n    = mtvec_r;
            mscratch_n = mscratch_r;
            mepc_n     = mepc_r;
            mcause_n   = mcause_r;
            mtval_n    = mtval_r;

            // Step 1: apply normal WB CSR write side effect first.
            if (wb_csr_we_i) begin
                case (wb_csr_addr_i)
                    12'h300: begin
                        // mstatus: implement MIE (bit 3), MPIE (bit 7), MPP (bits 12:11).
                        // MPP is WARL: only 2'b11 (M-mode) is supported in this implementation.
                        // Writes of other values are ignored; reads always return 2'b11.
                        mstatus_n[3] = wb_csr_wdata_i[3];
                        mstatus_n[7] = wb_csr_wdata_i[7];
                        mstatus_n[12:11] = 2'b11;  // Hard-wired to M-mode (WARL)
                    end
                    12'h304: begin
                        // mie: implement MSIE (bit 3), MTIE (bit 7), MEIE (bit 11).
                        mie_n[`MIP_MSIP_BIT] = wb_csr_wdata_i[`MIP_MSIP_BIT];
                        mie_n[`MIP_MTIP_BIT] = wb_csr_wdata_i[`MIP_MTIP_BIT];
                        mie_n[`MIP_MEIP_BIT] = wb_csr_wdata_i[`MIP_MEIP_BIT];
                    end
                    12'h305: begin
                        // mtvec: Direct mode only (MODE=0), low 2 bits hard-wired to 0.
                        mtvec_n = {wb_csr_wdata_i[31:2], 2'b00};
                    end
                    12'h340: begin
                        // mscratch: full 32-bit read/write.
                        mscratch_n = wb_csr_wdata_i;
                    end
                    12'h341: begin
                        // mepc: low 2 bits hard-wired to 0 (IALIGN=32).
                        mepc_n = {wb_csr_wdata_i[31:2], 2'b00};
                    end
                    12'h342: begin
                        // mcause: full 32-bit read/write.
                        // bit 31 = interrupt flag, bits 30:0 = cause code.
                        mcause_n = wb_csr_wdata_i;
                    end
                    12'h343: begin
                        // mtval: full 32-bit read/write.
                        // Written with faulting instruction or bad address on trap.
                        mtval_n = wb_csr_wdata_i;
                    end
                    default: begin
                        // Unimplemented CSR: write is ignored.
                    end
                endcase
            end

            // Step 2: apply MRET restore.
            // MRET reads MPIE from the pre-update mstatus_r value, not mstatus_n.
            // This ensures correct behavior even when wb_csr_we_i writes mstatus in the same cycle.
            if (mret_i) begin
                mstatus_n[3] = mstatus_r[7];    // MIE <= old MPIE (from pre-update state)
                mstatus_n[7] = 1'b1;            // MPIE <= 1 (per spec)
                mstatus_n[12:11] = 2'b11;       // MPP <= M-mode (WARL, only supported value)
            end

            // Step 3: apply trap entry after retire effects.
            if (trap_enter_i) begin
                mepc_n = {trap_mepc_i[31:2], 2'b00};
                mcause_n = trap_mcause_i;
                mtval_n = trap_mtval_i;
                mstatus_n[7] = mstatus_n[3];
                mstatus_n[3] = 1'b0;
                mstatus_n[12:11] = 2'b11;
            end

            mstatus_r <= mstatus_n;
            mie_r <= mie_n;
            mtvec_r <= mtvec_n;
            mscratch_r <= mscratch_n;
            mepc_r <= mepc_n;
            mcause_r <= mcause_n;
            mtval_r <= mtval_n;
        end
    end

endmodule
