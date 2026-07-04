module fpu (
    input  logic                         clk,
    input  logic                         rst,
    input  logic                         start_i,
    input  logic                         flush_i,
    input  logic [32-1:0]                 op1_i,
    input  logic [32-1:0]                 op2_i,
    input  logic [32-1:0]                 op3_i,
    input  logic [5:0]                   op_code_i,
    input  logic [2:0]                   rnd_mode_i,
    output logic                         busy_o,
    output logic                         result_ready_o,
    output logic [32-1:0]                 result_o,
    output logic                         exc_nv_o,
    output logic                         exc_dz_o,
    output logic                         exc_of_o,
    output logic                         exc_uf_o,
    output logic                         exc_nx_o
);
    localparam int unsigned W = 32;
    localparam fpnew_pkg::fpu_implementation_t Implementation = fpnew_pkg::DEFAULT_NOREGS;
    localparam fpnew_pkg::divsqrt_unit_t DivSqrtSel = fpnew_pkg::THMULTI;


    logic pending_r;
    logic inflight_r;

    logic [W-1:0] op1_r;
    logic [W-1:0] op2_r;
    logic [W-1:0] op3_r;
    logic [5:0]   opcode_r;
    logic [2:0]   rnd_mode_r;

    logic         in_ready;
    logic         fpu_busy;
    logic         fpu_result_valid;
    logic [W-1:0] fpu_result;

    logic req_valid;
    logic issue_fire;

    logic use_pending;
    logic [W-1:0] op1_sel;
    logic [W-1:0] op2_sel;
    logic [W-1:0] op3_sel;
    logic [5:0]   opcode_sel;
    logic [2:0]   rnd_mode_sel;

    // Assert valid for a fresh request only before it enters inflight.
    // While inflight_r=1, start_i may remain high due to EX stall on the
    // same instruction and must not be treated as a new request.
    assign req_valid = pending_r || (start_i && !inflight_r);
    assign issue_fire = req_valid && in_ready;

    assign use_pending = pending_r;
    assign op1_sel = use_pending ? op1_r : op1_i;
    assign op2_sel = use_pending ? op2_r : op2_i;
    assign op3_sel = use_pending ? op3_r : op3_i;
    assign opcode_sel = use_pending ? opcode_r : op_code_i;
    assign rnd_mode_sel = use_pending ? rnd_mode_r : rnd_mode_i;

    always @(posedge clk) begin
        if (rst || flush_i) begin
            pending_r <= 1'b0;
            inflight_r <= 1'b0;
            op1_r <= '0;
            op2_r <= '0;
            op3_r <= '0;
            opcode_r <= '0;
            rnd_mode_r <= '0;
        end else begin
            // One-entry skid buffer for requests that are not accepted this cycle.
            if (issue_fire) begin
                if (pending_r) begin
                    if (start_i) begin
                        // Pending is consumed this cycle; keep the new start as next pending.
                        pending_r <= 1'b1;
                        op1_r <= op1_i;
                        op2_r <= op2_i;
                        op3_r <= op3_i;
                        opcode_r <= op_code_i;
                        rnd_mode_r <= rnd_mode_i;
                    end else begin
                        pending_r <= 1'b0;
                    end
                end else begin
                    // Direct start_i request is accepted this cycle.
                    pending_r <= 1'b0;
                end
            end else if (start_i && !pending_r && !inflight_r) begin
                pending_r <= 1'b1;
                op1_r <= op1_i;
                op2_r <= op2_i;
                op3_r <= op3_i;
                opcode_r <= op_code_i;
                rnd_mode_r <= rnd_mode_i;
            end

            if (issue_fire && fpu_result_valid) begin
                // Issue and retire in same cycle: keep previous in-flight occupancy.
                inflight_r <= inflight_r;
            end else if (issue_fire) begin
                inflight_r <= 1'b1;
            end else if (inflight_r && fpu_result_valid) begin
                inflight_r <= 1'b0;
            end
        end
    end

    localparam fpnew_pkg::fpu_features_t FeaturesCfg = (W == 64) ? fpnew_pkg::RV64D : fpnew_pkg::RV32F;

    localparam logic [4:0] OP_ADD = 5'd0;
    localparam logic [4:0] OP_SUB = 5'd1;
    localparam logic [4:0] OP_MUL = 5'd2;
    localparam logic [4:0] OP_DIV = 5'd3;
    localparam logic [4:0] OP_SQRT = 5'd4;
    localparam logic [4:0] OP_MIN = 5'd5;
    localparam logic [4:0] OP_MAX = 5'd6;
    localparam logic [4:0] OP_CMP_LE = 5'd7;
    localparam logic [4:0] OP_CMP_LT = 5'd8;
    localparam logic [4:0] OP_CMP_EQ = 5'd9;
    localparam logic [4:0] OP_F2I = 5'd10;
    localparam logic [4:0] OP_F2IU = 5'd11;
    localparam logic [4:0] OP_I2F = 5'd12;
    localparam logic [4:0] OP_I2FU = 5'd13;
    localparam logic [4:0] OP_FMADD = 5'd14;
    localparam logic [4:0] OP_FMSUB = 5'd15;
    localparam logic [4:0] OP_FNMADD = 5'd16;
    localparam logic [4:0] OP_FNMSUB = 5'd17;
    localparam logic [4:0] OP_SGNJ = 5'd18;
    localparam logic [4:0] OP_SGNJN = 5'd19;
    localparam logic [4:0] OP_SGNJX = 5'd20;
    localparam logic [4:0] OP_CLASSIFY = 5'd21;

    logic [2:0][W-1:0]           operands;
    fpnew_pkg::operation_e       fp_op;
    logic                        fp_op_mod;
    fpnew_pkg::fp_format_e       fp_src_fmt;
    fpnew_pkg::fp_format_e       fp_dst_fmt;

    fpnew_pkg::status_t          fp_status;
    logic                        fp_early_valid;
    fpnew_pkg::roundmode_e       fp_rnd_mode;
    fpnew_pkg::int_format_e      fp_int_fmt;

    logic                        req_fire;
    logic                        op3_required;

    // 组合直通：当输入操作数就绪时，直接向 fpnew_top 发起一次请求。
    assign op3_required = (opcode_sel[4:0] == OP_FMADD) || (opcode_sel[4:0] == OP_FMSUB) ||
                          (opcode_sel[4:0] == OP_FNMADD) || (opcode_sel[4:0] == OP_FNMSUB);
    assign req_fire = req_valid;

    always_comb begin
        fp_op     = fpnew_pkg::ADD;
        fp_op_mod = 1'b0;

        unique case (opcode_sel[4:0])
            OP_ADD: begin
                fp_op     = fpnew_pkg::ADD;
                fp_op_mod = 1'b0;
            end
            OP_SUB: begin
                fp_op     = fpnew_pkg::ADD;
                fp_op_mod = 1'b1;
            end
            OP_MUL: begin
                fp_op     = fpnew_pkg::MUL;
                fp_op_mod = 1'b0;
            end
            OP_DIV: begin
                fp_op     = fpnew_pkg::DIV;
                fp_op_mod = 1'b0;
            end
            OP_SQRT: begin
                fp_op     = fpnew_pkg::SQRT;
                fp_op_mod = 1'b0;
            end
            OP_MIN: begin
                fp_op     = fpnew_pkg::MINMAX;
                fp_op_mod = 1'b0;
            end
            OP_MAX: begin
                fp_op     = fpnew_pkg::MINMAX;
                fp_op_mod = 1'b0;
            end
            OP_CMP_LE: begin
                fp_op     = fpnew_pkg::CMP;
                fp_op_mod = 1'b0;
            end
            OP_CMP_LT: begin
                fp_op     = fpnew_pkg::CMP;
                fp_op_mod = 1'b0;
            end
            OP_CMP_EQ: begin
                fp_op     = fpnew_pkg::CMP;
                fp_op_mod = 1'b0;
            end
            OP_F2I: begin
                fp_op     = fpnew_pkg::F2I;
                fp_op_mod = 1'b0;
            end
            OP_F2IU: begin
                fp_op     = fpnew_pkg::F2I;
                fp_op_mod = 1'b1;
            end
            OP_I2F: begin
                fp_op     = fpnew_pkg::I2F;
                fp_op_mod = 1'b0;
            end
            OP_I2FU: begin
                fp_op     = fpnew_pkg::I2F;
                fp_op_mod = 1'b1;
            end
            OP_FMADD: begin
                fp_op     = fpnew_pkg::FMADD;
                fp_op_mod = 1'b0;
            end
            OP_FMSUB: begin
                fp_op     = fpnew_pkg::FMADD;
                fp_op_mod = 1'b1;
            end
            OP_FNMADD: begin
                fp_op     = fpnew_pkg::FNMSUB;
                fp_op_mod = 1'b1;
            end
            OP_FNMSUB: begin
                fp_op     = fpnew_pkg::FNMSUB;
                fp_op_mod = 1'b0;
            end
            OP_SGNJ: begin
                fp_op     = fpnew_pkg::SGNJ;
                fp_op_mod = 1'b0;
            end
            OP_SGNJN: begin
                fp_op     = fpnew_pkg::SGNJ;
                fp_op_mod = 1'b0;
            end
            OP_SGNJX: begin
                fp_op     = fpnew_pkg::SGNJ;
                fp_op_mod = 1'b0;
            end
            OP_CLASSIFY: begin
                fp_op     = fpnew_pkg::CLASSIFY;
                fp_op_mod = 1'b0;
            end
            default: begin
                fp_op     = fpnew_pkg::ADD;
                fp_op_mod = 1'b0;
            end
        endcase
    end

    always_comb begin
        // fpnew arithmetic op semantics:
        // MUL/DIV/SQRT/FMA use op[0],op[1],op[2]; ADD/SUB use op[1],op[2].
        operands[0] = op1_sel;
        operands[1] = op2_sel;
        operands[2] = op3_sel;

        if (opcode_sel[4:0] == OP_ADD || opcode_sel[4:0] == OP_SUB) begin
            operands[1] = op1_sel;
            operands[2] = op2_sel;
        end else if (opcode_sel[4:0] == OP_MIN || opcode_sel[4:0] == OP_MAX ||
                    opcode_sel[4:0] == OP_CMP_LE || opcode_sel[4:0] == OP_CMP_LT ||
                    opcode_sel[4:0] == OP_CMP_EQ) begin
            // MINMAX和CMP操作使用OP0和OP1
            operands[0] = op1_sel;
            operands[1] = op2_sel;
        end else if (opcode_sel[4:0] == OP_SQRT ||
                     opcode_sel[4:0] == OP_F2I || opcode_sel[4:0] == OP_F2IU ||
                     opcode_sel[4:0] == OP_I2F || opcode_sel[4:0] == OP_I2FU ||
                     opcode_sel[4:0] == OP_CLASSIFY) begin
            operands[0] = op1_sel;
            operands[1] = '0;
            operands[2] = '0;
        end

        if (W == 64) begin
            fp_src_fmt = opcode_sel[5] ? fpnew_pkg::FP64 : fpnew_pkg::FP32;
            fp_dst_fmt = opcode_sel[5] ? fpnew_pkg::FP64 : fpnew_pkg::FP32;
            fp_int_fmt = opcode_sel[5] ? fpnew_pkg::INT64 : fpnew_pkg::INT32;
        end else begin
            // 32位指令集只支持单精度和32位整数格式
            fp_src_fmt = fpnew_pkg::FP32;
            fp_dst_fmt = fpnew_pkg::FP32;
            fp_int_fmt = fpnew_pkg::INT32;        
        end

        // MIN/MAX/CMP sub-operations are selected through rounding mode encoding in fpnew.
        fp_rnd_mode = fpnew_pkg::roundmode_e'(rnd_mode_sel);
        if (opcode_sel[4:0] == OP_MIN) begin
            fp_rnd_mode = fpnew_pkg::RNE;
        end else if (opcode_sel[4:0] == OP_MAX) begin
            fp_rnd_mode = fpnew_pkg::RTZ;
        end else if (opcode_sel[4:0] == OP_CMP_LE) begin
            fp_rnd_mode = fpnew_pkg::RNE;
        end else if (opcode_sel[4:0] == OP_CMP_LT) begin
            fp_rnd_mode = fpnew_pkg::RTZ;
        end else if (opcode_sel[4:0] == OP_CMP_EQ) begin
            fp_rnd_mode = fpnew_pkg::RDN;
        end else if (opcode_sel[4:0] == OP_SGNJ) begin
            fp_rnd_mode = fpnew_pkg::RNE;
        end else if (opcode_sel[4:0] == OP_SGNJN) begin
            fp_rnd_mode = fpnew_pkg::RTZ;
        end else if (opcode_sel[4:0] == OP_SGNJX) begin
            fp_rnd_mode = fpnew_pkg::RDN;
        end
    end

    fpnew_top #(
        .Features       (FeaturesCfg),
        .Implementation (Implementation),
        .DivSqrtSel     (DivSqrtSel),
        .TagType        (logic),
        .TrueSIMDClass  (0),
        .EnableSIMDMask (0)
    ) u_fpnew_top (
        .clk_i          (clk),
        .rst_ni         (~rst),
        .operands_i     (operands),
        .rnd_mode_i     (fp_rnd_mode),
        .op_i           (fp_op),
        .op_mod_i       (fp_op_mod),
        .src_fmt_i      (fp_src_fmt),
        .dst_fmt_i      (fp_dst_fmt),
        .int_fmt_i      (fp_int_fmt),
        .vectorial_op_i (1'b0),
        .tag_i          ('0),
        .simd_mask_i    ('1),
        .in_valid_i     (req_fire),
        .in_ready_o     (in_ready),
        .flush_i        (flush_i),
        .result_o       (fpu_result),
        .status_o       (fp_status),
        .tag_o          (),
        .out_valid_o    (fpu_result_valid),
        .out_ready_i    (1'b1),
        .busy_o         (fpu_busy),
        .early_valid_o  (fp_early_valid)
    );

    assign busy_o         = pending_r || inflight_r || fpu_busy;
    assign result_ready_o = fpu_result_valid;
    assign result_o       = fpu_result;
    assign exc_nv_o       = fp_status.NV;
    assign exc_dz_o       = fp_status.DZ;
    assign exc_of_o       = fp_status.OF;
    assign exc_uf_o       = fp_status.UF;
    assign exc_nx_o       = fp_status.NX;

endmodule