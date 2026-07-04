`include "defines.v"

// =============================================================================
// Module: regfile
//
// Function:
//   Integer register file (x0-x31) for RV32I core.
//
// Design idea:
//   - Synchronous write, combinational read
//   - x0 hard-wired to zero
//   - Simple same-cycle write-through on read ports to reduce hazards
//
// Responsibility:
//   - Store architectural GPR state
//   - Provide two read operands for ID stage
//   - Accept committed writeback from WB stage
// =============================================================================

module regfile (
	input  wire               clk   ,
	input  wire               rst   ,
	input  wire               we    ,
	input  wire [`RegAddrBus] waddr ,
	input  wire [    `RegBus] wdata ,
	input  wire               re1   ,
	input  wire [`RegAddrBus] raddr1,
	output reg  [    `RegBus] rdata1,
	input  wire               re2   ,
	input  wire [`RegAddrBus] raddr2,
	output reg  [    `RegBus] rdata2
);

	reg[`RegBus]  regs[0:`RegNum-1];

	// Write port.
	// Reset explicitly clears all entries for deterministic simulation startup.
	// x0 is hard-wired by write inhibit instead of dedicated storage logic.
	integer i;
	always @ (posedge clk) begin
		// Branch 1: reset clears all architectural registers.
		if (rst) begin
			for (i = 0; i < `RegNum; i = i + 1)
				regs[i] <= 32'b0;
		end else begin
			// x0 cannot be written
			// Branch 2: normal write when write-enable and waddr!=x0.
			if (we && waddr != 0) begin
				//$display("WRITE REGISTER FILE: x%d = %h", waddr, wdata);
				regs[waddr] <= wdata;
			end
			// Branch 3: otherwise keep register array unchanged.
		end
	end

	// Read port 1.
	// Write-through when raddr==waddr avoids an extra RAW bubble for same-cycle
	// read/write to the same architectural register.
	always @ (*) begin
		// Branch 1: reset/disabled/x0 read -> constant zero.
		if (rst || !re1 || raddr1 == 0) begin
			rdata1 = 0;
		// Branch 2: same-cycle RAW forwarding from write port.
		end else if (we && raddr1 == waddr) begin
			rdata1 = wdata;
		// Branch 3: standard register array read.
		end else begin
			rdata1 = regs[raddr1];
		end
	end

	// Read port 2 uses the same policy as port 1 for symmetry.
	always @ (*) begin
		// Branch 1: reset/disabled/x0 read -> constant zero.
		if (rst || !re2 || raddr2 == 0) begin
			rdata2 = 0;
		// Branch 2: same-cycle RAW forwarding from write port.
		end else if (we && raddr2 == waddr) begin
			rdata2 = wdata;
		// Branch 3: standard register array read.
		end else begin
			rdata2 = regs[raddr2];
		end
	end

endmodule // regfile