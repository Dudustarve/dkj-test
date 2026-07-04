`include "defines.v"

// =============================================================================
// Module: stage_mem
//
// Function:
//   Memory access stage for load/store completion and memory-related exceptions.
//
// Design idea (MEM allocate + WB commit + dcache drain):
//   - MEM sends store request as "allocate into dcache store buffer"
//     (not direct data-array update, not direct lower-memory write).
//   - Architectural commit still happens in WB (commit_store pulse in top).
//   - dcache background drains only committed stores to cache array.
//   - FENCE must wait until store buffer is empty before leaving MEM.
//
// Responsibility:
//   - Check address alignment before request issue
//   - Generate load/store misaligned exceptions
//   - Return load data and pass metadata to WB path
//   - Hold FENCE in MEM until store buffer is empty
// =============================================================================

module stage_mem (
    input  wire               clk,
    input  wire               rst,
    input  wire               valid_i,
    input  wire [`InstAddrBus] pc_i,
    input  wire [31:0]        next_pc_i,
    input  wire [`RegAddrBus] reg_waddr_i,
    input  wire               we_i,
    input  wire [    `RegBus] reg_wdata_i,
    input  wire [`MemAddrBus] mem_addr_i,
    input  wire [  `AluOpBus] aluop,
    input  wire [    `RegBus] rt_data,
    input  wire               fp_we_i,
    input  wire [`RegAddrBus] fp_waddr_i,
    input  wire [    `RegBus] fp_wdata_i,
    input  wire [4:0]         fp_fflags_i,
    input  wire               fp_fflags_valid_i,
    input  wire [    `RegBus] mem_data_i,
    input  wire               mem_busy,
    input  wire               mem_done,
    input  wire               mem_error_i,
    input  wire               serializing_i,
    input  wire               exc_valid_i,
    input  wire [31:0]        exc_cause_i,
    input  wire [31:0]        exc_tval_i,
    input  wire               is_mret_i,
    input  wire               csr_en_i,
    input  wire               csr_we_i,
    input  wire [1:0]         csr_cmd_i,
    input  wire [11:0]        csr_addr_i,
    input  wire [31:0]        csr_wdata_i,
    // Kill signal from WB redirect: when asserted, current MEM instruction
    // is younger than a trap/interrupt/MRET and must be terminated without
    // any architecturally visible side effect.
    input  wire               kill_i,
    // From dcache: indicates whether all stores (committed/uncommitted)
    // have been drained or removed from store buffer.
    input  wire               storebuf_empty_i,

    output reg                valid_o,
    output reg  [`InstAddrBus] pc_o,
    output reg  [31:0]        next_pc_o,
    output reg  [`RegAddrBus] reg_waddr_o,
    output reg                we_o,
    output reg  [    `RegBus] reg_wdata_o,
    output reg                serializing_o,
    output reg                exc_valid_o,
    output reg  [31:0]        exc_cause_o,
    output reg  [31:0]        exc_tval_o,
    output reg                is_mret_o,
    output reg                fp_we_o,
    output reg  [`RegAddrBus] fp_waddr_o,
    output reg  [    `RegBus] fp_wdata_o,
    output reg  [4:0]         fp_fflags_o,
    output reg                fp_fflags_valid_o,
    output reg                csr_en_o,
    output reg                csr_we_o,
    output reg  [1:0]         csr_cmd_o,
    output reg  [11:0]        csr_addr_o,
    output reg  [31:0]        csr_wdata_o,

    output reg                new_exc_flush_o,
    output wire               interrupt_block_o,

    output reg  [`MemAddrBus] mem_addr_o,
    output reg                mem_re,
    output reg                mem_we,
    output reg  [        3:0] mem_sel,
    output reg  [    `RegBus] mem_data_o,
    output reg                stallreq
);

    // MEM is the place where data-address exceptions become final for
    // memory operations. The faulting instruction is preserved and sent
    // toward WB, while younger instructions are flushed.

    // Single outstanding memory transaction model.
    // S_IDLE: no active memory request.
    // S_WAIT: load/store request issued, waiting for mem_done.
    localparam S_IDLE = 1'b0;
    localparam S_WAIT = 1'b1;

    reg state_r;

    wire is_load = (aluop == `EXE_LB_OP)  || (aluop == `EXE_LH_OP) ||
                   (aluop == `EXE_LW_OP)  || (aluop == `EXE_LBU_OP) ||
                   (aluop == `EXE_LHU_OP) || (aluop == `EXE_FLW_OP);

    function is_store_op;
        input [`AluOpBus] op;
        begin
            case (op)
                `EXE_SB_OP,
                `EXE_SH_OP,
                `EXE_SW_OP,
                `EXE_FSW_OP: is_store_op = 1'b1;
                default: is_store_op = 1'b0;
            endcase
        end
    endfunction

    wire is_store = is_store_op(aluop);
    wire is_fence = (aluop == `EXE_FENCE_OP);

    // Address alignment checks are done before issuing memory request.
    // If misaligned, no request is sent and an exception is generated.
    wire misalign_load = ((aluop == `EXE_LH_OP || aluop == `EXE_LHU_OP) && (mem_addr_i[0] != 1'b0)) ||
                         ((aluop == `EXE_LW_OP || aluop == `EXE_FLW_OP) && (mem_addr_i[1:0] != 2'b00));

    wire misalign_store = ((aluop == `EXE_SH_OP) && (mem_addr_i[0] != 1'b0)) ||
                          ((aluop == `EXE_SW_OP || aluop == `EXE_FSW_OP) && (mem_addr_i[1:0] != 2'b00));
    wire mem_op_active = valid_i && !exc_valid_i && !is_mret_i && (is_load || is_store);

    // A younger memory op may already have issued a request, may be about to
    // issue one this cycle, or may still be waiting for completion. Any of
    // those states must block post-retire interrupt sampling in WB.
    //
    // Note: interrupt_block only checks MEM stage state. EX stage store
    // instructions will be checked in riscv_cpu by a separate signal.
    assign interrupt_block_o = !rst && (mem_op_active || (state_r == S_WAIT)) && !kill_i;

    reg [31:0] load_result;
    // Load unpack/sign-extend helper.
    // Input word is from aligned cache read; byte/half select uses original
    // effective address low bits.
    always @(*) begin
        load_result = 32'b0;
        // Branch set: select data extract rule by load opcode.
        case (aluop)
            `EXE_LB_OP: begin
                // Sub-branch set: byte lane select by addr[1:0].
                case (mem_addr_i[1:0])
                    2'b00: load_result = {{24{mem_data_i[7]}}, mem_data_i[7:0]};
                    2'b01: load_result = {{24{mem_data_i[15]}}, mem_data_i[15:8]};
                    2'b10: load_result = {{24{mem_data_i[23]}}, mem_data_i[23:16]};
                    default: load_result = {{24{mem_data_i[31]}}, mem_data_i[31:24]};
                endcase
            end
            `EXE_LH_OP: begin
                // Sub-branch: halfword upper/lower by addr[1].
                if (mem_addr_i[1]) load_result = {{16{mem_data_i[31]}}, mem_data_i[31:16]};
                else load_result = {{16{mem_data_i[15]}}, mem_data_i[15:0]};
            end
            `EXE_LW_OP: load_result = mem_data_i;
            `EXE_FLW_OP: load_result = mem_data_i;
            `EXE_LBU_OP: begin
                // Sub-branch set: unsigned byte lane select.
                case (mem_addr_i[1:0])
                    2'b00: load_result = {24'b0, mem_data_i[7:0]};
                    2'b01: load_result = {24'b0, mem_data_i[15:8]};
                    2'b10: load_result = {24'b0, mem_data_i[23:16]};
                    default: load_result = {24'b0, mem_data_i[31:24]};
                endcase
            end
            `EXE_LHU_OP: begin
                // Sub-branch: unsigned halfword select.
                if (mem_addr_i[1]) load_result = {16'b0, mem_data_i[31:16]};
                else load_result = {16'b0, mem_data_i[15:0]};
            end
            default: load_result = 32'b0;
        endcase
    end

    // Main MEM combinational control.
    // Starts from transparent pass-through defaults, then overrides memory
    // op behavior and exception behavior.
    always @(*) begin
        valid_o = valid_i;
        pc_o = pc_i;
        next_pc_o = next_pc_i;
        reg_waddr_o = reg_waddr_i;
        we_o = we_i;
        reg_wdata_o = reg_wdata_i;
        serializing_o = serializing_i;
        exc_valid_o = exc_valid_i;
        exc_cause_o = exc_cause_i;
        exc_tval_o = exc_tval_i;
        is_mret_o = is_mret_i;
        fp_we_o = fp_we_i;
        fp_waddr_o = fp_waddr_i;
        fp_wdata_o = fp_wdata_i;
        fp_fflags_o = fp_fflags_i;
        fp_fflags_valid_o = fp_fflags_valid_i;
        csr_en_o = csr_en_i;
        csr_we_o = csr_we_i;
        csr_cmd_o = csr_cmd_i;
        csr_addr_o = csr_addr_i;
        csr_wdata_o = csr_wdata_i;

        new_exc_flush_o = 1'b0;

        mem_addr_o = {mem_addr_i[31:2], 2'b00};
        mem_re = 1'b0;
        mem_we = 1'b0;
        mem_sel = 4'b0000;
        mem_data_o = 32'b0;
        stallreq = 1'b0;

        // Branch 1: reset outputs to bubble/no-side-effect values.
        if (rst) begin
            valid_o = 1'b0;
            we_o = 1'b0;
            reg_wdata_o = 32'b0;
            exc_valid_o = 1'b0;
            fp_we_o = 1'b0;
            fp_waddr_o = 5'b0;
            fp_wdata_o = 32'b0;
            fp_fflags_o = 5'b0;
            fp_fflags_valid_o = 1'b0;
            csr_en_o = 1'b0;
            csr_we_o = 1'b0;
        // Branch 2: kill from WB redirect - terminate younger instruction.
        // Kill priority is highest (after rst) to guarantee that an older WB
        // redirect suppresses a younger MEM store before it can issue (pre-issue kill).
        end else if (kill_i) begin
            valid_o = 1'b0;
            we_o = 1'b0;
            reg_wdata_o = 32'b0;
            exc_valid_o = 1'b0;
            fp_we_o = 1'b0;
            fp_waddr_o = 5'b0;
            fp_wdata_o = 32'b0;
            fp_fflags_o = 5'b0;
            fp_fflags_valid_o = 1'b0;
            csr_en_o = 1'b0;
            csr_we_o = 1'b0;
            mem_re = 1'b0;
            mem_we = 1'b0;
            mem_sel = 4'b0000;
            mem_data_o = 32'b0;
            stallreq = 1'b0;
            new_exc_flush_o = 1'b0;
        // Branch 3: valid instruction without prior exception/MRET.
        end else if (valid_i && !exc_valid_i && !is_mret_i) begin
            // If an older stage already marked exception/MRET, MEM must not
            // generate normal side effects for this instruction.
            // Sub-branch 2a: no outstanding transaction.
            if (state_r == S_IDLE) begin
                // Sub-branch 2a-1: load path.
                if (is_load) begin
                    fp_we_o = 1'b0;
                    // Sub-branch 2a-1-i: misaligned load -> exception, no request.
                    if (misalign_load) begin
                        we_o = 1'b0;
                        fp_we_o = 1'b0;
                        exc_valid_o = 1'b1;
                        exc_cause_o = `EXC_LOAD_ADDR_MISALIGNED;
                        exc_tval_o = mem_addr_i;
                        // Flush younger stages immediately when this stage
                        // creates a new synchronous exception.
                        new_exc_flush_o = 1'b1;
                        csr_en_o = 1'b0;
                        csr_we_o = 1'b0;
                    // Sub-branch 2a-1-ii: aligned load -> issue request.
                    end else begin
                        // Launch load request and wait for completion.
                        mem_re = 1'b1;
                        if (mem_done) begin
                            stallreq = 1'b0;
                            if (mem_error_i) begin
                                we_o = 1'b0;
                                exc_valid_o = 1'b1;
                                exc_cause_o = `EXC_LOAD_ACCESS_FAULT;
                                exc_tval_o = mem_addr_i;
                                new_exc_flush_o = 1'b1;
                            end else if (aluop == `EXE_FLW_OP) begin
                                fp_wdata_o = load_result;
                                fp_we_o = fp_we_i;
                                we_o = 1'b0;
                            end else begin
                                reg_wdata_o = load_result;
                                we_o = we_i;
                            end
                        end else begin
                            stallreq = 1'b1;
                            we_o = 1'b0;
                        end
                    end
                // Sub-branch 3a-2: FENCE path.
                // FENCE cannot leave MEM until dcache store buffer is empty.
                end else if (is_fence) begin
                    we_o = 1'b0;
                    fp_we_o = 1'b0;
                    csr_en_o = 1'b0;
                    csr_we_o = 1'b0;
                    if (!storebuf_empty_i)
                        stallreq = 1'b1;
                // Sub-branch 3a-3: store path (MEM allocate into dcache SB).
                // Store request here means "try alloc into store buffer".
                // No direct cache-array/lower-memory side effect is done in MEM.
                end else if (is_store) begin
                    we_o = 1'b0;    // Store never writes GPR.
                    csr_en_o = 1'b0;
                    csr_we_o = 1'b0;
                    if (misalign_store) begin
                        // Misaligned store: exception, no memory request.
                        exc_valid_o = 1'b1;
                        exc_cause_o = `EXC_STORE_ADDR_MISALIGNED;
                        exc_tval_o = mem_addr_i;
                        new_exc_flush_o = 1'b1;
                    end else begin
                        // Aligned store: send alloc request to dcache store buffer.
                        // If SB has no free entry, mem_done stays 0 and MEM stalls.
                        mem_we = 1'b1;
                        stallreq = mem_done ? 1'b0 : 1'b1;
                        mem_addr_o = {mem_addr_i[31:2], 2'b00};
                        // Pack store data + byte-enable mask. dcache stores entry as-is.
                        case (aluop)
                            `EXE_SB_OP: begin
                                mem_data_o = {4{rt_data[7:0]}};
                                case (mem_addr_i[1:0])
                                    2'b00: mem_sel = 4'b0001;
                                    2'b01: mem_sel = 4'b0010;
                                    2'b10: mem_sel = 4'b0100;
                                    2'b11: mem_sel = 4'b1000;
                                endcase
                            end
                            `EXE_SH_OP: begin
                                mem_data_o = {2{rt_data[15:0]}};
                                if (mem_addr_i[1]) mem_sel = 4'b1100;
                                else               mem_sel = 4'b0011;
                            end
                            default: begin  // SW
                                mem_data_o = rt_data;
                                mem_sel = 4'b1111;
                            end
                        endcase
                        if (mem_done && mem_error_i) begin
                            exc_valid_o = 1'b1;
                            exc_cause_o = `EXC_STORE_ACCESS_FAULT;
                            exc_tval_o = mem_addr_i;
                            new_exc_flush_o = 1'b1;
                        end
                    end
                end
            // Sub-branch 2b: outstanding transaction in progress.
            end else begin
                // Wait-for-done applies to both load and store-alloc request.
                // This prevents younger trap/interrupt from overtaking memory ops.
                stallreq = 1'b1;
                we_o = 1'b0;
                fp_we_o = 1'b0;
                csr_en_o = 1'b0;
                csr_we_o = 1'b0;
                // Sub-branch 2b-i: transaction completed this cycle.
                if (mem_done) begin
                    stallreq = 1'b0;
                    if (mem_error_i) begin
                        // Access fault is precise: keep current instruction,
                        // mark exception, and flush younger instructions.
                        we_o = 1'b0;
                        exc_valid_o = 1'b1;
                        exc_tval_o = mem_addr_i;
                        new_exc_flush_o = 1'b1;
                        if (is_load) begin
                            exc_cause_o = `EXC_LOAD_ACCESS_FAULT;
                        end else begin
                            exc_cause_o = `EXC_STORE_ACCESS_FAULT;
                        end
                    end else begin
                        // Only loads produce GPR writeback from memory data.
                        if (is_load) begin
                            if (aluop == `EXE_FLW_OP) begin
                                fp_wdata_o = load_result;
                                fp_we_o = fp_we_i;
                                we_o = 1'b0;
                            end else begin
                                reg_wdata_o = load_result;
                                we_o = we_i;
                            end
                        end
                        // Store: we_o stays 0, no GPR write.
                    end
                end
                // Sub-branch 2b-ii: not done -> keep waiting.
            end
        end
        // Branch 3: invalid or prior exception/mret path keeps defaults.

        // Final guard: trap/mret suppresses normal data-path side effects.
        if (exc_valid_o || is_mret_o) begin
            // trap/mret path suppresses regular writeback and CSR write.
            we_o = 1'b0;
            csr_en_o = 1'b0;
            csr_we_o = 1'b0;
        end
    end

    // MEM transaction state machine.
    // S_IDLE -> S_WAIT when an aligned load/store-alloc request issues.
    // S_WAIT -> S_IDLE when mem_done arrives (or kill_i resets to IDLE).
    always @(posedge clk) begin
        // Branch 1: reset state machine.
        if (rst) begin
            state_r <= S_IDLE;
        end else if (kill_i) begin
            // WB redirect kills younger MEM: return to IDLE.
            // In Plan A, kill_i should not normally arrive during S_WAIT
            // because interrupt_block_o prevents WB from sampling async
            // interrupts while a memory op is in-flight.
            state_r <= S_IDLE;
        end else begin
            case (state_r)
                S_IDLE: begin
                    // Start WAIT for aligned load/store-alloc request and wait for done.
                    if (valid_i && !exc_valid_i && !is_mret_i && (is_load || is_store) &&
                        !misalign_load && !misalign_store && !mem_done) begin
                        state_r <= S_WAIT;
                    end
                    // Else remain IDLE.
                end
                S_WAIT: begin
                    // Return to IDLE after memory operation completion.
                    if (mem_done) begin
                        state_r <= S_IDLE;
                    end
                    // Else remain WAIT.
                end
                default: state_r <= S_IDLE;
            endcase
        end
    end

`ifndef SYNTHESIS
    // FENCE must never leave MEM while store buffer is non-empty.
    always @(posedge clk) begin
        if (!rst && valid_i && !exc_valid_i && !is_mret_i && is_fence && !storebuf_empty_i && !stallreq) begin
            $display("ASSERT FAIL(stage_mem): FENCE leaves MEM before store buffer empty");
            $stop;
        end
    end
`endif

endmodule
