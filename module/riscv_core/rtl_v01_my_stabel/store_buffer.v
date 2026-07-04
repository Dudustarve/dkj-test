// =============================================================================
// Module: store_buffer
//
// Function:
//   Program-order FIFO store buffer with separate valid/committed windows.
//
// Design idea:
//   - valid_count tracks total allocated entries from head
//   - committed_count tracks committed prefix length from head
//   - update order is strict: commit -> flush_uncommitted -> alloc -> pop
//
// Responsibility:
//   - Accept speculative MEM-stage store allocations
//   - Mark WB-retired stores as committed
//   - Drop only uncommitted tail entries on flush
//   - Provide committed head entry for background drain
//   - Provide load-merge query (youngest-byte-wins per lane)
// =============================================================================

`include "defines.v"
`include "utility.v"

module store_buffer #(
`ifdef CFG_STORE_BUFFER_DEPTH
    parameter SB_DEPTH = `CFG_STORE_BUFFER_DEPTH
`else
    parameter SB_DEPTH = 4
`endif
) (
    input  wire        clk,
    input  wire        rst,

    // MEM allocate request
    input  wire        alloc_valid_i,
    input  wire [29:0] alloc_addr_word_i,
    input  wire [31:0] alloc_data_i,
    input  wire [3:0]  alloc_mask_i,
    output wire        alloc_ready_o,
    output wire        alloc_fire_o,

    // WB/flush controls
    input  wire        commit_store_i,
    input  wire        flush_uncommitted_i,

    // Background drain pop (after cache array is updated)
    input  wire        pop_committed_i,

    // Status
    output wire        empty_o,
    output wire        full_o,
    output wire        has_committed_o,

`ifdef PMU_EN
    // Observe-only PMU exports from pure SB state machine.
    output wire        pmu_alloc_ok_pulse_o,
    output wire        pmu_commit_mark_pulse_o,
    output wire        pmu_flush_drop_pulse_o,
    output wire        pmu_full_level_o,
    output wire        pmu_nonempty_level_o,
    output wire        pmu_has_committed_level_o,
`endif

    // Committed head view
    output wire [29:0] head_addr_word_o,
    output wire [31:0] head_data_o,
    output wire [3:0]  head_mask_o,

    // Load merge query (youngest entry wins per byte lane)
    input  wire [29:0] query_addr_word_i,
    output reg  [3:0]  query_mask_o,
    output reg  [31:0] query_data_o
);

    localparam SB_PTR_W = (SB_DEPTH <= 1) ? 1 : `CLOG2(SB_DEPTH);
    localparam SB_CNT_W = `CLOG2(SB_DEPTH + 1);

    reg [29:0] sb_addr_word[SB_DEPTH-1:0];
    reg [31:0] sb_data     [SB_DEPTH-1:0];
    reg [3:0]  sb_mask     [SB_DEPTH-1:0];

    reg [SB_PTR_W-1:0] sb_head_r;
    reg [SB_CNT_W-1:0] sb_valid_count_r;
    reg [SB_CNT_W-1:0] sb_committed_count_r;

    wire sb_empty = (sb_valid_count_r == {SB_CNT_W{1'b0}});
    wire sb_full  = (sb_valid_count_r == SB_DEPTH[SB_CNT_W-1:0]);
   

    assign empty_o = sb_empty;
    assign full_o = sb_full;
    assign has_committed_o = (sb_committed_count_r != {SB_CNT_W{1'b0}});

    assign alloc_ready_o = !sb_full;
    // During flush_uncommitted cycle, suppress new alloc to keep ordering clear.
    assign alloc_fire_o = alloc_valid_i && alloc_ready_o && !flush_uncommitted_i;

    assign head_addr_word_o = sb_empty ? 30'b0 : sb_addr_word[sb_head_r];
    assign head_data_o      = sb_empty ? 32'b0 : sb_data[sb_head_r];
    assign head_mask_o      = sb_empty ? 4'b0  : sb_mask[sb_head_r];

    function [SB_PTR_W-1:0] sb_ptr_add_int;
        input [SB_PTR_W-1:0] base_i;
        input integer        off_i;
        integer sum_i;
        begin
            sum_i = base_i + off_i;
            if (sum_i >= SB_DEPTH)
                sum_i = sum_i - SB_DEPTH;
            sb_ptr_add_int = sum_i[SB_PTR_W-1:0];
        end
    endfunction

    wire [SB_PTR_W-1:0] sb_tail_ptr = sb_ptr_add_int(sb_head_r, sb_valid_count_r);

    reg [SB_PTR_W-1:0] sb_head_n;
    reg [SB_CNT_W-1:0] sb_valid_count_n;
    reg [SB_CNT_W-1:0] sb_committed_count_n;

    wire commit_fire_eff = commit_store_i && (sb_committed_count_r < sb_valid_count_r);

`ifdef PMU_EN
     wire sb_flush_drop = flush_uncommitted_i && (sb_valid_count_r > sb_committed_count_r);
    // PMU rationale:
    // - alloc_ok counts accepted speculative stores at MEM boundary.
    // - commit_mark counts WB retire turning oldest uncommitted into committed.
    // - flush_drop counts control events that actually discard speculative tail.
    assign pmu_alloc_ok_pulse_o = alloc_fire_o;
    assign pmu_commit_mark_pulse_o = commit_fire_eff;
    assign pmu_flush_drop_pulse_o = sb_flush_drop;
    assign pmu_full_level_o = sb_full;
    assign pmu_nonempty_level_o = !sb_empty;
    assign pmu_has_committed_level_o = (sb_committed_count_r != {SB_CNT_W{1'b0}});
`endif

    always @(*) begin
        sb_head_n = sb_head_r;
        sb_valid_count_n = sb_valid_count_r;
        sb_committed_count_n = sb_committed_count_r;

        // 1) WB retire marks oldest uncommitted entry as committed.
        if (commit_fire_eff)
            sb_committed_count_n = sb_committed_count_n + 1'b1;

        // 2) Flush drops only uncommitted tail entries.
        if (flush_uncommitted_i)
            sb_valid_count_n = sb_committed_count_n;

        // 3) MEM allocate appends new uncommitted entry at tail.
        if (alloc_fire_o)
            sb_valid_count_n = sb_valid_count_n + 1'b1;

        // 4) Background drain pops only committed head entries.
        if (pop_committed_i) begin
            sb_head_n = sb_ptr_add_int(sb_head_r, 1);
            sb_valid_count_n = sb_valid_count_n - 1'b1;
            sb_committed_count_n = sb_committed_count_n - 1'b1;
        end
    end

    integer i;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            sb_head_r <= {SB_PTR_W{1'b0}};
            sb_valid_count_r <= {SB_CNT_W{1'b0}};
            sb_committed_count_r <= {SB_CNT_W{1'b0}};
            for (i = 0; i < SB_DEPTH; i = i + 1) begin
                sb_addr_word[i] <= 30'b0;
                sb_data[i] <= 32'b0;
                sb_mask[i] <= 4'b0;
            end
        end else begin
            if (alloc_fire_o) begin
                sb_addr_word[sb_tail_ptr] <= alloc_addr_word_i;
                sb_data[sb_tail_ptr] <= alloc_data_i;
                sb_mask[sb_tail_ptr] <= alloc_mask_i;
            end
            sb_head_r <= sb_head_n;
            sb_valid_count_r <= sb_valid_count_n;
            sb_committed_count_r <= sb_committed_count_n;
        end
    end

    reg [SB_PTR_W-1:0] scan_ptr;
    integer scan_i;
    always @(*) begin
        query_mask_o = 4'b0000;
        query_data_o = 32'b0;

        // Youngest-to-oldest scan: first match per byte lane wins.
        for (scan_i = 0; scan_i < SB_DEPTH; scan_i = scan_i + 1) begin
            if (scan_i < sb_valid_count_r) begin
                scan_ptr = sb_ptr_add_int(sb_head_r, sb_valid_count_r - 1 - scan_i);
                if (sb_addr_word[scan_ptr] == query_addr_word_i) begin
                    if (sb_mask[scan_ptr][0] && !query_mask_o[0]) begin
                        query_mask_o[0] = 1'b1;
                        query_data_o[7:0] = sb_data[scan_ptr][7:0];
                    end
                    if (sb_mask[scan_ptr][1] && !query_mask_o[1]) begin
                        query_mask_o[1] = 1'b1;
                        query_data_o[15:8] = sb_data[scan_ptr][15:8];
                    end
                    if (sb_mask[scan_ptr][2] && !query_mask_o[2]) begin
                        query_mask_o[2] = 1'b1;
                        query_data_o[23:16] = sb_data[scan_ptr][23:16];
                    end
                    if (sb_mask[scan_ptr][3] && !query_mask_o[3]) begin
                        query_mask_o[3] = 1'b1;
                        query_data_o[31:24] = sb_data[scan_ptr][31:24];
                    end
                end
            end
        end
    end

`ifndef SYNTHESIS
    always @(posedge clk) begin
        if (!rst) begin
            if (commit_store_i && !(sb_valid_count_r > sb_committed_count_r)) begin
                $display("ASSERT FAIL(store_buffer): commit_store_i with no uncommitted entry");
                $stop;
            end
            if (pop_committed_i && !(sb_committed_count_r > 0)) begin
                $display("ASSERT FAIL(store_buffer): pop_committed_i requires committed_count>0");
                $stop;
            end
            if (sb_committed_count_n > sb_valid_count_n) begin
                $display("ASSERT FAIL(store_buffer): committed_count > valid_count");
                $stop;
            end
            if (sb_valid_count_n > SB_DEPTH[SB_CNT_W-1:0]) begin
                $display("ASSERT FAIL(store_buffer): valid_count exceeds SB_DEPTH");
                $stop;
            end
            if (flush_uncommitted_i && (sb_valid_count_n != sb_committed_count_n)) begin
                $display("ASSERT FAIL(store_buffer): flush_uncommitted must keep valid_count==committed_count");
                $stop;
            end
        end
    end
`endif

endmodule
