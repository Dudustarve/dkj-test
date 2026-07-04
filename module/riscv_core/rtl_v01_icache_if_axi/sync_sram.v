// =============================================================================
// Module: sync_sram
//
// Function:
//   Synchronous 1R1W SRAM behavioural model for icache tag/data arrays.
//
// Design idea:
//   - Separate read and write ports so refill write and lookup read can
//     proceed in parallel without structural hazard.
//   - Read is fully synchronous: address sampled on rising edge, r_data
//     available one cycle later.  No combinational read path.
//   - Write is synchronous with per-byte enable (w_sel).
//   - DataBusByteWidth is fully parameterised; no hard-coded 4-byte lanes.
//   - Data array is NOT reset; data content don't-care after power-on.
//   - No read-during-write same-address forwarding inside the RAM;
//     the cache controller must handle bypass externally if needed.
//
// Responsibility:
//   - Provide local storage for icache data RAM instances.
//   - Guarantee deterministic 1-cycle read latency for synthesis & sim.
// =============================================================================

module sync_sram #(
	parameter AddrBusWidth     = 16,
	parameter DataBusByteWidth = 4
) (
	input  wire                          clk   ,
	input  wire                          rst   ,
	// Read port — address sampled on posedge, data out next cycle
	input  wire                          re    ,
	input  wire [      AddrBusWidth-1:0] r_addr,
	// Write port — byte-enable synchronous write
	input  wire                          we    ,
	input  wire [8*DataBusByteWidth-1:0] w_data,
	input  wire [      AddrBusWidth-1:0] w_addr,
	input  wire [  DataBusByteWidth-1:0] w_sel ,
	// Registered read output (valid one cycle after re asserted)
	output reg  [8*DataBusByteWidth-1:0] r_data
);

	localparam DATA_W = 8 * DataBusByteWidth;
	localparam DEPTH  = 1 << AddrBusWidth;

	// Storage array — intentionally NOT reset (data content don't-care).
	reg [DATA_W-1:0] data [0:DEPTH-1];

	// ---- Write port: per-byte enable ----
	integer bi;
	always @(posedge clk) begin
		if (!rst && we) begin
			for (bi = 0; bi < DataBusByteWidth; bi = bi + 1) begin
				if (w_sel[bi])
					data[w_addr][bi*8 +: 8] <= w_data[bi*8 +: 8];
			end
		end
	end

	// ---- Read port: synchronous registered output ----
	// Address is sampled when re=1; output holds last read value otherwise.
	always @(posedge clk) begin
		if (rst) begin
			r_data <= {DATA_W{1'b0}};
		end else if (re) begin
			r_data <= data[r_addr];
		end
		// else: r_data holds previous value (acts like an output register)
	end

endmodule // sync_sram
