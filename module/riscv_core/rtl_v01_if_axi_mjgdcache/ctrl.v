`include "defines.v"

// =============================================================================
// Module: ctrl
//
// Function:
//   Centralized stall arbiter for the 5-stage in-order pipeline.
//
// Design idea:
//   Use fixed-priority stall requests from older stages to younger stages.
//   Older-stage stall has higher priority because it protects architectural
//   order and prevents younger instructions from overtaking.
//
// Responsibility:
//   - Merge stallreq_if / stallreq_id / stallreq_ex / stallreq_mem
//   - Generate unified stall[5:0] bus consumed by pipeline registers
// =============================================================================

module ctrl (
	input  wire       rst         ,
	input  wire       stallreq_if ,
	input  wire       stallreq_id ,
	input  wire       stallreq_ex ,
	input  wire       stallreq_mem,
	output reg  [5:0] stall
);

// stall[0] PC
// stall[1] IF
// stall[2] ID
// stall[3] EX
// stall[4] MEM
// stall[5] WB

	always @ (*) begin
		// Priority follows stage age: MEM > EX > ID > IF.
		// Older-stage stall must dominate to preserve in-order retirement.
		// Branch 1: reset clears all stall bits.
		if(rst) begin
			stall = 6'b000000;
		// Branch 2: MEM stall freezes PC..MEM (WB free to retire).
		end else if (stallreq_mem) begin
			stall = 6'b011111;
		// Branch 3: EX stall freezes PC..EX.
		end else if (stallreq_ex) begin
			stall = 6'b001111;
		// Branch 4: ID stall freezes PC..ID.
		end else if (stallreq_id) begin
			stall = 6'b000111;
		// Branch 5: IF stall freezes PC and IF only.
		end else if (stallreq_if) begin
			stall = 6'b000011;
		// Branch 6: no stall requests -> fully running pipeline.
		end else begin
			stall = 6'b000000;
		end
	end // always @ (*)

endmodule