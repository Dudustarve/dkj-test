// =============================================================================
// Module: cache  (Read-Only I$ — 2-stage pipelined lookup)
//
// Function:
//   Set-associative read-only instruction cache with:
//   - 2-stage synchronous tag/data parallel lookup (S0 launch → S1 compare)
//   - 1-cycle hit latency (accept-to-done)
//   - Steady-state 1 request/cycle throughput on sequential hits
//   - Critical-word-first + early-restart on miss
//   - In-order response guarantee (never reorder done pulses)
//   - Bit-PLRU replacement, parameterised for arbitrary NASSOC
//   - Single active refill context + 1 blocked-req slot
//   - Hit-under-refill for committed lines and partially-filled refill line
//
// Metadata storage strategy:
//   - Tag + valid   → per-way sync_sram (tag-valid RAM, 1R1W, sync read).
//     One instance per way, addressed by set index.
//     Word layout: { valid, tag[TAG_BIT-1:0] } = TAG_BIT+1 bits,
//     packed into ceil(TAG_BIT+1, 8) bytes.
//   - PLRU          → small register array (NASSOC bits × NSET entries).
//     Kept in registers because PLRU updates need simultaneous multi-way
//     read/write on the same set (full-reset clears all non-hit ways),
//     which is incompatible with 1R1W SRAM's single wdata bus.
//   - Data           → per-way sync_sram (data RAM) as before.
//
// After reset, a sweep FSM writes valid=0 to every set in every way's
// tag-valid RAM.  During sweep, busy=1 and no requests are accepted.
//
// External port shape intentionally kept close to old cache.v so that
// riscv_cpu.v instantiation changes are minimal.  write_data_ / write_mask_
// / rw_flag_[1] ports still exist for compatibility but are functionally
// dead; an assertion fires if a write request is ever seen.
//
// Key semantic changes vs old cache.v:
//   busy  — this cycle cannot accept a new read request
//   done  — oldest accepted request's response valid pulse (1 cycle)
//   read_data — valid only on the done cycle
//   No same-cycle hit-done; minimum hit latency is 1 cycle (sync SRAM).
// =============================================================================

`include "defines.v"
`include "utility.v"

