// =============================================================================
// Module: dcache_sb_bridge
//
// Function:
//   Data-side bridge that decouples Store Buffer and DCache core.
//
// Design idea:
//   - Standalone store_buffer module owns speculative/committed store states
//   - Standalone dcache module owns cache-array/miss/writeback logic only
//   - Bridge arbitrates foreground load/store-alloc and background drain
//
// Responsibility:
//   - MEM store request -> SB allocate (speculative)
//   - WB commit pulse -> SB committed window advance
//   - Load path -> SB merge + dcache base-word read
//   - Background drain -> committed FIFO head to dcache write path
// =============================================================================

`include "defines.v"

module dcache_sb_bridge #(
    parameter WORD_SELECT_BIT = 3,
    parameter INDEX_BIT       = 2,
    parameter NASSOC          = 4
`ifdef CFG_STORE_BUFFER_DEPTH
    ,
    parameter SB_DEPTH        = `CFG_STORE_BUFFER_DEPTH
`else
    ,
    parameter SB_DEPTH        = 4
`endif
) (
    input             clk           ,
    input             rst           ,
    // from cpu core
    input      [ 1:0] rw_flag_      , // [0] read request, [1] store-buffer allocate request
    input      [31:0] addr_         ,
    output     [31:0] read_data     ,
    input      [31:0] write_data_   ,
    input      [ 3:0] write_mask_   ,
    output reg        busy          ,
    output            done          ,
    input             flush_flag    ,
    input      [31:0] flush_addr    ,

    // store-buffer controls
    input             commit_store_i,
    input             flush_uncommitted_i,
    output wire       storebuf_empty_o,

    // to lower memory
    output wire [ 1:0] mem_rw_flag   ,
    output wire [31:0] mem_addr      ,
    input      [31:0] mem_read_data  ,
    output wire [31:0] mem_write_data,
    output wire [ 3:0] mem_write_mask,
    input             mem_busy      ,
    input             mem_done
`ifdef PMU_EN
    ,
    output wire       pmu_access_pulse_o,
    output wire       pmu_read_access_pulse_o,
    output wire       pmu_write_access_pulse_o,
    output wire       pmu_read_hit_pulse_o,
    output wire       pmu_read_miss_pulse_o,
    output wire       pmu_write_hit_pulse_o,
    output wire       pmu_write_miss_pulse_o,
    output wire       pmu_refill_start_pulse_o,
    output wire       pmu_mem_read_req_pulse_o,
    output wire       pmu_mem_write_req_pulse_o,
    output wire       pmu_busy_level_o
`endif
);

    // -------------------------------------------------------------------------
    // Standalone Store Buffer instance
    // -------------------------------------------------------------------------
    reg        sb_alloc_valid;
    reg [29:0] sb_alloc_addr_word;
    reg [31:0] sb_alloc_data;
    reg [3:0]  sb_alloc_mask;
    wire       sb_alloc_ready;
    wire       sb_alloc_fire;

    reg        sb_pop_committed;

    wire       sb_empty;
    wire       sb_full;
    wire       sb_has_committed;
    wire [29:0] sb_head_addr_word;
    wire [31:0] sb_head_data;
    wire [3:0]  sb_head_mask;

    reg  [29:0] sb_query_addr_word;
    wire [3:0]  sb_query_mask;
    wire [31:0] sb_query_data;

    store_buffer #(.SB_DEPTH(SB_DEPTH)) u_store_buffer (
        .clk(clk),
        .rst(rst),
        .alloc_valid_i(sb_alloc_valid),
        .alloc_addr_word_i(sb_alloc_addr_word),
        .alloc_data_i(sb_alloc_data),
        .alloc_mask_i(sb_alloc_mask),
        .alloc_ready_o(sb_alloc_ready),
        .alloc_fire_o(sb_alloc_fire),
        .commit_store_i(commit_store_i),
        .flush_uncommitted_i(flush_uncommitted_i),
        .pop_committed_i(sb_pop_committed),
        .empty_o(sb_empty),
        .full_o(sb_full),
        .has_committed_o(sb_has_committed),
        .head_addr_word_o(sb_head_addr_word),
        .head_data_o(sb_head_data),
        .head_mask_o(sb_head_mask),
        .query_addr_word_i(sb_query_addr_word),
        .query_mask_o(sb_query_mask),
        .query_data_o(sb_query_data)
    );

    assign storebuf_empty_o = sb_empty;

    // -------------------------------------------------------------------------
    // Pure DCache core instance (no store-buffer logic inside)
    // -------------------------------------------------------------------------
    reg [1:0]  dc_rw_flag;
    reg [31:0] dc_addr;
    reg [31:0] dc_write_data;
    reg [3:0]  dc_write_mask;

    wire [31:0] dc_read_data;
    wire        dc_busy;
    wire        dc_done;

`ifdef PMU_EN
    wire dc_pmu_access;
    wire dc_pmu_read_access;
    wire dc_pmu_write_access;
    wire dc_pmu_read_hit;
    wire dc_pmu_read_miss;
    wire dc_pmu_write_hit;
    wire dc_pmu_write_miss;
    wire dc_pmu_refill_start;
    wire dc_pmu_mem_read_req;
    wire dc_pmu_mem_write_req;
    wire dc_pmu_busy;
