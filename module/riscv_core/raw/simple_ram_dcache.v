// =============================================================================
// Module: simple_ram
//
// Function:
//   Lightweight synchronous single-port RAM model used by cache internals.
//
// Design idea:
//   - Byte-enable write on rising edge
//   - Registered read output on rising edge
//   - Minimal logic for predictable simulation behavior
//
// Responsibility:
//   - Provide local storage array for simple/cache-related modules
//   - Support per-byte write masking for sub-word updates
// =============================================================================

module simple_ram_dcache #(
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

	reg [8*DataBusByteWidth-1:0] data[(1<<AddrBusWidth)-1:0];
	reg [8*DataBusByteWidth-1:0] r_data_r;

	always @ (posedge clk) begin
		if (rst) begin
			r_data_r <= {8*DataBusByteWidth{1'b0}};
		end else begin
			if (we) begin
				if(w_sel[0]) data[w_addr][7:0] <= w_data[7:0];
				if(w_sel[1]) data[w_addr][15:8] <= w_data[15:8];
				if(w_sel[2]) data[w_addr][23:16] <= w_data[23:16];
				if(w_sel[3]) data[w_addr][31:24] <= w_data[31:24];
			end
			if (re)
				r_data_r <= data[r_addr];
		end
	end

	assign r_data = r_data_r;

endmodule // simple_ram