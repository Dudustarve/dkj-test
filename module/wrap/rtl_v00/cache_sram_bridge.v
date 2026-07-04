// =============================================================================
// Module: cache_sram_bridge
//
// Bridge cache memory interface to S55NLLGSPH_X512Y16D32_BW SRAM macro.
//
// cache side protocol:
//   mem_rw_flag == 2'b01 : read request
//   mem_rw_flag == 2'b10 : write request
//   mem_rw_flag == 2'b00 : idle
//   mem_addr is byte address, valid request requires mem_addr[1:0] == 2'b00
//
// Address mapping:
//   SRAM uses word address, so RAM_ADDR = mem_addr[14:2]
//
// Write-mask mapping:
//   cache mask is byte-level, active-high (1 means write this byte)
//   SRAM BWEN is bit-level, active-low (0 means write this bit)
//   mem_write_mask[0] -> D[7:0], ... mem_write_mask[3] -> D[31:24]
//
// Timing note (continuous refill support):
//   SRAM command path is combinational pass-through from current cache request,
//   so SRAM samples it on the very next rising edge without extra command staging.
//
//   Example: two continuous reads
//   - Cycle N (before edge): cache drives READ(A0)
//   - Rising edge N:
//       SRAM samples READ(A0)
//       bridge sets resp_valid_d <= 1
//   - Between N and N+1:
//       SRAM outputs data(A0) on RAM_RDATA
//       bridge outputs mem_done=1, mem_read_data=RAM_RDATA
//       cache can combinationally generate next READ(A1)
//   - Rising edge N+1:
//       SRAM samples READ(A1)
//       bridge again sets resp_valid_d <= 1
//
//   Therefore:
//   - one request can be accepted every cycle
//   - mem_done is previous-cycle req_valid delayed by one cycle
//   - mem_busy is fixed 0 (no backpressure)
// =============================================================================

module cache_sram_bridge (
    input         clk,
    input         rst,

    input  [1:0]  mem_rw_flag,
    input  [31:0] mem_addr,
    output [31:0] mem_read_data,
    input  [31:0] mem_write_data,
    input  [3:0]  mem_write_mask,
    output        mem_busy,
    output        mem_done
);

// -----------------------------------------------------------------------------
// Request decode (raw, before reset masking)
// -----------------------------------------------------------------------------
wire raw_req_read;
wire raw_req_write;
wire raw_req_valid;

assign raw_req_read  = (mem_rw_flag == 2'b01);
assign raw_req_write = (mem_rw_flag == 2'b10);
assign raw_req_valid = raw_req_read | raw_req_write;

// -----------------------------------------------------------------------------
// Reset-masked request signals
// During rst=1, all requests are suppressed to prevent SRAM access.
// -----------------------------------------------------------------------------
wire req_read;
wire req_write;
wire req_valid;

assign req_read  = (!rst) & raw_req_read;
assign req_write = (!rst) & raw_req_write;
assign req_valid = (!rst) & raw_req_valid;

// -----------------------------------------------------------------------------
// SRAM interface signals
// -----------------------------------------------------------------------------
wire         RAM_CLK;
reg          RAM_CEN;
reg          RAM_WEN;
reg  [31:0]  RAM_BWEN;
reg  [12:0]  RAM_ADDR;
reg  [31:0]  RAM_WDATA;
wire [31:0]  RAM_RDATA;

assign RAM_CLK = clk;

// -----------------------------------------------------------------------------
// Command path to SRAM: combinational pass-through from current request
// -----------------------------------------------------------------------------
always @(*) begin
    if (req_valid) begin
        RAM_CEN  = 1'b0;
        RAM_ADDR = mem_addr[14:2];

        if (req_read) begin
            RAM_WEN   = 1'b1;
            RAM_BWEN  = 32'hFFFF_FFFF;
            RAM_WDATA = 32'b0;
        end
        else begin
            RAM_WEN   = 1'b0;
            RAM_BWEN  = { {8{~mem_write_mask[3]}},
                          {8{~mem_write_mask[2]}},
                          {8{~mem_write_mask[1]}},
                          {8{~mem_write_mask[0]}} };
            RAM_WDATA = mem_write_data;
        end
    end
    else begin
        RAM_CEN   = 1'b1;
        RAM_WEN   = 1'b1;
        RAM_BWEN  = 32'hFFFF_FFFF;
        RAM_ADDR  = 13'b0;
        RAM_WDATA = 32'b0;
    end
end

// -----------------------------------------------------------------------------
// One-cycle response valid marker
// -----------------------------------------------------------------------------
reg resp_valid_d;
reg resp_read_d;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        resp_valid_d <= 1'b0;
        resp_read_d  <= 1'b0;
    end
    else begin
        resp_valid_d <= req_valid;
        resp_read_d  <= req_read;
    end
end

// mem_done: delayed one cycle from accepted request
assign mem_done = resp_valid_d;

// No backpressure: bridge accepts one request every cycle
assign mem_busy = 1'b0;

// mem_read_data is valid only during read completion cycle (resp_read_d=1).
// During write completion cycle, mem_read_data is driven to 0, ensuring
// clean semantics: upstream should only sample mem_read_data when mem_done=1
// and the original request was a read.
assign mem_read_data = resp_read_d ? RAM_RDATA : 32'b0;

// -----------------------------------------------------------------------------
// SRAM macro instance
// -----------------------------------------------------------------------------
S55NLLGSPH_X512Y16D32_BW u_ram_8192_32(
    .CLK  ( RAM_CLK   ),
    .CEN  ( RAM_CEN   ),
    .WEN  ( RAM_WEN   ),
    .BWEN ( RAM_BWEN  ),
    .A    ( RAM_ADDR  ),
    .D    ( RAM_WDATA ),
    .Q    ( RAM_RDATA )
);

// -----------------------------------------------------------------------------
// Simulation-only guards (clock-triggered to avoid combinational spam)
// -----------------------------------------------------------------------------
`ifndef SYNTHESIS
always @(posedge clk) begin
    if (!rst) begin
        if (mem_rw_flag == 2'b11) begin
            $display("[cache_sram_bridge][WARN] invalid mem_rw_flag=2'b11 at t=%0t", $time);
        end

        if (req_valid && (mem_addr[1:0] != 2'b00)) begin
            $display("[cache_sram_bridge][WARN] unaligned mem_addr=0x%08h at t=%0t", mem_addr, $time);
        end

        if (req_valid && (mem_addr[31:15] != 17'b0)) begin
            $display("[cache_sram_bridge][WARN] address out of 32KB SRAM range, mem_addr=0x%08h at t=%0t", mem_addr, $time);
        end
    end
end
`endif

endmodule
