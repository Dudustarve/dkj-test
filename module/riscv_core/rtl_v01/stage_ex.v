`include "defines.v"

// =============================================================================
// Module: stage_ex
//
// Function:
//   Execute ALU/jump-address/memory-address computations.
//
// Design idea:
//   Keep EX mostly data-path only. Control-heavy behaviors like trap commit
//   are intentionally deferred to later stages for precise retirement.
//
// Responsibility:
//   - Compute arithmetic/logic/shift results
//   - Produce link result for jumps
//   - Produce effective address for load/store
// =============================================================================

module stage_ex (
	input  wire                clk        ,
	input  wire                rst        ,
	input  wire                valid_i    ,
	input  wire                ex_fire_i  ,
	input  wire                kill_i     ,
	input  wire [   `AluOpBus] aluop      ,
	input  wire [  `AluSelBus] alusel     ,
	input  wire [     `RegBus] opv1       ,
	input  wire [     `RegBus] opv2       ,
	input  wire [     `RegBus] fp_op1     ,
	input  wire [     `RegBus] fp_op2     ,
	input  wire [     `RegBus] fp_op3     ,
	input  wire                fp_valid  ,
	input  wire [5:0]          fp_opcode ,
	input  wire [2:0]          fp_rnd_mode,
	input  wire                fp_we_i   ,
	input  wire [ `RegAddrBus] fp_waddr_i,
	input  wire [ `RegAddrBus] reg_waddr_i,
	input  wire                we_i       ,
	input  wire [`InstAddrBus] link_addr  ,
	input  wire [     `RegBus] mem_offset ,
	output reg  [ `RegAddrBus] reg_waddr_o,
	output reg                 we_o       ,
	output reg  [     `RegBus] reg_wdata  ,
	output reg                 stallreq   ,
	output reg  [ `MemAddrBus] mem_addr   ,
	output wire [   `AluOpBus] ex_aluop   ,
	output wire [     `RegBus] rt_data,
	output reg                 fp_we_o,
	output reg  [ `RegAddrBus] fp_waddr_o,
	output reg  [     `RegBus] fp_wdata_o,
	output reg  [4:0]          fp_fflags_o,
	output reg                 fp_fflags_valid_o
);

	assign ex_aluop = aluop;
	// rt_data is forwarded to MEM for store data path.
	// Integer stores use GPR rs2(opv2), while FSW uses FPR rs2(fp_op2).
	assign rt_data  = (aluop == `EXE_FSW_OP) ? fp_op2 : opv2;

	reg[`RegBus] logic_out;
	reg[`RegBus] shift_out;
	reg[`RegBus] arith_out;
	reg[`RegBus] mem_out;
	reg[`RegBus] mul_out;
	reg signed [63:0] mul_ss;
	reg signed [64:0] mul_su;
	reg [63:0] mul_uu;

	wire is_mul_op;
	wire is_divrem_op;
	wire is_div_signed_op;
	wire is_rem_op;
	assign is_mul_op = (aluop == `EXE_MUL_OP)    || (aluop == `EXE_MULH_OP) ||
					   (aluop == `EXE_MULHSU_OP) || (aluop == `EXE_MULHU_OP);
	assign is_divrem_op = (aluop == `EXE_DIV_OP)  || (aluop == `EXE_DIVU_OP) ||
					  (aluop == `EXE_REM_OP)  || (aluop == `EXE_REMU_OP);
	assign is_div_signed_op = (aluop == `EXE_DIV_OP) || (aluop == `EXE_REM_OP);
	assign is_rem_op = (aluop == `EXE_REM_OP) || (aluop == `EXE_REMU_OP);

	// Divider state:
	// - start: IDLE and a valid DIV/REM arrives
	// - busy : iterative update in progress (stall EX)
	// - done : result latched for one cycle, then instruction can leave EX
	reg                 div_busy_r;
	reg                 div_done_r;
	reg  [31:0]         div_result_r;
	reg  [4:0]          div_iter_r;
	reg  [31:0]         div_dividend_r;
	reg  [31:0]         div_divisor_r;
	reg  [33:0]         div_remainder_r;
	reg  [31:0]         div_quotient_r;
	reg                 div_q_neg_r;
	reg                 div_r_neg_r;
	reg                 div_is_signed_r;
	reg                 div_is_rem_r;
	reg  [`RegAddrBus]  div_reg_waddr_r;
	reg                 div_we_r;

	wire [33:0] div_rem_shifted_w;
	wire [33:0] div_mul1_w;
	wire [33:0] div_mul2_w;
	wire [33:0] div_mul3_w;
	reg  [1:0]  div_qdigit_w;
	reg  [33:0] div_remainder_next_w;
	wire [31:0] div_dividend_next_w;
	wire [31:0] div_quotient_next_w;
	wire        div_last_iter_w;
	wire [31:0] div_quotient_signed_w;
	wire [31:0] div_remainder_signed_w;
	wire [31:0] div_final_result_w;

	wire [31:0] div_abs_dividend_w;
	wire [31:0] div_abs_divisor_w;
	wire        div_by_zero_w;
	wire        div_overflow_w;
	wire        div_start_w;

	wire        fpu_busy;
	wire        fpu_result_valid;
	wire [31:0] fpu_result;
	wire        fpu_exc_nv;
	wire        fpu_exc_dz;
	wire        fpu_exc_of;
	wire        fpu_exc_uf;
	wire        fpu_exc_nx;
	wire [4:0]  fpu_fflags;
	wire        fpu_start_w;
	wire [31:0] fpu_op1_exec;
	wire        fp_to_gpr;
	reg         fpu_done_hold_r;
	reg  [31:0] fpu_result_hold_r;
	reg  [4:0]  fpu_fflags_hold_r;
	wire        fpu_done_eff;
	wire [31:0] fpu_result_eff;
	wire [4:0]  fpu_fflags_eff;
	localparam [4:0] FP_OP_FMV_X_W = 5'd22;
	localparam [4:0] FP_OP_FMV_W_X = 5'd23;

	assign div_rem_shifted_w = {div_remainder_r[31:0], div_dividend_r[31:30]};
	assign div_mul1_w = {2'b00, div_divisor_r};
	assign div_mul2_w = {1'b0, div_divisor_r, 1'b0};
	assign div_mul3_w = div_mul2_w + div_mul1_w;
	assign div_dividend_next_w = {div_dividend_r[29:0], 2'b00};
	assign div_quotient_next_w = {div_quotient_r[29:0], div_qdigit_w};
	assign div_last_iter_w = (div_iter_r == 5'd15);
	assign div_quotient_signed_w = div_q_neg_r ? (~div_quotient_next_w + 32'b1) : div_quotient_next_w;
	assign div_remainder_signed_w = div_r_neg_r ? (~div_remainder_next_w[31:0] + 32'b1) : div_remainder_next_w[31:0];
	assign div_final_result_w = div_is_rem_r ?
							(div_is_signed_r ? div_remainder_signed_w : div_remainder_next_w[31:0]) :
							(div_is_signed_r ? div_quotient_signed_w : div_quotient_next_w);

	assign div_by_zero_w = (opv2 == 32'b0);
	assign div_overflow_w = is_div_signed_op && (opv1 == 32'h8000_0000) && (opv2 == 32'hffff_ffff);
	assign div_abs_dividend_w = (is_div_signed_op && opv1[31]) ? (~opv1 + 32'b1) : opv1;
	assign div_abs_divisor_w = (is_div_signed_op && opv2[31]) ? (~opv2 + 32'b1) : opv2;
	assign div_start_w = valid_i && (alusel == `EXE_RES_MUL) && is_divrem_op &&
					 !div_busy_r && !div_done_r && !kill_i && !div_by_zero_w && !div_overflow_w;

	// Allow FPU start even when EX is about to request a stall; otherwise
	// EX self-stall would block the initial FPU handshake.
	assign fpu_start_w = valid_i && (alusel == `EXE_RES_FPU) && fp_valid && !kill_i;

	// fpu浮点状态寄存器[4:0]
	assign fpu_fflags = {fpu_exc_nv, fpu_exc_dz, fpu_exc_of, fpu_exc_uf, fpu_exc_nx};
	assign fpu_done_eff = fpu_result_valid || fpu_done_hold_r;
	assign fpu_result_eff = fpu_done_hold_r ? fpu_result_hold_r : fpu_result;
	assign fpu_fflags_eff = fpu_done_hold_r ? fpu_fflags_hold_r : fpu_fflags;
	// Ensure fcvt.s.w uses the integer RS1 path even if FP operand assembly is stale.
	assign fpu_op1_exec = ((fp_opcode[4:0] == 5'd12) || (fp_opcode[4:0] == 5'd13)) ? opv1 : fp_op1;
	assign fp_to_gpr = (fp_opcode[4:0] == 5'd10) || (fp_opcode[4:0] == 5'd11);

	fpu u_fpu (
		.clk(clk),
		.rst(rst),
		.start_i(fpu_start_w),
		.flush_i(kill_i),
		.op1_i(fpu_op1_exec),
		.op2_i(fp_op2),
		.op3_i(fp_op3),
		.op_code_i(fp_opcode),
		.rnd_mode_i(fp_rnd_mode),
		.busy_o(fpu_busy),
		.result_ready_o(fpu_result_valid),
		.result_o(fpu_result),
		.exc_nv_o(fpu_exc_nv),
		.exc_dz_o(fpu_exc_dz),
		.exc_of_o(fpu_exc_of),
		.exc_uf_o(fpu_exc_uf),
		.exc_nx_o(fpu_exc_nx)
	);

	always @(*) begin
		if (div_rem_shifted_w >= div_mul3_w) begin
			div_qdigit_w = 2'b11;
			div_remainder_next_w = div_rem_shifted_w - div_mul3_w;
		end else if (div_rem_shifted_w >= div_mul2_w) begin
			div_qdigit_w = 2'b10;
			div_remainder_next_w = div_rem_shifted_w - div_mul2_w;
		end else if (div_rem_shifted_w >= div_mul1_w) begin
			div_qdigit_w = 2'b01;
			div_remainder_next_w = div_rem_shifted_w - div_mul1_w;
		end else begin
			div_qdigit_w = 2'b00;
			div_remainder_next_w = div_rem_shifted_w;
		end
	end

	always @(posedge clk) begin
		if (rst || kill_i) begin
			// kill semantics: clear all divider internal state immediately.
			// This prevents ghost writeback after trap/interrupt/new MEM exception.
			div_busy_r         <= 1'b0;
			div_done_r         <= 1'b0;
			div_result_r       <= 32'b0;
			div_iter_r         <= 5'b0;
			div_dividend_r     <= 32'b0;
			div_divisor_r      <= 32'b0;
			div_remainder_r    <= 34'b0;
			div_quotient_r     <= 32'b0;
			div_q_neg_r        <= 1'b0;
			div_r_neg_r        <= 1'b0;
			div_is_signed_r    <= 1'b0;
			div_is_rem_r       <= 1'b0;
			div_reg_waddr_r    <= 5'b0;
			div_we_r           <= 1'b0;
			fpu_done_hold_r    <= 1'b0;
			fpu_result_hold_r  <= 32'b0;
			fpu_fflags_hold_r  <= 5'b0;
		end else begin
			if (fpu_result_valid) begin
				if (ex_fire_i) begin
					// Result consumed in the same cycle; do not retain stale hold.
					fpu_done_hold_r <= 1'b0;
				end else begin
					// Downstream blocked while result_ready pulses: retain one result.
					fpu_done_hold_r <= 1'b1;
					fpu_result_hold_r <= fpu_result;
					fpu_fflags_hold_r <= fpu_fflags;
				end
			end else if (fpu_done_hold_r && ex_fire_i) begin
				fpu_done_hold_r <= 1'b0;
			end

			if (div_start_w) begin
				div_reg_waddr_r <= reg_waddr_i;
				div_we_r        <= we_i;
				div_is_signed_r <= is_div_signed_op;
				div_is_rem_r    <= is_rem_op;
				div_busy_r <= 1'b1;
				div_done_r <= 1'b0;
				div_result_r <= 32'b0;
				div_iter_r <= 5'b0;
				div_dividend_r <= div_abs_dividend_w;
				div_divisor_r <= div_abs_divisor_w;
				div_remainder_r <= 34'b0;
				div_quotient_r <= 32'b0;
				div_q_neg_r <= is_div_signed_op ? (opv1[31] ^ opv2[31]) : 1'b0;
				div_r_neg_r <= is_div_signed_op ? opv1[31] : 1'b0;
			end else if (div_busy_r) begin
				div_dividend_r <= div_dividend_next_w;
				div_remainder_r <= div_remainder_next_w;
				div_quotient_r <= div_quotient_next_w;
				if (div_last_iter_w) begin
					div_busy_r <= 1'b0;
					div_done_r <= 1'b1;
					div_result_r <= div_final_result_w;
				end else begin
					div_iter_r <= div_iter_r + 5'b1;
				end
			end else if (div_done_r && ex_fire_i) begin
				// Clear done only when EX instruction is allowed to move to MEM.
				// This avoids losing result under older-stage stalls, and avoids stale
				// reuse when next DIV/REM enters EX.
				div_done_r <= 1'b0;
			end
		end
	end

	// EXE_RES_LOGIC
	always @ (*) begin
		if(rst || alusel != `EXE_RES_LOGIC) begin
			logic_out = 0;
		end else begin
			case (aluop)
				`EXE_XOR_OP : begin
					logic_out = opv1 ^ opv2;
				end
				`EXE_OR_OP : begin
					logic_out = opv1 | opv2;
				end
				`EXE_AND_OP : begin
					logic_out = opv1 & opv2;
				end
				default : begin
					logic_out = 0;
				end
			endcase // aluop
		end // end else
	end // always @ (*)

	// EXE_RES_SHIFT
	always @ (*) begin
		if(rst || alusel != `EXE_RES_SHIFT) begin
			shift_out = 0;
		end else begin
			case (aluop)
				`EXE_SLL_OP : begin
					shift_out = opv1 << opv2[4:0];
				end
				`EXE_SRL_OP : begin
					shift_out = opv1 >> opv2[4:0];
				end
				`EXE_SRA_OP : begin
					shift_out = ({32{opv1[31]}} << {6'd32 - {1'b0, opv2[4:0]}}) |
								 (opv1 >> opv2[4:0]);
				end
				default : begin
					shift_out = 0;
				end
			endcase // aluop
		end // end else
	end // always @ (*)

	// EXE_RES_ARITH
	always @ (*) begin
		if(rst || alusel != `EXE_RES_ARITH) begin
			arith_out = 0;
		end else begin
			case (aluop)
				`EXE_ADD_OP : begin
					arith_out = opv1 + opv2;
				end
				`EXE_SUB_OP : begin
					arith_out = opv1 - opv2;
				end
				`EXE_SLT_OP : begin
					arith_out = $signed(opv1) < $signed(opv2);
				end
				`EXE_SLTU_OP : begin
					arith_out = opv1 < opv2;
				end
				default : begin
					arith_out = 0;
				end
			endcase // aluop
		end // end else
	end // always @ (*)

	// EXE_RES_LOAD_STORE
	// Compute effective address in EX so MEM only handles protocol and checks.
	always @ (*) begin
		if(rst || alusel != `EXE_RES_LOAD_STORE) begin
			mem_out = 0;
		end else begin
			mem_out = opv1 + mem_offset;
		end // end else
	end // always @ (*)

	// EXE_RES_MUL (M extension class): MUL is single-cycle combinational.
	// DIV/REM are handled by the divider state machine above.
	always @(*) begin
		mul_ss = $signed(opv1) * $signed(opv2);
		// MULHSU uses rs1 as signed and rs2 as unsigned.
		mul_su = $signed(opv1) * $signed({1'b0, opv2});
		mul_uu = opv1 * opv2;
		if (rst || alusel != `EXE_RES_MUL) begin
			mul_out = 32'b0;
		end else begin
			case (aluop)
				`EXE_MUL_OP:    mul_out = mul_uu[31:0];
				`EXE_MULH_OP:   mul_out = mul_ss[63:32];
				`EXE_MULHSU_OP: mul_out = mul_su[63:32];
				`EXE_MULHU_OP:  mul_out = mul_uu[63:32];
				default:        mul_out = 32'b0;
			endcase
		end
	end

	// Result mux by decoded alusel.
	// stallreq is currently unused by EX datapath and held low.
	always @ (*) begin
		stallreq    = 0;
		reg_waddr_o = reg_waddr_i;
		we_o        = we_i;
		mem_addr    = 0;
		fp_we_o     = (aluop == `EXE_FLW_OP) ? fp_we_i : 1'b0;
		fp_waddr_o  = fp_waddr_i;
		fp_wdata_o  = 32'b0;
		fp_fflags_o = 5'b0;
		fp_fflags_valid_o = 1'b0;
		case (alusel)
			`EXE_RES_LOGIC : begin
				//$display("EXE_RES_LOGIC");
				reg_wdata = logic_out;
			end
			`EXE_RES_SHIFT : begin
				//$display("EXE_RES_SHIFT");
				reg_wdata = shift_out;
			end
			`EXE_RES_ARITH : begin
				//$display("EXE_RES_ARITH");
				reg_wdata = arith_out;
			end
			`EXE_RES_JUMP_BRANCH : begin
				//$display("EXE_RES_JUMP_BRANCH: %d", link_addr);
				reg_wdata = link_addr;
			end
			`EXE_RES_LOAD_STORE : begin
				//$display("EXE_RES_LOAD_STORE");
				reg_wdata = 0;
				mem_addr  = mem_out;
			end
			`EXE_RES_MUL: begin
				if (is_mul_op) begin
					// MUL family completes in one EX cycle and never stalls.
					stallreq = 1'b0;
					reg_wdata = mul_out;
				end else if (is_divrem_op) begin
					if (valid_i && (div_by_zero_w || div_overflow_w) && !div_busy_r && !div_done_r) begin
						// RV32M special cases are single-cycle short-circuit path.
						stallreq = 1'b0;
						reg_waddr_o = reg_waddr_i;
						we_o = we_i;
						if (div_by_zero_w) begin
							reg_wdata = is_rem_op ? opv1 : 32'hffff_ffff;
						end else begin
							reg_wdata = is_rem_op ? 32'h0000_0000 : 32'h8000_0000;
						end
					end else if (div_done_r) begin
						// Divider done: release EX stall and forward final result.
						stallreq = 1'b0;
						reg_waddr_o = div_reg_waddr_r;
						we_o = div_we_r;
						reg_wdata = div_result_r;
					end else begin
						// DIV/REM start and busy phase both hold EX.
						stallreq = valid_i ? 1'b1 : 1'b0;
						we_o = 1'b0;
						reg_wdata = 32'b0;
					end
				end else begin
					reg_wdata = 32'b0;
				end
			end
			`EXE_RES_FPU: begin
				if (fp_opcode[4:0] == FP_OP_FMV_X_W) begin
					stallreq = 1'b0;
					reg_wdata = fp_op1;
					we_o = we_i;
					fp_we_o = 1'b0;
					fp_fflags_valid_o = 1'b0;
				end else if (fp_opcode[4:0] == FP_OP_FMV_W_X) begin
					stallreq = 1'b0;
					reg_wdata = 32'b0;
					we_o = 1'b0;
					fp_wdata_o = opv1;
					fp_we_o = fp_we_i;
					fp_waddr_o = fp_waddr_i;
					fp_fflags_valid_o = 1'b0;
				end else if (fpu_done_eff) begin
					stallreq = 1'b0;
					reg_wdata = fpu_result_eff;
					fp_wdata_o = fpu_result_eff;
					fp_we_o = fp_we_i;
					fp_waddr_o = fp_waddr_i;
					fp_fflags_o = fpu_fflags_eff;
					fp_fflags_valid_o = fp_valid;
					we_o = we_i | fp_to_gpr;
				end else begin
					stallreq = valid_i ? 1'b1 : 1'b0;
					we_o = 1'b0;
					fp_we_o = 1'b0;
					reg_wdata = 32'b0;
				end
			end
			default : begin
				reg_wdata = 0;
			end
		endcase // alusel

		if (rst || kill_i) begin
			stallreq = 1'b0;
			we_o = 1'b0;
			fp_we_o = 1'b0;
			fp_fflags_valid_o = 1'b0;
			reg_wdata = 32'b0;
			mem_addr = 32'b0;
		end
	end // always @ (*)

endmodule // stage_ex