`endif

    dcache #(
        .WORD_SELECT_BIT(WORD_SELECT_BIT),
        .INDEX_BIT(INDEX_BIT),
        .NASSOC(NASSOC)
    ) u_dcache (
        .clk(clk),
        .rst(rst),
        .rw_flag_(dc_rw_flag),
        .addr_(dc_addr),
        .read_data(dc_read_data),
        .write_data_(dc_write_data),
        .write_mask_(dc_write_mask),
        .busy(dc_busy),
        .done(dc_done),
        .flush_flag(flush_flag),
        .flush_addr(flush_addr),
        .mem_rw_flag(mem_rw_flag),
        .mem_addr(mem_addr),
        .mem_read_data(mem_read_data),
        .mem_write_data(mem_write_data),
        .mem_write_mask(mem_write_mask),
        .mem_busy(mem_busy),
        .mem_done(mem_done)
`ifdef PMU_EN
        ,
        .pmu_access_pulse_o(dc_pmu_access),
        .pmu_read_access_pulse_o(dc_pmu_read_access),
        .pmu_write_access_pulse_o(dc_pmu_write_access),
        .pmu_read_hit_pulse_o(dc_pmu_read_hit),
        .pmu_read_miss_pulse_o(dc_pmu_read_miss),
        .pmu_write_hit_pulse_o(dc_pmu_write_hit),
        .pmu_write_miss_pulse_o(dc_pmu_write_miss),
        .pmu_refill_start_pulse_o(dc_pmu_refill_start),
        .pmu_mem_read_req_pulse_o(dc_pmu_mem_read_req),
        .pmu_mem_write_req_pulse_o(dc_pmu_mem_write_req),
        .pmu_busy_level_o(dc_pmu_busy)
