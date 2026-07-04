// This file is based on Zhekai Zhang's cache.v and refactored as pure dcache core
// =============================================================================
// Module: dcache
//
// Function:
//   Set-associative data cache core (write-back + write-allocate).
//
// Design idea:
//   Keep dcache as pure cache-array/miss-engine logic only.
//   Store buffer must be externalized by upper wrapper/top-level.
//
// Responsibility:
//   - Serve load/store requests on hit
//   - Handle dirty victim write-back on replacement
//   - Handle line refill on miss
// =============================================================================

`include "defines.v"
`include "utility.v"

module dcache #(
	parameter WORD_SELECT_BIT = 3, // block size: 2^3 * 4 = 32 bytes
	parameter INDEX_BIT       = 4, // block count: 2^2 = 4
	parameter NASSOC          = 4
) (
	input             clk           ,
	input             rst           ,
	// from upper layer
	input      [ 1:0] rw_flag_      , // [0] read, [1] write
	input      [31:0] addr_         ,
	output     [31:0] read_data     ,
	input      [31:0] write_data_   ,
	input      [ 3:0] write_mask_   ,
	output reg        busy          ,
	output            done          ,
	input             flush_flag    ,
	input      [31:0] flush_addr    ,
	// to lower memory
	output reg [ 1:0] mem_rw_flag   ,
	output reg [31:0] mem_addr      ,
	input      [31:0] mem_read_data ,
	output reg [31:0] mem_write_data,
	output reg [ 3:0] mem_write_mask,
	input             mem_busy      ,
	input             mem_done
`ifdef PMU_EN
	,
	output wire        pmu_access_pulse_o,
	output wire        pmu_read_access_pulse_o,
	output wire        pmu_write_access_pulse_o,
	output wire        pmu_read_hit_pulse_o,
	output wire        pmu_read_miss_pulse_o,
	output wire        pmu_write_hit_pulse_o,
	output wire        pmu_write_miss_pulse_o,
	output wire        pmu_refill_start_pulse_o,
	output wire        pmu_read_refill_start_pulse_o,
	output wire        pmu_write_refill_start_pulse_o,
	output wire        pmu_writeback_start_pulse_o,
	output wire        pmu_mem_read_req_pulse_o,
	output wire        pmu_mem_write_req_pulse_o,
	output wire        pmu_busy_level_o
`endif
);

	localparam TAG_BIT         = 32 - 2 - INDEX_BIT - WORD_SELECT_BIT;
	localparam BYTE_SELECT_BIT = WORD_SELECT_BIT + 2;
	localparam SET_SELECT_BIT  = `CLOG2(NASSOC);
	localparam NBLOCK          = 1 << INDEX_BIT;
	localparam NWORD           = 1 << WORD_SELECT_BIT;

	localparam [2:0] STATE_IDLE        = 3'd0;
	localparam [2:0] STATE_WB_REQ      = 3'd1;
	localparam [2:0] STATE_WB_WAIT     = 3'd2;
	localparam [2:0] STATE_REFILL_REQ  = 3'd3;
	localparam [2:0] STATE_REFILL_WAIT = 3'd4;
	localparam [2:0] STATE_APPLY_WRITE = 3'd5;

	// Pending request shadow registers.
	reg [1:0]  pending_rw_flag;
	reg [31:0] pending_addr;
	reg [31:0] pending_write_data;
	reg [3:0]  pending_write_mask;

	wire [1:0]  rw_flag       = busy ? pending_rw_flag    : rw_flag_;
	wire [31:0] addr          = busy ? pending_addr       : addr_;
	wire [31:0] write_data_in = busy ? pending_write_data : write_data_;
	wire [3:0]  write_mask_in = busy ? pending_write_mask : write_mask_;

	wire [TAG_BIT-1:0]         addr_tag   = addr[31:31-TAG_BIT+1];
	wire [INDEX_BIT-1:0]       addr_index = addr[BYTE_SELECT_BIT+INDEX_BIT-1:BYTE_SELECT_BIT];
	wire [WORD_SELECT_BIT-1:0] addr_ws    = addr[WORD_SELECT_BIT+2-1:2];

	reg [TAG_BIT-1:0]         tag  [NASSOC-1:0][NBLOCK-1:0];
	reg                       valid[NASSOC-1:0][NBLOCK-1:0];
	reg                       dirty[NASSOC-1:0][NBLOCK-1:0];
	reg [SET_SELECT_BIT-1:0]  recuse[NASSOC-1:0][NBLOCK-1:0];
	reg [SET_SELECT_BIT-1:0]  recent_use_counter[NBLOCK-1:0];

	reg [2:0] state;
	reg [2:0] next_state;

	reg [SET_SELECT_BIT-1:0]  current_cache;
	reg [SET_SELECT_BIT-1:0]  next_current_cache;
	reg [TAG_BIT-1:0]         current_tag;
	reg [TAG_BIT-1:0]         next_current_tag;
	reg [TAG_BIT-1:0]         victim_tag_r;
	reg [TAG_BIT-1:0]         next_victim_tag;
	reg [INDEX_BIT-1:0]       current_block;
	reg [INDEX_BIT-1:0]       next_current_block;
	reg [WORD_SELECT_BIT-1:0] current_word;
	reg [WORD_SELECT_BIT-1:0] next_current_word;

	reg                       req_is_write_r;
	reg                       next_req_is_write;
	reg [WORD_SELECT_BIT-1:0] req_word_r;
	reg [WORD_SELECT_BIT-1:0] next_req_word;
	reg [31:0]                req_write_data_r;
	reg [31:0]                next_req_write_data;
	reg [3:0]                 req_write_mask_r;
	reg [3:0]                 next_req_write_mask;

	reg [31:0]                refill_req_word_data_r;
	reg [31:0]                next_refill_req_word_data;

	// data RAM controls
	reg signed [SET_SELECT_BIT:0] read_cache;
	reg [INDEX_BIT-1:0]           read_block;
	reg [WORD_SELECT_BIT-1:0]     read_word;
	reg signed [SET_SELECT_BIT:0] write_cache;
	reg [INDEX_BIT-1:0]           write_block;
	reg [WORD_SELECT_BIT-1:0]     write_word;
	reg [31:0]                    write_data;
	reg [3:0]                     write_mask;

	wire [31:0]               RAM_read_data[NASSOC-1:0];
	wire [SET_SELECT_BIT-1:0] RAM_read_select;
	wire [31:0]               RAM_read_word;

	assign RAM_read_select = read_cache[SET_SELECT_BIT] ? {SET_SELECT_BIT{1'b0}} : read_cache[SET_SELECT_BIT-1:0];
	assign RAM_read_word = read_cache[SET_SELECT_BIT] ? 32'b0 : RAM_read_data[RAM_read_select];

	genvar gi;
	generate
		for (gi = 0; gi < NASSOC; gi = gi + 1) begin: gen_data_ram
			wire RAM_read_flag = (read_cache == gi);
			wire RAM_write_flag = (write_cache == gi);
			simple_ram #(.AddrBusWidth(INDEX_BIT+WORD_SELECT_BIT), .DataBusByteWidth(4)) RAM(
				clk,
				rst,
				RAM_read_flag,
				{read_block, read_word},
				RAM_write_flag,
				write_data,
				{write_block, write_word},
				write_mask,
				RAM_read_data[gi]
			);
		end
	endgenerate

	// lookup signals
	reg req_hit;
	reg [SET_SELECT_BIT-1:0] req_hit_way;
	reg req_victim_valid;
	reg req_victim_dirty;
	reg [SET_SELECT_BIT-1:0] req_victim_way;
	reg [TAG_BIT-1:0]        req_victim_tag;

	integer w;
	reg [SET_SELECT_BIT-1:0] cand_way;
	reg                      cand_valid;
	reg [SET_SELECT_BIT-1:0] cand_age;
	reg [SET_SELECT_BIT-1:0] this_age;

	always @(*) begin
		req_hit = 1'b0;
		req_hit_way = {SET_SELECT_BIT{1'b0}};
		for (w = 0; w < NASSOC; w = w + 1) begin
			if (!req_hit && valid[w][addr_index] && (tag[w][addr_index] == addr_tag)) begin
				req_hit = 1'b1;
				req_hit_way = w[SET_SELECT_BIT-1:0];
			end
		end

		cand_way = {SET_SELECT_BIT{1'b0}};
		cand_valid = 1'b0;
		cand_age = {SET_SELECT_BIT{1'b0}};
		for (w = 0; w < NASSOC; w = w + 1) begin
			if (!valid[w][addr_index]) begin
				if (!cand_valid) begin
					cand_way = w[SET_SELECT_BIT-1:0];
					cand_valid = 1'b1;
				end
			end
		end
		if (!cand_valid) begin
			for (w = 0; w < NASSOC; w = w + 1) begin
				this_age = recent_use_counter[addr_index] - recuse[w][addr_index];
				if ((w == 0) || (this_age >= cand_age)) begin
					cand_age = this_age;
					cand_way = w[SET_SELECT_BIT-1:0];
				end
			end
		end
		req_victim_way = cand_way;
		req_victim_valid = valid[cand_way][addr_index];
		req_victim_dirty = dirty[cand_way][addr_index];
		req_victim_tag = tag[cand_way][addr_index];
	end

	task use_cache;
		input [SET_SELECT_BIT-1:0] way_i;
		input [INDEX_BIT-1:0]      block_i;
		begin
			// Always advance recency on access.
			// Rationale: after reset, all recuse counters are equal to recent_use_counter.
			// If we skip update on equality, the first touched lines may never build
			// a strict age order, and victim selection can repeatedly pick one way,
			// preventing intended conflict eviction/writeback behavior.
			recent_use_counter[block_i] <= recent_use_counter[block_i] + 1'b1;
			recuse[way_i][block_i] <= recent_use_counter[block_i] + 1'b1;
		end
	endtask

	// meta update controls
	reg meta_use_en;
	reg [SET_SELECT_BIT-1:0] meta_use_way;
	reg [INDEX_BIT-1:0]      meta_use_block;

	reg meta_set_valid_en;
	reg                      meta_set_valid_value;
	reg [SET_SELECT_BIT-1:0] meta_set_valid_way;
	reg [INDEX_BIT-1:0]      meta_set_valid_block;

	reg meta_set_tag_en;
	reg [TAG_BIT-1:0]        meta_set_tag_value;
	reg [SET_SELECT_BIT-1:0] meta_set_tag_way;
	reg [INDEX_BIT-1:0]      meta_set_tag_block;

	reg meta_set_dirty_en;
	reg                      meta_set_dirty_value;
	reg [SET_SELECT_BIT-1:0] meta_set_dirty_way;
	reg [INDEX_BIT-1:0]      meta_set_dirty_block;

	reg req_done_now;
	reg [31:0] read_data_out;
	assign done = req_done_now;
	assign read_data = read_data_out;

	always @(*) begin
		next_state = state;
		next_current_cache = current_cache;
		next_current_tag = current_tag;
		next_victim_tag = victim_tag_r;
		next_current_block = current_block;
		next_current_word = current_word;

		next_req_is_write = req_is_write_r;
		next_req_word = req_word_r;
		next_req_write_data = req_write_data_r;
		next_req_write_mask = req_write_mask_r;
		next_refill_req_word_data = refill_req_word_data_r;

		read_cache = -1;
		read_block = {INDEX_BIT{1'b0}};
		read_word = {WORD_SELECT_BIT{1'b0}};
		write_cache = -1;
		write_block = {INDEX_BIT{1'b0}};
		write_word = {WORD_SELECT_BIT{1'b0}};
		write_data = 32'b0;
		write_mask = 4'b0000;

		mem_rw_flag = 2'b00;
		mem_addr = 32'b0;
		mem_write_data = 32'b0;
		mem_write_mask = 4'b0000;

		meta_use_en = 1'b0;
		meta_use_way = {SET_SELECT_BIT{1'b0}};
		meta_use_block = {INDEX_BIT{1'b0}};

		meta_set_valid_en = 1'b0;
		meta_set_valid_value = 1'b0;
		meta_set_valid_way = {SET_SELECT_BIT{1'b0}};
		meta_set_valid_block = {INDEX_BIT{1'b0}};

		meta_set_tag_en = 1'b0;
		meta_set_tag_value = {TAG_BIT{1'b0}};
		meta_set_tag_way = {SET_SELECT_BIT{1'b0}};
		meta_set_tag_block = {INDEX_BIT{1'b0}};

		meta_set_dirty_en = 1'b0;
		meta_set_dirty_value = 1'b0;
		meta_set_dirty_way = {SET_SELECT_BIT{1'b0}};
		meta_set_dirty_block = {INDEX_BIT{1'b0}};

		req_done_now = 1'b0;
		read_data_out = 32'b0;

		case (state)
			STATE_IDLE: begin
				if (rw_flag[0]) begin
					if (req_hit) begin
						read_cache = req_hit_way;
						read_block = addr_index;
						read_word = addr_ws;
						read_data_out = RAM_read_data[req_hit_way];
						req_done_now = 1'b1;

						meta_use_en = 1'b1;
						meta_use_way = req_hit_way;
						meta_use_block = addr_index;
					end else begin
						next_req_is_write = 1'b0;
						next_req_word = addr_ws;
						next_req_write_data = 32'b0;
						next_req_write_mask = 4'b0000;
						next_refill_req_word_data = 32'b0;

						next_current_cache = req_victim_way;
						next_current_tag = addr_tag;
						next_victim_tag = req_victim_tag;
						next_current_block = addr_index;
						next_current_word = {WORD_SELECT_BIT{1'b0}};
						next_state = (req_victim_valid && req_victim_dirty) ? STATE_WB_REQ : STATE_REFILL_REQ;
					end
				end else if (rw_flag[1]) begin
					if (req_hit) begin
						write_cache = req_hit_way;
						write_block = addr_index;
						write_word = addr_ws;
						write_data = write_data_in;
						write_mask = write_mask_in;
						req_done_now = 1'b1;

						meta_use_en = 1'b1;
						meta_use_way = req_hit_way;
						meta_use_block = addr_index;

						meta_set_dirty_en = 1'b1;
						meta_set_dirty_value = 1'b1;
						meta_set_dirty_way = req_hit_way;
						meta_set_dirty_block = addr_index;
					end else begin
						next_req_is_write = 1'b1;
						next_req_word = addr_ws;
						next_req_write_data = write_data_in;
						next_req_write_mask = write_mask_in;
						next_refill_req_word_data = 32'b0;

						next_current_cache = req_victim_way;
						next_current_tag = addr_tag;
						next_victim_tag = req_victim_tag;
						next_current_block = addr_index;
						next_current_word = {WORD_SELECT_BIT{1'b0}};
						next_state = (req_victim_valid && req_victim_dirty) ? STATE_WB_REQ : STATE_REFILL_REQ;
					end
				end
			end

			STATE_WB_REQ: begin
				// Single-beat pulse request: issue writeback only when bridge is idle.
				if (!mem_busy) begin
					read_cache = current_cache;
					read_block = current_block;
					read_word = current_word;
					mem_rw_flag = 2'b10;
					mem_addr = {victim_tag_r, current_block, current_word, 2'b00};
					mem_write_data = RAM_read_word;
					mem_write_mask = 4'b1111;
					next_state = STATE_WB_WAIT;
				end
			end

			STATE_WB_WAIT: begin
				if (mem_done) begin
					if (current_word == (NWORD-1)) begin
						next_current_word = {WORD_SELECT_BIT{1'b0}};
						next_state = STATE_REFILL_REQ;
					end else begin
						next_current_word = current_word + 1'b1;
						next_state = STATE_WB_REQ;
					end
				end
			end

			STATE_REFILL_REQ: begin
				// Single-beat pulse request: issue refill read only when bridge is idle.
				if (!mem_busy) begin
					mem_rw_flag = 2'b01;
					mem_addr = {current_tag, current_block, current_word, 2'b00};
					next_state = STATE_REFILL_WAIT;
				end
			end

			STATE_REFILL_WAIT: begin
				if (mem_done) begin
					write_cache = current_cache;
					write_block = current_block;
					write_word = current_word;
					write_data = mem_read_data;
					write_mask = 4'b1111;

					if (current_word == req_word_r)
						next_refill_req_word_data = mem_read_data;

					if (current_word == (NWORD-1)) begin
						meta_set_valid_en = 1'b1;
						meta_set_valid_value = 1'b1;
						meta_set_valid_way = current_cache;
						meta_set_valid_block = current_block;

						meta_set_tag_en = 1'b1;
						meta_set_tag_value = current_tag;
						meta_set_tag_way = current_cache;
						meta_set_tag_block = current_block;

						meta_set_dirty_en = 1'b1;
						meta_set_dirty_value = 1'b0;
						meta_set_dirty_way = current_cache;
						meta_set_dirty_block = current_block;

						meta_use_en = 1'b1;
						meta_use_way = current_cache;
						meta_use_block = current_block;

						if (req_is_write_r) begin
							next_state = STATE_APPLY_WRITE;
						end else begin
							read_data_out = (current_word == req_word_r) ? mem_read_data : refill_req_word_data_r;
							req_done_now = 1'b1;
							next_state = STATE_IDLE;
						end
					end else begin
						next_current_word = current_word + 1'b1;
						next_state = STATE_REFILL_REQ;
					end
				end
			end

			STATE_APPLY_WRITE: begin
				write_cache = current_cache;
				write_block = current_block;
				write_word = req_word_r;
				write_data = req_write_data_r;
				write_mask = req_write_mask_r;
				req_done_now = 1'b1;

				meta_use_en = 1'b1;
				meta_use_way = current_cache;
				meta_use_block = current_block;

				meta_set_dirty_en = 1'b1;
				meta_set_dirty_value = 1'b1;
				meta_set_dirty_way = current_cache;
				meta_set_dirty_block = current_block;

				next_state = STATE_IDLE;
			end

			default: begin
				next_state = STATE_IDLE;
			end
		endcase
	end

	integer j, k;
	always @(posedge clk or posedge rst) begin
		if (rst) begin
			busy <= 1'b0;
			pending_rw_flag <= 2'b00;
			pending_addr <= 32'b0;
			pending_write_data <= 32'b0;
			pending_write_mask <= 4'b0;

			state <= STATE_IDLE;
			current_cache <= {SET_SELECT_BIT{1'b0}};
			current_tag <= {TAG_BIT{1'b0}};
			victim_tag_r <= {TAG_BIT{1'b0}};
			current_block <= {INDEX_BIT{1'b0}};
			current_word <= {WORD_SELECT_BIT{1'b0}};

			req_is_write_r <= 1'b0;
			req_word_r <= {WORD_SELECT_BIT{1'b0}};
			req_write_data_r <= 32'b0;
			req_write_mask_r <= 4'b0;
			refill_req_word_data_r <= 32'b0;

			for (j = 0; j < NASSOC; j = j + 1) begin
				for (k = 0; k < NBLOCK; k = k + 1) begin
					tag[j][k] <= {TAG_BIT{1'b0}};
					valid[j][k] <= 1'b0;
					dirty[j][k] <= 1'b0;
					recuse[j][k] <= {SET_SELECT_BIT{1'b0}};
				end
			end
			for (k = 0; k < NBLOCK; k = k + 1)
				recent_use_counter[k] <= {SET_SELECT_BIT{1'b0}};
		end else begin
			if (!busy) begin
				if ((rw_flag_ != 2'b00) && !req_done_now) begin
					busy <= 1'b1;
					pending_rw_flag <= rw_flag_;
					pending_addr <= addr_;
					pending_write_data <= write_data_;
					pending_write_mask <= write_mask_;
				end
			end else if (req_done_now) begin
				busy <= 1'b0;
			end

			state <= next_state;
			current_cache <= next_current_cache;
			current_tag <= next_current_tag;
			victim_tag_r <= next_victim_tag;
			current_block <= next_current_block;
			current_word <= next_current_word;

			req_is_write_r <= next_req_is_write;
			req_word_r <= next_req_word;
			req_write_data_r <= next_req_write_data;
			req_write_mask_r <= next_req_write_mask;
			refill_req_word_data_r <= next_refill_req_word_data;

			if (meta_use_en)
				use_cache(meta_use_way, meta_use_block);
			if (meta_set_valid_en)
				valid[meta_set_valid_way][meta_set_valid_block] <= meta_set_valid_value;
			if (meta_set_tag_en)
				tag[meta_set_tag_way][meta_set_tag_block] <= meta_set_tag_value;
			if (meta_set_dirty_en)
				dirty[meta_set_dirty_way][meta_set_dirty_block] <= meta_set_dirty_value;

		end
	end

`ifndef SYNTHESIS
	reg check_write_miss_dirty_r;

	always @(posedge clk or posedge rst) begin
		if (rst) begin
			check_write_miss_dirty_r <= 1'b0;
		end else begin
			if (state == STATE_WB_WAIT && mem_rw_flag != 2'b00) begin
				$display("ASSERT FAIL(dcache): STATE_WB_WAIT must keep mem_rw_flag=0");
				$stop;
			end
			if (state == STATE_REFILL_WAIT && mem_rw_flag != 2'b00) begin
				$display("ASSERT FAIL(dcache): STATE_REFILL_WAIT must keep mem_rw_flag=0");
				$stop;
			end
			if (mem_done && !(state == STATE_WB_WAIT || state == STATE_REFILL_WAIT)) begin
				$display("ASSERT FAIL(dcache): mem_done observed outside WAIT states");
				$stop;
			end
			if ((state == STATE_WB_REQ || state == STATE_REFILL_REQ) && mem_busy && (mem_rw_flag != 2'b00)) begin
				$display("ASSERT FAIL(dcache): REQ state must not drive request while mem_busy=1");
				$stop;
			end
			if (flush_flag) begin
				$display("ASSERT FAIL(dcache): flush_flag is unsupported for write-back dcache in current design, flush_addr=%h", flush_addr);
				$stop;
			end

			if (check_write_miss_dirty_r && !dirty[current_cache][current_block]) begin
				$display("ASSERT FAIL(dcache): write-miss completion must leave current line dirty");
				$stop;
			end
			check_write_miss_dirty_r <= (state == STATE_APPLY_WRITE) && req_done_now && req_is_write_r;
		end
	end
`endif

`ifdef PMU_EN
	wire pmu_live_access = (!busy) && (rw_flag_ != 2'b00);
	wire pmu_live_read_access = (!busy) && rw_flag_[0];
	wire pmu_live_write_access = (!busy) && rw_flag_[1];
	wire pmu_live_read_miss = pmu_live_read_access && !req_hit;
	wire pmu_live_write_miss = pmu_live_write_access && !req_hit;
	wire pmu_live_miss = pmu_live_read_miss || pmu_live_write_miss;

	// Refill/writeback start are sampled at miss acceptance point in IDLE path.
	assign pmu_access_pulse_o = pmu_live_access;
	assign pmu_read_access_pulse_o = pmu_live_read_access;
	assign pmu_write_access_pulse_o = pmu_live_write_access;
	assign pmu_read_hit_pulse_o = pmu_live_read_access && req_hit;
	assign pmu_read_miss_pulse_o = pmu_live_read_miss;
	assign pmu_write_hit_pulse_o = pmu_live_write_access && req_hit;
	assign pmu_write_miss_pulse_o = pmu_live_write_miss;
	assign pmu_refill_start_pulse_o = pmu_live_miss;
	assign pmu_read_refill_start_pulse_o = pmu_live_read_miss;
	assign pmu_write_refill_start_pulse_o = pmu_live_write_miss;
	assign pmu_writeback_start_pulse_o = pmu_live_miss && req_victim_valid && req_victim_dirty;
	assign pmu_mem_read_req_pulse_o = (mem_rw_flag == 2'b01);
	assign pmu_mem_write_req_pulse_o = (mem_rw_flag == 2'b10);
	assign pmu_busy_level_o = busy;
`endif

endmodule // dcache
