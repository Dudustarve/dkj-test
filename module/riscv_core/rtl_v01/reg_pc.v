`include "defines.v"

// =============================================================================
// Module: reg_pc
//
// Function:
//   Fetch word program counter register and redirect priority point.
//
// Design idea:
//   Priority is fixed as:
//   rst > wb_redirect > id_redirect > hold(stall) > pc+4
//   This guarantees older control-flow events (trap/mret/interrupt in WB)
//   cannot be overridden by younger ID branch redirects.
//
// Responsibility:
//   - Hold next 32-bit aligned fetch word PC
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
			pc_o <= {wb_redirect_pc[31:2], 2'b00};
		// Branch 3: younger redirect from ID (branch/jump) wins over sequential.
		end else if (id_redirect_valid) begin
			pc_o <= {id_redirect_pc[31:2], 2'b00};
		// Branch 4: IF accepted instruction into front-end buffer.
		end else if (if_accept_valid) begin
			pc_o <= {if_accept_next_pc[31:2], 2'b00};
		// Branch 5: no accepted fetch -> hold PC.
		end else begin
			pc_o <= pc_o;
		end
	end

`ifdef SIM
	always @(posedge clk) begin
		if (!rst && pc_o[1:0] != 2'b00) begin
			$display("ASSERTION FAIL [reg_pc]: fetch word PC is not aligned, pc=%h", pc_o);
		end
	end
`endif

endmodule // reg_pc
