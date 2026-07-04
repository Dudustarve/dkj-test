// =============================================================================
// Module: store_buffer_glue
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

module store_buffer_glue #(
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

    // store-buffer controls
    input             commit_store_i,
    input             flush_uncommitted_i,
    output wire       storebuf_empty_o,

    // to dcache core
    output reg  [ 1:0] dc_rw_flag_o  ,
    output reg  [31:0] dc_addr_o     ,
    input       [31:0] dc_read_data_i,
    output reg  [31:0] dc_write_data_o,
    output reg  [ 3:0] dc_write_mask_o,
    input              dc_busy_i,
    input              dc_done_i
`ifdef PMU_EN
    ,
    output wire       pmu_sb_alloc_ok_pulse_o,             // SB层：成功分配store entry
    output wire       pmu_sb_alloc_block_full_pulse_o,     // SB层：新到store首拍因SB满被阻塞
    output wire       pmu_sb_commit_mark_pulse_o,          // SB层：WB退休将最老未提交entry标记为committed
    output wire       pmu_sb_flush_drop_pulse_o,           // SB层：flush实际丢弃了未提交tail
    output wire       pmu_sb_full_level_o,                 // SB层：SB当前满
    output wire       pmu_sb_nonempty_level_o,             // SB层：SB当前非空
    output wire       pmu_sb_has_committed_level_o,        // SB层：SB当前存在可后台drain的committed前缀
    output wire       pmu_glue_load_full_forward_pulse_o,  // glue层：load被SB全字前递，未访问dcache
    output wire       pmu_glue_load_partial_forward_pulse_o,// glue层：load部分前递并发起dcache补基底字
    output wire       pmu_glue_load_no_forward_pulse_o,    // glue层：load无前递，纯dcache基底字
    output wire       pmu_glue_drain_launch_pulse_o,       // glue层：后台drain发起一个dcache写请求
    output wire       pmu_glue_drain_done_pulse_o,         // glue层：后台drain完成并弹出一个committed entry
    output wire       pmu_glue_drain_inflight_level_o,     // glue层：后台drain事务在途
    output wire       pmu_glue_busy_level_o                // glue层：前台请求在pending队列中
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

    reg        sb_pop_committed;

    wire       sb_empty;
    wire       sb_has_committed;
    wire [29:0] sb_head_addr_word;
    wire [31:0] sb_head_data;
    wire [3:0]  sb_head_mask;

    reg  [29:0] sb_query_addr_word;
    wire [3:0]  sb_query_mask;
    wire [31:0] sb_query_data;

`ifdef PMU_EN
    wire sb_pmu_alloc_ok;
    wire sb_pmu_commit_mark;
    wire sb_pmu_flush_drop;
    wire sb_pmu_full;
    wire sb_pmu_nonempty;
    wire sb_pmu_has_committed;
`endif

    store_buffer #(.SB_DEPTH(SB_DEPTH)) u_store_buffer (
        .clk(clk),
        .rst(rst),
        .alloc_valid_i(sb_alloc_valid),
        .alloc_addr_word_i(sb_alloc_addr_word),
        .alloc_data_i(sb_alloc_data),
        .alloc_mask_i(sb_alloc_mask),
        .alloc_ready_o(sb_alloc_ready),
        .alloc_fire_o(),
        .commit_store_i(commit_store_i),
        .flush_uncommitted_i(flush_uncommitted_i),
        .pop_committed_i(sb_pop_committed),
        .empty_o(sb_empty),
        .full_o(),
        .has_committed_o(sb_has_committed),
`ifdef PMU_EN
        .pmu_alloc_ok_pulse_o(sb_pmu_alloc_ok),
        .pmu_commit_mark_pulse_o(sb_pmu_commit_mark),
        .pmu_flush_drop_pulse_o(sb_pmu_flush_drop),
        .pmu_full_level_o(sb_pmu_full),
        .pmu_nonempty_level_o(sb_pmu_nonempty),
        .pmu_has_committed_level_o(sb_pmu_has_committed),
