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

module dcache_mjg #(
	parameter WORD_SELECT_BIT = 3, // block size: 2^3 * 4 = 32 bytes
	parameter INDEX_BIT       = 4, // block count: 2^4 = 16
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

	localparam META_BIT        = TAG_BIT + 2; // {tag, valid, dirty}
	localparam META_BYTE       = (META_BIT + 7) / 8;
	localparam META_EXT_BIT    = 8 * META_BYTE;

	localparam [3:0] STATE_IDLE        = 4'd0;
	localparam [3:0] STATE_LOOKUP_RESP = 4'd1;
	localparam [3:0] STATE_WB_REQ      = 4'd2;
	localparam [3:0] STATE_WB_SEND     = 4'd3;
	localparam [3:0] STATE_WB_WAIT     = 4'd4;
	localparam [3:0] STATE_REFILL_REQ  = 4'd5;
	localparam [3:0] STATE_REFILL_WAIT = 4'd6;
	localparam [3:0] STATE_APPLY_WRITE = 4'd7;

	function [WORD_SELECT_BIT-1:0] word_inc_wrap;
		input [WORD_SELECT_BIT-1:0] word_i;
		begin
			if (word_i == (NWORD-1))
				word_inc_wrap = {WORD_SELECT_BIT{1'b0}};
			else
				word_inc_wrap = word_i + 1'b1;
		end
	endfunction

	function [META_BIT-1:0] pack_meta;
		input [TAG_BIT-1:0] tag_i;
		input               valid_i;
		input               dirty_i;
		begin
			pack_meta = {tag_i, valid_i, dirty_i};
		end
	endfunction

	// Current request shadow registers (one outstanding request).
	reg [1:0]  req_rw_flag_r;
	reg [31:0] req_addr_r;
	reg [31:0] req_write_data_r;
	reg [3:0]  req_write_mask_r;
	reg        queued_valid_r;
	reg [1:0]  queued_rw_flag_r;
	reg [31:0] queued_addr_r;
	reg [31:0] queued_write_data_r;
	reg [3:0]  queued_write_mask_r;

	reg [1:0]  next_req_rw_flag;
	reg [31:0] next_req_addr;
	reg [31:0] next_req_write_data;
	reg [3:0]  next_req_write_mask;
	reg        next_queued_valid;
	reg [1:0]  next_queued_rw_flag;
	reg [31:0] next_queued_addr;
	reg [31:0] next_queued_write_data;
	reg [3:0]  next_queued_write_mask;

	wire req_is_read  = req_rw_flag_r[0];
	wire req_is_write = req_rw_flag_r[1];

	wire [TAG_BIT-1:0]         req_tag   = req_addr_r[31:31-TAG_BIT+1];
	wire [INDEX_BIT-1:0]       req_index = req_addr_r[BYTE_SELECT_BIT+INDEX_BIT-1:BYTE_SELECT_BIT];
	wire [WORD_SELECT_BIT-1:0] req_word  = req_addr_r[WORD_SELECT_BIT+2-1:2];

	reg [3:0] state;
	reg [3:0] next_state;

	reg next_busy;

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

	reg [WORD_SELECT_BIT:0]   refill_count_r;
	reg [WORD_SELECT_BIT:0]   next_refill_count;
	reg                       req_resp_sent_r;
	reg                       next_req_resp_sent;

	// data RAM controls
	reg                              data_read_en;
	reg [INDEX_BIT+WORD_SELECT_BIT-1:0] data_read_addr;
	reg                              data_write_en;
	reg [SET_SELECT_BIT-1:0]         data_write_way;
	reg [INDEX_BIT+WORD_SELECT_BIT-1:0] data_write_addr;
	reg [31:0]                       data_write_data;
	reg [3:0]                        data_write_mask;

	// meta RAM controls
	reg                              meta_read_en;
	reg [INDEX_BIT-1:0]              meta_read_addr;
	reg                              meta_write_en;
	reg [SET_SELECT_BIT-1:0]         meta_write_way;
	reg [INDEX_BIT-1:0]              meta_write_addr;
	reg [META_EXT_BIT-1:0]           meta_write_data;
	reg [META_BYTE-1:0]              meta_write_mask;

	wire [31:0]             data_read_out_way[NASSOC-1:0];
	wire [META_EXT_BIT-1:0] meta_read_out_way[NASSOC-1:0];
	wire [META_BIT-1:0]     meta_word_way[NASSOC-1:0];
	wire [TAG_BIT-1:0]      lookup_tag_way[NASSOC-1:0];
	wire                    lookup_valid_way[NASSOC-1:0];
	wire                    lookup_dirty_way[NASSOC-1:0];

	genvar gi;
	generate
		for (gi = 0; gi < NASSOC; gi = gi + 1) begin: gen_cache_way_ram
			wire data_write_hit = data_write_en && (data_write_way == gi[SET_SELECT_BIT-1:0]);
			wire meta_write_hit = meta_write_en && (meta_write_way == gi[SET_SELECT_BIT-1:0]);

			simple_ram_dcache #(.AddrBusWidth(INDEX_BIT+WORD_SELECT_BIT), .DataBusByteWidth(4)) data_ram (
				clk,
				rst,
				data_read_en,
				data_read_addr,
				data_write_hit,
				data_write_data,
				data_write_addr,
				data_write_mask,
				data_read_out_way[gi]
			);

			simple_ram_dcache #(.AddrBusWidth(INDEX_BIT), .DataBusByteWidth(META_BYTE)) meta_ram (
				clk,
				rst,
				meta_read_en,
				meta_read_addr,
				meta_write_hit,
				meta_write_data,
				meta_write_addr,
				meta_write_mask,
				meta_read_out_way[gi]
			);

			assign meta_word_way[gi] = meta_read_out_way[gi][META_BIT-1:0];
			assign lookup_tag_way[gi] = meta_word_way[gi][META_BIT-1:2];
			assign lookup_valid_way[gi] = meta_word_way[gi][1];
			assign lookup_dirty_way[gi] = meta_word_way[gi][0];
		end
	endgenerate

	// Lookup result from the synchronous outputs sampled in LOOKUP_RESP.
	reg                      lookup_hit;
	reg [SET_SELECT_BIT-1:0] lookup_hit_way;
	reg [31:0]               lookup_hit_data;
	reg                      lookup_victim_valid;
	reg                      lookup_victim_dirty;
	reg [SET_SELECT_BIT-1:0] lookup_victim_way;
	reg [TAG_BIT-1:0]        lookup_victim_tag;

	integer w;
	reg [SET_SELECT_BIT-1:0] cand_way;
	reg                      cand_valid;
	reg [SET_SELECT_BIT-1:0] cand_age;
	reg [SET_SELECT_BIT-1:0] this_age;

	reg [SET_SELECT_BIT-1:0] recuse[NASSOC-1:0][NBLOCK-1:0];
	reg [SET_SELECT_BIT-1:0] recent_use_counter[NBLOCK-1:0];

	always @(*) begin
		lookup_hit = 1'b0;
		lookup_hit_way = {SET_SELECT_BIT{1'b0}};
		lookup_hit_data = 32'b0;

		for (w = 0; w < NASSOC; w = w + 1) begin
			if (!lookup_hit && lookup_valid_way[w] && (lookup_tag_way[w] == req_tag)) begin
				lookup_hit = 1'b1;
				lookup_hit_way = w[SET_SELECT_BIT-1:0];
				lookup_hit_data = data_read_out_way[w];
			end
		end

		cand_way = {SET_SELECT_BIT{1'b0}};
		cand_valid = 1'b0;
		cand_age = {SET_SELECT_BIT{1'b0}};
		for (w = 0; w < NASSOC; w = w + 1) begin
			if (!lookup_valid_way[w]) begin
				if (!cand_valid) begin
					cand_way = w[SET_SELECT_BIT-1:0];
					cand_valid = 1'b1;
				end
			end
		end
		if (!cand_valid) begin
			for (w = 0; w < NASSOC; w = w + 1) begin
				this_age = recent_use_counter[req_index] - recuse[w][req_index];
				if ((w == 0) || (this_age >= cand_age)) begin
					cand_age = this_age;
					cand_way = w[SET_SELECT_BIT-1:0];
				end
			end
		end

		lookup_victim_way = cand_way;
		lookup_victim_valid = lookup_valid_way[cand_way];
		lookup_victim_dirty = lookup_dirty_way[cand_way];
		lookup_victim_tag = lookup_tag_way[cand_way];
	end

	// meta recency update controls
	reg                      meta_use_en;
	reg [SET_SELECT_BIT-1:0] meta_use_way;
	reg [INDEX_BIT-1:0]      meta_use_block;

	task use_cache;
		input [SET_SELECT_BIT-1:0] way_i;
		input [INDEX_BIT-1:0]      block_i;
		begin
			recent_use_counter[block_i] <= recent_use_counter[block_i] + 1'b1;
			recuse[way_i][block_i] <= recent_use_counter[block_i] + 1'b1;
		end
	endtask

	reg req_done_now;
	reg req_finish_now;
	reg [31:0] read_data_out;

	assign done = req_done_now;
	assign read_data = read_data_out;

	always @(*) begin
		next_state = state;
		next_busy = busy;

		next_req_rw_flag = req_rw_flag_r;
		next_req_addr = req_addr_r;
		next_req_write_data = req_write_data_r;
		next_req_write_mask = req_write_mask_r;
		next_queued_valid = queued_valid_r;
		next_queued_rw_flag = queued_rw_flag_r;
		next_queued_addr = queued_addr_r;
		next_queued_write_data = queued_write_data_r;
		next_queued_write_mask = queued_write_mask_r;

		next_current_cache = current_cache;
		next_current_tag = current_tag;
		next_victim_tag = victim_tag_r;
		next_current_block = current_block;
		next_current_word = current_word;
		next_refill_count = refill_count_r;
		next_req_resp_sent = req_resp_sent_r;

		data_read_en = 1'b0;
		data_read_addr = {(INDEX_BIT+WORD_SELECT_BIT){1'b0}};
		data_write_en = 1'b0;
		data_write_way = {SET_SELECT_BIT{1'b0}};
		data_write_addr = {(INDEX_BIT+WORD_SELECT_BIT){1'b0}};
		data_write_data = 32'b0;
		data_write_mask = 4'b0000;

		meta_read_en = 1'b0;
		meta_read_addr = {INDEX_BIT{1'b0}};
		meta_write_en = 1'b0;
		meta_write_way = {SET_SELECT_BIT{1'b0}};
		meta_write_addr = {INDEX_BIT{1'b0}};
		meta_write_data = {META_EXT_BIT{1'b0}};
		meta_write_mask = {META_BYTE{1'b1}};

		mem_rw_flag = 2'b00;
		mem_addr = 32'b0;
		mem_write_data = 32'b0;
		mem_write_mask = 4'b0000;

		meta_use_en = 1'b0;
		meta_use_way = {SET_SELECT_BIT{1'b0}};
		meta_use_block = {INDEX_BIT{1'b0}};

		req_done_now = 1'b0;
		req_finish_now = 1'b0;
		read_data_out = 32'b0;

		case (state)
			STATE_IDLE: begin
				if (queued_valid_r) begin
					// Drain buffered request first to preserve in-order behavior.
					data_read_en = 1'b1;
					data_read_addr = {queued_addr_r[BYTE_SELECT_BIT+INDEX_BIT-1:BYTE_SELECT_BIT], queued_addr_r[WORD_SELECT_BIT+2-1:2]};
					meta_read_en = 1'b1;
					meta_read_addr = queued_addr_r[BYTE_SELECT_BIT+INDEX_BIT-1:BYTE_SELECT_BIT];

					next_req_rw_flag = queued_rw_flag_r;
					next_req_addr = queued_addr_r;
					next_req_write_data = queued_write_data_r;
					next_req_write_mask = queued_write_mask_r;
					next_queued_valid = 1'b0;
					next_state = STATE_LOOKUP_RESP;
					next_busy = queued_rw_flag_r[0];
				end else if (rw_flag_ != 2'b00) begin
					// Accept request and launch synchronous RAM lookup in the same cycle.
					data_read_en = 1'b1;
					data_read_addr = {addr_[BYTE_SELECT_BIT+INDEX_BIT-1:BYTE_SELECT_BIT], addr_[WORD_SELECT_BIT+2-1:2]};
					meta_read_en = 1'b1;
					meta_read_addr = addr_[BYTE_SELECT_BIT+INDEX_BIT-1:BYTE_SELECT_BIT];

					next_req_rw_flag = rw_flag_;
					next_req_addr = addr_;
					next_req_write_data = write_data_;
					next_req_write_mask = write_mask_;
					next_state = STATE_LOOKUP_RESP;
					next_busy = rw_flag_[0];
				end
			end

			STATE_LOOKUP_RESP: begin
				if (req_is_write && !queued_valid_r && (rw_flag_ != 2'b00)) begin
					// Store lookup keeps pipeline open for one extra request.
					next_queued_valid = 1'b1;
					next_queued_rw_flag = rw_flag_;
					next_queued_addr = addr_;
					next_queued_write_data = write_data_;
					next_queued_write_mask = write_mask_;
				end

				if (lookup_hit) begin
					if (req_is_read) begin
						read_data_out = lookup_hit_data;
						req_done_now = 1'b1;
						req_finish_now = 1'b1;
					end else begin
						data_write_en = 1'b1;
						data_write_way = lookup_hit_way;
						data_write_addr = {req_index, req_word};
						data_write_data = req_write_data_r;
						data_write_mask = req_write_mask_r;

						meta_write_en = 1'b1;
						meta_write_way = lookup_hit_way;
						meta_write_addr = req_index;
						meta_write_data = {{(META_EXT_BIT-META_BIT){1'b0}}, pack_meta(req_tag, 1'b1, 1'b1)};

						req_done_now = 1'b1;
						req_finish_now = 1'b1;
					end

					meta_use_en = 1'b1;
					meta_use_way = lookup_hit_way;
					meta_use_block = req_index;
					next_state = STATE_IDLE;
				end else begin
					next_busy = 1'b1;
					next_current_cache = lookup_victim_way;
					next_current_tag = req_tag;
					next_victim_tag = lookup_victim_tag;
					next_current_block = req_index;
					next_refill_count = {WORD_SELECT_BIT+1{1'b0}};
					next_req_resp_sent = 1'b0;
					if (lookup_victim_valid && lookup_victim_dirty) begin
						next_current_word = {WORD_SELECT_BIT{1'b0}};
						next_state = STATE_WB_REQ;
					end else begin
						next_current_word = req_word;
						next_state = STATE_REFILL_REQ;
					end
				end
			end

			STATE_WB_REQ: begin
				data_read_en = 1'b1;
				data_read_addr = {current_block, current_word};
				next_state = STATE_WB_SEND;
			end

			STATE_WB_SEND: begin
				if (!mem_busy) begin
					mem_rw_flag = 2'b10;
					mem_addr = {victim_tag_r, current_block, current_word, 2'b00};
					mem_write_data = data_read_out_way[current_cache];
					mem_write_mask = 4'b1111;
					next_state = STATE_WB_WAIT;
				end
			end

			STATE_WB_WAIT: begin
				if (mem_done) begin
					if (current_word == (NWORD-1)) begin
						next_current_word = req_word;
						next_refill_count = {WORD_SELECT_BIT+1{1'b0}};
						next_state = STATE_REFILL_REQ;
					end else begin
						next_current_word = word_inc_wrap(current_word);
						next_state = STATE_WB_REQ;
					end
				end
			end

			STATE_REFILL_REQ: begin
				if (!mem_busy) begin
					mem_rw_flag = 2'b01;
					mem_addr = {current_tag, current_block, current_word, 2'b00};
					next_state = STATE_REFILL_WAIT;
				end
			end

			STATE_REFILL_WAIT: begin
				if (mem_done) begin
					data_write_en = 1'b1;
					data_write_way = current_cache;
					data_write_addr = {current_block, current_word};
					data_write_data = mem_read_data;
					data_write_mask = 4'b1111;

					if (refill_count_r == {WORD_SELECT_BIT+1{1'b0}}) begin
						meta_write_en = 1'b1;
						meta_write_way = current_cache;
						meta_write_addr = current_block;
						meta_write_data = {{(META_EXT_BIT-META_BIT){1'b0}}, pack_meta(current_tag, 1'b1, 1'b0)};
					end

					if (!req_is_write && (current_word == req_word) && !req_resp_sent_r) begin
						read_data_out = mem_read_data;
						req_done_now = 1'b1;
						next_req_resp_sent = 1'b1;
					end

					if (refill_count_r == (NWORD-1)) begin
						meta_use_en = 1'b1;
						meta_use_way = current_cache;
						meta_use_block = current_block;

						if (req_is_write) begin
							next_state = STATE_APPLY_WRITE;
						end else begin
							if (!req_resp_sent_r) begin
								read_data_out = mem_read_data;
								req_done_now = 1'b1;
								next_req_resp_sent = 1'b1;
							end
							req_finish_now = 1'b1;
							next_state = STATE_IDLE;
						end
					end else begin
						next_current_word = word_inc_wrap(current_word);
						next_refill_count = refill_count_r + 1'b1;
						next_state = STATE_REFILL_REQ;
					end
				end
			end

			STATE_APPLY_WRITE: begin
				data_write_en = 1'b1;
				data_write_way = current_cache;
				data_write_addr = {current_block, req_word};
				data_write_data = req_write_data_r;
				data_write_mask = req_write_mask_r;

				meta_write_en = 1'b1;
				meta_write_way = current_cache;
				meta_write_addr = current_block;
				meta_write_data = {{(META_EXT_BIT-META_BIT){1'b0}}, pack_meta(current_tag, 1'b1, 1'b1)};

				meta_use_en = 1'b1;
				meta_use_way = current_cache;
				meta_use_block = current_block;

				req_done_now = 1'b1;
				req_finish_now = 1'b1;
				next_state = STATE_IDLE;
			end

			default: begin
				next_state = STATE_IDLE;
			end
		endcase

		if (req_finish_now)
			next_busy = next_queued_valid;
	end

	integer j, k;
	always @(posedge clk or posedge rst) begin
		if (rst) begin
			busy <= 1'b0;
			state <= STATE_IDLE;

			req_rw_flag_r <= 2'b00;
			req_addr_r <= 32'b0;
			req_write_data_r <= 32'b0;
			req_write_mask_r <= 4'b0000;
			queued_valid_r <= 1'b0;
			queued_rw_flag_r <= 2'b00;
			queued_addr_r <= 32'b0;
			queued_write_data_r <= 32'b0;
			queued_write_mask_r <= 4'b0000;

			current_cache <= {SET_SELECT_BIT{1'b0}};
			current_tag <= {TAG_BIT{1'b0}};
			victim_tag_r <= {TAG_BIT{1'b0}};
			current_block <= {INDEX_BIT{1'b0}};
			current_word <= {WORD_SELECT_BIT{1'b0}};
			refill_count_r <= {WORD_SELECT_BIT+1{1'b0}};
			req_resp_sent_r <= 1'b0;

			for (j = 0; j < NASSOC; j = j + 1) begin
				for (k = 0; k < NBLOCK; k = k + 1)
					recuse[j][k] <= {SET_SELECT_BIT{1'b0}};
			end
			for (k = 0; k < NBLOCK; k = k + 1)
				recent_use_counter[k] <= {SET_SELECT_BIT{1'b0}};
		end else begin
			busy <= next_busy;
			state <= next_state;

			req_rw_flag_r <= next_req_rw_flag;
			req_addr_r <= next_req_addr;
			req_write_data_r <= next_req_write_data;
			req_write_mask_r <= next_req_write_mask;
			queued_valid_r <= next_queued_valid;
			queued_rw_flag_r <= next_queued_rw_flag;
			queued_addr_r <= next_queued_addr;
			queued_write_data_r <= next_queued_write_data;
			queued_write_mask_r <= next_queued_write_mask;

			current_cache <= next_current_cache;
			current_tag <= next_current_tag;
			victim_tag_r <= next_victim_tag;
			current_block <= next_current_block;
			current_word <= next_current_word;
			refill_count_r <= next_refill_count;
			req_resp_sent_r <= next_req_resp_sent;

			if (meta_use_en)
				use_cache(meta_use_way, meta_use_block);
		end
	end

`ifndef SYNTHESIS
	always @(posedge clk or posedge rst) begin
		if (!rst) begin
			if (state == STATE_WB_WAIT && mem_rw_flag != 2'b00) begin
				$display("ASSERT FAIL(dcache): STATE_WB_WAIT must keep mem_rw_flag=0");
				$stop;
			end
			if (state == STATE_REFILL_WAIT && mem_rw_flag != 2'b00) begin
				$display("ASSERT FAIL(dcache): STATE_REFILL_WAIT must keep mem_rw_flag=0");
				$stop;
			end
			if ((state == STATE_WB_REQ || state == STATE_REFILL_REQ) && mem_busy && (mem_rw_flag != 2'b00)) begin
				$display("ASSERT FAIL(dcache): REQ state must not drive request while mem_busy=1");
				$stop;
			end
		end
	end
`endif

`ifdef PMU_EN
	wire pmu_live_access = (!busy) && (rw_flag_ != 2'b00);
	wire pmu_live_read_access = (!busy) && rw_flag_[0];
	wire pmu_live_write_access = (!busy) && rw_flag_[1];
	wire pmu_lookup_fire = (state == STATE_LOOKUP_RESP);

	assign pmu_access_pulse_o = pmu_live_access;
	assign pmu_read_access_pulse_o = pmu_live_read_access;
	assign pmu_write_access_pulse_o = pmu_live_write_access;

	assign pmu_read_hit_pulse_o = pmu_lookup_fire && req_is_read && lookup_hit;
	assign pmu_read_miss_pulse_o = pmu_lookup_fire && req_is_read && !lookup_hit;
	assign pmu_write_hit_pulse_o = pmu_lookup_fire && req_is_write && lookup_hit;
	assign pmu_write_miss_pulse_o = pmu_lookup_fire && req_is_write && !lookup_hit;

	assign pmu_refill_start_pulse_o = pmu_lookup_fire && !lookup_hit;
	assign pmu_read_refill_start_pulse_o = pmu_lookup_fire && req_is_read && !lookup_hit;
	assign pmu_write_refill_start_pulse_o = pmu_lookup_fire && req_is_write && !lookup_hit;
	assign pmu_writeback_start_pulse_o = pmu_lookup_fire && !lookup_hit && lookup_victim_valid && lookup_victim_dirty;

	assign pmu_mem_read_req_pulse_o = (mem_rw_flag == 2'b01);
	assign pmu_mem_write_req_pulse_o = (mem_rw_flag == 2'b10);
	assign pmu_busy_level_o = busy;
`endif

endmodule // dcache