// Address layout (32-bit):
//   [TAG | INDEX | WORD_SELECT | 2'b00]
module cache #(
	parameter WORD_SELECT_BIT = 3,   // line size = 2^WS * 4 bytes
	parameter INDEX_BIT       = 2,   // number of sets = 2^INDEX_BIT
	parameter NASSOC          = 4    // ways per set
) (
	input             clk           ,
	input             rst           ,
	// CPU-side request (kept for port compatibility)
	input      [ 1:0] rw_flag_      , // [0]=read, [1]=write (write must be 0 for I$)
	input      [31:0] addr_         ,
	output     [31:0] read_data     ,
	input      [31:0] write_data_   , // unused — I$ is read-only
	input      [ 3:0] write_mask_   , // unused
	output            busy          ,
	output            done          ,
	input             flush_flag    ,
	input      [31:0] flush_addr    ,
	// Memory-side interface (word-level, non-burst)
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
	output wire        pmu_mem_read_req_pulse_o,
	output wire        pmu_mem_write_req_pulse_o,
	output wire        pmu_busy_level_o
`endif
);

	// =====================================================================
	//  Derived parameters
	// =====================================================================
	localparam TAG_BIT         = 32 - 2 - INDEX_BIT - WORD_SELECT_BIT;
	localparam BYTE_SELECT_BIT = WORD_SELECT_BIT + 2;  // low bits below index
	localparam WAY_W           = `CLOG2(NASSOC);        // bits to encode a way
	localparam NSET            = 1 << INDEX_BIT;
	localparam NWORD           = 1 << WORD_SELECT_BIT;  // words per cache line

	// Tag-valid RAM word layout: { valid, tag }
	localparam TV_TAG_LO  = 0;
	localparam TV_TAG_HI  = TAG_BIT - 1;
	localparam TV_VALID   = TAG_BIT;          // valid bit position
	localparam TV_WIDTH   = TAG_BIT + 1;      // total useful width
	localparam TV_BYTE_W  = (TV_WIDTH + 7) / 8; // byte width for sync_sram

	// =====================================================================
	//  Address field extraction helpers
	// =====================================================================
	function [TAG_BIT-1:0] addr_tag_f;
		input [31:0] a;
		addr_tag_f = a[31 : 31-TAG_BIT+1];
	endfunction
	function [INDEX_BIT-1:0] addr_idx_f;
		input [31:0] a;
		addr_idx_f = a[BYTE_SELECT_BIT+INDEX_BIT-1 : BYTE_SELECT_BIT];
	endfunction
	function [WORD_SELECT_BIT-1:0] addr_wsel_f;
		input [31:0] a;
		addr_wsel_f = a[WORD_SELECT_BIT+2-1 : 2];
	endfunction

	// =====================================================================
	//  Tag-valid RAM instances  (one sync_sram per way)
	//
	//  Stores { valid, tag } per set.  Addressed by INDEX_BIT.
	//  Read in S0, output available in S1 for tag compare.
	//  Written on: reset sweep, flush invalidation, refill commit.
	// =====================================================================
	reg  [NASSOC-1:0]            tv_re;             // per-way read enable
	reg  [INDEX_BIT-1:0]         tv_raddr;           // shared read address
	reg  [NASSOC-1:0]            tv_we;             // per-way write enable
	reg  [INDEX_BIT-1:0]         tv_waddr;           // shared write address
	reg  [8*TV_BYTE_W-1:0]      tv_wdata;           // shared write data
	wire [8*TV_BYTE_W-1:0]      tv_rdata [0:NASSOC-1]; // per-way read data

	genvar gi;
	generate
		for (gi = 0; gi < NASSOC; gi = gi + 1) begin : gen_tvram
			sync_sram #(
				.AddrBusWidth     (INDEX_BIT),
				.DataBusByteWidth (TV_BYTE_W)
			) tag_valid_ram (
				.clk    (clk),
				.rst    (1'b0),       // data array NOT reset; sweep FSM clears valid
				.re     (tv_re[gi]),
				.r_addr (tv_raddr),
				.we     (tv_we[gi]),
				.w_data (tv_wdata),
				.w_addr (tv_waddr),
				.w_sel  ({TV_BYTE_W{1'b1}}),  // always write full word
				.r_data (tv_rdata[gi])
			);
		end
	endgenerate

	// Tag-valid RAM field extraction
	function [TAG_BIT-1:0] tv_get_tag;
		input [8*TV_BYTE_W-1:0] w;
		tv_get_tag = w[TV_TAG_HI:TV_TAG_LO];
	endfunction
	function tv_get_valid;
		input [8*TV_BYTE_W-1:0] w;
		tv_get_valid = w[TV_VALID];
	endfunction

	// Build a tag-valid RAM word
	function [8*TV_BYTE_W-1:0] tv_build;
		input [TAG_BIT-1:0] t;
		input               v;
		reg [8*TV_BYTE_W-1:0] tmp;
		begin
			tmp = {(8*TV_BYTE_W){1'b0}};
			tmp[TV_TAG_HI:TV_TAG_LO] = t;
			tmp[TV_VALID]             = v;
			tv_build = tmp;
		end
	endfunction

	// =====================================================================
	//  PLRU register array  (bit-PLRU, NASSOC bits per set)
	//
	//  Kept in registers because PLRU full-reset requires simultaneous
	//  multi-way update, which is trivial with regs but incompatible
	//  with a shared-wdata 1R1W SRAM.  Storage is small:
	//  NASSOC × NSET bits (e.g. 2×16 = 32 bits for typical configs).
	// =====================================================================
	reg [NASSOC-1:0] plru [0:NSET-1];

	// =====================================================================
	//  Data RAM instances  (one sync_sram per way, 1R1W, sync read)
	//  Address width = INDEX_BIT + WORD_SELECT_BIT (word-addressed)
	// =====================================================================
	localparam DRAM_AW = INDEX_BIT + WORD_SELECT_BIT;

	reg  [NASSOC-1:0]         dram_re;
	reg  [DRAM_AW-1:0]       dram_raddr;
	reg  [NASSOC-1:0]         dram_we;
	reg  [DRAM_AW-1:0]       dram_waddr;
	reg  [31:0]               dram_wdata;
	wire [31:0]               dram_rdata [0:NASSOC-1];

	generate
		for (gi = 0; gi < NASSOC; gi = gi + 1) begin : gen_dram
			sync_sram #(
				.AddrBusWidth     (DRAM_AW),
				.DataBusByteWidth (4)
			) data_ram (
				.clk    (clk),
				.rst    (1'b0),   // data content don't-care after reset
				.re     (dram_re[gi]),
				.r_addr (dram_raddr),
				.we     (dram_we[gi]),
				.w_data (dram_wdata),
				.w_addr (dram_waddr),
				.w_sel  (4'b1111),
				.r_data (dram_rdata[gi])
			);
		end
	endgenerate

	// =====================================================================
	//  Reset sweep FSM
	//  After rst deasserts, sweep through NSET sets writing valid=0 into
	//  all ways' tag-valid RAMs.  During sweep, busy=1.
	// =====================================================================
	reg                    rst_sweep_active;
	reg  [INDEX_BIT-1:0]  rst_sweep_idx;
	wire                   rst_sweep_last = (rst_sweep_idx == NSET[INDEX_BIT-1:0] - 1'b1);

	// =====================================================================
	//  Flush pipeline
	//  Tag-valid RAM is sync (1-cycle read latency), so flush requires a
	//  2-cycle protocol:
	//    Cycle A (flush_flag): launch tag-valid RAM read at flush set index.
	//    Cycle B (flush_s1):   compare tags from RAM output, write valid=0
	//                          for matching way(s).
	//  During flush_s1, busy is held high so no normal requests are accepted.
	// =====================================================================
	reg                    flush_s1;
	reg  [INDEX_BIT-1:0]  flush_s1_idx;
	reg  [TAG_BIT-1:0]    flush_s1_tag;

	// =====================================================================
	//  Flush address decode
	// =====================================================================
	wire [TAG_BIT-1:0]         flush_tag = addr_tag_f(flush_addr);
	wire [INDEX_BIT-1:0]       flush_idx = addr_idx_f(flush_addr);

	// =====================================================================
	//  Refill context  (at most 1 active miss at a time)
	// =====================================================================
	reg                        refill_active;
	reg  [WAY_W-1:0]           refill_way;
	reg  [TAG_BIT-1:0]         refill_tag;
	reg  [INDEX_BIT-1:0]       refill_idx;
	reg  [WORD_SELECT_BIT-1:0] refill_crit_word;    // critical word offset
	reg  [NWORD-1:0]           refill_word_valid;   // bitmask: which words filled
	reg  [WORD_SELECT_BIT-1:0] refill_next_beat;    // next word to fetch from mem
	reg                        refill_phase1;       // 1 = waiting for critical word
	reg                        refill_done_pending; // critical word arrived, output done
	reg                        refill_beat_req_sent;
	reg  [WORD_SELECT_BIT:0]   refill_words_rcvd;   // total words received

	// =====================================================================
	//  Blocked request slot  (≤ 1 request waiting behind refill)
	// =====================================================================
	reg                        blocked_valid;
	reg  [31:0]                blocked_addr;

	// =====================================================================
	//  S0 / S1 pipeline registers
	// =====================================================================
	reg                        s1_valid;
	reg  [31:0]                s1_addr;
	reg  [TAG_BIT-1:0]         s1_tag;
	reg  [INDEX_BIT-1:0]       s1_idx;
	reg  [WORD_SELECT_BIT-1:0] s1_wsel;
	// Bypass data for the specific S0 request that collides with
	// refill write (same line+word, same cycle). This avoids depending on
	// undefined/implementation-specific read-during-write RAM behavior.
	reg                        s1_refill_rw_bypass_valid;
	reg  [31:0]                s1_refill_rw_bypass_data;

	// =====================================================================
	//  Request accept logic  (S0)
	// =====================================================================
	wire req_read = rw_flag_[0];
	// I$ must never see a write request — assert in simulation
	// synopsys translate_off
	always @(posedge clk) begin
		if (!rst && rw_flag_[1])
			$display("ASSERTION FAIL [cache]: I$ write request detected — rw_flag_[1] must never be 1.");
	end
	// synopsys translate_on

	wire s1_completing;  // S1 produces done this cycle
	wire s1_stall;       // S1 cannot complete (miss / word not ready)
	reg  busy_r;
	wire req_accept = req_read && !busy_r;

	assign busy = busy_r;

	// =====================================================================
	//  S1 — tag compare using tag-valid RAM read outputs + reg PLRU
	// =====================================================================
	// Extract per-way tag/valid from sync_sram registered output
	wire [TAG_BIT-1:0] s1_tv_tag   [0:NASSOC-1];
	wire               s1_tv_valid [0:NASSOC-1];

	generate
		for (gi = 0; gi < NASSOC; gi = gi + 1) begin : gen_s1_tv
			assign s1_tv_tag[gi]   = tv_get_tag(tv_rdata[gi]);
			assign s1_tv_valid[gi] = tv_get_valid(tv_rdata[gi]);
		end
	endgenerate

	// Committed-line hit per way
	wire [NASSOC-1:0] s1_way_hit;
	generate
		for (gi = 0; gi < NASSOC; gi = gi + 1) begin : gen_hit
			assign s1_way_hit[gi] = s1_tv_valid[gi] &&
			                        (s1_tv_tag[gi] == s1_tag);
		end
	endgenerate

	wire s1_any_hit = |s1_way_hit;

	// Encode hit way index (priority: lowest-numbered way wins)
	reg [WAY_W-1:0] s1_hit_way;
	reg             s1_hit_found;
	integer hi;
	always @(*) begin
		s1_hit_way = {WAY_W{1'b0}};
		s1_hit_found = 1'b0;
		for (hi = 0; hi < NASSOC; hi = hi + 1) begin
			if (!s1_hit_found && s1_way_hit[hi]) begin
				s1_hit_way = hi[WAY_W-1:0];
				s1_hit_found = 1'b1;
			end
		end
	end

	// Refill-line hit: address matches active refill line AND requested word
	// has already been written to data RAM
	wire s1_refill_line_match = refill_active &&
	                            (s1_idx == refill_idx) &&
	                            (s1_tag == refill_tag);
	wire s1_refill_word_ready = s1_refill_line_match && refill_word_valid[s1_wsel];

	// Overall S1 hit/miss
	wire s1_hit  = s1_valid && (s1_any_hit || s1_refill_word_ready);
	wire s1_miss = s1_valid && !s1_any_hit && !s1_refill_word_ready;
	// Miss-launch cycle: immediately invalidate chosen victim tag-valid.
	// This prevents old-tag hit on partially-overwritten refill data.
	wire refill_launch_invalidate = s1_miss && !refill_active;

	// Select data way: committed hit → hit way; refill hit → refill way
	wire [WAY_W-1:0] s1_data_way = s1_any_hit ? s1_hit_way : refill_way;

	// Mux data RAM output for selected way
	reg [31:0] s1_rdata_mux;
	integer di;
	always @(*) begin
		s1_rdata_mux = 32'b0;
		for (di = 0; di < NASSOC; di = di + 1) begin
			if (s1_data_way == di[WAY_W-1:0])
				s1_rdata_mux = dram_rdata[di];
		end
	end

	// Early-restart bypass: refill critical-word mem_done arrives in the
	// SAME cycle as S1 compare, and S1 needs exactly that critical word
	wire s1_early_restart_bypass = s1_valid && s1_refill_line_match &&
	                               !refill_word_valid[s1_wsel] &&
	                               refill_phase1 && mem_done &&
	                               (refill_crit_word == s1_wsel);

	wire s1_final_hit = s1_hit || s1_early_restart_bypass;
	// One response pulse per cycle: while deferred refill response is being
	// emitted (refill_done_pending), freeze S1 completion for one cycle.
	wire s1_resp_defer_active = refill_done_pending;

	assign s1_completing = s1_final_hit && !s1_resp_defer_active;
	assign s1_stall      = s1_valid && !s1_completing;

	// =====================================================================
	//  done / read_data output  (combinational from S1)
	//  done and read_data are combinational: S1 hit produces done=1 on the
	//  SAME cycle as tag compare, giving 1-cycle accept-to-done latency.
	//  For the original miss's critical word, done is also same-cycle in the
	//  common case. If that cycle already carries an S1 done pulse, we defer
	//  the miss completion by one cycle via refill_done_pending.
	// =====================================================================
	wire s1_hit_done = s1_completing;
	wire refill_phase1_resp_now = refill_active && refill_phase1 && mem_done;
	wire refill_phase1_done_now = refill_phase1_resp_now && !s1_hit_done;
	assign done      = s1_hit_done || refill_phase1_done_now || refill_done_pending;

	reg [31:0] rdata_r;  // latched critical-word data for refill_done_pending
	assign read_data = s1_hit_done
	                 ? (s1_early_restart_bypass
	                    ? mem_read_data
	                    : ((s1_refill_rw_bypass_valid && !s1_any_hit)
	                       ? s1_refill_rw_bypass_data
	                       : s1_rdata_mux))
	                 : (refill_phase1_done_now ? mem_read_data : rdata_r);

	// =====================================================================
	//  PLRU victim selection  (combinational, for S1 miss path)
	//  Uses tag-valid RAM output (s1_tv_valid) and register-based plru.
	// =====================================================================
	reg [WAY_W-1:0] victim_way;
	reg             victim_found;
	integer vi;
	always @(*) begin
		victim_way   = {WAY_W{1'b0}};
		victim_found = 1'b0;
		// Priority 1: first invalid way (from tag-valid RAM output)
		for (vi = 0; vi < NASSOC; vi = vi + 1) begin
			if (!victim_found && !s1_tv_valid[vi]) begin
				victim_way   = vi[WAY_W-1:0];
				victim_found = 1'b1;
			end
		end
		// Priority 2: first way with plru bit = 0 (from register array)
		if (!victim_found) begin
			for (vi = 0; vi < NASSOC; vi = vi + 1) begin
				if (!victim_found && !plru[s1_idx][vi]) begin
					victim_way   = vi[WAY_W-1:0];
					victim_found = 1'b1;
				end
			end
			// All plru bits 1 → shouldn't happen after proper reset, default way 0
			if (!victim_found)
				victim_way = {WAY_W{1'b0}};
		end
	end

	// =====================================================================
	//  Wrap-order next-beat calculator for refill
	//  Order: crit, crit+1, ..., NWORD-1, 0, ..., crit-1
	// =====================================================================
	function [WORD_SELECT_BIT-1:0] wrap_next;
		input [WORD_SELECT_BIT-1:0] cur;
		input [WORD_SELECT_BIT-1:0] crit;
		reg   [WORD_SELECT_BIT-1:0] nxt;
		begin
			nxt = cur + 1'b1;
			if (nxt == crit)
				nxt = nxt + 1'b1;
			wrap_next = nxt;
		end
	endfunction

	// =====================================================================
	//  Refill completion detection
	// =====================================================================
	wire refill_all_done = refill_active && (refill_words_rcvd == NWORD[WORD_SELECT_BIT:0]);
	wire mem_req_fire = (mem_rw_flag == 2'b01) && !mem_busy;

	// Refill commit: last word arriving this cycle
	wire refill_committing = refill_active && mem_done &&
	                         (refill_words_rcvd + 1'b1 == NWORD[WORD_SELECT_BIT:0]);

	// =====================================================================
	//  Blocked-req replay conditions
	// =====================================================================
	wire [TAG_BIT-1:0]         blocked_tag  = addr_tag_f(blocked_addr);
	wire [INDEX_BIT-1:0]       blocked_idx  = addr_idx_f(blocked_addr);
	wire [WORD_SELECT_BIT-1:0] blocked_wsel = addr_wsel_f(blocked_addr);

	wire blocked_is_refill_hit = refill_active &&
	                             (blocked_idx == refill_idx) &&
	                             (blocked_tag == refill_tag) &&
	                             refill_word_valid[blocked_wsel];
	wire blocked_can_replay = blocked_valid && !refill_done_pending && (
		!refill_active || blocked_is_refill_hit
	);

	// =====================================================================
	//  busy logic
	//  busy means "cannot accept a new S0 request this cycle".
	// =====================================================================
	always @(*) begin
		busy_r = 1'b0;
		if (rst) begin
			busy_r = 1'b1;
		end else if (rst_sweep_active) begin
			// Reset sweep in progress — not ready for any requests
			busy_r = 1'b1;
		end else if (flush_s1) begin
			// Flush phase 2 in progress — write port occupied
			busy_r = 1'b1;
		end else begin
			// Preserve in-order response: while the oldest miss critical-word
			// is still pending, do not accept younger requests.
			if (refill_phase1)
				busy_r = 1'b1;
			if (s1_stall)
				busy_r = 1'b1;
			if (blocked_valid)
				busy_r = 1'b1;
			if (s1_valid && !s1_completing)
				busy_r = 1'b1;
			if (refill_done_pending)
				busy_r = 1'b1;
		end
	end

	// =====================================================================
	//  S0 launch signals
	// =====================================================================
	wire s0_launch = req_accept || blocked_can_replay;
	wire [31:0]                s0_addr = blocked_can_replay ? blocked_addr : addr_;
	wire [TAG_BIT-1:0]         s0_tag  = addr_tag_f(s0_addr);
	wire [INDEX_BIT-1:0]       s0_idx  = addr_idx_f(s0_addr);
	wire [WORD_SELECT_BIT-1:0] s0_wsel = addr_wsel_f(s0_addr);
	// Same-cycle collision: S0 reads a word exactly when refill writes it.
	// sync_sram has no R/W same-cycle forwarding guarantee, so capture
	// mem_read_data and use it in S1 for this request.
	wire s0_refill_rw_collision = s0_launch && refill_active && mem_done &&
	                              (s0_idx == refill_idx) &&
	                              (s0_tag == refill_tag) &&
	                              (s0_wsel == refill_next_beat);

	// =====================================================================
	//  Flush S1 match detect (per way, combinational from tv_rdata)
	//  At most one way should match; if an alias exists, invalidate both.
	// =====================================================================
	wire [NASSOC-1:0] flush_s1_way_match;
	generate
		for (gi = 0; gi < NASSOC; gi = gi + 1) begin : gen_flush_match
			assign flush_s1_way_match[gi] = flush_s1 &&
			                                tv_get_valid(tv_rdata[gi]) &&
			                                (tv_get_tag(tv_rdata[gi]) == flush_s1_tag);
		end
	endgenerate

	// =====================================================================
	//  Tag-valid RAM + Data RAM port mux (combinational)
	//
	//  Tag-valid write priority:
	//    P0  rst_sweep            — sweep all ways, valid=0
	//    P1  flush_s1             — invalidate matching way(s)
	//    P2  refill_launch_invld  — invalidate chosen victim immediately
	//    P3  refill_commit        — write {tag, valid=1} for refill way
	//    (no PLRU writes here — PLRU is in register array)
	//
	//  Tag-valid read priority:
	//    flush S0 launch > normal S0 lookup
	//
	//  Data RAM write: refill beat
	//  Data RAM read:  S0 lookup
	// =====================================================================
	always @(*) begin : port_mux
		integer mi;

		// --- Tag-valid RAM defaults ---
		tv_re    = {NASSOC{1'b0}};
		tv_raddr = {INDEX_BIT{1'b0}};
		tv_we    = {NASSOC{1'b0}};
		tv_waddr = {INDEX_BIT{1'b0}};
		tv_wdata = {(8*TV_BYTE_W){1'b0}};

		// --- Data RAM defaults ---
		dram_re    = {NASSOC{1'b0}};
		dram_raddr = {DRAM_AW{1'b0}};
		dram_we    = {NASSOC{1'b0}};
		dram_waddr = {DRAM_AW{1'b0}};
		dram_wdata = 32'b0;

		// ===== Tag-valid WRITE port =====
		if (rst_sweep_active) begin
			// (P0) Reset sweep: clear valid on all ways at current sweep index
			tv_we    = {NASSOC{1'b1}};
			tv_waddr = rst_sweep_idx;
			tv_wdata = tv_build({TAG_BIT{1'b0}}, 1'b0);
		end else if (flush_s1) begin
			// (P1) Flush S1: invalidate matching way(s)
			//   All matching ways get the same wdata (tag preserved, valid=0).
			//   Normally at most one way matches; shared wdata is fine since
			//   the tag is flush_s1_tag for any matching way.
			for (mi = 0; mi < NASSOC; mi = mi + 1) begin
				tv_we[mi] = flush_s1_way_match[mi];
			end
			tv_waddr = flush_s1_idx;
			tv_wdata = tv_build(flush_s1_tag, 1'b0);
		end else if (refill_launch_invalidate) begin
			// (P2) Miss launch: invalidate victim immediately so old tag
			// cannot hit while refill data words are partially written.
			tv_we[victim_way] = 1'b1;
			tv_waddr = s1_idx;
			tv_wdata = tv_build({TAG_BIT{1'b0}}, 1'b0);
		end else if (refill_committing) begin
			// (P3) Refill commit: mark refill way as valid with correct tag
			tv_we[refill_way] = 1'b1;
			tv_waddr = refill_idx;
			tv_wdata = tv_build(refill_tag, 1'b1);
		end

		// ===== Tag-valid READ port =====
		if (flush_flag && !rst_sweep_active) begin
			// Flush S0: launch read at flush set index
			tv_re    = {NASSOC{1'b1}};
			tv_raddr = flush_idx;
		end else if (s0_launch) begin
			// Normal S0 lookup: read all ways at request set index
			tv_re    = {NASSOC{1'b1}};
			tv_raddr = s0_idx;
		end

		// ===== Data RAM WRITE port: refill beat =====
		if (refill_active && mem_done) begin
			dram_we[refill_way] = 1'b1;
			dram_waddr = {refill_idx, refill_next_beat};
			dram_wdata = mem_read_data;
		end

		// ===== Data RAM READ port: S0 lookup =====
		if (s0_launch && !rst_sweep_active && !flush_s1) begin
			dram_re    = {NASSOC{1'b1}};
			dram_raddr = {s0_idx, s0_wsel};
		end
	end

	// =====================================================================
	//  Refill memory request FSM  (word-level, non-burst)
	// =====================================================================
	always @(*) begin
		mem_rw_flag    = 2'b00;
		mem_addr       = 32'b0;
		mem_write_data = 32'b0;
		mem_write_mask = 4'b0000;

		if (refill_active && !refill_beat_req_sent && !refill_all_done) begin
			mem_rw_flag = 2'b01;   // read request
			mem_addr    = {refill_tag, refill_idx, refill_next_beat, 2'b00};
		end
	end

	// =====================================================================
	//  Main sequential logic
	// =====================================================================
	integer j, k;
	always @(posedge clk) begin
		if (rst) begin
			// --- Pipeline / state reset ---
			s1_valid             <= 1'b0;
			s1_addr              <= 32'b0;
			s1_tag               <= {TAG_BIT{1'b0}};
			s1_idx               <= {INDEX_BIT{1'b0}};
			s1_wsel              <= {WORD_SELECT_BIT{1'b0}};
			s1_refill_rw_bypass_valid <= 1'b0;
			s1_refill_rw_bypass_data  <= 32'b0;
			rdata_r              <= 32'b0;
			refill_active        <= 1'b0;
			refill_way           <= {WAY_W{1'b0}};
			refill_tag           <= {TAG_BIT{1'b0}};
			refill_idx           <= {INDEX_BIT{1'b0}};
			refill_crit_word     <= {WORD_SELECT_BIT{1'b0}};
			refill_word_valid    <= {NWORD{1'b0}};
			refill_next_beat     <= {WORD_SELECT_BIT{1'b0}};
			refill_phase1        <= 1'b0;
			refill_done_pending  <= 1'b0;
			refill_beat_req_sent <= 1'b0;
			refill_words_rcvd    <= {(WORD_SELECT_BIT+1){1'b0}};
			blocked_valid        <= 1'b0;
			blocked_addr         <= 32'b0;
			flush_s1             <= 1'b0;
			flush_s1_idx         <= {INDEX_BIT{1'b0}};
			flush_s1_tag         <= {TAG_BIT{1'b0}};
			// PLRU register array reset
			for (k = 0; k < NSET; k = k + 1)
				plru[k] <= {NASSOC{1'b0}};
			// Initiate reset sweep to clear tag-valid RAM valid bits
			rst_sweep_active     <= 1'b1;
			rst_sweep_idx        <= {INDEX_BIT{1'b0}};
		end else begin

			// ============================================================
			//  Reset sweep: advance index each cycle; tag-valid RAM write
			//  is driven by the combinational port mux above.
			// ============================================================
			if (rst_sweep_active) begin
				if (rst_sweep_last)
					rst_sweep_active <= 1'b0;
				else
					rst_sweep_idx <= rst_sweep_idx + 1'b1;
			end

			// ============================================================
			//  Flush pipeline:
			//  Cycle A: flush_flag → launch tag-valid read (comb mux).
			//           Register flush context for cycle B.
			//  Cycle B: flush_s1 → compare + write invalid (comb mux).
			// ============================================================
			if (flush_flag && !rst_sweep_active) begin
				flush_s1     <= 1'b1;
				flush_s1_idx <= flush_idx;
				flush_s1_tag <= flush_tag;
			end else begin
				flush_s1 <= 1'b0;
			end

			// ============================================================
			//  refill_done_pending consumed → clear (1-cycle pulse)
			// ============================================================
			if (refill_done_pending) begin
				refill_done_pending <= 1'b0;
			end

			// ============================================================
			//  Refill beat handling
			// ============================================================
			if (refill_active && mem_done) begin
				// Word arrived — mark valid
				refill_word_valid[refill_next_beat] <= 1'b1;
				refill_words_rcvd <= refill_words_rcvd + 1'b1;

				// Critical word: same-cycle early restart in common case.
				// If this cycle already carries an S1 done pulse, defer miss
				// completion by one cycle via refill_done_pending.
				if (refill_phase1) begin
					rdata_r <= mem_read_data;
					refill_done_pending <= s1_hit_done;
					refill_phase1 <= 1'b0;
				end

				refill_beat_req_sent <= 1'b0;
				if (refill_words_rcvd + 1'b1 == NWORD[WORD_SELECT_BIT:0]) begin
					// All words received — line committed to data RAM.
					// Tag-valid RAM commit is in the combinational port mux.
					refill_active <= 1'b0;
					// Update PLRU for the refilled way (register-based)
					plru[refill_idx][refill_way] <= 1'b1;
					// If all plru bits would be 1, reset to only refill way
					if (&(plru[refill_idx] | ({{(NASSOC-1){1'b0}}, 1'b1} << refill_way)))
						plru[refill_idx] <= ({{(NASSOC-1){1'b0}}, 1'b1} << refill_way);
				end else begin
					refill_next_beat <= wrap_next(refill_next_beat, refill_crit_word);
				end
			end

			// Track whether current beat request is accepted by lower memory.
			// Mark "sent" only on real fire (request valid and !mem_busy).
			if (mem_req_fire) begin
				refill_beat_req_sent <= 1'b1;
			end

			// ============================================================
			//  S1 processing
			// ============================================================
			if (s1_valid) begin
				if (refill_done_pending) begin
					// Deferred refill response is emitted this cycle; hold S1 so
					// we never collapse two completions into one done pulse.
					s1_valid <= s1_valid;
				end else if (s1_early_restart_bypass) begin
					// Early-restart: done/read_data driven combinationally.
					// Keep refill_done_pending untouched here. If a critical-word
					// completion collided with this S1 done, pending pulse is used
					// to preserve one response per cycle.
					s1_valid <= 1'b0;
				end else if (s1_any_hit) begin
					// --- Committed line hit ---
					s1_valid <= 1'b0;
					// Update PLRU (register-based, all-way access in one cycle)
					plru[s1_idx][s1_hit_way] <= 1'b1;
					if (&(plru[s1_idx] | ({{(NASSOC-1){1'b0}}, 1'b1} << s1_hit_way)))
						plru[s1_idx] <= ({{(NASSOC-1){1'b0}}, 1'b1} << s1_hit_way);
				end else if (s1_refill_word_ready) begin
					// --- Refill-line partial hit ---
					s1_valid <= 1'b0;
				end else begin
					// --- Miss ---
					if (!refill_active) begin
						// Launch new refill
						refill_active        <= 1'b1;
						refill_way           <= victim_way;
						refill_tag           <= s1_tag;
						refill_idx           <= s1_idx;
						refill_crit_word     <= s1_wsel;
						refill_next_beat     <= s1_wsel;
						refill_word_valid    <= {NWORD{1'b0}};
						refill_phase1        <= 1'b1;
						refill_done_pending  <= 1'b0;
						refill_beat_req_sent <= 1'b0;
						refill_words_rcvd    <= {(WORD_SELECT_BIT+1){1'b0}};
						// Victim tag-valid is invalidated at miss launch (port_mux
						// P2), then overwritten with new {tag,valid=1} at commit.
						s1_valid <= 1'b0;
					end else begin
						// Refill active — capture to blocked slot
						if (!blocked_valid) begin
							blocked_valid <= 1'b1;
							blocked_addr  <= s1_addr;
							s1_valid      <= 1'b0;
						end
						// else: blocked slot full — S1 stays stalled
					end
				end
			end

			// ============================================================
			//  Blocked request replay
			// ============================================================
			if (blocked_can_replay && !s1_stall) begin
				s1_valid <= 1'b1;
				s1_addr  <= blocked_addr;
				s1_tag   <= blocked_tag;
				s1_idx   <= blocked_idx;
				s1_wsel  <= blocked_wsel;
				s1_refill_rw_bypass_valid <= s0_refill_rw_collision;
				s1_refill_rw_bypass_data  <= mem_read_data;
				blocked_valid <= 1'b0;
			end

			// ============================================================
			//  S0 → S1 pipeline advance
			// ============================================================
			if (req_accept && !blocked_can_replay) begin
				s1_valid <= 1'b1;
				s1_addr  <= addr_;
				s1_tag   <= addr_tag_f(addr_);
				s1_idx   <= addr_idx_f(addr_);
				s1_wsel  <= addr_wsel_f(addr_);
				s1_refill_rw_bypass_valid <= s0_refill_rw_collision;
				s1_refill_rw_bypass_data  <= mem_read_data;
			end else if (s1_completing && !blocked_can_replay && !req_accept) begin
				// S1 completed and nothing new — clear S1
				s1_valid <= 1'b0;
				s1_refill_rw_bypass_valid <= 1'b0;
			end

		end // !rst
	end // always

	// =====================================================================
	//  Assertions (simulation only)
	// =====================================================================
	// synopsys translate_off
	always @(posedge clk) begin
		if (!rst && !rst_sweep_active) begin
			if (mem_done && !refill_active)
				$display("ASSERTION FAIL [cache]: mem_done with no active refill.");
			if (s1_miss && !s1_final_hit && refill_active && blocked_valid)
				$display("ASSERTION FAIL [cache]: second miss with blocked_req already full.");
		end
	end
	// synopsys translate_on

	// =====================================================================
	//  PMU compatibility  (I$ is read-only so write PMU counters = 0)
	// =====================================================================
`ifdef PMU_EN
	assign pmu_access_pulse_o       = req_accept;
	assign pmu_read_access_pulse_o  = req_accept;
	assign pmu_write_access_pulse_o = 1'b0;
	assign pmu_read_hit_pulse_o     = s1_completing;
	assign pmu_read_miss_pulse_o    = s1_valid && s1_miss && !refill_active;
	assign pmu_write_hit_pulse_o    = 1'b0;
	assign pmu_write_miss_pulse_o   = 1'b0;
	assign pmu_refill_start_pulse_o = s1_valid && s1_miss && !refill_active;
	assign pmu_mem_read_req_pulse_o = mem_req_fire;
	assign pmu_mem_write_req_pulse_o= 1'b0;
	assign pmu_busy_level_o         = busy_r;
`endif

endmodule // cache