`endif
        .head_addr_word_o(sb_head_addr_word),
        .head_data_o(sb_head_data),
        .head_mask_o(sb_head_mask),
        .query_addr_word_i(sb_query_addr_word),
        .query_mask_o(sb_query_mask),
        .query_data_o(sb_query_data)
    );

    assign storebuf_empty_o = sb_empty;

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
    wire [29:0] req_addr_word = req_addr[31:2];

    wire sb_query_full_word = &sb_query_mask;

    reg        req_done_now;
    reg [31:0] read_data_r;
    assign done = req_done_now;
    assign read_data = read_data_r;

    reg launch_fg_load;

    reg capture_pending_new;
    reg capture_pending_load_issued;
    reg set_pending_load_issued;
    reg clear_pending;

    reg set_drain_inflight;
    reg clear_drain_inflight;

    // Flush only kills speculative foreground requests (live + pending).
    // Committed background drain must remain alive.
    wire kill_fg_req = flush_uncommitted_i;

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

        dc_rw_flag_o = 2'b00;
        dc_addr_o = 32'b0;
        dc_write_data_o = 32'b0;
        dc_write_mask_o = 4'b0000;

        launch_fg_load = 1'b0;

        capture_pending_new = 1'b0;
        capture_pending_load_issued = 1'b0;
        set_pending_load_issued = 1'b0;
        clear_pending = 1'b0;

        set_drain_inflight = 1'b0;
        clear_drain_inflight = 1'b0;

        // -----------------------------------------------------------------
        // Foreground path
        // -----------------------------------------------------------------
        if (!kill_fg_req) begin
            if (!busy) begin
                if (rw_flag_[0]) begin
                    // Load: first try full-word SB forward.
                    if (sb_query_full_word) begin
                        read_data_r = sb_query_data;
                        req_done_now = 1'b1;
                    end else begin
                        // Need base cache word from dcache.
                        if (!dc_busy_i && !drain_inflight_r) begin
                            launch_fg_load = 1'b1;
                            dc_rw_flag_o = 2'b01;
                            dc_addr_o = {addr_[31:2], 2'b00};

                            if (dc_done_i) begin
                                read_data_r = merge_word(dc_read_data_i, sb_query_data, sb_query_mask);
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
                    if (sb_alloc_ready) begin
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
                        end else if (!dc_busy_i && !drain_inflight_r) begin
                            launch_fg_load = 1'b1;
                            dc_rw_flag_o = 2'b01;
                            dc_addr_o = {pending_addr[31:2], 2'b00};
                            if (dc_done_i) begin
                                read_data_r = merge_word(dc_read_data_i, sb_query_data, sb_query_mask);
                                req_done_now = 1'b1;
                                clear_pending = 1'b1;
                            end else begin
                                set_pending_load_issued = 1'b1;
                            end
                        end
                    end else if (dc_done_i) begin
                        read_data_r = merge_word(dc_read_data_i, sb_query_data, sb_query_mask);
                        req_done_now = 1'b1;
                        clear_pending = 1'b1;
                    end
                end else if (pending_rw_flag[1]) begin
                    if (sb_alloc_ready) begin
                        sb_alloc_valid = 1'b1;
                        sb_alloc_addr_word = pending_addr[31:2];
                        sb_alloc_data = pending_write_data;
                        sb_alloc_mask = pending_write_mask;
                        req_done_now = 1'b1;
                        clear_pending = 1'b1;
                    end
                end
            end
        end

        // -----------------------------------------------------------------
        // Background drain (only when no foreground dcache launch this cycle)
        // -----------------------------------------------------------------
        if (!launch_fg_load) begin
            if (drain_inflight_r) begin
                if (dc_done_i) begin
                    sb_pop_committed = 1'b1;
                    clear_drain_inflight = 1'b1;
                end
            end else if (sb_has_committed && !dc_busy_i) begin
                dc_rw_flag_o = 2'b10;
                dc_addr_o = {sb_head_addr_word, 2'b00};
                dc_write_data_o = sb_head_data;
                dc_write_mask_o = sb_head_mask;

                if (dc_done_i) begin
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
        end else if (flush_uncommitted_i) begin
            // Flush kills only speculative foreground shadow state.
            // Committed drain state is preserved unless an actual drain completion arrives.
            busy <= 1'b0;
            pending_rw_flag <= 2'b00;
            pending_addr <= 32'b0;
            pending_write_data <= 32'b0;
            pending_write_mask <= 4'b0;
            pending_load_issued_r <= 1'b0;

            if (drain_inflight_r && dc_done_i)
                drain_inflight_r <= 1'b0;
            else if (!drain_inflight_r && set_drain_inflight)
                drain_inflight_r <= 1'b1;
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
                pending_rw_flag <= 2'b00;
                pending_addr <= 32'b0;
                pending_write_data <= 32'b0;
                pending_write_mask <= 4'b0;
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

`ifndef SYNTHESIS
    reg flush_d_r;
    reg flush_keep_drain_r;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            flush_d_r <= 1'b0;
            flush_keep_drain_r <= 1'b0;
        end else begin
            flush_d_r <= flush_uncommitted_i;
            flush_keep_drain_r <= flush_uncommitted_i && drain_inflight_r && !dc_done_i;
        end
    end

    always @(posedge clk) begin
        if (!rst) begin
            if (flush_uncommitted_i && req_done_now) begin
                $display("ASSERT FAIL(store_buffer_glue): flush cycle must not produce foreground done");
                $stop;
            end
            if (flush_uncommitted_i && sb_alloc_valid) begin
                $display("ASSERT FAIL(store_buffer_glue): flush cycle must not allocate foreground store");
                $stop;
            end
            if (flush_uncommitted_i && launch_fg_load) begin
                $display("ASSERT FAIL(store_buffer_glue): flush cycle must not launch foreground load");
                $stop;
            end
            if (flush_keep_drain_r && !drain_inflight_r) begin
                $display("ASSERT FAIL(store_buffer_glue): flush must not clear drain_inflight without drain completion");
                $stop;
            end
            if (flush_d_r && busy) begin
                $display("ASSERT FAIL(store_buffer_glue): pending foreground busy must be cleared after flush");
                $stop;
            end
        end
    end
