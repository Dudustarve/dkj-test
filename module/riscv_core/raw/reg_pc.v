`include "defines.v"

// =============================================================================
// Module: reg_pc
//
// Function:
//   Program counter register and redirect priority point.
//
// Design idea:
//   Priority is fixed as:
//   rst > wb_redirect > id_redirect > hold(stall) > pc+4
//   This guarantees older control-flow events (trap/mret/interrupt in WB)
//   cannot be overridden by younger ID branch redirects.
//
// Responsibility:
//   - Hold current fetch PC
//   - Apply redirects in strict age-based order
//   - Freeze sequential increment when pipeline requests stall
// =============================================================================
module reg_pc (
	input  wire                clk     ,
	input  wire                rst     ,
	input  wire                wb_redirect_valid,
	input  wire [`InstAddrBus] wb_redirect_pc,		
	input  wire                id_redirect_valid,
	input  wire [`InstAddrBus] id_redirect_pc,
	input  wire                if_accept_valid,
	input  wire [`InstAddrBus] if_accept_next_pc,
	output reg  [`InstAddrBus] pc_o
);

	always @(posedge clk) begin
		// Branch 1: reset drives PC to boot address.
		if (rst) begin
			pc_o <= 32'h0;
		// Branch 2: oldest redirect from WB (trap/mret/interrupt) wins.
		end else if (wb_redirect_valid) begin
			pc_o <= wb_redirect_pc;
		// Branch 3: younger redirect from ID (branch/jump) wins over sequential.
		end else if (id_redirect_valid) begin
			pc_o <= id_redirect_pc;
		// Branch 4: IF accepted instruction into front-end buffer.
		end else if (if_accept_valid) begin
			pc_o <= if_accept_next_pc;
		// Branch 5: no accepted fetch -> hold PC.
		end else begin
			pc_o <= pc_o;
		end
	end

endmodule // reg_pc

