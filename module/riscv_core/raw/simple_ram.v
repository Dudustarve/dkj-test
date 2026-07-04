// =============================================================================
// Module: simple_ram
//
// Function:
//   Lightweight single-port RAM model used by dcache and other modules.
//
// Design idea:
//   - Byte-enable write on rising edge
//   - Combinational read output (for backward compatibility with dcache)
//   - Minimal logic for predictable simulation behavior
//
// Responsibility:
//   - Provide local storage array for cache-related modules
//   - Support per-byte write masking for sub-word updates
// =============================================================================

module simple_ram #(
	parameter AddrBusWidth     = 16,
	parameter DataBusByteWidth = 4
) (
	input  wire                          clk   ,
	input  wire                          rst   ,
	input  wire                          re    ,
	input  wire [      AddrBusWidth-1:0] r_addr,
	input  wire                          we    ,
	input  wire [8*DataBusByteWidth-1:0] w_data,
	input  wire [      AddrBusWidth-1:0] w_addr,
	input  wire [  DataBusByteWidth-1:0] w_sel ,
	output wire [8*DataBusByteWidth-1:0] r_data
);

	localparam DATA_W = 8 * DataBusByteWidth;

	reg [DATA_W-1:0] data[(1<<AddrBusWidth)-1:0];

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

	// ---- Read port: combinational (legacy behavior for dcache) ----
	assign r_data = (!rst && re) ? data[r_addr] : {DATA_W{1'b0}};

endmodule // simple_ram