`endif
    );

    // -------------------------------------------------------------------------
    // Bridge front request shadow registers
    // -------------------------------------------------------------------------
    reg [1:0]  pending_rw_flag;
    reg [31:0] pending_addr;
    reg [31:0] pending_write_data;
    reg [3:0]  pending_write_mask;
    reg        pending_load_issued_r;

    // Track background drain transaction ownership to know when dcache done
    // corresponds to drain completion and should pop committed SB head.
    reg drain_inflight_r;

    // -------------------------------------------------------------------------
    // Helpers
    // -------------------------------------------------------------------------
    function [31:0] merge_word;
        input [31:0] base_i;
        input [31:0] sb_data_i;
        input [3:0]  sb_mask_i;
        reg [31:0] mask_expand_i;
        begin
            mask_expand_i = {{8{sb_mask_i[3]}}, {8{sb_mask_i[2]}}, {8{sb_mask_i[1]}}, {8{sb_mask_i[0]}}};
            merge_word = (base_i & ~mask_expand_i) | (sb_data_i & mask_expand_i);
        end
    endfunction

    // Active foreground request source
    wire [1:0]  req_rw_flag   = busy ? pending_rw_flag   : rw_flag_;
    wire [31:0] req_addr      = busy ? pending_addr      : addr_;
    wire [31:0] req_wdata     = busy ? pending_write_data: write_data_;
    wire [3:0]  req_wmask     = busy ? pending_write_mask: write_mask_;

    wire req_is_load  = req_rw_flag[0];
    wire req_is_store = req_rw_flag[1];
    wire [29:0] req_addr_word = req_addr[31:2];

    wire sb_query_full_word = &sb_query_mask;

    reg        req_done_now;
    reg [31:0] read_data_r;
    assign done = req_done_now;
    assign read_data = read_data_r;

    reg launch_fg_load;
    reg launch_bg_drain;

    reg capture_pending_new;
    reg capture_pending_load_issued;
    reg set_pending_load_issued;
    reg clear_pending;

    reg set_drain_inflight;
    reg clear_drain_inflight;

    always @(*) begin
        // defaults
        req_done_now = 1'b0;
        read_data_r = 32'b0;

        sb_alloc_valid = 1'b0;
        sb_alloc_addr_word = 30'b0;
        sb_alloc_data = 32'b0;
        sb_alloc_mask = 4'b0;
        sb_pop_committed = 1'b0;

        // SB query always follows current request address.
        sb_query_addr_word = req_addr_word;

        dc_rw_flag = 2'b00;
        dc_addr = 32'b0;
        dc_write_data = 32'b0;
        dc_write_mask = 4'b0000;

        launch_fg_load = 1'b0;
        launch_bg_drain = 1'b0;

        capture_pending_new = 1'b0;
        capture_pending_load_issued = 1'b0;
        set_pending_load_issued = 1'b0;
        clear_pending = 1'b0;

        set_drain_inflight = 1'b0;
        clear_drain_inflight = 1'b0;

        // -----------------------------------------------------------------
        // Foreground path
        // -----------------------------------------------------------------
        if (!busy) begin
            if (rw_flag_[0]) begin
                // Load: first try full-word SB forward.
                if (sb_query_full_word) begin
                    read_data_r = sb_query_data;
                    req_done_now = 1'b1;
                end else begin
                    // Need base cache word from dcache.
                    if (!dc_busy && !drain_inflight_r) begin
                        launch_fg_load = 1'b1;
                        dc_rw_flag = 2'b01;
                        dc_addr = {addr_[31:2], 2'b00};

                        if (dc_done) begin
                            read_data_r = merge_word(dc_read_data, sb_query_data, sb_query_mask);
                            req_done_now = 1'b1;
                        end else begin
                            capture_pending_new = 1'b1;
                            capture_pending_load_issued = 1'b1;
                        end
                    end else begin
                        // Wait until dcache is free to launch load.
                        capture_pending_new = 1'b1;
                        capture_pending_load_issued = 1'b0;
                    end
                end
            end else if (rw_flag_[1]) begin
                // Store in MEM means only allocate into SB.
                if (sb_alloc_ready && !flush_uncommitted_i) begin
                    sb_alloc_valid = 1'b1;
                    sb_alloc_addr_word = addr_[31:2];
                    sb_alloc_data = write_data_;
                    sb_alloc_mask = write_mask_;
                    req_done_now = 1'b1;
                end else begin
                    // SB full: hold request until a drain pop creates room.
                    capture_pending_new = 1'b1;
                    capture_pending_load_issued = 1'b0;
                end
            end
        end else begin
            // busy -> operate on pending request
            if (pending_rw_flag[0]) begin
                if (!pending_load_issued_r) begin
                    if (sb_query_full_word) begin
                        read_data_r = sb_query_data;
                        req_done_now = 1'b1;
                        clear_pending = 1'b1;
                    end else if (!dc_busy && !drain_inflight_r) begin
                        launch_fg_load = 1'b1;
                        dc_rw_flag = 2'b01;
                        dc_addr = {pending_addr[31:2], 2'b00};
                        if (dc_done) begin
                            read_data_r = merge_word(dc_read_data, sb_query_data, sb_query_mask);
                            req_done_now = 1'b1;
                            clear_pending = 1'b1;
                        end else begin
                            set_pending_load_issued = 1'b1;
                        end
                    end
                end else if (dc_done) begin
                    read_data_r = merge_word(dc_read_data, sb_query_data, sb_query_mask);
                    req_done_now = 1'b1;
                    clear_pending = 1'b1;
                end
            end else if (pending_rw_flag[1]) begin
                if (sb_alloc_ready && !flush_uncommitted_i) begin
                    sb_alloc_valid = 1'b1;
                    sb_alloc_addr_word = pending_addr[31:2];
                    sb_alloc_data = pending_write_data;
                    sb_alloc_mask = pending_write_mask;
                    req_done_now = 1'b1;
                    clear_pending = 1'b1;
                end
            end
        end

        // -----------------------------------------------------------------
        // Background drain (only when no foreground dcache launch this cycle)
        // -----------------------------------------------------------------
        if (!launch_fg_load) begin
            if (drain_inflight_r) begin
                if (dc_done) begin
                    sb_pop_committed = 1'b1;
                    clear_drain_inflight = 1'b1;
                end
            end else if (sb_has_committed && !dc_busy) begin
                launch_bg_drain = 1'b1;
                dc_rw_flag = 2'b10;
                dc_addr = {sb_head_addr_word, 2'b00};
                dc_write_data = sb_head_data;
                dc_write_mask = sb_head_mask;

                if (dc_done) begin
                    sb_pop_committed = 1'b1;
                end else begin
                    set_drain_inflight = 1'b1;
                end
            end
        end
    end

    // -------------------------------------------------------------------------
    // Sequential state updates
    // -------------------------------------------------------------------------
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            busy <= 1'b0;
            pending_rw_flag <= 2'b00;
            pending_addr <= 32'b0;
            pending_write_data <= 32'b0;
            pending_write_mask <= 4'b0;
            pending_load_issued_r <= 1'b0;
            drain_inflight_r <= 1'b0;
        end else begin
            // Capture new pending request from live input.
            if (!busy && capture_pending_new) begin
                busy <= 1'b1;
                pending_rw_flag <= rw_flag_;
                pending_addr <= addr_;
                pending_write_data <= write_data_;
                pending_write_mask <= write_mask_;
                pending_load_issued_r <= capture_pending_load_issued;
            end

            // Pending request completion.
            if (busy && clear_pending) begin
                busy <= 1'b0;
                pending_load_issued_r <= 1'b0;
            end else if (busy && set_pending_load_issued) begin
                pending_load_issued_r <= 1'b1;
            end

            if (set_drain_inflight)
                drain_inflight_r <= 1'b1;
            if (clear_drain_inflight)
                drain_inflight_r <= 1'b0;
        end
    end

`ifdef PMU_EN
    wire live_access = (!busy) && (rw_flag_ != 2'b00);
    wire live_read_access = (!busy) && rw_flag_[0];
    wire live_write_access = (!busy) && rw_flag_[1];

    wire live_read_hit = live_read_access && (sb_query_full_word || (launch_fg_load && dc_done));
    wire live_read_miss = live_read_access && !live_read_hit;

    wire live_write_hit = live_write_access && sb_alloc_ready;
    wire live_write_miss = live_write_access && !sb_alloc_ready;

    assign pmu_access_pulse_o = live_access;
    assign pmu_read_access_pulse_o = live_read_access;
    assign pmu_write_access_pulse_o = live_write_access;
    assign pmu_read_hit_pulse_o = live_read_hit;
    assign pmu_read_miss_pulse_o = live_read_miss;
    assign pmu_write_hit_pulse_o = live_write_hit;
    assign pmu_write_miss_pulse_o = live_write_miss;
    assign pmu_refill_start_pulse_o = launch_fg_load && !dc_done;
    assign pmu_mem_read_req_pulse_o = (mem_rw_flag == 2'b01);
    assign pmu_mem_write_req_pulse_o = (mem_rw_flag == 2'b10);
    assign pmu_busy_level_o = busy;
`endif

endmodule