`endif

`ifdef PMU_EN
    // glue层事件只反映“前台调度和后台drain行为”，不再混入dcache core命中统计。
    wire glue_live_store_req = (!busy) && rw_flag_[1] && !kill_fg_req;
    wire glue_load_full_forward_evt = ((!busy) && rw_flag_[0] && !kill_fg_req && sb_query_full_word)
                                    || (busy && pending_rw_flag[0] && !pending_load_issued_r && sb_query_full_word);
    wire glue_load_partial_forward_evt = launch_fg_load && (|sb_query_mask) && !sb_query_full_word;
    wire glue_load_no_forward_evt = launch_fg_load && (sb_query_mask == 4'b0000);
    wire glue_drain_launch_evt = (!launch_fg_load) && !drain_inflight_r && sb_has_committed && !dc_busy_i;

    assign pmu_sb_alloc_ok_pulse_o = sb_pmu_alloc_ok;
    assign pmu_sb_alloc_block_full_pulse_o = glue_live_store_req && !sb_alloc_ready;
    assign pmu_sb_commit_mark_pulse_o = sb_pmu_commit_mark;
    assign pmu_sb_flush_drop_pulse_o = sb_pmu_flush_drop;
    assign pmu_sb_full_level_o = sb_pmu_full;
    assign pmu_sb_nonempty_level_o = sb_pmu_nonempty;
    assign pmu_sb_has_committed_level_o = sb_pmu_has_committed;

    assign pmu_glue_load_full_forward_pulse_o = glue_load_full_forward_evt;
    assign pmu_glue_load_partial_forward_pulse_o = glue_load_partial_forward_evt;
    assign pmu_glue_load_no_forward_pulse_o = glue_load_no_forward_evt;
    assign pmu_glue_drain_launch_pulse_o = glue_drain_launch_evt;
    assign pmu_glue_drain_done_pulse_o = sb_pop_committed;
    assign pmu_glue_drain_inflight_level_o = drain_inflight_r;
    assign pmu_glue_busy_level_o = busy;
`endif

endmodule
