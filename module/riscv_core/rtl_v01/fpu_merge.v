module ct_vfdsu_ctrl (
	cp0_vfpu_icg_en,
	cp0_yy_clk_en,
	cpurst_b,
	dp_vfdsu_ex1_pipex_sel,
	dp_vfdsu_fdiv_gateclk_issue,
	dp_vfdsu_idu_fdiv_issue,
	ex1_data_clk,
	ex1_double,
	ex1_pipedown,
	ex1_single,
	ex1_half,
	ex1_bfloat,
	ex2_data_clk,
	ex2_pipedown,
	ex2_srt_first_round,
	ex3_data_clk,
	ex3_pipedown,
	forever_cpuclk,
	pad_yy_icg_scan_en,
	pipex_dp_vfdsu_inst_vld,
	rtu_yy_xx_flush,
	srt_ctrl_rem_zero,
	srt_ctrl_skip_srt,
	srt_secd_round,
	srt_sm_on,
	vfdsu_dp_fdiv_busy,
	vfdsu_dp_inst_wb_req,
	vfdsu_ex2_double,
	vfdsu_ex2_single,
	vfdsu_ex2_half,
	vfdsu_ex2_bfloat,
	vfdsu_ifu_debug_ex2_wait,
	vfdsu_ifu_debug_idle,
	vfdsu_ifu_debug_pipe_busy
);
	input wire cp0_vfpu_icg_en;
	input wire cp0_yy_clk_en;
	input wire cpurst_b;
	input wire dp_vfdsu_ex1_pipex_sel;
	input wire dp_vfdsu_fdiv_gateclk_issue;
	input wire dp_vfdsu_idu_fdiv_issue;
	input wire ex1_double;
	input wire ex1_single;
	input wire ex1_half;
	input wire ex1_bfloat;
	input wire forever_cpuclk;
	input wire pad_yy_icg_scan_en;
	input wire rtu_yy_xx_flush;
	input wire srt_ctrl_rem_zero;
	input wire srt_ctrl_skip_srt;
	input wire vfdsu_ex2_double;
	input wire vfdsu_ex2_single;
	input wire vfdsu_ex2_half;
	input wire vfdsu_ex2_bfloat;
	output wire ex1_data_clk;
	output wire ex1_pipedown;
	output wire ex2_data_clk;
	output wire ex2_pipedown;
	output reg ex2_srt_first_round;
	output wire ex3_data_clk;
	output wire ex3_pipedown;
	output wire pipex_dp_vfdsu_inst_vld;
	output wire srt_secd_round;
	output wire srt_sm_on;
	output wire vfdsu_dp_fdiv_busy;
	output wire vfdsu_dp_inst_wb_req;
	output wire vfdsu_ifu_debug_ex2_wait;
	output wire vfdsu_ifu_debug_idle;
	output wire vfdsu_ifu_debug_pipe_busy;
	reg [3:0] div_cur_state;
	reg [3:0] div_next_state;
	reg ex2_srt_secd_round;
	reg [4:0] srt_cnt;
	reg srt_cur_state;
	reg srt_nxt_state;
	reg vfdsu_ex3_vld;
	reg vfdsu_ex4_vld;
	wire div_sm_clk;
	wire div_sm_clk_en;
	wire div_st_ex2;
	wire ex1_data_clk_en;
	wire ex2_data_clk_en;
	wire ex2_pipe_clk;
	wire ex2_pipe_clk_en;
	wire ex2_srt_secd_round_pre;
	wire ex3_data_clk_en;
	wire ex3_pipe_clk;
	wire ex3_pipe_clk_en;
	wire ex4_pipedown;
	wire skip_srt;
	wire [4:0] srt_cnt_ini;
	wire srt_cnt_zero;
	wire srt_last_round;
	wire srt_secd_round_pre;
	wire srt_sm_clk;
	wire srt_sm_clk_en;
	wire vfdsu_ex2_vld;
	assign ex1_pipedown = dp_vfdsu_ex1_pipex_sel;
	parameter SRT_IDLE = 1'b0;
	parameter SRT_BUSY = 1'b1;
	gated_clk_cell x_srt_sm_clk(
		.clk_in(forever_cpuclk),
		.clk_out(srt_sm_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(srt_sm_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	assign srt_sm_clk_en = (srt_cur_state || ex1_pipedown) || rtu_yy_xx_flush;
	always @(posedge srt_sm_clk or negedge cpurst_b)
		if (!cpurst_b)
			srt_cur_state <= SRT_IDLE;
		else if (rtu_yy_xx_flush)
			srt_cur_state <= SRT_IDLE;
		else
			srt_cur_state <= srt_nxt_state;
	always @(ex1_pipedown or srt_last_round or srt_cur_state)
		case (srt_cur_state)
			SRT_IDLE:
				if (ex1_pipedown)
					srt_nxt_state = SRT_BUSY;
				else
					srt_nxt_state = SRT_IDLE;
			SRT_BUSY:
				if (srt_last_round)
					srt_nxt_state = SRT_IDLE;
				else
					srt_nxt_state = SRT_BUSY;
			default: srt_nxt_state = SRT_IDLE;
		endcase
	assign srt_sm_on = srt_cur_state;
	assign srt_last_round = ((skip_srt || srt_ctrl_rem_zero) || srt_cnt_zero) && srt_sm_on;
	assign skip_srt = srt_ctrl_skip_srt;
	assign srt_cnt_zero = ~|srt_cnt[4:0];
	always @(posedge srt_sm_clk or negedge cpurst_b)
		if (!cpurst_b)
			srt_cnt[4:0] <= 5'b00000;
		else if (rtu_yy_xx_flush)
			srt_cnt[4:0] <= 5'b00000;
		else if (ex1_pipedown)
			srt_cnt[4:0] <= srt_cnt_ini[4:0];
		else if (srt_sm_on)
			srt_cnt[4:0] <= srt_cnt[4:0] - 5'b00001;
		else
			srt_cnt[4:0] <= srt_cnt[4:0];
	assign srt_cnt_ini[4:0] = (ex1_double ? 5'b01101 : (ex1_single ? 5'b00110 : (ex1_half ? 5'b00011 : 5'b00010)));
	assign ex2_pipedown = srt_last_round && div_st_ex2;
	always @(posedge srt_sm_clk or negedge cpurst_b)
		if (!cpurst_b)
			ex2_srt_first_round <= 1'b0;
		else if (rtu_yy_xx_flush)
			ex2_srt_first_round <= 1'b0;
		else if (ex1_pipedown)
			ex2_srt_first_round <= 1'h1;
		else
			ex2_srt_first_round <= 1'b0;
	always @(posedge srt_sm_clk or negedge cpurst_b)
		if (!cpurst_b)
			ex2_srt_secd_round <= 1'b0;
		else if (rtu_yy_xx_flush)
			ex2_srt_secd_round <= 1'b0;
		else
			ex2_srt_secd_round <= {ex2_srt_secd_round_pre};
	assign srt_secd_round = ex2_srt_secd_round;
	assign ex2_srt_secd_round_pre = srt_sm_on && srt_secd_round_pre;
	assign srt_secd_round_pre = (vfdsu_ex2_double ? srt_cnt[4:0] == 5'b01101 : (vfdsu_ex2_single ? srt_cnt[4:0] == 5'b00110 : (vfdsu_ex2_half ? srt_cnt[4:0] == 5'b00011 : srt_cnt[4:0] == 5'b00010)));
	gated_clk_cell x_ex2_pipe_clk(
		.clk_in(forever_cpuclk),
		.clk_out(ex2_pipe_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(ex2_pipe_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	assign ex2_pipe_clk_en = (vfdsu_ex2_vld || vfdsu_ex3_vld) || rtu_yy_xx_flush;
	assign vfdsu_ex2_vld = ex2_pipedown;
	always @(posedge ex2_pipe_clk or negedge cpurst_b)
		if (!cpurst_b)
			vfdsu_ex3_vld <= 1'b0;
		else if (rtu_yy_xx_flush)
			vfdsu_ex3_vld <= 1'b0;
		else if (ex2_pipedown)
			vfdsu_ex3_vld <= 1'b1;
		else
			vfdsu_ex3_vld <= 1'b0;
	assign ex3_pipedown = vfdsu_ex3_vld;
	gated_clk_cell x_ex3_pipe_clk(
		.clk_in(forever_cpuclk),
		.clk_out(ex3_pipe_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(ex3_pipe_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	assign ex3_pipe_clk_en = (ex3_pipedown || vfdsu_ex4_vld) || rtu_yy_xx_flush;
	always @(posedge ex3_pipe_clk or negedge cpurst_b)
		if (!cpurst_b)
			vfdsu_ex4_vld <= 1'b0;
		else if (rtu_yy_xx_flush)
			vfdsu_ex4_vld <= 1'b0;
		else if (ex3_pipedown)
			vfdsu_ex4_vld <= 1'b1;
		else
			vfdsu_ex4_vld <= 1'b0;
	assign ex4_pipedown = vfdsu_ex4_vld;
	parameter IDLE = 4'b0000;
	parameter RF = 4'b0100;
	parameter EX1 = 4'b0101;
	parameter EX2 = 4'b0110;
	parameter WB_REQ = 4'b0111;
	parameter WB = 4'b1000;
	gated_clk_cell x_div_sm_clk(
		.clk_in(forever_cpuclk),
		.clk_out(div_sm_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(div_sm_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	assign div_sm_clk_en = dp_vfdsu_fdiv_gateclk_issue || (div_cur_state[3:0] != IDLE);
	always @(posedge div_sm_clk or negedge cpurst_b)
		if (!cpurst_b)
			div_cur_state[3:0] <= IDLE;
		else if (rtu_yy_xx_flush)
			div_cur_state[3:0] <= IDLE;
		else
			div_cur_state[3:0] <= div_next_state[3:0];
	always @(dp_vfdsu_idu_fdiv_issue or dp_vfdsu_ex1_pipex_sel or ex4_pipedown or srt_last_round or div_cur_state[3:0])
		case (div_cur_state[3:0])
			IDLE:
				if (dp_vfdsu_idu_fdiv_issue)
					div_next_state[3:0] = RF;
				else
					div_next_state[3:0] = IDLE;
			RF: div_next_state[3:0] = EX1;
			EX1:
				if (dp_vfdsu_ex1_pipex_sel)
					div_next_state[3:0] = EX2;
				else
					div_next_state[3:0] = IDLE;
			EX2:
				if (srt_last_round)
					div_next_state[3:0] = WB_REQ;
				else
					div_next_state[3:0] = EX2;
			WB_REQ:
				if (ex4_pipedown)
					div_next_state[3:0] = WB;
				else
					div_next_state[3:0] = WB_REQ;
			WB:
				if (dp_vfdsu_idu_fdiv_issue)
					div_next_state[3:0] = RF;
				else
					div_next_state[3:0] = IDLE;
			default: div_next_state[3:0] = IDLE;
		endcase
	assign div_st_ex2 = div_cur_state[3:0] == EX2;
	gated_clk_cell x_ex1_data_clk(
		.clk_in(forever_cpuclk),
		.clk_out(ex1_data_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(ex1_data_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	assign ex1_data_clk_en = ex1_pipedown;
	gated_clk_cell x_ex2_data_clk(
		.clk_in(forever_cpuclk),
		.clk_out(ex2_data_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(ex2_data_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	assign ex2_data_clk_en = ex2_pipedown;
	gated_clk_cell x_ex3_data_clk(
		.clk_in(forever_cpuclk),
		.clk_out(ex3_data_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(ex3_data_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	assign ex3_data_clk_en = ex3_pipedown;
	assign pipex_dp_vfdsu_inst_vld = div_cur_state[3:0] == WB;
	assign vfdsu_dp_inst_wb_req = vfdsu_ex3_vld;
	assign vfdsu_dp_fdiv_busy = div_cur_state[2];
	assign vfdsu_ifu_debug_ex2_wait = 1'b0;
	assign vfdsu_ifu_debug_idle = div_cur_state[3:0] == IDLE;
	assign vfdsu_ifu_debug_pipe_busy = 1'b0;
endmodule
module ct_vfdsu_double (
	cp0_vfpu_icg_en,
	cp0_yy_clk_en,
	cpurst_b,
	ex1_div,
	ex1_double,
	ex1_pipedown,
	ex1_scalar,
	ex1_single,
	ex1_half,
	ex1_bfloat,
	ex1_sqrt,
	ex1_src0,
	ex1_src1,
	ex1_static_rm,
	ex2_pipedown,
	ex2_srt_first_round,
	ex3_pipedown,
	ex4_out_expt,
	ex4_out_result,
	forever_cpuclk,
	pad_yy_icg_scan_en,
	srt_ctrl_rem_zero,
	srt_ctrl_skip_srt,
	srt_secd_round,
	srt_sm_on,
	vfpu_yy_xx_dqnan,
	vfpu_yy_xx_rm
);
	input wire cp0_vfpu_icg_en;
	input wire cp0_yy_clk_en;
	input wire cpurst_b;
	input wire ex1_div;
	input wire ex1_double;
	input wire ex1_pipedown;
	input wire ex1_scalar;
	input wire ex1_single;
	input wire ex1_half;
	input wire ex1_bfloat;
	input wire ex1_sqrt;
	input wire [63:0] ex1_src0;
	input wire [63:0] ex1_src1;
	input wire [2:0] ex1_static_rm;
	input wire ex2_pipedown;
	input wire ex2_srt_first_round;
	input wire ex3_pipedown;
	input wire forever_cpuclk;
	input wire pad_yy_icg_scan_en;
	input wire srt_secd_round;
	input wire srt_sm_on;
	input wire vfpu_yy_xx_dqnan;
	input wire [2:0] vfpu_yy_xx_rm;
	output wire [4:0] ex4_out_expt;
	output wire [63:0] ex4_out_result;
	output wire srt_ctrl_rem_zero;
	output wire srt_ctrl_skip_srt;
	wire [52:0] ex1_divisor;
	wire [59:0] ex1_remainder;
	wire [57:0] total_qt_rt_58;
	wire vfdsu_ex2_div;
	wire vfdsu_ex2_double;
	wire vfdsu_ex2_dz;
	wire [12:0] vfdsu_ex2_expnt_add0;
	wire [12:0] vfdsu_ex2_expnt_add1;
	wire vfdsu_ex2_nv;
	wire vfdsu_ex2_of_rm_lfn;
	wire vfdsu_ex2_op0_norm;
	wire vfdsu_ex2_op1_norm;
	wire [51:0] vfdsu_ex2_qnan_f;
	wire vfdsu_ex2_qnan_sign;
	wire vfdsu_ex2_result_inf;
	wire vfdsu_ex2_result_qnan;
	wire vfdsu_ex2_result_sign;
	wire vfdsu_ex2_result_zero;
	wire [2:0] vfdsu_ex2_rm;
	wire vfdsu_ex2_single;
	wire vfdsu_ex2_half;
	wire vfdsu_ex2_bfloat;
	wire vfdsu_ex2_sqrt;
	wire vfdsu_ex2_srt_skip;
	wire [12:0] vfdsu_ex3_doub_expnt_rst;
	wire vfdsu_ex3_double;
	wire vfdsu_ex3_dz;
	wire [12:0] vfdsu_ex3_half_expnt_rst;
	wire [12:0] vfdsu_ex3_bfloat_expnt_rst;
	wire vfdsu_ex3_id_srt_skip;
	wire vfdsu_ex3_nv;
	wire vfdsu_ex3_of;
	wire vfdsu_ex3_potnt_of;
	wire vfdsu_ex3_potnt_uf;
	wire [51:0] vfdsu_ex3_qnan_f;
	wire vfdsu_ex3_qnan_sign;
	wire vfdsu_ex3_rem_sign;
	wire vfdsu_ex3_rem_zero;
	wire [52:0] vfdsu_ex3_result_denorm_round_add_num;
	wire vfdsu_ex3_result_inf;
	wire vfdsu_ex3_result_lfn;
	wire vfdsu_ex3_result_qnan;
	wire vfdsu_ex3_result_sign;
	wire vfdsu_ex3_result_zero;
	wire [2:0] vfdsu_ex3_rm;
	wire vfdsu_ex3_rslt_denorm;
	wire [8:0] vfdsu_ex3_sing_expnt_rst;
	wire vfdsu_ex3_single;
	wire vfdsu_ex3_half;
	wire vfdsu_ex3_bfloat;
	wire vfdsu_ex3_uf;
	wire vfdsu_ex4_denorm_to_tiny_frac;
	wire vfdsu_ex4_double;
	wire vfdsu_ex4_dz;
	wire [12:0] vfdsu_ex4_expnt_rst;
	wire [54:0] vfdsu_ex4_frac;
	wire vfdsu_ex4_nv;
	wire vfdsu_ex4_nx;
	wire vfdsu_ex4_of;
	wire vfdsu_ex4_of_rst_lfn;
	wire [1:0] vfdsu_ex4_potnt_norm;
	wire vfdsu_ex4_potnt_of;
	wire vfdsu_ex4_potnt_uf;
	wire [51:0] vfdsu_ex4_qnan_f;
	wire vfdsu_ex4_qnan_sign;
	wire vfdsu_ex4_result_inf;
	wire vfdsu_ex4_result_lfn;
	wire vfdsu_ex4_result_nor;
	wire vfdsu_ex4_result_qnan;
	wire vfdsu_ex4_result_sign;
	wire vfdsu_ex4_result_zero;
	wire vfdsu_ex4_rslt_denorm;
	wire vfdsu_ex4_single;
	wire vfdsu_ex4_half;
	wire vfdsu_ex4_bfloat;
	wire vfdsu_ex4_uf;
	ct_vfdsu_prepare x_ct_vfdsu_prepare(
		.cp0_vfpu_icg_en(cp0_vfpu_icg_en),
		.cp0_yy_clk_en(cp0_yy_clk_en),
		.cpurst_b(cpurst_b),
		.ex1_div(ex1_div),
		.ex1_divisor(ex1_divisor),
		.ex1_double(ex1_double),
		.ex1_pipedown(ex1_pipedown),
		.ex1_remainder(ex1_remainder),
		.ex1_scalar(ex1_scalar),
		.ex1_single(ex1_single),
		.ex1_half(ex1_half),
		.ex1_bfloat(ex1_bfloat),
		.ex1_sqrt(ex1_sqrt),
		.ex1_src0(ex1_src0),
		.ex1_src1(ex1_src1),
		.ex1_static_rm(ex1_static_rm),
		.forever_cpuclk(forever_cpuclk),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en),
		.vfdsu_ex2_div(vfdsu_ex2_div),
		.vfdsu_ex2_double(vfdsu_ex2_double),
		.vfdsu_ex2_dz(vfdsu_ex2_dz),
		.vfdsu_ex2_expnt_add0(vfdsu_ex2_expnt_add0),
		.vfdsu_ex2_expnt_add1(vfdsu_ex2_expnt_add1),
		.vfdsu_ex2_nv(vfdsu_ex2_nv),
		.vfdsu_ex2_of_rm_lfn(vfdsu_ex2_of_rm_lfn),
		.vfdsu_ex2_op0_norm(vfdsu_ex2_op0_norm),
		.vfdsu_ex2_op1_norm(vfdsu_ex2_op1_norm),
		.vfdsu_ex2_qnan_f(vfdsu_ex2_qnan_f),
		.vfdsu_ex2_qnan_sign(vfdsu_ex2_qnan_sign),
		.vfdsu_ex2_result_inf(vfdsu_ex2_result_inf),
		.vfdsu_ex2_result_qnan(vfdsu_ex2_result_qnan),
		.vfdsu_ex2_result_sign(vfdsu_ex2_result_sign),
		.vfdsu_ex2_result_zero(vfdsu_ex2_result_zero),
		.vfdsu_ex2_rm(vfdsu_ex2_rm),
		.vfdsu_ex2_single(vfdsu_ex2_single),
		.vfdsu_ex2_half(vfdsu_ex2_half),
		.vfdsu_ex2_bfloat(vfdsu_ex2_bfloat),
		.vfdsu_ex2_sqrt(vfdsu_ex2_sqrt),
		.vfdsu_ex2_srt_skip(vfdsu_ex2_srt_skip),
		.vfpu_yy_xx_dqnan(vfpu_yy_xx_dqnan),
		.vfpu_yy_xx_rm(vfpu_yy_xx_rm)
	);
	ct_vfdsu_srt x_ct_vfdsu_srt(
		.cp0_vfpu_icg_en(cp0_vfpu_icg_en),
		.cp0_yy_clk_en(cp0_yy_clk_en),
		.cpurst_b(cpurst_b),
		.ex1_div(ex1_div),
		.ex1_divisor(ex1_divisor),
		.ex1_pipedown(ex1_pipedown),
		.ex1_remainder(ex1_remainder),
		.ex1_sqrt(ex1_sqrt),
		.ex2_pipedown(ex2_pipedown),
		.ex2_srt_first_round(ex2_srt_first_round),
		.forever_cpuclk(forever_cpuclk),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en),
		.srt_ctrl_rem_zero(srt_ctrl_rem_zero),
		.srt_ctrl_skip_srt(srt_ctrl_skip_srt),
		.srt_secd_round(srt_secd_round),
		.srt_sm_on(srt_sm_on),
		.total_qt_rt_58(total_qt_rt_58),
		.vfdsu_ex2_div(vfdsu_ex2_div),
		.vfdsu_ex2_double(vfdsu_ex2_double),
		.vfdsu_ex2_dz(vfdsu_ex2_dz),
		.vfdsu_ex2_expnt_add0(vfdsu_ex2_expnt_add0),
		.vfdsu_ex2_expnt_add1(vfdsu_ex2_expnt_add1),
		.vfdsu_ex2_nv(vfdsu_ex2_nv),
		.vfdsu_ex2_of_rm_lfn(vfdsu_ex2_of_rm_lfn),
		.vfdsu_ex2_op0_norm(vfdsu_ex2_op0_norm),
		.vfdsu_ex2_op1_norm(vfdsu_ex2_op1_norm),
		.vfdsu_ex2_qnan_f(vfdsu_ex2_qnan_f),
		.vfdsu_ex2_qnan_sign(vfdsu_ex2_qnan_sign),
		.vfdsu_ex2_result_inf(vfdsu_ex2_result_inf),
		.vfdsu_ex2_result_qnan(vfdsu_ex2_result_qnan),
		.vfdsu_ex2_result_sign(vfdsu_ex2_result_sign),
		.vfdsu_ex2_result_zero(vfdsu_ex2_result_zero),
		.vfdsu_ex2_rm(vfdsu_ex2_rm),
		.vfdsu_ex2_single(vfdsu_ex2_single),
		.vfdsu_ex2_half(vfdsu_ex2_half),
		.vfdsu_ex2_bfloat(vfdsu_ex2_bfloat),
		.vfdsu_ex2_sqrt(vfdsu_ex2_sqrt),
		.vfdsu_ex2_srt_skip(vfdsu_ex2_srt_skip),
		.vfdsu_ex3_doub_expnt_rst(vfdsu_ex3_doub_expnt_rst),
		.vfdsu_ex3_double(vfdsu_ex3_double),
		.vfdsu_ex3_dz(vfdsu_ex3_dz),
		.vfdsu_ex3_half_expnt_rst(vfdsu_ex3_half_expnt_rst),
		.vfdsu_ex3_bfloat_expnt_rst(vfdsu_ex3_bfloat_expnt_rst),
		.vfdsu_ex3_id_srt_skip(vfdsu_ex3_id_srt_skip),
		.vfdsu_ex3_nv(vfdsu_ex3_nv),
		.vfdsu_ex3_of(vfdsu_ex3_of),
		.vfdsu_ex3_potnt_of(vfdsu_ex3_potnt_of),
		.vfdsu_ex3_potnt_uf(vfdsu_ex3_potnt_uf),
		.vfdsu_ex3_qnan_f(vfdsu_ex3_qnan_f),
		.vfdsu_ex3_qnan_sign(vfdsu_ex3_qnan_sign),
		.vfdsu_ex3_rem_sign(vfdsu_ex3_rem_sign),
		.vfdsu_ex3_rem_zero(vfdsu_ex3_rem_zero),
		.vfdsu_ex3_result_denorm_round_add_num(vfdsu_ex3_result_denorm_round_add_num),
		.vfdsu_ex3_result_inf(vfdsu_ex3_result_inf),
		.vfdsu_ex3_result_lfn(vfdsu_ex3_result_lfn),
		.vfdsu_ex3_result_qnan(vfdsu_ex3_result_qnan),
		.vfdsu_ex3_result_sign(vfdsu_ex3_result_sign),
		.vfdsu_ex3_result_zero(vfdsu_ex3_result_zero),
		.vfdsu_ex3_rm(vfdsu_ex3_rm),
		.vfdsu_ex3_rslt_denorm(vfdsu_ex3_rslt_denorm),
		.vfdsu_ex3_sing_expnt_rst(vfdsu_ex3_sing_expnt_rst),
		.vfdsu_ex3_single(vfdsu_ex3_single),
		.vfdsu_ex3_half(vfdsu_ex3_half),
		.vfdsu_ex3_bfloat(vfdsu_ex3_bfloat),
		.vfdsu_ex3_uf(vfdsu_ex3_uf)
	);
	ct_vfdsu_round x_ct_vfdsu_round(
		.cp0_vfpu_icg_en(cp0_vfpu_icg_en),
		.cp0_yy_clk_en(cp0_yy_clk_en),
		.cpurst_b(cpurst_b),
		.ex3_pipedown(ex3_pipedown),
		.forever_cpuclk(forever_cpuclk),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en),
		.total_qt_rt_58(total_qt_rt_58),
		.vfdsu_ex2_of_rm_lfn(vfdsu_ex2_of_rm_lfn),
		.vfdsu_ex3_doub_expnt_rst(vfdsu_ex3_doub_expnt_rst),
		.vfdsu_ex3_double(vfdsu_ex3_double),
		.vfdsu_ex3_dz(vfdsu_ex3_dz),
		.vfdsu_ex3_half_expnt_rst(vfdsu_ex3_half_expnt_rst),
		.vfdsu_ex3_bfloat_expnt_rst(vfdsu_ex3_bfloat_expnt_rst),
		.vfdsu_ex3_id_srt_skip(vfdsu_ex3_id_srt_skip),
		.vfdsu_ex3_nv(vfdsu_ex3_nv),
		.vfdsu_ex3_of(vfdsu_ex3_of),
		.vfdsu_ex3_potnt_of(vfdsu_ex3_potnt_of),
		.vfdsu_ex3_potnt_uf(vfdsu_ex3_potnt_uf),
		.vfdsu_ex3_qnan_f(vfdsu_ex3_qnan_f),
		.vfdsu_ex3_qnan_sign(vfdsu_ex3_qnan_sign),
		.vfdsu_ex3_rem_sign(vfdsu_ex3_rem_sign),
		.vfdsu_ex3_rem_zero(vfdsu_ex3_rem_zero),
		.vfdsu_ex3_result_denorm_round_add_num(vfdsu_ex3_result_denorm_round_add_num),
		.vfdsu_ex3_result_inf(vfdsu_ex3_result_inf),
		.vfdsu_ex3_result_lfn(vfdsu_ex3_result_lfn),
		.vfdsu_ex3_result_qnan(vfdsu_ex3_result_qnan),
		.vfdsu_ex3_result_sign(vfdsu_ex3_result_sign),
		.vfdsu_ex3_result_zero(vfdsu_ex3_result_zero),
		.vfdsu_ex3_rm(vfdsu_ex3_rm),
		.vfdsu_ex3_rslt_denorm(vfdsu_ex3_rslt_denorm),
		.vfdsu_ex3_sing_expnt_rst(vfdsu_ex3_sing_expnt_rst),
		.vfdsu_ex3_single(vfdsu_ex3_single),
		.vfdsu_ex3_half(vfdsu_ex3_half),
		.vfdsu_ex3_bfloat(vfdsu_ex3_bfloat),
		.vfdsu_ex3_uf(vfdsu_ex3_uf),
		.vfdsu_ex4_denorm_to_tiny_frac(vfdsu_ex4_denorm_to_tiny_frac),
		.vfdsu_ex4_double(vfdsu_ex4_double),
		.vfdsu_ex4_dz(vfdsu_ex4_dz),
		.vfdsu_ex4_expnt_rst(vfdsu_ex4_expnt_rst),
		.vfdsu_ex4_frac(vfdsu_ex4_frac),
		.vfdsu_ex4_nv(vfdsu_ex4_nv),
		.vfdsu_ex4_nx(vfdsu_ex4_nx),
		.vfdsu_ex4_of(vfdsu_ex4_of),
		.vfdsu_ex4_of_rst_lfn(vfdsu_ex4_of_rst_lfn),
		.vfdsu_ex4_potnt_norm(vfdsu_ex4_potnt_norm),
		.vfdsu_ex4_potnt_of(vfdsu_ex4_potnt_of),
		.vfdsu_ex4_potnt_uf(vfdsu_ex4_potnt_uf),
		.vfdsu_ex4_qnan_f(vfdsu_ex4_qnan_f),
		.vfdsu_ex4_qnan_sign(vfdsu_ex4_qnan_sign),
		.vfdsu_ex4_result_inf(vfdsu_ex4_result_inf),
		.vfdsu_ex4_result_lfn(vfdsu_ex4_result_lfn),
		.vfdsu_ex4_result_nor(vfdsu_ex4_result_nor),
		.vfdsu_ex4_result_qnan(vfdsu_ex4_result_qnan),
		.vfdsu_ex4_result_sign(vfdsu_ex4_result_sign),
		.vfdsu_ex4_result_zero(vfdsu_ex4_result_zero),
		.vfdsu_ex4_rslt_denorm(vfdsu_ex4_rslt_denorm),
		.vfdsu_ex4_single(vfdsu_ex4_single),
		.vfdsu_ex4_half(vfdsu_ex4_half),
		.vfdsu_ex4_bfloat(vfdsu_ex4_bfloat),
		.vfdsu_ex4_uf(vfdsu_ex4_uf)
	);
	ct_vfdsu_pack x_ct_vfdsu_pack(
		.ex4_out_expt(ex4_out_expt),
		.ex4_out_result(ex4_out_result),
		.vfdsu_ex4_denorm_to_tiny_frac(vfdsu_ex4_denorm_to_tiny_frac),
		.vfdsu_ex4_double(vfdsu_ex4_double),
		.vfdsu_ex4_dz(vfdsu_ex4_dz),
		.vfdsu_ex4_expnt_rst(vfdsu_ex4_expnt_rst),
		.vfdsu_ex4_frac(vfdsu_ex4_frac),
		.vfdsu_ex4_nv(vfdsu_ex4_nv),
		.vfdsu_ex4_nx(vfdsu_ex4_nx),
		.vfdsu_ex4_of(vfdsu_ex4_of),
		.vfdsu_ex4_of_rst_lfn(vfdsu_ex4_of_rst_lfn),
		.vfdsu_ex4_potnt_norm(vfdsu_ex4_potnt_norm),
		.vfdsu_ex4_potnt_of(vfdsu_ex4_potnt_of),
		.vfdsu_ex4_potnt_uf(vfdsu_ex4_potnt_uf),
		.vfdsu_ex4_qnan_f(vfdsu_ex4_qnan_f),
		.vfdsu_ex4_qnan_sign(vfdsu_ex4_qnan_sign),
		.vfdsu_ex4_result_inf(vfdsu_ex4_result_inf),
		.vfdsu_ex4_result_lfn(vfdsu_ex4_result_lfn),
		.vfdsu_ex4_result_nor(vfdsu_ex4_result_nor),
		.vfdsu_ex4_result_qnan(vfdsu_ex4_result_qnan),
		.vfdsu_ex4_result_sign(vfdsu_ex4_result_sign),
		.vfdsu_ex4_result_zero(vfdsu_ex4_result_zero),
		.vfdsu_ex4_rslt_denorm(vfdsu_ex4_rslt_denorm),
		.vfdsu_ex4_single(vfdsu_ex4_single),
		.vfdsu_ex4_half(vfdsu_ex4_half),
		.vfdsu_ex4_bfloat(vfdsu_ex4_bfloat),
		.vfdsu_ex4_uf(vfdsu_ex4_uf)
	);
endmodule
module ct_vfdsu_ff1 (
	fanc_shift_num,
	frac_bin_val,
	frac_num
);
	input wire [51:0] frac_num;
	output reg [51:0] fanc_shift_num;
	output reg [12:0] frac_bin_val;
	always @(frac_num[51:0])
		casez (frac_num[51:0])
			52'b1zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h0000;
				fanc_shift_num[51:0] = frac_num[51:0];
			end
			52'b01zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fff;
				fanc_shift_num[51:0] = {frac_num[50:0], 1'b0};
			end
			52'b001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ffe;
				fanc_shift_num[51:0] = {frac_num[49:0], 2'b00};
			end
			52'b0001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ffd;
				fanc_shift_num[51:0] = {frac_num[48:0], 3'b000};
			end
			52'b00001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ffc;
				fanc_shift_num[51:0] = {frac_num[47:0], 4'b0000};
			end
			52'b000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ffb;
				fanc_shift_num[51:0] = {frac_num[46:0], 5'b00000};
			end
			52'b0000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ffa;
				fanc_shift_num[51:0] = {frac_num[45:0], 6'b000000};
			end
			52'b00000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ff9;
				fanc_shift_num[51:0] = {frac_num[44:0], 7'b0000000};
			end
			52'b000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ff8;
				fanc_shift_num[51:0] = {frac_num[43:0], 8'b00000000};
			end
			52'b0000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ff7;
				fanc_shift_num[51:0] = {frac_num[42:0], 9'b000000000};
			end
			52'b00000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ff6;
				fanc_shift_num[51:0] = {frac_num[41:0], 10'b0000000000};
			end
			52'b000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ff5;
				fanc_shift_num[51:0] = {frac_num[40:0], 11'b00000000000};
			end
			52'b0000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ff4;
				fanc_shift_num[51:0] = {frac_num[39:0], 12'b000000000000};
			end
			52'b00000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ff3;
				fanc_shift_num[51:0] = {frac_num[38:0], 13'b0000000000000};
			end
			52'b000000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ff2;
				fanc_shift_num[51:0] = {frac_num[37:0], 14'b00000000000000};
			end
			52'b0000000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ff1;
				fanc_shift_num[51:0] = {frac_num[36:0], 15'b000000000000000};
			end
			52'b00000000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1ff0;
				fanc_shift_num[51:0] = {frac_num[35:0], 16'b0000000000000000};
			end
			52'b000000000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fef;
				fanc_shift_num[51:0] = {frac_num[34:0], 17'b00000000000000000};
			end
			52'b0000000000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fee;
				fanc_shift_num[51:0] = {frac_num[33:0], 18'b000000000000000000};
			end
			52'b00000000000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fed;
				fanc_shift_num[51:0] = {frac_num[32:0], 19'b0000000000000000000};
			end
			52'b000000000000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fec;
				fanc_shift_num[51:0] = {frac_num[31:0], 20'b00000000000000000000};
			end
			52'b0000000000000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1feb;
				fanc_shift_num[51:0] = {frac_num[30:0], 21'b000000000000000000000};
			end
			52'b00000000000000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fea;
				fanc_shift_num[51:0] = {frac_num[29:0], 22'b0000000000000000000000};
			end
			52'b000000000000000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fe9;
				fanc_shift_num[51:0] = {frac_num[28:0], 23'b00000000000000000000000};
			end
			52'b0000000000000000000000001zzzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fe8;
				fanc_shift_num[51:0] = {frac_num[27:0], 24'b000000000000000000000000};
			end
			52'b00000000000000000000000001zzzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fe7;
				fanc_shift_num[51:0] = {frac_num[26:0], 25'b0000000000000000000000000};
			end
			52'b000000000000000000000000001zzzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fe6;
				fanc_shift_num[51:0] = {frac_num[25:0], 26'b00000000000000000000000000};
			end
			52'b0000000000000000000000000001zzzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fe5;
				fanc_shift_num[51:0] = {frac_num[24:0], 27'b000000000000000000000000000};
			end
			52'b00000000000000000000000000001zzzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fe4;
				fanc_shift_num[51:0] = {frac_num[23:0], 28'b0000000000000000000000000000};
			end
			52'b000000000000000000000000000001zzzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fe3;
				fanc_shift_num[51:0] = {frac_num[22:0], 29'b00000000000000000000000000000};
			end
			52'b0000000000000000000000000000001zzzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fe2;
				fanc_shift_num[51:0] = {frac_num[21:0], 30'b000000000000000000000000000000};
			end
			52'b00000000000000000000000000000001zzzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fe1;
				fanc_shift_num[51:0] = {frac_num[20:0], 31'b0000000000000000000000000000000};
			end
			52'b000000000000000000000000000000001zzzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fe0;
				fanc_shift_num[51:0] = {frac_num[19:0], 32'b00000000000000000000000000000000};
			end
			52'b0000000000000000000000000000000001zzzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fdf;
				fanc_shift_num[51:0] = {frac_num[18:0], 33'b000000000000000000000000000000000};
			end
			52'b00000000000000000000000000000000001zzzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fde;
				fanc_shift_num[51:0] = {frac_num[17:0], 34'b0000000000000000000000000000000000};
			end
			52'b000000000000000000000000000000000001zzzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fdd;
				fanc_shift_num[51:0] = {frac_num[16:0], 35'b00000000000000000000000000000000000};
			end
			52'b0000000000000000000000000000000000001zzzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fdc;
				fanc_shift_num[51:0] = {frac_num[15:0], 36'b000000000000000000000000000000000000};
			end
			52'b00000000000000000000000000000000000001zzzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fdb;
				fanc_shift_num[51:0] = {frac_num[14:0], 37'b0000000000000000000000000000000000000};
			end
			52'b000000000000000000000000000000000000001zzzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fda;
				fanc_shift_num[51:0] = {frac_num[13:0], 38'b00000000000000000000000000000000000000};
			end
			52'b0000000000000000000000000000000000000001zzzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fd9;
				fanc_shift_num[51:0] = {frac_num[12:0], 39'b000000000000000000000000000000000000000};
			end
			52'b00000000000000000000000000000000000000001zzzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fd8;
				fanc_shift_num[51:0] = {frac_num[11:0], 40'b0000000000000000000000000000000000000000};
			end
			52'b000000000000000000000000000000000000000001zzzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fd7;
				fanc_shift_num[51:0] = {frac_num[10:0], 41'b00000000000000000000000000000000000000000};
			end
			52'b0000000000000000000000000000000000000000001zzzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fd6;
				fanc_shift_num[51:0] = {frac_num[9:0], 42'b000000000000000000000000000000000000000000};
			end
			52'b00000000000000000000000000000000000000000001zzzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fd5;
				fanc_shift_num[51:0] = {frac_num[8:0], 43'b0000000000000000000000000000000000000000000};
			end
			52'b000000000000000000000000000000000000000000001zzzzzzz: begin
				frac_bin_val[12:0] = 13'h1fd4;
				fanc_shift_num[51:0] = {frac_num[7:0], 44'b00000000000000000000000000000000000000000000};
			end
			52'b0000000000000000000000000000000000000000000001zzzzzz: begin
				frac_bin_val[12:0] = 13'h1fd3;
				fanc_shift_num[51:0] = {frac_num[6:0], 45'b000000000000000000000000000000000000000000000};
			end
			52'b00000000000000000000000000000000000000000000001zzzzz: begin
				frac_bin_val[12:0] = 13'h1fd2;
				fanc_shift_num[51:0] = {frac_num[5:0], 46'b0000000000000000000000000000000000000000000000};
			end
			52'b000000000000000000000000000000000000000000000001zzzz: begin
				frac_bin_val[12:0] = 13'h1fd1;
				fanc_shift_num[51:0] = {frac_num[4:0], 47'b00000000000000000000000000000000000000000000000};
			end
			52'b0000000000000000000000000000000000000000000000001zzz: begin
				frac_bin_val[12:0] = 13'h1fd0;
				fanc_shift_num[51:0] = {frac_num[3:0], 48'b000000000000000000000000000000000000000000000000};
			end
			52'b00000000000000000000000000000000000000000000000001zz: begin
				frac_bin_val[12:0] = 13'h1fcf;
				fanc_shift_num[51:0] = {frac_num[2:0], 49'b0000000000000000000000000000000000000000000000000};
			end
			52'b000000000000000000000000000000000000000000000000001z: begin
				frac_bin_val[12:0] = 13'h1fce;
				fanc_shift_num[51:0] = {frac_num[1:0], 50'b00000000000000000000000000000000000000000000000000};
			end
			52'b0000000000000000000000000000000000000000000000000001: begin
				frac_bin_val[12:0] = 13'h1fcd;
				fanc_shift_num[51:0] = {frac_num[0:0], 51'b000000000000000000000000000000000000000000000000000};
			end
			52'b0000000000000000000000000000000000000000000000000000: begin
				frac_bin_val[12:0] = 13'h1fcc;
				fanc_shift_num[51:0] = 52'b0000000000000000000000000000000000000000000000000000;
			end
			default: begin
				frac_bin_val[12:0] = 13'h0000;
				fanc_shift_num[51:0] = 52'b0000000000000000000000000000000000000000000000000000;
			end
		endcase
endmodule
module ct_vfdsu_pack (
	ex4_out_expt,
	ex4_out_result,
	vfdsu_ex4_denorm_to_tiny_frac,
	vfdsu_ex4_double,
	vfdsu_ex4_dz,
	vfdsu_ex4_expnt_rst,
	vfdsu_ex4_frac,
	vfdsu_ex4_nv,
	vfdsu_ex4_nx,
	vfdsu_ex4_of,
	vfdsu_ex4_of_rst_lfn,
	vfdsu_ex4_potnt_norm,
	vfdsu_ex4_potnt_of,
	vfdsu_ex4_potnt_uf,
	vfdsu_ex4_qnan_f,
	vfdsu_ex4_qnan_sign,
	vfdsu_ex4_result_inf,
	vfdsu_ex4_result_lfn,
	vfdsu_ex4_result_nor,
	vfdsu_ex4_result_qnan,
	vfdsu_ex4_result_sign,
	vfdsu_ex4_result_zero,
	vfdsu_ex4_rslt_denorm,
	vfdsu_ex4_single,
	vfdsu_ex4_half,
	vfdsu_ex4_bfloat,
	vfdsu_ex4_uf
);
	input wire vfdsu_ex4_denorm_to_tiny_frac;
	input wire vfdsu_ex4_double;
	input wire vfdsu_ex4_dz;
	input wire [12:0] vfdsu_ex4_expnt_rst;
	input wire [54:0] vfdsu_ex4_frac;
	input wire vfdsu_ex4_nv;
	input wire vfdsu_ex4_nx;
	input wire vfdsu_ex4_of;
	input wire vfdsu_ex4_of_rst_lfn;
	input wire [1:0] vfdsu_ex4_potnt_norm;
	input wire vfdsu_ex4_potnt_of;
	input wire vfdsu_ex4_potnt_uf;
	input wire [51:0] vfdsu_ex4_qnan_f;
	input wire vfdsu_ex4_qnan_sign;
	input wire vfdsu_ex4_result_inf;
	input wire vfdsu_ex4_result_lfn;
	input wire vfdsu_ex4_result_nor;
	input wire vfdsu_ex4_result_qnan;
	input wire vfdsu_ex4_result_sign;
	input wire vfdsu_ex4_result_zero;
	input wire vfdsu_ex4_rslt_denorm;
	input wire vfdsu_ex4_single;
	input wire vfdsu_ex4_half;
	input wire vfdsu_ex4_bfloat;
	input wire vfdsu_ex4_uf;
	output wire [4:0] ex4_out_expt;
	output reg [63:0] ex4_out_result;
	reg [51:0] ex4_denorm_frac;
	reg [51:0] ex4_frac_52;
	reg [51:0] ex4_half_denorm_frac;
	reg [51:0] ex4_bfloat_denorm_frac;
	reg [51:0] ex4_single_denorm_frac;
	reg [12:0] expnt_add_op1;
	wire ex4_cor_nx;
	wire ex4_cor_uf;
	wire ex4_denorm_potnt_norm;
	wire [63:0] ex4_denorm_result;
	wire [63:0] ex4_doub_lfn;
	wire [63:0] ex4_doub_rst0;
	wire [63:0] ex4_doub_rst_inf;
	wire [63:0] ex4_doub_rst_norm;
	wire [63:0] ex4_doub_rst_qnan;
	wire [12:0] ex4_expnt_rst;
	wire ex4_final_rst_norm;
	wire [54:0] ex4_frac;
	wire [63:0] ex4_half_lfn;
	wire [63:0] ex4_half_rst0;
	wire [63:0] ex4_half_rst_inf;
	wire [63:0] ex4_half_rst_norm;
	wire [63:0] ex4_half_rst_qnan;
	wire [63:0] ex4_bfloat_lfn;
	wire [63:0] ex4_bfloat_rst0;
	wire [63:0] ex4_bfloat_rst_inf;
	wire [63:0] ex4_bfloat_rst_norm;
	wire [63:0] ex4_bfloat_rst_qnan;
	wire ex4_of_plus;
	wire ex4_result_inf;
	wire ex4_result_lfn;
	wire ex4_rslt_denorm;
	wire [63:0] ex4_rst0;
	wire [63:0] ex4_rst_inf;
	wire [63:0] ex4_rst_lfn;
	wire ex4_rst_nor;
	wire [63:0] ex4_rst_norm;
	wire [63:0] ex4_rst_qnan;
	wire [63:0] ex4_sing_lfn;
	wire [63:0] ex4_sing_rst0;
	wire [63:0] ex4_sing_rst_inf;
	wire [63:0] ex4_sing_rst_norm;
	wire [63:0] ex4_sing_rst_qnan;
	wire ex4_uf_plus;
	assign ex4_frac[54:0] = vfdsu_ex4_frac[54:0];
	always @(ex4_frac[54:53])
		casez (ex4_frac[54:53])
			2'b00: expnt_add_op1[12:0] = 13'h0fff;
			2'b01: expnt_add_op1[12:0] = 13'h0000;
			2'b1z: expnt_add_op1[12:0] = 13'h0001;
			default: expnt_add_op1[12:0] = 13'b0000000000000;
		endcase
	assign ex4_expnt_rst[12:0] = vfdsu_ex4_expnt_rst[12:0] + expnt_add_op1[12:0];
	always @(vfdsu_ex4_expnt_rst[12:0] or ex4_frac[54:1] or vfdsu_ex4_denorm_to_tiny_frac)
		case (vfdsu_ex4_expnt_rst[12:0])
			13'h0001: ex4_denorm_frac[51:0] = {ex4_frac[52:1]};
			13'h0000: ex4_denorm_frac[51:0] = {ex4_frac[53:2]};
			13'h1fff: ex4_denorm_frac[51:0] = {ex4_frac[54:3]};
			13'h1ffe: ex4_denorm_frac[51:0] = {1'b0, ex4_frac[54:4]};
			13'h1ffd: ex4_denorm_frac[51:0] = {2'b00, ex4_frac[54:5]};
			13'h1ffc: ex4_denorm_frac[51:0] = {3'b000, ex4_frac[54:6]};
			13'h1ffb: ex4_denorm_frac[51:0] = {4'b0000, ex4_frac[54:7]};
			13'h1ffa: ex4_denorm_frac[51:0] = {5'b00000, ex4_frac[54:8]};
			13'h1ff9: ex4_denorm_frac[51:0] = {6'b000000, ex4_frac[54:9]};
			13'h1ff8: ex4_denorm_frac[51:0] = {7'b0000000, ex4_frac[54:10]};
			13'h1ff7: ex4_denorm_frac[51:0] = {8'b00000000, ex4_frac[54:11]};
			13'h1ff6: ex4_denorm_frac[51:0] = {9'b000000000, ex4_frac[54:12]};
			13'h1ff5: ex4_denorm_frac[51:0] = {10'b0000000000, ex4_frac[54:13]};
			13'h1ff4: ex4_denorm_frac[51:0] = {11'b00000000000, ex4_frac[54:14]};
			13'h1ff3: ex4_denorm_frac[51:0] = {12'b000000000000, ex4_frac[54:15]};
			13'h1ff2: ex4_denorm_frac[51:0] = {13'b0000000000000, ex4_frac[54:16]};
			13'h1ff1: ex4_denorm_frac[51:0] = {14'b00000000000000, ex4_frac[54:17]};
			13'h1ff0: ex4_denorm_frac[51:0] = {15'b000000000000000, ex4_frac[54:18]};
			13'h1fef: ex4_denorm_frac[51:0] = {16'b0000000000000000, ex4_frac[54:19]};
			13'h1fee: ex4_denorm_frac[51:0] = {17'b00000000000000000, ex4_frac[54:20]};
			13'h1fed: ex4_denorm_frac[51:0] = {18'b000000000000000000, ex4_frac[54:21]};
			13'h1fec: ex4_denorm_frac[51:0] = {19'b0000000000000000000, ex4_frac[54:22]};
			13'h1feb: ex4_denorm_frac[51:0] = {20'b00000000000000000000, ex4_frac[54:23]};
			13'h1fea: ex4_denorm_frac[51:0] = {21'b000000000000000000000, ex4_frac[54:24]};
			13'h1fe9: ex4_denorm_frac[51:0] = {22'b0000000000000000000000, ex4_frac[54:25]};
			13'h1fe8: ex4_denorm_frac[51:0] = {23'b00000000000000000000000, ex4_frac[54:26]};
			13'h1fe7: ex4_denorm_frac[51:0] = {24'b000000000000000000000000, ex4_frac[54:27]};
			13'h1fe6: ex4_denorm_frac[51:0] = {25'b0000000000000000000000000, ex4_frac[54:28]};
			13'h1fe5: ex4_denorm_frac[51:0] = {26'b00000000000000000000000000, ex4_frac[54:29]};
			13'h1fe4: ex4_denorm_frac[51:0] = {27'b000000000000000000000000000, ex4_frac[54:30]};
			13'h1fe3: ex4_denorm_frac[51:0] = {28'b0000000000000000000000000000, ex4_frac[54:31]};
			13'h1fe2: ex4_denorm_frac[51:0] = {29'b00000000000000000000000000000, ex4_frac[54:32]};
			13'h1fe1: ex4_denorm_frac[51:0] = {30'b000000000000000000000000000000, ex4_frac[54:33]};
			13'h1fe0: ex4_denorm_frac[51:0] = {31'b0000000000000000000000000000000, ex4_frac[54:34]};
			13'h1fdf: ex4_denorm_frac[51:0] = {32'b00000000000000000000000000000000, ex4_frac[54:35]};
			13'h1fde: ex4_denorm_frac[51:0] = {33'b000000000000000000000000000000000, ex4_frac[54:36]};
			13'h1fdd: ex4_denorm_frac[51:0] = {34'b0000000000000000000000000000000000, ex4_frac[54:37]};
			13'h1fdc: ex4_denorm_frac[51:0] = {35'b00000000000000000000000000000000000, ex4_frac[54:38]};
			13'h1fdb: ex4_denorm_frac[51:0] = {36'b000000000000000000000000000000000000, ex4_frac[54:39]};
			13'h1fda: ex4_denorm_frac[51:0] = {37'b0000000000000000000000000000000000000, ex4_frac[54:40]};
			13'h1fd9: ex4_denorm_frac[51:0] = {38'b00000000000000000000000000000000000000, ex4_frac[54:41]};
			13'h1fd8: ex4_denorm_frac[51:0] = {39'b000000000000000000000000000000000000000, ex4_frac[54:42]};
			13'h1fd7: ex4_denorm_frac[51:0] = {40'b0000000000000000000000000000000000000000, ex4_frac[54:43]};
			13'h1fd6: ex4_denorm_frac[51:0] = {41'b00000000000000000000000000000000000000000, ex4_frac[54:44]};
			13'h1fd5: ex4_denorm_frac[51:0] = {42'b000000000000000000000000000000000000000000, ex4_frac[54:45]};
			13'h1fd4: ex4_denorm_frac[51:0] = {43'b0000000000000000000000000000000000000000000, ex4_frac[54:46]};
			13'h1fd3: ex4_denorm_frac[51:0] = {44'b00000000000000000000000000000000000000000000, ex4_frac[54:47]};
			13'h1fd2: ex4_denorm_frac[51:0] = {45'b000000000000000000000000000000000000000000000, ex4_frac[54:48]};
			13'h1fd1: ex4_denorm_frac[51:0] = {46'b0000000000000000000000000000000000000000000000, ex4_frac[54:49]};
			13'h1fd0: ex4_denorm_frac[51:0] = {47'b00000000000000000000000000000000000000000000000, ex4_frac[54:50]};
			13'h1fcf: ex4_denorm_frac[51:0] = {48'b000000000000000000000000000000000000000000000000, ex4_frac[54:51]};
			13'h1fce: ex4_denorm_frac[51:0] = {49'b0000000000000000000000000000000000000000000000000, ex4_frac[54:52]};
			13'h1fcd: ex4_denorm_frac[51:0] = {50'b00000000000000000000000000000000000000000000000000, ex4_frac[54:53]};
			default: ex4_denorm_frac[51:0] = (vfdsu_ex4_denorm_to_tiny_frac ? 52'b0000000000000000000000000000000000000000000000000001 : 52'b0000000000000000000000000000000000000000000000000000);
		endcase
	always @(vfdsu_ex4_expnt_rst[12:0] or ex4_frac[54:1] or vfdsu_ex4_denorm_to_tiny_frac)
		case (vfdsu_ex4_expnt_rst[12:0])
			13'h0001: ex4_single_denorm_frac[51:0] = {ex4_frac[52:1]};
			13'h0000: ex4_single_denorm_frac[51:0] = {ex4_frac[53:2]};
			13'h1fff: ex4_single_denorm_frac[51:0] = {ex4_frac[54:3]};
			13'h1ffe: ex4_single_denorm_frac[51:0] = {1'b0, ex4_frac[54:4]};
			13'h1ffd: ex4_single_denorm_frac[51:0] = {2'b00, ex4_frac[54:5]};
			13'h1ffc: ex4_single_denorm_frac[51:0] = {3'b000, ex4_frac[54:6]};
			13'h1ffb: ex4_single_denorm_frac[51:0] = {4'b0000, ex4_frac[54:7]};
			13'h1ffa: ex4_single_denorm_frac[51:0] = {5'b00000, ex4_frac[54:8]};
			13'h1ff9: ex4_single_denorm_frac[51:0] = {6'b000000, ex4_frac[54:9]};
			13'h1ff8: ex4_single_denorm_frac[51:0] = {7'b0000000, ex4_frac[54:10]};
			13'h1ff7: ex4_single_denorm_frac[51:0] = {8'b00000000, ex4_frac[54:11]};
			13'h1ff6: ex4_single_denorm_frac[51:0] = {9'b000000000, ex4_frac[54:12]};
			13'h1ff5: ex4_single_denorm_frac[51:0] = {10'b0000000000, ex4_frac[54:13]};
			13'h1ff4: ex4_single_denorm_frac[51:0] = {11'b00000000000, ex4_frac[54:14]};
			13'h1ff3: ex4_single_denorm_frac[51:0] = {12'b000000000000, ex4_frac[54:15]};
			13'h1ff2: ex4_single_denorm_frac[51:0] = {13'b0000000000000, ex4_frac[54:16]};
			13'h1ff1: ex4_single_denorm_frac[51:0] = {14'b00000000000000, ex4_frac[54:17]};
			13'h1ff0: ex4_single_denorm_frac[51:0] = {15'b000000000000000, ex4_frac[54:18]};
			13'h1fef: ex4_single_denorm_frac[51:0] = {16'b0000000000000000, ex4_frac[54:19]};
			13'h1fee: ex4_single_denorm_frac[51:0] = {17'b00000000000000000, ex4_frac[54:20]};
			13'h1fed: ex4_single_denorm_frac[51:0] = {18'b000000000000000000, ex4_frac[54:21]};
			13'h1fec: ex4_single_denorm_frac[51:0] = {19'b0000000000000000000, ex4_frac[54:22]};
			13'h1feb: ex4_single_denorm_frac[51:0] = {20'b00000000000000000000, ex4_frac[54:23]};
			13'h1fea: ex4_single_denorm_frac[51:0] = {21'b000000000000000000000, ex4_frac[54:24]};
			default: ex4_single_denorm_frac[51:0] = (vfdsu_ex4_denorm_to_tiny_frac ? 52'b0000000000000000000000100000000000000000000000000000 : 52'b0000000000000000000000000000000000000000000000000000);
		endcase
	always @(vfdsu_ex4_expnt_rst[12:0] or ex4_frac[54:1] or vfdsu_ex4_denorm_to_tiny_frac)
		case (vfdsu_ex4_expnt_rst[12:0])
			13'h0001: ex4_half_denorm_frac[51:0] = {ex4_frac[52:1]};
			13'h0000: ex4_half_denorm_frac[51:0] = {ex4_frac[53:2]};
			13'h1fff: ex4_half_denorm_frac[51:0] = {ex4_frac[54:3]};
			13'h1ffe: ex4_half_denorm_frac[51:0] = {1'b0, ex4_frac[54:4]};
			13'h1ffd: ex4_half_denorm_frac[51:0] = {2'b00, ex4_frac[54:5]};
			13'h1ffc: ex4_half_denorm_frac[51:0] = {3'b000, ex4_frac[54:6]};
			13'h1ffb: ex4_half_denorm_frac[51:0] = {4'b0000, ex4_frac[54:7]};
			13'h1ffa: ex4_half_denorm_frac[51:0] = {5'b00000, ex4_frac[54:8]};
			13'h1ff9: ex4_half_denorm_frac[51:0] = {6'b000000, ex4_frac[54:9]};
			13'h1ff8: ex4_half_denorm_frac[51:0] = {7'b0000000, ex4_frac[54:10]};
			13'h1ff7: ex4_half_denorm_frac[51:0] = {8'b00000000, ex4_frac[54:11]};
			default: ex4_half_denorm_frac[51:0] = (vfdsu_ex4_denorm_to_tiny_frac ? 52'b0000000001000000000000000000000000000000000000000000 : 52'b0000000000000000000000000000000000000000000000000000);
		endcase
	always @(vfdsu_ex4_expnt_rst[12:0] or ex4_frac[54:1] or vfdsu_ex4_denorm_to_tiny_frac)
		case (vfdsu_ex4_expnt_rst[12:0])
			13'h0001: ex4_bfloat_denorm_frac[51:0] = {ex4_frac[52:1]};
			13'h0000: ex4_bfloat_denorm_frac[51:0] = {ex4_frac[53:2]};
			13'h1fff: ex4_bfloat_denorm_frac[51:0] = {ex4_frac[54:3]};
			13'h1ffe: ex4_bfloat_denorm_frac[51:0] = {1'b0, ex4_frac[54:4]};
			13'h1ffd: ex4_bfloat_denorm_frac[51:0] = {2'b00, ex4_frac[54:5]};
			13'h1ffc: ex4_bfloat_denorm_frac[51:0] = {3'b000, ex4_frac[54:6]};
			13'h1ffb: ex4_bfloat_denorm_frac[51:0] = {4'b0000, ex4_frac[54:7]};
			13'h1ffa: ex4_bfloat_denorm_frac[51:0] = {5'b00000, ex4_frac[54:8]};
			default: ex4_bfloat_denorm_frac[51:0] = (vfdsu_ex4_denorm_to_tiny_frac ? 52'b0000001000000000000000000000000000000000000000000000 : 52'b0000000000000000000000000000000000000000000000000000);
		endcase
	assign ex4_denorm_potnt_norm = (vfdsu_ex4_potnt_norm[1] && ex4_frac[53]) || (vfdsu_ex4_potnt_norm[0] && ex4_frac[54]);
	assign ex4_rslt_denorm = (!vfdsu_ex4_result_qnan && !vfdsu_ex4_result_zero) && (vfdsu_ex4_rslt_denorm && !ex4_denorm_potnt_norm);
	assign ex4_denorm_result[63:0] = (vfdsu_ex4_double ? {vfdsu_ex4_result_sign, 11'h000, ex4_denorm_frac[51:0]} : (vfdsu_ex4_single ? {32'hffffffff, vfdsu_ex4_result_sign, 8'h00, ex4_single_denorm_frac[51:29]} : (vfdsu_ex4_half ? {48'hffffffffffff, vfdsu_ex4_result_sign, 5'h00, ex4_half_denorm_frac[51:42]} : {48'hffffffffffff, vfdsu_ex4_result_sign, 8'h00, ex4_bfloat_denorm_frac[51:45]})));
	assign ex4_half_lfn[63:0] = {48'hffffffffffff, vfdsu_ex4_result_sign, 5'h1e, {10 {1'b1}}};
	assign ex4_half_rst_qnan[63:0] = {48'hffffffffffff, vfdsu_ex4_qnan_sign, 6'h3f, vfdsu_ex4_qnan_f[8:0]};
	assign ex4_half_rst_inf[63:0] = {48'hffffffffffff, vfdsu_ex4_result_sign, 15'h7c00};
	assign ex4_half_rst_norm[63:0] = {48'hffffffffffff, vfdsu_ex4_result_sign, ex4_expnt_rst[4:0], ex4_frac_52[51:42]};
	assign ex4_half_rst0[63:0] = {48'hffffffffffff, vfdsu_ex4_result_sign, 15'h0000};
	assign ex4_bfloat_lfn[63:0] = {48'hffffffffffff, vfdsu_ex4_result_sign, 8'hfe, {7 {1'b1}}};
	assign ex4_bfloat_rst_qnan[63:0] = {48'hffffffffffff, vfdsu_ex4_qnan_sign, 9'h1ff, vfdsu_ex4_qnan_f[5:0]};
	assign ex4_bfloat_rst_inf[63:0] = {48'hffffffffffff, vfdsu_ex4_result_sign, 15'h7f80};
	assign ex4_bfloat_rst_norm[63:0] = {48'hffffffffffff, vfdsu_ex4_result_sign, ex4_expnt_rst[7:0], ex4_frac_52[51:45]};
	assign ex4_bfloat_rst0[63:0] = {48'hffffffffffff, vfdsu_ex4_result_sign, 15'h0000};
	assign ex4_rst_nor = vfdsu_ex4_result_nor;
	assign ex4_of_plus = (vfdsu_ex4_potnt_of && |ex4_frac[54:53]) && ex4_rst_nor;
	assign ex4_uf_plus = (vfdsu_ex4_potnt_uf && ~|ex4_frac[54:53]) && ex4_rst_nor;
	assign ex4_result_lfn = (ex4_of_plus && vfdsu_ex4_of_rst_lfn) || vfdsu_ex4_result_lfn;
	assign ex4_result_inf = (ex4_of_plus && !vfdsu_ex4_of_rst_lfn) || vfdsu_ex4_result_inf;
	assign ex4_doub_lfn[63:0] = {vfdsu_ex4_result_sign, 11'h7fe, {52 {1'b1}}};
	assign ex4_sing_lfn[63:0] = {32'hffffffff, vfdsu_ex4_result_sign, 8'hfe, {23 {1'b1}}};
	assign ex4_doub_rst0[63:0] = {vfdsu_ex4_result_sign, 63'b000000000000000000000000000000000000000000000000000000000000000};
	assign ex4_sing_rst0[63:0] = {32'hffffffff, vfdsu_ex4_result_sign, 31'b0000000000000000000000000000000};
	assign ex4_doub_rst_qnan[63:0] = {vfdsu_ex4_qnan_sign, 12'hfff, vfdsu_ex4_qnan_f[50:0]};
	assign ex4_sing_rst_qnan[63:0] = {32'hffffffff, vfdsu_ex4_qnan_sign, 9'h1ff, vfdsu_ex4_qnan_f[21:0]};
	assign ex4_doub_rst_inf[63:0] = {vfdsu_ex4_result_sign, 63'h7ff0000000000000};
	assign ex4_sing_rst_inf[63:0] = {32'hffffffff, vfdsu_ex4_result_sign, 31'h7f800000};
	always @(ex4_frac[54:0])
		casez (ex4_frac[54:53])
			2'b00: ex4_frac_52[51:0] = ex4_frac[51:0];
			2'b01: ex4_frac_52[51:0] = ex4_frac[52:1];
			2'b1z: ex4_frac_52[51:0] = ex4_frac[53:2];
			default: ex4_frac_52[51:0] = 52'b0000000000000000000000000000000000000000000000000000;
		endcase
	assign ex4_doub_rst_norm[63:0] = {vfdsu_ex4_result_sign, ex4_expnt_rst[10:0], ex4_frac_52[51:0]};
	assign ex4_sing_rst_norm[63:0] = {32'hffffffff, vfdsu_ex4_result_sign, ex4_expnt_rst[7:0], ex4_frac_52[51:29]};
	assign ex4_rst_lfn[63:0] = (vfdsu_ex4_double ? ex4_doub_lfn[63:0] : (vfdsu_ex4_single ? ex4_sing_lfn[63:0] : (vfdsu_ex4_half ? ex4_half_lfn[63:0] : ex4_bfloat_lfn[63:0])));
	assign ex4_rst0[63:0] = (vfdsu_ex4_double ? ex4_doub_rst0[63:0] : (vfdsu_ex4_single ? ex4_sing_rst0[63:0] : (vfdsu_ex4_half ? ex4_half_rst0[63:0] : ex4_bfloat_rst0[63:0])));
	assign ex4_rst_qnan[63:0] = (vfdsu_ex4_double ? ex4_doub_rst_qnan[63:0] : (vfdsu_ex4_single ? ex4_sing_rst_qnan[63:0] : (vfdsu_ex4_half ? ex4_half_rst_qnan[63:0] : ex4_bfloat_rst_qnan[63:0])));
	assign ex4_rst_norm[63:0] = (vfdsu_ex4_double ? ex4_doub_rst_norm[63:0] : (vfdsu_ex4_single ? ex4_sing_rst_norm[63:0] : (vfdsu_ex4_half ? ex4_half_rst_norm[63:0] : ex4_bfloat_rst_norm[63:0])));
	assign ex4_rst_inf[63:0] = (vfdsu_ex4_double ? ex4_doub_rst_inf[63:0] : (vfdsu_ex4_single ? ex4_sing_rst_inf[63:0] : (vfdsu_ex4_half ? ex4_half_rst_inf[63:0] : ex4_bfloat_rst_inf[63:0])));
	assign ex4_cor_uf = ((vfdsu_ex4_uf || ex4_denorm_potnt_norm) || ex4_uf_plus) && vfdsu_ex4_nx;
	assign ex4_cor_nx = (vfdsu_ex4_nx || vfdsu_ex4_of) || ex4_of_plus;
	assign ex4_out_expt[4:0] = {vfdsu_ex4_nv, vfdsu_ex4_dz, vfdsu_ex4_of | ex4_of_plus, ex4_cor_uf, ex4_cor_nx};
	assign ex4_final_rst_norm = (((!vfdsu_ex4_result_qnan && !ex4_result_inf) && !ex4_result_lfn) && !vfdsu_ex4_result_zero) && !ex4_rslt_denorm;
	always @(ex4_rst_norm[63:0] or ex4_result_lfn or vfdsu_ex4_result_qnan or ex4_rst_qnan[63:0] or ex4_rst0[63:0] or ex4_rslt_denorm or ex4_denorm_result[63:0] or ex4_result_inf or ex4_final_rst_norm or ex4_rst_lfn[63:0] or vfdsu_ex4_result_zero or ex4_rst_inf[63:0])
		case ({ex4_rslt_denorm, vfdsu_ex4_result_qnan, ex4_result_inf, ex4_result_lfn, vfdsu_ex4_result_zero, ex4_final_rst_norm})
			6'b100000: ex4_out_result[63:0] = ex4_denorm_result[63:0];
			6'b010000: ex4_out_result[63:0] = ex4_rst_qnan[63:0];
			6'b001000: ex4_out_result[63:0] = ex4_rst_inf[63:0];
			6'b000100: ex4_out_result[63:0] = ex4_rst_lfn[63:0];
			6'b000010: ex4_out_result[63:0] = ex4_rst0[63:0];
			6'b000001: ex4_out_result[63:0] = ex4_rst_norm[63:0];
			default: ex4_out_result[63:0] = 64'b0000000000000000000000000000000000000000000000000000000000000000;
		endcase
endmodule
module ct_vfdsu_prepare (
	cp0_vfpu_icg_en,
	cp0_yy_clk_en,
	cpurst_b,
	ex1_div,
	ex1_divisor,
	ex1_double,
	ex1_pipedown,
	ex1_remainder,
	ex1_scalar,
	ex1_single,
	ex1_half,
	ex1_bfloat,
	ex1_sqrt,
	ex1_src0,
	ex1_src1,
	ex1_static_rm,
	forever_cpuclk,
	pad_yy_icg_scan_en,
	vfdsu_ex2_div,
	vfdsu_ex2_double,
	vfdsu_ex2_dz,
	vfdsu_ex2_expnt_add0,
	vfdsu_ex2_expnt_add1,
	vfdsu_ex2_nv,
	vfdsu_ex2_of_rm_lfn,
	vfdsu_ex2_op0_norm,
	vfdsu_ex2_op1_norm,
	vfdsu_ex2_qnan_f,
	vfdsu_ex2_qnan_sign,
	vfdsu_ex2_result_inf,
	vfdsu_ex2_result_qnan,
	vfdsu_ex2_result_sign,
	vfdsu_ex2_result_zero,
	vfdsu_ex2_rm,
	vfdsu_ex2_single,
	vfdsu_ex2_half,
	vfdsu_ex2_bfloat,
	vfdsu_ex2_sqrt,
	vfdsu_ex2_srt_skip,
	vfpu_yy_xx_dqnan,
	vfpu_yy_xx_rm
);
	input wire cp0_vfpu_icg_en;
	input wire cp0_yy_clk_en;
	input wire cpurst_b;
	input wire ex1_div;
	input wire ex1_double;
	input wire ex1_pipedown;
	input wire ex1_scalar;
	input wire ex1_single;
	input wire ex1_half;
	input wire ex1_bfloat;
	input wire ex1_sqrt;
	input wire [63:0] ex1_src0;
	input wire [63:0] ex1_src1;
	input wire [2:0] ex1_static_rm;
	input wire forever_cpuclk;
	input wire pad_yy_icg_scan_en;
	input wire vfpu_yy_xx_dqnan;
	input wire [2:0] vfpu_yy_xx_rm;
	output wire [52:0] ex1_divisor;
	output wire [59:0] ex1_remainder;
	output reg vfdsu_ex2_div;
	output reg vfdsu_ex2_double;
	output reg vfdsu_ex2_dz;
	output reg [12:0] vfdsu_ex2_expnt_add0;
	output reg [12:0] vfdsu_ex2_expnt_add1;
	output reg vfdsu_ex2_nv;
	output reg vfdsu_ex2_of_rm_lfn;
	output reg vfdsu_ex2_op0_norm;
	output reg vfdsu_ex2_op1_norm;
	output reg [51:0] vfdsu_ex2_qnan_f;
	output reg vfdsu_ex2_qnan_sign;
	output reg vfdsu_ex2_result_inf;
	output reg vfdsu_ex2_result_qnan;
	output reg vfdsu_ex2_result_sign;
	output reg vfdsu_ex2_result_zero;
	output reg [2:0] vfdsu_ex2_rm;
	output reg vfdsu_ex2_single;
	output reg vfdsu_ex2_half;
	output reg vfdsu_ex2_bfloat;
	output reg vfdsu_ex2_sqrt;
	output reg vfdsu_ex2_srt_skip;
	reg [12:0] ex1_expnt_adder_op1;
	reg ex1_of_result_lfn;
	reg [51:0] ex1_qnan_f;
	reg ex1_qnan_sign;
	wire div_sign;
	wire ex1_div_dz;
	wire [52:0] ex1_div_noid_nor_srt_op0;
	wire [52:0] ex1_div_noid_nor_srt_op1;
	wire [52:0] ex1_div_nor_srt_op0;
	wire [52:0] ex1_div_nor_srt_op1;
	wire ex1_div_nv;
	wire [12:0] ex1_div_op0_expnt;
	wire [12:0] ex1_div_op1_expnt;
	wire ex1_div_rst_inf;
	wire ex1_div_rst_qnan;
	wire ex1_div_rst_zero;
	wire [52:0] ex1_div_srt_op0;
	wire [52:0] ex1_div_srt_op1;
	wire ex1_doub_expnt0_max;
	wire ex1_doub_expnt0_zero;
	wire ex1_doub_expnt1_max;
	wire ex1_doub_expnt1_zero;
	wire ex1_doub_frac0_all0;
	wire ex1_doub_frac1_all0;
	wire ex1_dz;
	wire ex1_expnt0_max;
	wire ex1_expnt0_zero;
	wire ex1_expnt1_max;
	wire ex1_expnt1_zero;
	wire [12:0] ex1_expnt_adder_op0;
	wire ex1_frac0_all0;
	wire ex1_frac0_msb;
	wire ex1_frac1_all0;
	wire ex1_frac1_msb;
	wire ex1_half_expnt0_max;
	wire ex1_half_expnt0_zero;
	wire ex1_half_expnt1_max;
	wire ex1_half_expnt1_zero;
	wire ex1_half_frac0_all0;
	wire ex1_half_frac1_all0;
	wire ex1_bfloat_expnt0_max;
	wire ex1_bfloat_expnt1_max;
	wire ex1_bfloat_expnt0_zero;
	wire ex1_bfloat_expnt1_zero;
	wire ex1_bfloat_frac0_all0;
	wire ex1_bfloat_frac1_all0;
	wire ex1_nv;
	wire ex1_op0_cnan;
	wire [51:0] ex1_op0_f;
	wire ex1_op0_id;
	wire ex1_op0_id_nor;
	wire ex1_op0_inf;
	wire ex1_op0_is_qnan;
	wire ex1_op0_is_snan;
	wire ex1_op0_norm;
	wire ex1_op0_qnan;
	wire ex1_op0_sign;
	wire ex1_op0_snan;
	wire ex1_op0_tt_zero;
	wire ex1_op0_zero;
	wire ex1_op1_cnan;
	wire [51:0] ex1_op1_f;
	wire ex1_op1_id;
	wire ex1_op1_id_nor;
	wire ex1_op1_inf;
	wire ex1_op1_is_qnan;
	wire ex1_op1_is_snan;
	wire ex1_op1_norm;
	wire ex1_op1_qnan;
	wire ex1_op1_sign;
	wire ex1_op1_snan;
	wire ex1_op1_tt_zero;
	wire ex1_op1_zero;
	wire [63:0] ex1_oper0;
	wire [51:0] ex1_oper0_frac;
	wire ex1_oper0_high_all1;
	wire [12:0] ex1_oper0_id_expnt;
	wire [51:0] ex1_oper0_id_frac;
	wire [63:0] ex1_oper1;
	wire [51:0] ex1_oper1_frac;
	wire ex1_oper1_high_all1;
	wire [12:0] ex1_oper1_id_expnt;
	wire [51:0] ex1_oper1_id_frac;
	wire ex1_pipe_clk;
	wire ex1_pipe_clk_en;
	wire ex1_result_inf;
	wire ex1_result_qnan;
	wire ex1_result_sign;
	wire ex1_result_zero;
	wire [2:0] ex1_rm;
	wire ex1_rst_default_qnan;
	wire ex1_sing_expnt0_max;
	wire ex1_sing_expnt0_zero;
	wire ex1_sing_expnt1_max;
	wire ex1_sing_expnt1_zero;
	wire ex1_sing_frac0_all0;
	wire ex1_sing_frac1_all0;
	wire ex1_sqrt_expnt_odd;
	wire ex1_sqrt_expnt_result_odd;
	wire ex1_sqrt_nv;
	wire [12:0] ex1_sqrt_op1_expnt;
	wire ex1_sqrt_rst_inf;
	wire ex1_sqrt_rst_qnan;
	wire ex1_sqrt_rst_zero;
	wire [52:0] ex1_sqrt_srt_op0;
	wire ex1_srt_skip;
	wire [59:0] sqrt_remainder;
	wire sqrt_sign;
	assign ex1_oper0[63:0] = ex1_src0[63:0];
	assign ex1_oper1[63:0] = ex1_src1[63:0];
	assign ex1_op0_sign = (ex1_double ? ex1_oper0[63] : (ex1_single ? ex1_oper0[31] : (ex1_half ? ex1_oper0[15] : ex1_oper0[15])));
	assign ex1_op1_sign = (ex1_double ? ex1_oper1[63] : (ex1_single ? ex1_oper1[31] : (ex1_half ? ex1_oper1[15] : ex1_oper1[15])));
	assign div_sign = ex1_op0_sign ^ ex1_op1_sign;
	assign sqrt_sign = ex1_op0_sign;
	assign ex1_result_sign = (ex1_div ? div_sign : sqrt_sign);
	assign ex1_doub_expnt0_max = &ex1_oper0[62:52];
	assign ex1_sing_expnt0_max = &ex1_oper0[30:23];
	assign ex1_doub_expnt1_max = &ex1_oper1[62:52];
	assign ex1_sing_expnt1_max = &ex1_oper1[30:23];
	assign ex1_half_expnt0_max = &ex1_oper0[14:10];
	assign ex1_half_expnt1_max = &ex1_oper1[14:10];
	assign ex1_bfloat_expnt0_max = &ex1_oper0[14:7];
	assign ex1_bfloat_expnt1_max = &ex1_oper1[14:7];
	assign ex1_expnt0_max = (ex1_double ? ex1_doub_expnt0_max : (ex1_single ? ex1_sing_expnt0_max : (ex1_half ? ex1_half_expnt0_max : ex1_bfloat_expnt0_max)));
	assign ex1_expnt1_max = (ex1_double ? ex1_doub_expnt1_max : (ex1_single ? ex1_sing_expnt1_max : (ex1_half ? ex1_half_expnt1_max : ex1_bfloat_expnt1_max)));
	assign ex1_doub_expnt0_zero = ~|ex1_oper0[62:52];
	assign ex1_sing_expnt0_zero = ~|ex1_oper0[30:23];
	assign ex1_doub_expnt1_zero = ~|ex1_oper1[62:52];
	assign ex1_sing_expnt1_zero = ~|ex1_oper1[30:23];
	assign ex1_half_expnt0_zero = ~|ex1_oper0[14:10];
	assign ex1_half_expnt1_zero = ~|ex1_oper1[14:10];
	assign ex1_bfloat_expnt0_zero = ~|ex1_oper0[14:7];
	assign ex1_bfloat_expnt1_zero = ~|ex1_oper1[14:7];
	assign ex1_expnt0_zero = (ex1_double ? ex1_doub_expnt0_zero : (ex1_single ? ex1_sing_expnt0_zero : (ex1_half ? ex1_half_expnt0_zero : ex1_bfloat_expnt0_zero)));
	assign ex1_expnt1_zero = (ex1_double ? ex1_doub_expnt1_zero : (ex1_single ? ex1_sing_expnt1_zero : (ex1_half ? ex1_half_expnt1_zero : ex1_bfloat_expnt1_zero)));
	assign ex1_doub_frac0_all0 = ~|ex1_oper0[51:0];
	assign ex1_sing_frac0_all0 = ~|ex1_oper0[22:0];
	assign ex1_doub_frac1_all0 = ~|ex1_oper1[51:0];
	assign ex1_sing_frac1_all0 = ~|ex1_oper1[22:0];
	assign ex1_half_frac0_all0 = ~|ex1_oper0[9:0];
	assign ex1_half_frac1_all0 = ~|ex1_oper1[9:0];
	assign ex1_bfloat_frac0_all0 = ~|ex1_oper0[6:0];
	assign ex1_bfloat_frac1_all0 = ~|ex1_oper1[6:0];
	assign ex1_frac0_all0 = (ex1_double ? ex1_doub_frac0_all0 : (ex1_single ? ex1_sing_frac0_all0 : (ex1_half ? ex1_half_frac0_all0 : ex1_bfloat_frac0_all0)));
	assign ex1_frac1_all0 = (ex1_double ? ex1_doub_frac1_all0 : (ex1_single ? ex1_sing_frac1_all0 : (ex1_half ? ex1_half_frac1_all0 : ex1_bfloat_frac1_all0)));
	assign ex1_frac0_msb = (ex1_double ? ex1_oper0[51] : (ex1_single ? ex1_oper0[22] : (ex1_half ? ex1_oper0[9] : ex1_oper0[6])));
	assign ex1_frac1_msb = (ex1_double ? ex1_oper1[51] : (ex1_single ? ex1_oper1[22] : (ex1_half ? ex1_oper1[9] : ex1_oper1[6])));
	assign ex1_oper0_high_all1 = (ex1_single ? &ex1_oper0[63:32] : &ex1_oper0[63:16]);
	assign ex1_oper1_high_all1 = (ex1_single ? &ex1_oper1[63:32] : &ex1_oper1[63:16]);
	assign ex1_op0_inf = (ex1_expnt0_max && ex1_frac0_all0) && ~ex1_op0_cnan;
	assign ex1_op1_inf = (ex1_expnt1_max && ex1_frac1_all0) && ~ex1_op1_cnan;
	assign ex1_op0_zero = (ex1_expnt0_zero && ex1_frac0_all0) && ~ex1_op0_cnan;
	assign ex1_op1_zero = (ex1_expnt1_zero && ex1_frac1_all0) && ~ex1_op1_cnan;
	assign ex1_op0_id = (ex1_expnt0_zero && ~ex1_frac0_all0) && ~ex1_op0_cnan;
	assign ex1_op1_id = (ex1_expnt1_zero && ~ex1_frac1_all0) && ~ex1_op1_cnan;
	assign ex1_op0_id_nor = ex1_op0_id;
	assign ex1_op1_id_nor = ex1_op1_id;
	assign ex1_op0_cnan = (ex1_scalar && !ex1_double) && !ex1_oper0_high_all1;
	assign ex1_op1_cnan = (ex1_scalar && !ex1_double) && !ex1_oper1_high_all1;
	assign ex1_op0_snan = ((ex1_expnt0_max && ~ex1_frac0_all0) && ~ex1_frac0_msb) && ~ex1_op0_cnan;
	assign ex1_op1_snan = ((ex1_expnt1_max && ~ex1_frac1_all0) && ~ex1_frac1_msb) && ~ex1_op1_cnan;
	assign ex1_op0_qnan = (ex1_expnt0_max && ex1_frac0_msb) || ex1_op0_cnan;
	assign ex1_op1_qnan = (ex1_expnt1_max && ex1_frac1_msb) || ex1_op1_cnan;
	ct_vfdsu_ff1 x_frac0_expnt(
		.fanc_shift_num(ex1_oper0_id_frac[51:0]),
		.frac_bin_val(ex1_oper0_id_expnt[12:0]),
		.frac_num(ex1_oper0_frac[51:0])
	);
	ct_vfdsu_ff1 x_frac1_expnt(
		.fanc_shift_num(ex1_oper1_id_frac[51:0]),
		.frac_bin_val(ex1_oper1_id_expnt[12:0]),
		.frac_num(ex1_oper1_frac[51:0])
	);
	assign ex1_oper0_frac[51:0] = (ex1_double ? ex1_oper0[51:0] : (ex1_single ? {ex1_oper0[22:0], 29'b00000000000000000000000000000} : (ex1_half ? {ex1_oper0[9:0], 42'b000000000000000000000000000000000000000000} : {ex1_oper0[6:0], 45'b000000000000000000000000000000000000000000000})));
	assign ex1_oper1_frac[51:0] = (ex1_double ? ex1_oper1[51:0] : (ex1_single ? {ex1_oper1[22:0], 29'b00000000000000000000000000000} : (ex1_half ? {ex1_oper1[9:0], 42'b000000000000000000000000000000000000000000} : {ex1_oper1[6:0], 45'b000000000000000000000000000000000000000000000})));
	assign ex1_div_op0_expnt[12:0] = (ex1_double ? {2'b00, ex1_oper0[62:52]} : (ex1_single ? {5'b00000, ex1_oper0[30:23]} : (ex1_half ? {8'b00000000, ex1_oper0[14:10]} : {5'b00000, ex1_oper0[14:7]})));
	assign ex1_expnt_adder_op0[12:0] = (ex1_op0_id_nor ? ex1_oper0_id_expnt[12:0] : ex1_div_op0_expnt[12:0]);
	assign ex1_div_op1_expnt[12:0] = (ex1_double ? {2'b00, ex1_oper1[62:52]} : (ex1_single ? {5'b00000, ex1_oper1[30:23]} : (ex1_half ? {8'b00000000, ex1_oper1[14:10]} : {5'b00000, ex1_oper1[14:7]})));
	assign ex1_sqrt_op1_expnt[12:0] = (ex1_double ? {3'b000, {10 {1'b1}}} : (ex1_single ? {6'b000000, {7 {1'b1}}} : (ex1_half ? {9'b000000000, {4 {1'b1}}} : {6'b000000, {7 {1'b1}}})));
	always @(ex1_oper1_id_expnt[12:0] or ex1_div or ex1_op1_id_nor or ex1_sqrt_op1_expnt[12:0] or ex1_sqrt or ex1_div_op1_expnt[12:0])
		case ({ex1_div, ex1_sqrt})
			2'b10: ex1_expnt_adder_op1[12:0] = (ex1_op1_id_nor ? ex1_oper1_id_expnt[12:0] : ex1_div_op1_expnt[12:0]);
			2'b01: ex1_expnt_adder_op1[12:0] = ex1_sqrt_op1_expnt[12:0];
			default: ex1_expnt_adder_op1[12:0] = 13'b0000000000000;
		endcase
	assign ex1_sqrt_expnt_result_odd = ex1_expnt_adder_op0[0] ^ ex1_expnt_adder_op1[0];
	assign ex1_nv = (ex1_div && ex1_div_nv) || (ex1_sqrt && ex1_sqrt_nv);
	assign ex1_div_nv = ((ex1_op0_snan || ex1_op1_snan) || (ex1_op0_tt_zero && ex1_op1_tt_zero)) || (ex1_op0_inf && ex1_op1_inf);
	assign ex1_op0_tt_zero = ex1_op0_zero;
	assign ex1_op1_tt_zero = ex1_op1_zero;
	assign ex1_sqrt_nv = ex1_op0_snan || (ex1_op0_sign && (ex1_op0_norm || ex1_op0_inf));
	assign ex1_op0_norm = ((!ex1_expnt0_zero && !ex1_expnt0_max) && !ex1_op0_cnan) || ex1_op0_id_nor;
	assign ex1_op1_norm = ((!ex1_expnt1_zero && !ex1_expnt1_max) && !ex1_op1_cnan) || ex1_op1_id_nor;
	assign ex1_dz = ex1_div && ex1_div_dz;
	assign ex1_div_dz = ex1_op1_tt_zero && ex1_op0_norm;
	assign ex1_sqrt_expnt_odd = ex1_sqrt_expnt_result_odd;
	assign ex1_result_zero = (ex1_div_rst_zero && ex1_div) || (ex1_sqrt_rst_zero && ex1_sqrt);
	assign ex1_div_rst_zero = (ex1_op0_tt_zero && ex1_op1_norm) || ((!ex1_expnt0_max && !ex1_op0_cnan) && ex1_op1_inf);
	assign ex1_sqrt_rst_zero = ex1_op0_tt_zero;
	assign ex1_result_qnan = ((ex1_div_rst_qnan && ex1_div) || (ex1_sqrt_rst_qnan && ex1_sqrt)) || ex1_nv;
	assign ex1_div_rst_qnan = ex1_op0_qnan || ex1_op1_qnan;
	assign ex1_sqrt_rst_qnan = ex1_op0_qnan;
	assign ex1_rst_default_qnan = (((ex1_div && ex1_op0_zero) && ex1_op1_zero) || ((ex1_div && ex1_op0_inf) && ex1_op1_inf)) || ((ex1_sqrt && ex1_op0_sign) && (ex1_op0_norm || ex1_op0_inf));
	assign ex1_result_inf = ((ex1_div_rst_inf && ex1_div) || (ex1_sqrt_rst_inf && ex1_sqrt)) || ex1_dz;
	assign ex1_div_rst_inf = (ex1_op0_inf && !ex1_expnt1_max) && !ex1_op1_cnan;
	assign ex1_sqrt_rst_inf = ex1_op0_inf && !ex1_op0_sign;
	assign ex1_rm[2:0] = ((ex1_static_rm[2:0] == 3'b111) || !ex1_scalar ? vfpu_yy_xx_rm[2:0] : ex1_static_rm[2:0]);
	always @(ex1_rm[2:0] or ex1_result_sign)
		case (ex1_rm[2:0])
			3'b000: ex1_of_result_lfn = 1'b0;
			3'b001: ex1_of_result_lfn = 1'b1;
			3'b010: ex1_of_result_lfn = !ex1_result_sign;
			3'b011: ex1_of_result_lfn = ex1_result_sign;
			3'b100: ex1_of_result_lfn = 1'b0;
			default: ex1_of_result_lfn = 1'b0;
		endcase
	assign ex1_remainder[59:0] = ({60 {ex1_div}} & {5'b00000, ex1_div_srt_op0[52:0], 2'b00}) | ({60 {ex1_sqrt}} & sqrt_remainder[59:0]);
	assign ex1_divisor[52:0] = ex1_div_srt_op1[52:0];
	assign ex1_div_srt_op0[52:0] = ex1_div_nor_srt_op0[52:0];
	assign ex1_div_srt_op1[52:0] = ex1_div_nor_srt_op1[52:0];
	assign ex1_div_noid_nor_srt_op0[52:0] = (ex1_double ? {1'b1, ex1_oper0[51:0]} : (ex1_single ? {1'b1, ex1_oper0[22:0], 29'b00000000000000000000000000000} : (ex1_half ? {1'b1, ex1_oper0[9:0], 42'b000000000000000000000000000000000000000000} : {1'b1, ex1_oper0[6:0], 45'b000000000000000000000000000000000000000000000})));
	assign ex1_div_noid_nor_srt_op1[52:0] = (ex1_double ? {1'b1, ex1_oper1[51:0]} : (ex1_single ? {1'b1, ex1_oper1[22:0], 29'b00000000000000000000000000000} : (ex1_half ? {1'b1, ex1_oper1[9:0], 42'b000000000000000000000000000000000000000000} : {1'b1, ex1_oper1[6:0], 45'b000000000000000000000000000000000000000000000})));
	assign ex1_div_nor_srt_op0[52:0] = (ex1_op0_id_nor ? {ex1_oper0_id_frac[51:0], 1'b0} : ex1_div_noid_nor_srt_op0[52:0]);
	assign ex1_div_nor_srt_op1[52:0] = (ex1_op1_id_nor ? {ex1_oper1_id_frac[51:0], 1'b0} : ex1_div_noid_nor_srt_op1[52:0]);
	assign sqrt_remainder[59:0] = (ex1_sqrt_expnt_odd ? {5'b00000, ex1_sqrt_srt_op0[52:0], 2'b00} : {6'b000000, ex1_sqrt_srt_op0[52:0], 1'b0});
	assign ex1_sqrt_srt_op0[52:0] = ex1_div_srt_op0[52:0];
	assign ex1_op0_is_snan = ex1_op0_snan;
	assign ex1_op1_is_snan = ex1_op1_snan && ex1_div;
	assign ex1_op0_is_qnan = ex1_op0_qnan;
	assign ex1_op1_is_qnan = ex1_op1_qnan && ex1_div;
	assign ex1_op0_f[51:0] = (ex1_op0_cnan ? 52'b0000000000000000000000000000000000000000000000000000 : ex1_oper0[51:0]);
	assign ex1_op1_f[51:0] = (ex1_op1_cnan ? 52'b0000000000000000000000000000000000000000000000000000 : ex1_oper1[51:0]);
	always @(ex1_op0_is_snan or ex1_op0_is_qnan or ex1_op0_f[51:0] or ex1_rst_default_qnan or ex1_op1_f[51:0] or vfpu_yy_xx_dqnan or ex1_op1_is_snan or ex1_op1_is_qnan)
		if (ex1_rst_default_qnan)
			ex1_qnan_f[51:0] = 52'b1000000000000000000000000000000000000000000000000000;
		else if (ex1_op0_is_snan && vfpu_yy_xx_dqnan)
			ex1_qnan_f[51:0] = ex1_op0_f[51:0];
		else if (ex1_op1_is_snan && vfpu_yy_xx_dqnan)
			ex1_qnan_f[51:0] = ex1_op1_f[51:0];
		else if (ex1_op0_is_qnan && vfpu_yy_xx_dqnan)
			ex1_qnan_f[51:0] = ex1_op0_f[51:0];
		else if (ex1_op1_is_qnan && vfpu_yy_xx_dqnan)
			ex1_qnan_f[51:0] = ex1_op1_f[51:0];
		else
			ex1_qnan_f[51:0] = 52'b1000000000000000000000000000000000000000000000000000;
	always @(ex1_op0_is_snan or ex1_op0_cnan or ex1_op0_is_qnan or ex1_op1_sign or ex1_op0_sign or ex1_rst_default_qnan or vfpu_yy_xx_dqnan or ex1_op1_cnan or ex1_op1_is_snan or ex1_op1_is_qnan)
		if (ex1_rst_default_qnan)
			ex1_qnan_sign = 1'b0;
		else if (ex1_op0_is_snan && vfpu_yy_xx_dqnan)
			ex1_qnan_sign = ex1_op0_sign;
		else if (ex1_op1_is_snan && vfpu_yy_xx_dqnan)
			ex1_qnan_sign = ex1_op1_sign;
		else if (ex1_op0_is_qnan && vfpu_yy_xx_dqnan)
			ex1_qnan_sign = ex1_op0_sign && !ex1_op0_cnan;
		else if (ex1_op1_is_qnan && vfpu_yy_xx_dqnan)
			ex1_qnan_sign = ex1_op1_sign && !ex1_op1_cnan;
		else
			ex1_qnan_sign = 1'b0;
	assign ex1_srt_skip = (ex1_result_zero || ex1_result_qnan) || ex1_result_inf;
	gated_clk_cell x_ex1_pipe_clk(
		.clk_in(forever_cpuclk),
		.clk_out(ex1_pipe_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(ex1_pipe_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	assign ex1_pipe_clk_en = ex1_pipedown;
	always @(posedge ex1_pipe_clk or negedge cpurst_b)
		if (!cpurst_b) begin
			vfdsu_ex2_result_zero <= 1'b0;
			vfdsu_ex2_result_qnan <= 1'b0;
			vfdsu_ex2_result_inf <= 1'b0;
			vfdsu_ex2_result_sign <= 1'b0;
			vfdsu_ex2_op0_norm <= 1'b0;
			vfdsu_ex2_op1_norm <= 1'b0;
			vfdsu_ex2_expnt_add0[12:0] <= 13'b0000000000000;
			vfdsu_ex2_expnt_add1[12:0] <= 13'b0000000000000;
			vfdsu_ex2_nv <= 1'b0;
			vfdsu_ex2_dz <= 1'b0;
			vfdsu_ex2_srt_skip <= 1'b0;
			vfdsu_ex2_of_rm_lfn <= 1'b0;
			vfdsu_ex2_qnan_sign <= 1'b0;
			vfdsu_ex2_qnan_f[51:0] <= 52'b0000000000000000000000000000000000000000000000000000;
			vfdsu_ex2_rm[2:0] <= 3'b000;
			vfdsu_ex2_div <= 1'b0;
			vfdsu_ex2_sqrt <= 1'b0;
			vfdsu_ex2_double <= 1'b0;
			vfdsu_ex2_single <= 1'b0;
			vfdsu_ex2_half <= 1'b0;
			vfdsu_ex2_bfloat <= 1'b0;
		end
		else if (ex1_pipedown) begin
			vfdsu_ex2_result_zero <= ex1_result_zero;
			vfdsu_ex2_result_qnan <= ex1_result_qnan;
			vfdsu_ex2_result_inf <= ex1_result_inf;
			vfdsu_ex2_result_sign <= ex1_result_sign;
			vfdsu_ex2_op0_norm <= ex1_op0_norm;
			vfdsu_ex2_op1_norm <= ex1_op1_norm;
			vfdsu_ex2_expnt_add0[12:0] <= ex1_expnt_adder_op0[12:0];
			vfdsu_ex2_expnt_add1[12:0] <= ex1_expnt_adder_op1[12:0];
			vfdsu_ex2_nv <= ex1_nv;
			vfdsu_ex2_dz <= ex1_dz;
			vfdsu_ex2_srt_skip <= ex1_srt_skip;
			vfdsu_ex2_of_rm_lfn <= ex1_of_result_lfn;
			vfdsu_ex2_qnan_sign <= ex1_qnan_sign;
			vfdsu_ex2_qnan_f[51:0] <= ex1_qnan_f[51:0];
			vfdsu_ex2_rm[2:0] <= ex1_rm[2:0];
			vfdsu_ex2_div <= ex1_div;
			vfdsu_ex2_sqrt <= ex1_sqrt;
			vfdsu_ex2_double <= ex1_double;
			vfdsu_ex2_single <= ex1_single;
			vfdsu_ex2_half <= ex1_half;
			vfdsu_ex2_bfloat <= ex1_bfloat;
		end
		else begin
			vfdsu_ex2_result_zero <= vfdsu_ex2_result_zero;
			vfdsu_ex2_result_qnan <= vfdsu_ex2_result_qnan;
			vfdsu_ex2_result_inf <= vfdsu_ex2_result_inf;
			vfdsu_ex2_result_sign <= vfdsu_ex2_result_sign;
			vfdsu_ex2_op0_norm <= vfdsu_ex2_op0_norm;
			vfdsu_ex2_op1_norm <= vfdsu_ex2_op1_norm;
			vfdsu_ex2_expnt_add0[12:0] <= vfdsu_ex2_expnt_add0[12:0];
			vfdsu_ex2_expnt_add1[12:0] <= vfdsu_ex2_expnt_add1[12:0];
			vfdsu_ex2_nv <= vfdsu_ex2_nv;
			vfdsu_ex2_dz <= vfdsu_ex2_dz;
			vfdsu_ex2_srt_skip <= vfdsu_ex2_srt_skip;
			vfdsu_ex2_of_rm_lfn <= vfdsu_ex2_of_rm_lfn;
			vfdsu_ex2_qnan_sign <= vfdsu_ex2_qnan_sign;
			vfdsu_ex2_qnan_f[51:0] <= vfdsu_ex2_qnan_f[51:0];
			vfdsu_ex2_rm[2:0] <= vfdsu_ex2_rm[2:0];
			vfdsu_ex2_div <= vfdsu_ex2_div;
			vfdsu_ex2_sqrt <= vfdsu_ex2_sqrt;
			vfdsu_ex2_double <= vfdsu_ex2_double;
			vfdsu_ex2_single <= vfdsu_ex2_single;
			vfdsu_ex2_half <= vfdsu_ex2_half;
			vfdsu_ex2_bfloat <= vfdsu_ex2_bfloat;
		end
endmodule
module ct_vfdsu_round (
	cp0_vfpu_icg_en,
	cp0_yy_clk_en,
	cpurst_b,
	ex3_pipedown,
	forever_cpuclk,
	pad_yy_icg_scan_en,
	total_qt_rt_58,
	vfdsu_ex2_of_rm_lfn,
	vfdsu_ex3_doub_expnt_rst,
	vfdsu_ex3_double,
	vfdsu_ex3_dz,
	vfdsu_ex3_half_expnt_rst,
	vfdsu_ex3_bfloat_expnt_rst,
	vfdsu_ex3_id_srt_skip,
	vfdsu_ex3_nv,
	vfdsu_ex3_of,
	vfdsu_ex3_potnt_of,
	vfdsu_ex3_potnt_uf,
	vfdsu_ex3_qnan_f,
	vfdsu_ex3_qnan_sign,
	vfdsu_ex3_rem_sign,
	vfdsu_ex3_rem_zero,
	vfdsu_ex3_result_denorm_round_add_num,
	vfdsu_ex3_result_inf,
	vfdsu_ex3_result_lfn,
	vfdsu_ex3_result_qnan,
	vfdsu_ex3_result_sign,
	vfdsu_ex3_result_zero,
	vfdsu_ex3_rm,
	vfdsu_ex3_rslt_denorm,
	vfdsu_ex3_sing_expnt_rst,
	vfdsu_ex3_single,
	vfdsu_ex3_half,
	vfdsu_ex3_bfloat,
	vfdsu_ex3_uf,
	vfdsu_ex4_denorm_to_tiny_frac,
	vfdsu_ex4_double,
	vfdsu_ex4_dz,
	vfdsu_ex4_expnt_rst,
	vfdsu_ex4_frac,
	vfdsu_ex4_nv,
	vfdsu_ex4_nx,
	vfdsu_ex4_of,
	vfdsu_ex4_of_rst_lfn,
	vfdsu_ex4_potnt_norm,
	vfdsu_ex4_potnt_of,
	vfdsu_ex4_potnt_uf,
	vfdsu_ex4_qnan_f,
	vfdsu_ex4_qnan_sign,
	vfdsu_ex4_result_inf,
	vfdsu_ex4_result_lfn,
	vfdsu_ex4_result_nor,
	vfdsu_ex4_result_qnan,
	vfdsu_ex4_result_sign,
	vfdsu_ex4_result_zero,
	vfdsu_ex4_rslt_denorm,
	vfdsu_ex4_single,
	vfdsu_ex4_half,
	vfdsu_ex4_bfloat,
	vfdsu_ex4_uf
);
	input wire cp0_vfpu_icg_en;
	input wire cp0_yy_clk_en;
	input wire cpurst_b;
	input wire ex3_pipedown;
	input wire forever_cpuclk;
	input wire pad_yy_icg_scan_en;
	input wire [57:0] total_qt_rt_58;
	input wire vfdsu_ex2_of_rm_lfn;
	input wire [12:0] vfdsu_ex3_doub_expnt_rst;
	input wire vfdsu_ex3_double;
	input wire vfdsu_ex3_dz;
	input wire [12:0] vfdsu_ex3_half_expnt_rst;
	input wire [12:0] vfdsu_ex3_bfloat_expnt_rst;
	input wire vfdsu_ex3_id_srt_skip;
	input wire vfdsu_ex3_nv;
	input wire vfdsu_ex3_of;
	input wire vfdsu_ex3_potnt_of;
	input wire vfdsu_ex3_potnt_uf;
	input wire [51:0] vfdsu_ex3_qnan_f;
	input wire vfdsu_ex3_qnan_sign;
	input wire vfdsu_ex3_rem_sign;
	input wire vfdsu_ex3_rem_zero;
	input wire [52:0] vfdsu_ex3_result_denorm_round_add_num;
	input wire vfdsu_ex3_result_inf;
	input wire vfdsu_ex3_result_lfn;
	input wire vfdsu_ex3_result_qnan;
	input wire vfdsu_ex3_result_sign;
	input wire vfdsu_ex3_result_zero;
	input wire [2:0] vfdsu_ex3_rm;
	input wire vfdsu_ex3_rslt_denorm;
	input wire [8:0] vfdsu_ex3_sing_expnt_rst;
	input wire vfdsu_ex3_single;
	input wire vfdsu_ex3_half;
	input wire vfdsu_ex3_bfloat;
	input wire vfdsu_ex3_uf;
	output reg vfdsu_ex4_denorm_to_tiny_frac;
	output reg vfdsu_ex4_double;
	output reg vfdsu_ex4_dz;
	output reg [12:0] vfdsu_ex4_expnt_rst;
	output reg [54:0] vfdsu_ex4_frac;
	output reg vfdsu_ex4_nv;
	output reg vfdsu_ex4_nx;
	output reg vfdsu_ex4_of;
	output reg vfdsu_ex4_of_rst_lfn;
	output reg [1:0] vfdsu_ex4_potnt_norm;
	output reg vfdsu_ex4_potnt_of;
	output reg vfdsu_ex4_potnt_uf;
	output reg [51:0] vfdsu_ex4_qnan_f;
	output reg vfdsu_ex4_qnan_sign;
	output reg vfdsu_ex4_result_inf;
	output reg vfdsu_ex4_result_lfn;
	output reg vfdsu_ex4_result_nor;
	output reg vfdsu_ex4_result_qnan;
	output reg vfdsu_ex4_result_sign;
	output reg vfdsu_ex4_result_zero;
	output reg vfdsu_ex4_rslt_denorm;
	output reg vfdsu_ex4_single;
	output reg vfdsu_ex4_half;
	output reg vfdsu_ex4_bfloat;
	output reg vfdsu_ex4_uf;
	reg denorm_to_tiny_frac;
	reg double_denorm_lst_frac;
	reg [54:0] frac_add1_op1;
	reg frac_add_1;
	reg frac_orig;
	reg [54:0] frac_sub1_op1;
	reg frac_sub_1;
	reg half_denorm_lst_frac;
	reg bfloat_denorm_lst_frac;
	reg [56:0] qt_result_double_denorm_for_round;
	reg [13:0] qt_result_half_denorm_for_round;
	reg [10:0] qt_result_bfloat_denorm_for_round;
	reg [27:0] qt_result_single_denorm_for_round;
	reg single_denorm_lst_frac;
	wire ex3_denorm_eq;
	wire ex3_denorm_gr;
	wire ex3_denorm_lst_frac;
	wire ex3_denorm_nx;
	wire ex3_denorm_plus;
	wire ex3_denorm_potnt_norm;
	wire ex3_denorm_zero;
	wire ex3_doub_denorm_plus;
	wire ex3_doub_denorm_potnt_norm;
	wire ex3_doub_eq;
	wire ex3_doub_gr;
	wire ex3_doub_rst_eq_1;
	wire ex3_doub_zero;
	wire ex3_double_denorm_eq;
	wire ex3_double_denorm_gr;
	wire ex3_double_denorm_zero;
	wire ex3_double_low_not_zero;
	wire [12:0] ex3_expnt_adjst;
	wire [12:0] ex3_expnt_adjust_result;
	wire ex3_half_denorm_eq;
	wire ex3_half_denorm_gr;
	wire ex3_half_denorm_plus;
	wire ex3_half_denorm_potnt_norm;
	wire ex3_half_denorm_zero;
	wire ex3_half_eq;
	wire ex3_half_gr;
	wire ex3_half_low_not_zero;
	wire ex3_half_rst_eq_1;
	wire ex3_half_zero;
	wire ex3_bfloat_denorm_eq;
	wire ex3_bfloat_denorm_gr;
	wire ex3_bfloat_denorm_plus;
	wire ex3_bfloat_denorm_potnt_norm;
	wire ex3_bfloat_denorm_zero;
	wire ex3_bfloat_eq;
	wire ex3_bfloat_gr;
	wire ex3_bfloat_low_not_zero;
	wire ex3_bfloat_rst_eq_1;
	wire ex3_bfloat_zero;
	wire ex3_nx;
	wire ex3_pipe_clk;
	wire ex3_pipe_clk_en;
	wire [1:0] ex3_potnt_norm;
	wire ex3_qt_doub_lo2_not0;
	wire ex3_qt_doub_lo3_not0;
	wire ex3_qt_eq;
	wire ex3_qt_gr;
	wire ex3_qt_half_lo2_not0;
	wire ex3_qt_half_lo3_not0;
	wire ex3_qt_bfloat_lo2_not0;
	wire ex3_qt_bfloat_lo3_not0;
	wire ex3_qt_sing_lo3_not0;
	wire ex3_qt_sing_lo4_not0;
	wire ex3_qt_zero;
	wire ex3_rslt_denorm;
	wire ex3_rst_eq_1;
	wire ex3_rst_nor;
	wire ex3_sing_denorm_plus;
	wire ex3_sing_denorm_potnt_norm;
	wire ex3_sing_eq;
	wire ex3_sing_gr;
	wire ex3_sing_rst_eq_1;
	wire ex3_sing_zero;
	wire ex3_single_denorm_eq;
	wire ex3_single_denorm_gr;
	wire ex3_single_denorm_zero;
	wire ex3_single_low_not_zero;
	wire [54:0] frac_add1_op1_with_denorm;
	wire [54:0] frac_add1_rst;
	wire frac_denorm_rdn_add_1;
	wire frac_denorm_rdn_sub_1;
	wire frac_denorm_rmm_add_1;
	wire frac_denorm_rne_add_1;
	wire frac_denorm_rtz_sub_1;
	wire frac_denorm_rup_add_1;
	wire frac_denorm_rup_sub_1;
	wire [54:0] frac_final_rst;
	wire frac_rdn_add_1;
	wire frac_rdn_sub_1;
	wire frac_rmm_add_1;
	wire frac_rne_add_1;
	wire frac_rtz_sub_1;
	wire frac_rup_add_1;
	wire frac_rup_sub_1;
	wire [54:0] frac_sub1_op1_with_denorm;
	wire [54:0] frac_sub1_rst;
	wire [12:0] vfdsu_ex3_expnt_rst;
	assign ex3_qt_half_lo3_not0 = |total_qt_rt_58[44:42];
	assign ex3_qt_half_lo2_not0 = |total_qt_rt_58[43:42];
	assign ex3_half_gr = (total_qt_rt_58[56] ? total_qt_rt_58[45] && ex3_qt_half_lo3_not0 : total_qt_rt_58[44] && ex3_qt_half_lo2_not0);
	assign ex3_half_eq = (total_qt_rt_58[56] ? total_qt_rt_58[45] && !ex3_qt_sing_lo4_not0 : total_qt_rt_58[44] && !ex3_qt_sing_lo3_not0);
	assign ex3_half_zero = (total_qt_rt_58[56] ? ~|total_qt_rt_58[45:42] : ~|total_qt_rt_58[44:42]);
	assign ex3_half_rst_eq_1 = total_qt_rt_58[56] && ~|total_qt_rt_58[55:46];
	assign ex3_half_denorm_plus = !total_qt_rt_58[56] && (vfdsu_ex3_expnt_rst[12:0] == 13'h1ff2);
	assign ex3_half_denorm_potnt_norm = total_qt_rt_58[56] && (vfdsu_ex3_expnt_rst[12:0] == 13'h1ff1);
	assign ex3_qt_bfloat_lo3_not0 = |total_qt_rt_58[47:45];
	assign ex3_qt_bfloat_lo2_not0 = |total_qt_rt_58[46:45];
	assign ex3_bfloat_gr = (total_qt_rt_58[56] ? total_qt_rt_58[48] && ex3_qt_bfloat_lo3_not0 : total_qt_rt_58[47] && ex3_qt_bfloat_lo2_not0);
	assign ex3_bfloat_eq = (total_qt_rt_58[56] ? total_qt_rt_58[48] && !ex3_qt_sing_lo4_not0 : total_qt_rt_58[47] && !ex3_qt_sing_lo3_not0);
	assign ex3_bfloat_zero = (total_qt_rt_58[56] ? ~|total_qt_rt_58[48:45] : ~|total_qt_rt_58[47:45]);
	assign ex3_bfloat_rst_eq_1 = total_qt_rt_58[56] && ~|total_qt_rt_58[55:49];
	assign ex3_bfloat_denorm_plus = !total_qt_rt_58[56] && (vfdsu_ex3_expnt_rst[12:0] == 13'h1f82);
	assign ex3_bfloat_denorm_potnt_norm = total_qt_rt_58[56] && (vfdsu_ex3_expnt_rst[12:0] == 13'h1f81);
	assign vfdsu_ex3_expnt_rst[12:0] = vfdsu_ex3_half_expnt_rst[12:0];
	assign ex3_qt_doub_lo3_not0 = |total_qt_rt_58[2:0];
	assign ex3_qt_doub_lo2_not0 = |total_qt_rt_58[1:0];
	assign ex3_qt_sing_lo4_not0 = |total_qt_rt_58[31:28];
	assign ex3_qt_sing_lo3_not0 = |total_qt_rt_58[30:28];
	assign ex3_doub_gr = (total_qt_rt_58[56] ? total_qt_rt_58[3] && ex3_qt_doub_lo3_not0 : total_qt_rt_58[2] && ex3_qt_doub_lo2_not0);
	assign ex3_sing_gr = (total_qt_rt_58[56] ? total_qt_rt_58[32] && ex3_qt_sing_lo4_not0 : total_qt_rt_58[31] && ex3_qt_sing_lo3_not0);
	assign ex3_doub_eq = (total_qt_rt_58[56] ? total_qt_rt_58[3] && !ex3_qt_doub_lo3_not0 : total_qt_rt_58[2] && !ex3_qt_doub_lo2_not0);
	assign ex3_sing_eq = (total_qt_rt_58[56] ? total_qt_rt_58[32] && !ex3_qt_sing_lo4_not0 : total_qt_rt_58[31] && !ex3_qt_sing_lo3_not0);
	assign ex3_doub_zero = (total_qt_rt_58[56] ? ~|total_qt_rt_58[3:0] : ~|total_qt_rt_58[2:0]);
	assign ex3_sing_zero = (total_qt_rt_58[56] ? ~|total_qt_rt_58[32:28] : ~|total_qt_rt_58[31:28]);
	assign ex3_doub_rst_eq_1 = total_qt_rt_58[56] && ~|total_qt_rt_58[55:4];
	assign ex3_sing_rst_eq_1 = total_qt_rt_58[56] && ~|total_qt_rt_58[55:33];
	assign ex3_doub_denorm_plus = !total_qt_rt_58[56] && (vfdsu_ex3_expnt_rst[12:0] == 13'h1c02);
	assign ex3_sing_denorm_plus = !total_qt_rt_58[56] && (vfdsu_ex3_expnt_rst[12:0] == 13'h1f82);
	assign ex3_doub_denorm_potnt_norm = total_qt_rt_58[56] && (vfdsu_ex3_expnt_rst[12:0] == 13'h1c01);
	assign ex3_sing_denorm_potnt_norm = total_qt_rt_58[56] && (vfdsu_ex3_expnt_rst[12:0] == 13'h1f81);
	assign ex3_rslt_denorm = ex3_denorm_plus || vfdsu_ex3_rslt_denorm;
	assign ex3_denorm_potnt_norm = (vfdsu_ex3_double ? ex3_doub_denorm_potnt_norm : (vfdsu_ex3_single ? ex3_sing_denorm_potnt_norm : (vfdsu_ex3_half ? ex3_half_denorm_potnt_norm : ex3_bfloat_denorm_potnt_norm)));
	assign ex3_rst_eq_1 = (vfdsu_ex3_double ? ex3_doub_rst_eq_1 : (vfdsu_ex3_single ? ex3_sing_rst_eq_1 : (vfdsu_ex3_half ? ex3_half_rst_eq_1 : ex3_bfloat_rst_eq_1)));
	assign ex3_qt_eq = (vfdsu_ex3_double ? ex3_doub_eq : (vfdsu_ex3_single ? ex3_sing_eq : (vfdsu_ex3_half ? ex3_half_eq : ex3_bfloat_eq)));
	assign ex3_qt_gr = (vfdsu_ex3_double ? ex3_doub_gr : (vfdsu_ex3_single ? ex3_sing_gr : (vfdsu_ex3_half ? ex3_half_gr : ex3_bfloat_gr)));
	assign ex3_qt_zero = (vfdsu_ex3_double ? ex3_doub_zero : (vfdsu_ex3_single ? ex3_sing_zero : (vfdsu_ex3_half ? ex3_half_zero : ex3_bfloat_zero)));
	assign ex3_denorm_plus = (vfdsu_ex3_double ? ex3_doub_denorm_plus : (vfdsu_ex3_single ? ex3_sing_denorm_plus : (vfdsu_ex3_half ? ex3_half_denorm_plus : ex3_bfloat_denorm_plus)));
	always @(vfdsu_ex3_doub_expnt_rst[12:0] or total_qt_rt_58[56:0])
		case (vfdsu_ex3_doub_expnt_rst[12:0])
			13'h1c02: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[3:0], 53'b00000000000000000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[4];
			end
			13'h1c01: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[4:0], 52'b0000000000000000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[5];
			end
			13'h1c00: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[5:0], 51'b000000000000000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[6];
			end
			13'h1bff: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[6:0], 50'b00000000000000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[7];
			end
			13'h1bfe: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[7:0], 49'b0000000000000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[8];
			end
			13'h1bfd: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[8:0], 48'b000000000000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[9];
			end
			13'h1bfc: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[9:0], 47'b00000000000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[10];
			end
			13'h1bfb: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[10:0], 46'b0000000000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[11];
			end
			13'h1bfa: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[11:0], 45'b000000000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[12];
			end
			13'h1bf9: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[12:0], 44'b00000000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[13];
			end
			13'h1bf8: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[13:0], 43'b0000000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[14];
			end
			13'h1bf7: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[14:0], 42'b000000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[15];
			end
			13'h1bf6: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[15:0], 41'b00000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[16];
			end
			13'h1bf5: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[16:0], 40'b0000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[17];
			end
			13'h1bf4: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[17:0], 39'b000000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[18];
			end
			13'h1bf3: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[18:0], 38'b00000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[19];
			end
			13'h1bf2: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[19:0], 37'b0000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[20];
			end
			13'h1bf1: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[20:0], 36'b000000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[21];
			end
			13'h1bf0: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[21:0], 35'b00000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[22];
			end
			13'h1bef: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[22:0], 34'b0000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[23];
			end
			13'h1bee: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[23:0], 33'b000000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[24];
			end
			13'h1bed: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[24:0], 32'b00000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[25];
			end
			13'h1bec: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[25:0], 31'b0000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[26];
			end
			13'h1beb: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[26:0], 30'b000000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[27];
			end
			13'h1bea: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[27:0], 29'b00000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[28];
			end
			13'h1be9: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[28:0], 28'b0000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[29];
			end
			13'h1be8: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[29:0], 27'b000000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[30];
			end
			13'h1be7: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[30:0], 26'b00000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[31];
			end
			13'h1be6: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[31:0], 25'b0000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[32];
			end
			13'h1be5: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[32:0], 24'b000000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[33];
			end
			13'h1be4: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[33:0], 23'b00000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[34];
			end
			13'h1be3: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[34:0], 22'b0000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[35];
			end
			13'h1be2: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[35:0], 21'b000000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[36];
			end
			13'h1be1: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[36:0], 20'b00000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[37];
			end
			13'h1be0: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[37:0], 19'b0000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[38];
			end
			13'h1bdf: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[38:0], 18'b000000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[39];
			end
			13'h1bde: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[39:0], 17'b00000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[40];
			end
			13'h1bdd: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[40:0], 16'b0000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[41];
			end
			13'h1bdc: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[41:0], 15'b000000000000000};
				double_denorm_lst_frac = total_qt_rt_58[42];
			end
			13'h1bdb: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[42:0], 14'b00000000000000};
				double_denorm_lst_frac = total_qt_rt_58[43];
			end
			13'h1bda: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[43:0], 13'b0000000000000};
				double_denorm_lst_frac = total_qt_rt_58[44];
			end
			13'h1bd9: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[44:0], 12'b000000000000};
				double_denorm_lst_frac = total_qt_rt_58[45];
			end
			13'h1bd8: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[45:0], 11'b00000000000};
				double_denorm_lst_frac = total_qt_rt_58[46];
			end
			13'h1bd7: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[46:0], 10'b0000000000};
				double_denorm_lst_frac = total_qt_rt_58[47];
			end
			13'h1bd6: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[47:0], 9'b000000000};
				double_denorm_lst_frac = total_qt_rt_58[48];
			end
			13'h1bd5: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[48:0], 8'b00000000};
				double_denorm_lst_frac = total_qt_rt_58[49];
			end
			13'h1bd4: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[49:0], 7'b0000000};
				double_denorm_lst_frac = total_qt_rt_58[50];
			end
			13'h1bd3: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[50:0], 6'b000000};
				double_denorm_lst_frac = total_qt_rt_58[51];
			end
			13'h1bd2: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[51:0], 5'b00000};
				double_denorm_lst_frac = total_qt_rt_58[52];
			end
			13'h1bd1: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[52:0], 4'b0000};
				double_denorm_lst_frac = total_qt_rt_58[53];
			end
			13'h1bd0: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[53:0], 3'b000};
				double_denorm_lst_frac = total_qt_rt_58[54];
			end
			13'h1bcf: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[54:0], 2'b00};
				double_denorm_lst_frac = total_qt_rt_58[55];
			end
			13'h1bce: begin
				qt_result_double_denorm_for_round[56:0] = {total_qt_rt_58[55:0], 1'b0};
				double_denorm_lst_frac = total_qt_rt_58[56];
			end
			default: begin
				qt_result_double_denorm_for_round[56:0] = total_qt_rt_58[56:0];
				double_denorm_lst_frac = 1'b0;
			end
		endcase
	assign ex3_double_denorm_eq = qt_result_double_denorm_for_round[56] && !ex3_double_low_not_zero;
	assign ex3_double_low_not_zero = |qt_result_double_denorm_for_round[55:0];
	assign ex3_double_denorm_gr = qt_result_double_denorm_for_round[56] && ex3_double_low_not_zero;
	assign ex3_double_denorm_zero = !qt_result_double_denorm_for_round[56] && !ex3_double_low_not_zero;
	always @(vfdsu_ex3_sing_expnt_rst[8:0] or total_qt_rt_58[56:28])
		case (vfdsu_ex3_sing_expnt_rst[8:0])
			9'h182: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[32:28], 23'b00000000000000000000000};
				single_denorm_lst_frac = total_qt_rt_58[33];
			end
			9'h181: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[33:28], 22'b0000000000000000000000};
				single_denorm_lst_frac = total_qt_rt_58[34];
			end
			9'h180: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[34:28], 21'b000000000000000000000};
				single_denorm_lst_frac = total_qt_rt_58[35];
			end
			9'h17f: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[35:28], 20'b00000000000000000000};
				single_denorm_lst_frac = total_qt_rt_58[36];
			end
			9'h17e: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[36:28], 19'b0000000000000000000};
				single_denorm_lst_frac = total_qt_rt_58[37];
			end
			9'h17d: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[37:28], 18'b000000000000000000};
				single_denorm_lst_frac = total_qt_rt_58[38];
			end
			9'h17c: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[38:28], 17'b00000000000000000};
				single_denorm_lst_frac = total_qt_rt_58[39];
			end
			9'h17b: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[39:28], 16'b0000000000000000};
				single_denorm_lst_frac = total_qt_rt_58[40];
			end
			9'h17a: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[40:28], 15'b000000000000000};
				single_denorm_lst_frac = total_qt_rt_58[41];
			end
			9'h179: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[41:28], 14'b00000000000000};
				single_denorm_lst_frac = total_qt_rt_58[42];
			end
			9'h178: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[42:28], 13'b0000000000000};
				single_denorm_lst_frac = total_qt_rt_58[43];
			end
			9'h177: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[43:28], 12'b000000000000};
				single_denorm_lst_frac = total_qt_rt_58[44];
			end
			9'h176: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[44:28], 11'b00000000000};
				single_denorm_lst_frac = total_qt_rt_58[45];
			end
			9'h175: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[45:28], 10'b0000000000};
				single_denorm_lst_frac = total_qt_rt_58[46];
			end
			9'h174: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[46:28], 9'b000000000};
				single_denorm_lst_frac = total_qt_rt_58[47];
			end
			9'h173: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[47:28], 8'b00000000};
				single_denorm_lst_frac = total_qt_rt_58[48];
			end
			9'h172: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[48:28], 7'b0000000};
				single_denorm_lst_frac = total_qt_rt_58[49];
			end
			9'h171: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[49:28], 6'b000000};
				single_denorm_lst_frac = total_qt_rt_58[50];
			end
			9'h170: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[50:28], 5'b00000};
				single_denorm_lst_frac = total_qt_rt_58[51];
			end
			9'h16f: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[51:28], 4'b0000};
				single_denorm_lst_frac = total_qt_rt_58[52];
			end
			9'h16e: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[52:28], 3'b000};
				single_denorm_lst_frac = total_qt_rt_58[53];
			end
			9'h16d: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[53:28], 2'b00};
				single_denorm_lst_frac = total_qt_rt_58[54];
			end
			9'h16c: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[54:28], 1'b0};
				single_denorm_lst_frac = total_qt_rt_58[55];
			end
			9'h16b: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[55:28]};
				single_denorm_lst_frac = total_qt_rt_58[56];
			end
			default: begin
				qt_result_single_denorm_for_round[27:0] = {total_qt_rt_58[56:29]};
				single_denorm_lst_frac = 1'b0;
			end
		endcase
	assign ex3_single_denorm_eq = qt_result_single_denorm_for_round[27] && !ex3_single_low_not_zero;
	assign ex3_single_low_not_zero = |qt_result_single_denorm_for_round[26:0];
	assign ex3_single_denorm_gr = qt_result_single_denorm_for_round[27] && ex3_single_low_not_zero;
	assign ex3_single_denorm_zero = !qt_result_single_denorm_for_round[27] && !ex3_single_low_not_zero;
	always @(total_qt_rt_58[56:42] or vfdsu_ex3_half_expnt_rst[12:0])
		case (vfdsu_ex3_half_expnt_rst[12:0])
			13'h1ff2: begin
				qt_result_half_denorm_for_round[13:0] = {total_qt_rt_58[45:42], 10'b0000000000};
				half_denorm_lst_frac = total_qt_rt_58[46];
			end
			13'h1ff1: begin
				qt_result_half_denorm_for_round[13:0] = {total_qt_rt_58[46:42], 9'b000000000};
				half_denorm_lst_frac = total_qt_rt_58[47];
			end
			13'h1ff0: begin
				qt_result_half_denorm_for_round[13:0] = {total_qt_rt_58[47:42], 8'b00000000};
				half_denorm_lst_frac = total_qt_rt_58[48];
			end
			13'h1fef: begin
				qt_result_half_denorm_for_round[13:0] = {total_qt_rt_58[48:42], 7'b0000000};
				half_denorm_lst_frac = total_qt_rt_58[49];
			end
			13'h1fee: begin
				qt_result_half_denorm_for_round[13:0] = {total_qt_rt_58[49:42], 6'b000000};
				half_denorm_lst_frac = total_qt_rt_58[50];
			end
			13'h1fed: begin
				qt_result_half_denorm_for_round[13:0] = {total_qt_rt_58[50:42], 5'b00000};
				half_denorm_lst_frac = total_qt_rt_58[51];
			end
			13'h1fec: begin
				qt_result_half_denorm_for_round[13:0] = {total_qt_rt_58[51:42], 4'b0000};
				half_denorm_lst_frac = total_qt_rt_58[52];
			end
			13'h1feb: begin
				qt_result_half_denorm_for_round[13:0] = {total_qt_rt_58[52:42], 3'b000};
				half_denorm_lst_frac = total_qt_rt_58[53];
			end
			13'h1fea: begin
				qt_result_half_denorm_for_round[13:0] = {total_qt_rt_58[53:42], 2'b00};
				half_denorm_lst_frac = total_qt_rt_58[54];
			end
			13'h1fe9: begin
				qt_result_half_denorm_for_round[13:0] = {total_qt_rt_58[54:42], 1'b0};
				half_denorm_lst_frac = total_qt_rt_58[55];
			end
			13'h1fe8: begin
				qt_result_half_denorm_for_round[13:0] = {total_qt_rt_58[55:42]};
				half_denorm_lst_frac = total_qt_rt_58[56];
			end
			default: begin
				qt_result_half_denorm_for_round[13:0] = {total_qt_rt_58[56:43]};
				half_denorm_lst_frac = 1'b0;
			end
		endcase
	assign ex3_half_denorm_eq = qt_result_half_denorm_for_round[13] && !ex3_half_low_not_zero;
	assign ex3_half_low_not_zero = |qt_result_half_denorm_for_round[12:0];
	assign ex3_half_denorm_gr = qt_result_half_denorm_for_round[13] && ex3_half_low_not_zero;
	assign ex3_half_denorm_zero = !qt_result_half_denorm_for_round[13] && !ex3_half_low_not_zero;
	always @(vfdsu_ex3_bfloat_expnt_rst[8:0] or total_qt_rt_58[56:45])
		case (vfdsu_ex3_bfloat_expnt_rst[8:0])
			9'h182: begin
				qt_result_bfloat_denorm_for_round[10:0] = {total_qt_rt_58[48:45], 7'b0000000};
				bfloat_denorm_lst_frac = total_qt_rt_58[49];
			end
			9'h181: begin
				qt_result_bfloat_denorm_for_round[10:0] = {total_qt_rt_58[49:45], 6'b000000};
				bfloat_denorm_lst_frac = total_qt_rt_58[50];
			end
			9'h180: begin
				qt_result_bfloat_denorm_for_round[10:0] = {total_qt_rt_58[50:45], 5'b00000};
				bfloat_denorm_lst_frac = total_qt_rt_58[51];
			end
			9'h17f: begin
				qt_result_bfloat_denorm_for_round[10:0] = {total_qt_rt_58[51:45], 4'b0000};
				bfloat_denorm_lst_frac = total_qt_rt_58[52];
			end
			9'h17e: begin
				qt_result_bfloat_denorm_for_round[10:0] = {total_qt_rt_58[52:45], 3'b000};
				bfloat_denorm_lst_frac = total_qt_rt_58[53];
			end
			9'h17d: begin
				qt_result_bfloat_denorm_for_round[10:0] = {total_qt_rt_58[53:45], 2'b00};
				bfloat_denorm_lst_frac = total_qt_rt_58[54];
			end
			9'h17c: begin
				qt_result_bfloat_denorm_for_round[10:0] = {total_qt_rt_58[54:45], 1'b0};
				bfloat_denorm_lst_frac = total_qt_rt_58[55];
			end
			9'h17b: begin
				qt_result_bfloat_denorm_for_round[10:0] = {total_qt_rt_58[55:45]};
				bfloat_denorm_lst_frac = total_qt_rt_58[56];
			end
			9'h17a: begin
				qt_result_bfloat_denorm_for_round[10:0] = {total_qt_rt_58[56:46]};
				bfloat_denorm_lst_frac = 1'b0;
			end
			default: begin
				qt_result_bfloat_denorm_for_round[10:0] = 11'b00000000000;
				bfloat_denorm_lst_frac = 1'b0;
			end
		endcase
	assign ex3_bfloat_denorm_eq = qt_result_bfloat_denorm_for_round[10] && !ex3_bfloat_low_not_zero;
	assign ex3_bfloat_low_not_zero = |qt_result_bfloat_denorm_for_round[9:0];
	assign ex3_bfloat_denorm_gr = qt_result_bfloat_denorm_for_round[10] && ex3_bfloat_low_not_zero;
	assign ex3_bfloat_denorm_zero = !qt_result_bfloat_denorm_for_round[10] && !ex3_bfloat_low_not_zero;
	assign ex3_denorm_eq = (vfdsu_ex3_double ? ex3_double_denorm_eq : (vfdsu_ex3_single ? ex3_single_denorm_eq : (vfdsu_ex3_half ? ex3_half_denorm_eq : ex3_bfloat_denorm_eq)));
	assign ex3_denorm_gr = (vfdsu_ex3_double ? ex3_double_denorm_gr : (vfdsu_ex3_single ? ex3_single_denorm_gr : (vfdsu_ex3_half ? ex3_half_denorm_gr : ex3_bfloat_denorm_gr)));
	assign ex3_denorm_zero = (vfdsu_ex3_double ? ex3_double_denorm_zero : (vfdsu_ex3_single ? ex3_single_denorm_zero : (vfdsu_ex3_half ? ex3_half_denorm_zero : ex3_bfloat_denorm_zero)));
	assign ex3_denorm_lst_frac = (vfdsu_ex3_double ? double_denorm_lst_frac : (vfdsu_ex3_single ? single_denorm_lst_frac : (vfdsu_ex3_half ? half_denorm_lst_frac : bfloat_denorm_lst_frac)));
	assign frac_rne_add_1 = ex3_qt_gr || (ex3_qt_eq && !vfdsu_ex3_rem_sign);
	assign frac_rtz_sub_1 = ex3_qt_zero && vfdsu_ex3_rem_sign;
	assign frac_rup_add_1 = !vfdsu_ex3_result_sign && (!ex3_qt_zero || (!vfdsu_ex3_rem_sign && !vfdsu_ex3_rem_zero));
	assign frac_rup_sub_1 = vfdsu_ex3_result_sign && (ex3_qt_zero && vfdsu_ex3_rem_sign);
	assign frac_rdn_add_1 = vfdsu_ex3_result_sign && (!ex3_qt_zero || (!vfdsu_ex3_rem_sign && !vfdsu_ex3_rem_zero));
	assign frac_rdn_sub_1 = !vfdsu_ex3_result_sign && (ex3_qt_zero && vfdsu_ex3_rem_sign);
	assign frac_rmm_add_1 = ex3_qt_gr || (ex3_qt_eq && !vfdsu_ex3_rem_sign);
	assign frac_denorm_rne_add_1 = ex3_denorm_gr || (ex3_denorm_eq && ((vfdsu_ex3_rem_zero && ex3_denorm_lst_frac) || (!vfdsu_ex3_rem_zero && !vfdsu_ex3_rem_sign)));
	assign frac_denorm_rtz_sub_1 = ex3_denorm_zero && vfdsu_ex3_rem_sign;
	assign frac_denorm_rup_add_1 = !vfdsu_ex3_result_sign && (!ex3_denorm_zero || (!vfdsu_ex3_rem_sign && !vfdsu_ex3_rem_zero));
	assign frac_denorm_rup_sub_1 = vfdsu_ex3_result_sign && (ex3_denorm_zero && vfdsu_ex3_rem_sign);
	assign frac_denorm_rdn_add_1 = vfdsu_ex3_result_sign && (!ex3_denorm_zero || (!vfdsu_ex3_rem_sign && !vfdsu_ex3_rem_zero));
	assign frac_denorm_rdn_sub_1 = !vfdsu_ex3_result_sign && (ex3_denorm_zero && vfdsu_ex3_rem_sign);
	assign frac_denorm_rmm_add_1 = ex3_denorm_gr || (ex3_denorm_eq && !vfdsu_ex3_rem_sign);
	always @(vfdsu_ex3_result_sign or frac_rtz_sub_1 or frac_rdn_add_1 or frac_denorm_rtz_sub_1 or frac_rup_sub_1 or frac_denorm_rmm_add_1 or frac_denorm_rne_add_1 or frac_rmm_add_1 or frac_denorm_rdn_add_1 or frac_rne_add_1 or frac_denorm_rdn_sub_1 or frac_rup_add_1 or frac_denorm_rup_sub_1 or frac_rdn_sub_1 or ex3_rslt_denorm or vfdsu_ex3_rm[2:0] or frac_denorm_rup_add_1 or vfdsu_ex3_id_srt_skip)
		case (vfdsu_ex3_rm[2:0])
			3'b000: begin
				frac_add_1 = (ex3_rslt_denorm ? frac_denorm_rne_add_1 : frac_rne_add_1);
				frac_sub_1 = 1'b0;
				frac_orig = (ex3_rslt_denorm ? !frac_denorm_rne_add_1 : !frac_rne_add_1);
				denorm_to_tiny_frac = (vfdsu_ex3_id_srt_skip ? 1'b0 : frac_denorm_rne_add_1);
			end
			3'b001: begin
				frac_add_1 = 1'b0;
				frac_sub_1 = (ex3_rslt_denorm ? frac_denorm_rtz_sub_1 : frac_rtz_sub_1);
				frac_orig = (ex3_rslt_denorm ? !frac_denorm_rtz_sub_1 : !frac_rtz_sub_1);
				denorm_to_tiny_frac = 1'b0;
			end
			3'b010: begin
				frac_add_1 = (ex3_rslt_denorm ? frac_denorm_rdn_add_1 : frac_rdn_add_1);
				frac_sub_1 = (ex3_rslt_denorm ? frac_denorm_rdn_sub_1 : frac_rdn_sub_1);
				frac_orig = (ex3_rslt_denorm ? !frac_denorm_rdn_add_1 && !frac_denorm_rdn_sub_1 : !frac_rdn_add_1 && !frac_rdn_sub_1);
				denorm_to_tiny_frac = (vfdsu_ex3_id_srt_skip ? vfdsu_ex3_result_sign : frac_denorm_rdn_add_1);
			end
			3'b011: begin
				frac_add_1 = (ex3_rslt_denorm ? frac_denorm_rup_add_1 : frac_rup_add_1);
				frac_sub_1 = (ex3_rslt_denorm ? frac_denorm_rup_sub_1 : frac_rup_sub_1);
				frac_orig = (ex3_rslt_denorm ? !frac_denorm_rup_add_1 && !frac_denorm_rup_sub_1 : !frac_rup_add_1 && !frac_rup_sub_1);
				denorm_to_tiny_frac = (vfdsu_ex3_id_srt_skip ? !vfdsu_ex3_result_sign : frac_denorm_rup_add_1);
			end
			3'b100: begin
				frac_add_1 = (ex3_rslt_denorm ? frac_denorm_rmm_add_1 : frac_rmm_add_1);
				frac_sub_1 = 1'b0;
				frac_orig = (ex3_rslt_denorm ? !frac_denorm_rmm_add_1 : !frac_rmm_add_1);
				denorm_to_tiny_frac = (vfdsu_ex3_id_srt_skip ? 1'b0 : frac_denorm_rmm_add_1);
			end
			default: begin
				frac_add_1 = 1'b0;
				frac_sub_1 = 1'b0;
				frac_orig = 1'b0;
				denorm_to_tiny_frac = 1'b0;
			end
		endcase
	always @(total_qt_rt_58[56] or vfdsu_ex3_single or vfdsu_ex3_double or vfdsu_ex3_half or vfdsu_ex3_bfloat)
		case ({total_qt_rt_58[56], vfdsu_ex3_double, vfdsu_ex3_single})
			3'b001: begin
				frac_add1_op1[54:0] = 55'b0000000000000000000000000100000000000000000000000000000;
				frac_sub1_op1[54:0] = {2'b11, {24 {1'b1}}, 29'b00000000000000000000000000000};
			end
			3'b010: begin
				frac_add1_op1[54:0] = 55'b0000000000000000000000000000000000000000000000000000001;
				frac_sub1_op1[54:0] = {55 {1'b1}};
			end
			3'b101: begin
				frac_add1_op1[54:0] = 55'b0000000000000000000000001000000000000000000000000000000;
				frac_sub1_op1[54:0] = {{25 {1'b1}}, 30'b000000000000000000000000000000};
			end
			3'b110: begin
				frac_add1_op1[54:0] = 55'b0000000000000000000000000000000000000000000000000000010;
				frac_sub1_op1[54:0] = {{54 {1'b1}}, 1'b0};
			end
			3'b100:
				if (vfdsu_ex3_half) begin
					frac_add1_op1[54:0] = 55'b0000000000010000000000000000000000000000000000000000000;
					frac_sub1_op1[54:0] = {{12 {1'b1}}, 43'b0000000000000000000000000000000000000000000};
				end
				else begin
					frac_add1_op1[54:0] = 55'b0000000010000000000000000000000000000000000000000000000;
					frac_sub1_op1[54:0] = {{9 {1'b1}}, 46'b0000000000000000000000000000000000000000000000};
				end
			3'b000:
				if (vfdsu_ex3_half) begin
					frac_add1_op1[54:0] = 55'b0000000000001000000000000000000000000000000000000000000;
					frac_sub1_op1[54:0] = {{13 {1'b1}}, 42'b000000000000000000000000000000000000000000};
				end
				else begin
					frac_add1_op1[54:0] = 55'b0000000001000000000000000000000000000000000000000000000;
					frac_sub1_op1[54:0] = {{10 {1'b1}}, 45'b000000000000000000000000000000000000000000000};
				end
			default: begin
				frac_add1_op1[54:0] = 55'b0000000000000000000000000000000000000000000000000000000;
				frac_sub1_op1[54:0] = 55'b0000000000000000000000000000000000000000000000000000000;
			end
		endcase
	assign frac_add1_rst[54:0] = {1'b0, total_qt_rt_58[56:3]} + frac_add1_op1_with_denorm[54:0];
	assign frac_add1_op1_with_denorm[54:0] = (ex3_rslt_denorm ? {1'b0, vfdsu_ex3_result_denorm_round_add_num[52:0], 1'b0} : frac_add1_op1[54:0]);
	assign frac_sub1_rst[54:0] = (ex3_rst_eq_1 ? {2'b00, {53 {1'b1}}} : ({1'b0, total_qt_rt_58[56:3]} + frac_sub1_op1_with_denorm[54:0]) + {54'b000000000000000000000000000000000000000000000000000000, ex3_rslt_denorm});
	assign frac_sub1_op1_with_denorm[54:0] = (ex3_rslt_denorm ? ~{1'b0, vfdsu_ex3_result_denorm_round_add_num[52:0], 1'b0} : frac_sub1_op1[54:0]);
	assign frac_final_rst[54:0] = ((frac_add1_rst[54:0] & {55 {frac_add_1}}) | (frac_sub1_rst[54:0] & {55 {frac_sub_1}})) | ({1'b0, total_qt_rt_58[56:3]} & {55 {frac_orig}});
	assign ex3_rst_nor = ((!vfdsu_ex3_result_zero && !vfdsu_ex3_result_qnan) && !vfdsu_ex3_result_inf) && !vfdsu_ex3_result_lfn;
	assign ex3_nx = ex3_rst_nor && ((!ex3_qt_zero || !vfdsu_ex3_rem_zero) || ex3_denorm_nx);
	assign ex3_denorm_nx = ex3_rslt_denorm && (!ex3_denorm_zero || !vfdsu_ex3_rem_zero);
	assign ex3_expnt_adjst[12:0] = (vfdsu_ex3_double ? 13'h03ff : (vfdsu_ex3_single ? 13'h007f : (vfdsu_ex3_half ? 13'h000f : 13'h007f)));
	assign ex3_expnt_adjust_result[12:0] = vfdsu_ex3_expnt_rst[12:0] + ex3_expnt_adjst[12:0];
	assign ex3_potnt_norm[1:0] = {ex3_denorm_plus, ex3_denorm_potnt_norm};
	gated_clk_cell x_ex3_pipe_clk(
		.clk_in(forever_cpuclk),
		.clk_out(ex3_pipe_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(ex3_pipe_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	assign ex3_pipe_clk_en = ex3_pipedown;
	always @(posedge ex3_pipe_clk or negedge cpurst_b)
		if (!cpurst_b) begin
			vfdsu_ex4_result_zero <= 1'b0;
			vfdsu_ex4_result_qnan <= 1'b0;
			vfdsu_ex4_result_inf <= 1'b0;
			vfdsu_ex4_result_lfn <= 1'b0;
			vfdsu_ex4_result_sign <= 1'b0;
			vfdsu_ex4_potnt_of <= 1'b0;
			vfdsu_ex4_potnt_uf <= 1'b0;
			vfdsu_ex4_result_nor <= 1'b0;
			vfdsu_ex4_expnt_rst[12:0] <= 13'b0000000000000;
			vfdsu_ex4_nv <= 1'b0;
			vfdsu_ex4_nx <= 1'b0;
			vfdsu_ex4_uf <= 1'b0;
			vfdsu_ex4_of <= 1'b0;
			vfdsu_ex4_dz <= 1'b0;
			vfdsu_ex4_of_rst_lfn <= 1'b0;
			vfdsu_ex4_frac[54:0] <= 55'b0000000000000000000000000000000000000000000000000000000;
			vfdsu_ex4_qnan_sign <= 1'b0;
			vfdsu_ex4_qnan_f[51:0] <= 52'b0000000000000000000000000000000000000000000000000000;
			vfdsu_ex4_rslt_denorm <= 1'b0;
			vfdsu_ex4_denorm_to_tiny_frac <= 1'b0;
			vfdsu_ex4_potnt_norm[1:0] <= 2'b00;
			vfdsu_ex4_double <= 1'b0;
			vfdsu_ex4_single <= 1'b0;
			vfdsu_ex4_half <= 1'b0;
			vfdsu_ex4_bfloat <= 1'b0;
		end
		else if (ex3_pipedown) begin
			vfdsu_ex4_result_zero <= vfdsu_ex3_result_zero;
			vfdsu_ex4_result_qnan <= vfdsu_ex3_result_qnan;
			vfdsu_ex4_result_inf <= vfdsu_ex3_result_inf;
			vfdsu_ex4_result_lfn <= vfdsu_ex3_result_lfn;
			vfdsu_ex4_result_sign <= vfdsu_ex3_result_sign;
			vfdsu_ex4_potnt_of <= vfdsu_ex3_potnt_of;
			vfdsu_ex4_potnt_uf <= vfdsu_ex3_potnt_uf;
			vfdsu_ex4_result_nor <= ex3_rst_nor;
			vfdsu_ex4_expnt_rst[12:0] <= ex3_expnt_adjust_result[12:0];
			vfdsu_ex4_nv <= vfdsu_ex3_nv;
			vfdsu_ex4_nx <= ex3_nx;
			vfdsu_ex4_uf <= vfdsu_ex3_uf;
			vfdsu_ex4_of <= vfdsu_ex3_of;
			vfdsu_ex4_dz <= vfdsu_ex3_dz;
			vfdsu_ex4_of_rst_lfn <= vfdsu_ex2_of_rm_lfn;
			vfdsu_ex4_frac[54:0] <= frac_final_rst[54:0];
			vfdsu_ex4_qnan_sign <= vfdsu_ex3_qnan_sign;
			vfdsu_ex4_qnan_f[51:0] <= vfdsu_ex3_qnan_f[51:0];
			vfdsu_ex4_rslt_denorm <= ex3_rslt_denorm;
			vfdsu_ex4_denorm_to_tiny_frac <= denorm_to_tiny_frac;
			vfdsu_ex4_potnt_norm[1:0] <= ex3_potnt_norm[1:0];
			vfdsu_ex4_double <= vfdsu_ex3_double;
			vfdsu_ex4_single <= vfdsu_ex3_single;
			vfdsu_ex4_half <= vfdsu_ex3_half;
			vfdsu_ex4_bfloat <= vfdsu_ex3_bfloat;
		end
		else begin
			vfdsu_ex4_result_zero <= vfdsu_ex4_result_zero;
			vfdsu_ex4_result_qnan <= vfdsu_ex4_result_qnan;
			vfdsu_ex4_result_inf <= vfdsu_ex4_result_inf;
			vfdsu_ex4_result_lfn <= vfdsu_ex4_result_lfn;
			vfdsu_ex4_result_sign <= vfdsu_ex4_result_sign;
			vfdsu_ex4_potnt_of <= vfdsu_ex4_potnt_of;
			vfdsu_ex4_potnt_uf <= vfdsu_ex4_potnt_uf;
			vfdsu_ex4_result_nor <= vfdsu_ex4_result_nor;
			vfdsu_ex4_expnt_rst[12:0] <= vfdsu_ex4_expnt_rst[12:0];
			vfdsu_ex4_nv <= vfdsu_ex4_nv;
			vfdsu_ex4_nx <= vfdsu_ex4_nx;
			vfdsu_ex4_uf <= vfdsu_ex4_uf;
			vfdsu_ex4_of <= vfdsu_ex4_of;
			vfdsu_ex4_dz <= vfdsu_ex4_dz;
			vfdsu_ex4_of_rst_lfn <= vfdsu_ex4_of_rst_lfn;
			vfdsu_ex4_frac[54:0] <= vfdsu_ex4_frac[54:0];
			vfdsu_ex4_qnan_sign <= vfdsu_ex4_qnan_sign;
			vfdsu_ex4_qnan_f[51:0] <= vfdsu_ex4_qnan_f[51:0];
			vfdsu_ex4_rslt_denorm <= vfdsu_ex4_rslt_denorm;
			vfdsu_ex4_denorm_to_tiny_frac <= vfdsu_ex4_denorm_to_tiny_frac;
			vfdsu_ex4_potnt_norm[1:0] <= vfdsu_ex4_potnt_norm[1:0];
			vfdsu_ex4_double <= vfdsu_ex4_double;
			vfdsu_ex4_single <= vfdsu_ex4_single;
			vfdsu_ex4_half <= vfdsu_ex4_half;
			vfdsu_ex4_bfloat <= vfdsu_ex4_bfloat;
		end
endmodule
module ct_vfdsu_scalar_dp (
	cp0_vfpu_icg_en,
	cp0_yy_clk_en,
	cpurst_b,
	dp_vfdsu_ex1_pipex_dst_ereg,
	dp_vfdsu_ex1_pipex_dst_vreg,
	dp_vfdsu_ex1_pipex_iid,
	dp_vfdsu_ex1_pipex_imm0,
	dp_vfdsu_ex1_pipex_srcf0,
	dp_vfdsu_ex1_pipex_srcf1,
	ex1_data_clk,
	ex1_div,
	ex1_double,
	ex1_pipedown,
	ex1_scalar,
	ex1_half,
	ex1_bfloat,
	ex1_single,
	ex1_sqrt,
	ex1_src0,
	ex1_src1,
	ex1_static_rm,
	ex2_data_clk,
	ex2_pipedown,
	ex3_data_clk,
	ex3_pipedown,
	ex4_out_expt,
	ex4_out_result,
	forever_cpuclk,
	idu_vfpu_rf_pipex_func,
	idu_vfpu_rf_pipex_gateclk_sel,
	pad_yy_icg_scan_en,
	pipex_dp_vfdsu_ereg,
	pipex_dp_vfdsu_ereg_data,
	pipex_dp_vfdsu_freg_data,
	pipex_dp_vfdsu_vreg,
	vfdsu_ex2_double,
	vfdsu_ex2_single,
	vfdsu_ex2_half,
	vfdsu_ex2_bfloat
);
	input wire cp0_vfpu_icg_en;
	input wire cp0_yy_clk_en;
	input wire cpurst_b;
	input wire [4:0] dp_vfdsu_ex1_pipex_dst_ereg;
	input wire [6:0] dp_vfdsu_ex1_pipex_dst_vreg;
	input wire [6:0] dp_vfdsu_ex1_pipex_iid;
	input wire [2:0] dp_vfdsu_ex1_pipex_imm0;
	input wire [63:0] dp_vfdsu_ex1_pipex_srcf0;
	input wire [63:0] dp_vfdsu_ex1_pipex_srcf1;
	input wire ex1_data_clk;
	input wire ex1_pipedown;
	input wire ex2_data_clk;
	input wire ex2_pipedown;
	input wire ex3_data_clk;
	input wire ex3_pipedown;
	input wire [4:0] ex4_out_expt;
	input wire [63:0] ex4_out_result;
	input wire forever_cpuclk;
	input wire [19:0] idu_vfpu_rf_pipex_func;
	input wire idu_vfpu_rf_pipex_gateclk_sel;
	input wire pad_yy_icg_scan_en;
	output reg ex1_div;
	output reg ex1_double;
	output wire ex1_scalar;
	output reg ex1_single;
	output reg ex1_half;
	output reg ex1_bfloat;
	output reg ex1_sqrt;
	output wire [63:0] ex1_src0;
	output wire [63:0] ex1_src1;
	output wire [2:0] ex1_static_rm;
	output wire [4:0] pipex_dp_vfdsu_ereg;
	output wire [4:0] pipex_dp_vfdsu_ereg_data;
	output wire [63:0] pipex_dp_vfdsu_freg_data;
	output wire [6:0] pipex_dp_vfdsu_vreg;
	output reg vfdsu_ex2_double;
	output reg vfdsu_ex2_single;
	output reg vfdsu_ex2_half;
	output reg vfdsu_ex2_bfloat;
	reg vfdsu_ex2_div;
	reg [4:0] vfdsu_ex2_dst_ereg;
	reg [6:0] vfdsu_ex2_dst_vreg;
	reg [6:0] vfdsu_ex2_iid;
	reg vfdsu_ex2_sqrt;
	reg [4:0] vfdsu_ex3_dst_ereg;
	reg [6:0] vfdsu_ex3_dst_vreg;
	reg [6:0] vfdsu_ex3_iid;
	reg [4:0] vfdsu_ex4_dst_ereg;
	reg [6:0] vfdsu_ex4_dst_vreg;
	reg [6:0] vfdsu_ex4_iid;
	wire vfdsu_sew_clk;
	wire vfdsu_sew_clk_en;
	gated_clk_cell x_vfdsu_sew_clk(
		.clk_in(forever_cpuclk),
		.clk_out(vfdsu_sew_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(vfdsu_sew_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	assign vfdsu_sew_clk_en = idu_vfpu_rf_pipex_gateclk_sel;
	always @(posedge vfdsu_sew_clk or negedge cpurst_b)
		if (!cpurst_b) begin
			ex1_div <= 1'b0;
			ex1_sqrt <= 1'b0;
			ex1_double <= 1'b0;
			ex1_single <= 1'b0;
			ex1_half <= 1'b0;
			ex1_bfloat <= 1'b0;
		end
		else if (idu_vfpu_rf_pipex_gateclk_sel) begin
			ex1_div <= idu_vfpu_rf_pipex_func[0];
			ex1_sqrt <= idu_vfpu_rf_pipex_func[1];
			ex1_double <= idu_vfpu_rf_pipex_func[16];
			ex1_single <= idu_vfpu_rf_pipex_func[15];
			ex1_half <= idu_vfpu_rf_pipex_func[14];
			ex1_bfloat <= idu_vfpu_rf_pipex_func[13];
		end
	assign ex1_scalar = 1'b1;
	assign ex1_static_rm[2:0] = dp_vfdsu_ex1_pipex_imm0[2:0];
	assign ex1_src0[63:0] = dp_vfdsu_ex1_pipex_srcf0[63:0];
	assign ex1_src1[63:0] = dp_vfdsu_ex1_pipex_srcf1[63:0];
	always @(posedge ex1_data_clk or negedge cpurst_b)
		if (!cpurst_b) begin
			vfdsu_ex2_dst_ereg[4:0] <= 5'b00000;
			vfdsu_ex2_dst_vreg[6:0] <= 7'b0000000;
			vfdsu_ex2_iid[6:0] <= 7'b0000000;
			vfdsu_ex2_double <= 1'b0;
			vfdsu_ex2_single <= 1'b0;
			vfdsu_ex2_half <= 1'b0;
			vfdsu_ex2_bfloat <= 1'b0;
			vfdsu_ex2_div <= 1'b0;
			vfdsu_ex2_sqrt <= 1'b0;
		end
		else if (ex1_pipedown) begin
			vfdsu_ex2_dst_ereg[4:0] <= dp_vfdsu_ex1_pipex_dst_ereg[4:0];
			vfdsu_ex2_dst_vreg[6:0] <= dp_vfdsu_ex1_pipex_dst_vreg[6:0];
			vfdsu_ex2_iid[6:0] <= dp_vfdsu_ex1_pipex_iid[6:0];
			vfdsu_ex2_double <= ex1_double;
			vfdsu_ex2_single <= ex1_single;
			vfdsu_ex2_half <= ex1_half;
			vfdsu_ex2_bfloat <= ex1_bfloat;
			vfdsu_ex2_div <= ex1_div;
			vfdsu_ex2_sqrt <= ex1_sqrt;
		end
		else begin
			vfdsu_ex2_dst_ereg[4:0] <= vfdsu_ex2_dst_ereg[4:0];
			vfdsu_ex2_dst_vreg[6:0] <= vfdsu_ex2_dst_vreg[6:0];
			vfdsu_ex2_iid[6:0] <= vfdsu_ex2_iid[6:0];
			vfdsu_ex2_double <= vfdsu_ex2_double;
			vfdsu_ex2_single <= vfdsu_ex2_single;
			vfdsu_ex2_half <= ex1_half;
			vfdsu_ex2_bfloat <= ex1_bfloat;
			vfdsu_ex2_div <= vfdsu_ex2_div;
			vfdsu_ex2_sqrt <= vfdsu_ex2_sqrt;
		end
	always @(posedge ex2_data_clk or negedge cpurst_b)
		if (!cpurst_b) begin
			vfdsu_ex3_dst_ereg[4:0] <= 5'b00000;
			vfdsu_ex3_dst_vreg[6:0] <= 7'b0000000;
			vfdsu_ex3_iid[6:0] <= 7'b0000000;
		end
		else if (ex2_pipedown) begin
			vfdsu_ex3_dst_ereg[4:0] <= vfdsu_ex2_dst_ereg[4:0];
			vfdsu_ex3_dst_vreg[6:0] <= vfdsu_ex2_dst_vreg[6:0];
			vfdsu_ex3_iid[6:0] <= vfdsu_ex2_iid[6:0];
		end
		else begin
			vfdsu_ex3_dst_ereg[4:0] <= vfdsu_ex3_dst_ereg[4:0];
			vfdsu_ex3_dst_vreg[6:0] <= vfdsu_ex3_dst_vreg[6:0];
			vfdsu_ex3_iid[6:0] <= vfdsu_ex3_iid[6:0];
		end
	always @(posedge ex3_data_clk or negedge cpurst_b)
		if (!cpurst_b) begin
			vfdsu_ex4_dst_ereg[4:0] <= 5'b00000;
			vfdsu_ex4_dst_vreg[6:0] <= 7'b0000000;
			vfdsu_ex4_iid[6:0] <= 7'b0000000;
		end
		else if (ex3_pipedown) begin
			vfdsu_ex4_dst_ereg[4:0] <= vfdsu_ex3_dst_ereg[4:0];
			vfdsu_ex4_dst_vreg[6:0] <= vfdsu_ex3_dst_vreg[6:0];
			vfdsu_ex4_iid[6:0] <= vfdsu_ex3_iid[6:0];
		end
		else begin
			vfdsu_ex4_dst_ereg[4:0] <= vfdsu_ex4_dst_ereg[4:0];
			vfdsu_ex4_dst_vreg[6:0] <= vfdsu_ex4_dst_vreg[6:0];
			vfdsu_ex4_iid[6:0] <= vfdsu_ex4_iid[6:0];
		end
	assign pipex_dp_vfdsu_ereg_data[4:0] = ex4_out_expt[4:0];
	assign pipex_dp_vfdsu_freg_data[63:0] = ex4_out_result[63:0];
	assign pipex_dp_vfdsu_ereg[4:0] = vfdsu_ex4_dst_ereg[4:0];
	assign pipex_dp_vfdsu_vreg[6:0] = vfdsu_ex4_dst_vreg[6:0];
endmodule
module ct_vfdsu_srt_radix16_bound_table (
	bound_sel,
	digit_bound_1,
	digit_bound_2,
	digit_bound_3,
	digit_bound_4,
	digit_bound_5,
	digit_bound_6,
	digit_bound_7,
	digit_bound_8,
	digit_bound_9,
	sqrt_first_round,
	sqrt_secd_round,
	sqrt_secd_round_sign
);
	input wire [6:0] bound_sel;
	input wire sqrt_first_round;
	input wire sqrt_secd_round;
	input wire sqrt_secd_round_sign;
	output wire [11:0] digit_bound_1;
	output wire [11:0] digit_bound_2;
	output wire [11:0] digit_bound_3;
	output wire [11:0] digit_bound_4;
	output wire [11:0] digit_bound_5;
	output wire [11:0] digit_bound_6;
	output wire [11:0] digit_bound_7;
	output wire [11:0] digit_bound_8;
	output wire [11:0] digit_bound_9;
	reg [11:0] ori_digit_bound_1;
	reg [11:0] ori_digit_bound_2;
	reg [11:0] ori_digit_bound_3;
	reg [11:0] ori_digit_bound_4;
	reg [11:0] ori_digit_bound_5;
	reg [11:0] ori_digit_bound_6;
	reg [11:0] ori_digit_bound_7;
	reg [11:0] ori_digit_bound_8;
	reg [11:0] ori_digit_bound_9;
	reg [11:0] sqrt_digit_boundm2_1;
	reg [11:0] sqrt_digit_boundm2_2;
	reg [11:0] sqrt_digit_boundm2_3;
	reg [11:0] sqrt_digit_boundm2_4;
	reg [11:0] sqrt_digit_boundm2_5;
	reg [11:0] sqrt_digit_boundm2_6;
	reg [11:0] sqrt_digit_boundm2_7;
	reg [11:0] sqrt_digit_boundm2_8;
	reg [11:0] sqrt_digit_boundm2_9;
	reg [11:0] sqrt_digit_boundp2_1;
	reg [11:0] sqrt_digit_boundp2_2;
	reg [11:0] sqrt_digit_boundp2_3;
	reg [11:0] sqrt_digit_boundp2_4;
	reg [11:0] sqrt_digit_boundp2_5;
	reg [11:0] sqrt_digit_boundp2_6;
	reg [11:0] sqrt_digit_boundp2_7;
	reg [11:0] sqrt_digit_boundp2_8;
	reg [11:0] sqrt_digit_boundp2_9;
	wire [11:0] sqrt_digit_bound2_1;
	wire [11:0] sqrt_digit_bound2_2;
	wire [11:0] sqrt_digit_bound2_3;
	wire [11:0] sqrt_digit_bound2_4;
	wire [11:0] sqrt_digit_bound2_5;
	wire [11:0] sqrt_digit_bound2_6;
	wire [11:0] sqrt_digit_bound2_7;
	wire [11:0] sqrt_digit_bound2_8;
	wire [11:0] sqrt_digit_bound2_9;
	always @(bound_sel[6:0])
		case (bound_sel[6:0])
			7'h40: begin
				ori_digit_bound_1[11:0] = 12'h01b;
				ori_digit_bound_2[11:0] = 12'h05c;
				ori_digit_bound_3[11:0] = 12'h09d;
				ori_digit_bound_4[11:0] = 12'h0de;
				ori_digit_bound_5[11:0] = 12'h120;
				ori_digit_bound_6[11:0] = 12'h161;
				ori_digit_bound_7[11:0] = 12'h1a2;
				ori_digit_bound_8[11:0] = 12'h1e3;
				ori_digit_bound_9[11:0] = 12'h225;
			end
			7'h41: begin
				ori_digit_bound_1[11:0] = 12'h01b;
				ori_digit_bound_2[11:0] = 12'h05d;
				ori_digit_bound_3[11:0] = 12'h0a0;
				ori_digit_bound_4[11:0] = 12'h0e2;
				ori_digit_bound_5[11:0] = 12'h124;
				ori_digit_bound_6[11:0] = 12'h166;
				ori_digit_bound_7[11:0] = 12'h1a9;
				ori_digit_bound_8[11:0] = 12'h1eb;
				ori_digit_bound_9[11:0] = 12'h22d;
			end
			7'h42: begin
				ori_digit_bound_1[11:0] = 12'h01b;
				ori_digit_bound_2[11:0] = 12'h05f;
				ori_digit_bound_3[11:0] = 12'h0a2;
				ori_digit_bound_4[11:0] = 12'h0e5;
				ori_digit_bound_5[11:0] = 12'h128;
				ori_digit_bound_6[11:0] = 12'h16c;
				ori_digit_bound_7[11:0] = 12'h1af;
				ori_digit_bound_8[11:0] = 12'h1f2;
				ori_digit_bound_9[11:0] = 12'h236;
			end
			7'h43: begin
				ori_digit_bound_1[11:0] = 12'h01c;
				ori_digit_bound_2[11:0] = 12'h060;
				ori_digit_bound_3[11:0] = 12'h0a4;
				ori_digit_bound_4[11:0] = 12'h0e9;
				ori_digit_bound_5[11:0] = 12'h12d;
				ori_digit_bound_6[11:0] = 12'h171;
				ori_digit_bound_7[11:0] = 12'h1b5;
				ori_digit_bound_8[11:0] = 12'h1fa;
				ori_digit_bound_9[11:0] = 12'h23e;
			end
			7'h44: begin
				ori_digit_bound_1[11:0] = 12'h01c;
				ori_digit_bound_2[11:0] = 12'h061;
				ori_digit_bound_3[11:0] = 12'h0a7;
				ori_digit_bound_4[11:0] = 12'h0ec;
				ori_digit_bound_5[11:0] = 12'h131;
				ori_digit_bound_6[11:0] = 12'h177;
				ori_digit_bound_7[11:0] = 12'h1bc;
				ori_digit_bound_8[11:0] = 12'h201;
				ori_digit_bound_9[11:0] = 12'h246;
			end
			7'h45: begin
				ori_digit_bound_1[11:0] = 12'h01d;
				ori_digit_bound_2[11:0] = 12'h063;
				ori_digit_bound_3[11:0] = 12'h0a9;
				ori_digit_bound_4[11:0] = 12'h0ef;
				ori_digit_bound_5[11:0] = 12'h136;
				ori_digit_bound_6[11:0] = 12'h17c;
				ori_digit_bound_7[11:0] = 12'h1c2;
				ori_digit_bound_8[11:0] = 12'h208;
				ori_digit_bound_9[11:0] = 12'h24f;
			end
			7'h46: begin
				ori_digit_bound_1[11:0] = 12'h01d;
				ori_digit_bound_2[11:0] = 12'h064;
				ori_digit_bound_3[11:0] = 12'h0ac;
				ori_digit_bound_4[11:0] = 12'h0f3;
				ori_digit_bound_5[11:0] = 12'h13a;
				ori_digit_bound_6[11:0] = 12'h181;
				ori_digit_bound_7[11:0] = 12'h1c9;
				ori_digit_bound_8[11:0] = 12'h210;
				ori_digit_bound_9[11:0] = 12'h257;
			end
			7'h47: begin
				ori_digit_bound_1[11:0] = 12'h01d;
				ori_digit_bound_2[11:0] = 12'h066;
				ori_digit_bound_3[11:0] = 12'h0ae;
				ori_digit_bound_4[11:0] = 12'h0f6;
				ori_digit_bound_5[11:0] = 12'h13e;
				ori_digit_bound_6[11:0] = 12'h187;
				ori_digit_bound_7[11:0] = 12'h1cf;
				ori_digit_bound_8[11:0] = 12'h217;
				ori_digit_bound_9[11:0] = 12'h260;
			end
			7'h48: begin
				ori_digit_bound_1[11:0] = 12'h01e;
				ori_digit_bound_2[11:0] = 12'h067;
				ori_digit_bound_3[11:0] = 12'h0b0;
				ori_digit_bound_4[11:0] = 12'h0fa;
				ori_digit_bound_5[11:0] = 12'h143;
				ori_digit_bound_6[11:0] = 12'h18c;
				ori_digit_bound_7[11:0] = 12'h1d5;
				ori_digit_bound_8[11:0] = 12'h21f;
				ori_digit_bound_9[11:0] = 12'h268;
			end
			7'h49: begin
				ori_digit_bound_1[11:0] = 12'h01e;
				ori_digit_bound_2[11:0] = 12'h068;
				ori_digit_bound_3[11:0] = 12'h0b3;
				ori_digit_bound_4[11:0] = 12'h0fd;
				ori_digit_bound_5[11:0] = 12'h147;
				ori_digit_bound_6[11:0] = 12'h192;
				ori_digit_bound_7[11:0] = 12'h1dc;
				ori_digit_bound_8[11:0] = 12'h226;
				ori_digit_bound_9[11:0] = 12'h270;
			end
			7'h4a: begin
				ori_digit_bound_1[11:0] = 12'h01f;
				ori_digit_bound_2[11:0] = 12'h06a;
				ori_digit_bound_3[11:0] = 12'h0b5;
				ori_digit_bound_4[11:0] = 12'h100;
				ori_digit_bound_5[11:0] = 12'h14c;
				ori_digit_bound_6[11:0] = 12'h197;
				ori_digit_bound_7[11:0] = 12'h1e2;
				ori_digit_bound_8[11:0] = 12'h22d;
				ori_digit_bound_9[11:0] = 12'h279;
			end
			7'h4b: begin
				ori_digit_bound_1[11:0] = 12'h01f;
				ori_digit_bound_2[11:0] = 12'h06b;
				ori_digit_bound_3[11:0] = 12'h0b8;
				ori_digit_bound_4[11:0] = 12'h104;
				ori_digit_bound_5[11:0] = 12'h150;
				ori_digit_bound_6[11:0] = 12'h19c;
				ori_digit_bound_7[11:0] = 12'h1e9;
				ori_digit_bound_8[11:0] = 12'h235;
				ori_digit_bound_9[11:0] = 12'h281;
			end
			7'h4c: begin
				ori_digit_bound_1[11:0] = 12'h01f;
				ori_digit_bound_2[11:0] = 12'h06d;
				ori_digit_bound_3[11:0] = 12'h0ba;
				ori_digit_bound_4[11:0] = 12'h107;
				ori_digit_bound_5[11:0] = 12'h154;
				ori_digit_bound_6[11:0] = 12'h1a2;
				ori_digit_bound_7[11:0] = 12'h1ef;
				ori_digit_bound_8[11:0] = 12'h23c;
				ori_digit_bound_9[11:0] = 12'h28a;
			end
			7'h4d: begin
				ori_digit_bound_1[11:0] = 12'h020;
				ori_digit_bound_2[11:0] = 12'h06e;
				ori_digit_bound_3[11:0] = 12'h0bc;
				ori_digit_bound_4[11:0] = 12'h10b;
				ori_digit_bound_5[11:0] = 12'h159;
				ori_digit_bound_6[11:0] = 12'h1a7;
				ori_digit_bound_7[11:0] = 12'h1f5;
				ori_digit_bound_8[11:0] = 12'h244;
				ori_digit_bound_9[11:0] = 12'h292;
			end
			7'h4e: begin
				ori_digit_bound_1[11:0] = 12'h020;
				ori_digit_bound_2[11:0] = 12'h06f;
				ori_digit_bound_3[11:0] = 12'h0bf;
				ori_digit_bound_4[11:0] = 12'h10e;
				ori_digit_bound_5[11:0] = 12'h15d;
				ori_digit_bound_6[11:0] = 12'h1ad;
				ori_digit_bound_7[11:0] = 12'h1fc;
				ori_digit_bound_8[11:0] = 12'h24b;
				ori_digit_bound_9[11:0] = 12'h29a;
			end
			7'h4f: begin
				ori_digit_bound_1[11:0] = 12'h021;
				ori_digit_bound_2[11:0] = 12'h071;
				ori_digit_bound_3[11:0] = 12'h0c1;
				ori_digit_bound_4[11:0] = 12'h111;
				ori_digit_bound_5[11:0] = 12'h162;
				ori_digit_bound_6[11:0] = 12'h1b2;
				ori_digit_bound_7[11:0] = 12'h202;
				ori_digit_bound_8[11:0] = 12'h252;
				ori_digit_bound_9[11:0] = 12'h2a3;
			end
			7'h50: begin
				ori_digit_bound_1[11:0] = 12'h021;
				ori_digit_bound_2[11:0] = 12'h072;
				ori_digit_bound_3[11:0] = 12'h0c4;
				ori_digit_bound_4[11:0] = 12'h115;
				ori_digit_bound_5[11:0] = 12'h166;
				ori_digit_bound_6[11:0] = 12'h1b7;
				ori_digit_bound_7[11:0] = 12'h209;
				ori_digit_bound_8[11:0] = 12'h25a;
				ori_digit_bound_9[11:0] = 12'h2ab;
			end
			7'h51: begin
				ori_digit_bound_1[11:0] = 12'h021;
				ori_digit_bound_2[11:0] = 12'h074;
				ori_digit_bound_3[11:0] = 12'h0c6;
				ori_digit_bound_4[11:0] = 12'h118;
				ori_digit_bound_5[11:0] = 12'h16a;
				ori_digit_bound_6[11:0] = 12'h1bd;
				ori_digit_bound_7[11:0] = 12'h20f;
				ori_digit_bound_8[11:0] = 12'h261;
				ori_digit_bound_9[11:0] = 12'h2b4;
			end
			7'h52: begin
				ori_digit_bound_1[11:0] = 12'h022;
				ori_digit_bound_2[11:0] = 12'h075;
				ori_digit_bound_3[11:0] = 12'h0c8;
				ori_digit_bound_4[11:0] = 12'h11c;
				ori_digit_bound_5[11:0] = 12'h16f;
				ori_digit_bound_6[11:0] = 12'h1c2;
				ori_digit_bound_7[11:0] = 12'h215;
				ori_digit_bound_8[11:0] = 12'h269;
				ori_digit_bound_9[11:0] = 12'h2bc;
			end
			7'h53: begin
				ori_digit_bound_1[11:0] = 12'h022;
				ori_digit_bound_2[11:0] = 12'h076;
				ori_digit_bound_3[11:0] = 12'h0cb;
				ori_digit_bound_4[11:0] = 12'h11f;
				ori_digit_bound_5[11:0] = 12'h173;
				ori_digit_bound_6[11:0] = 12'h1c8;
				ori_digit_bound_7[11:0] = 12'h21c;
				ori_digit_bound_8[11:0] = 12'h270;
				ori_digit_bound_9[11:0] = 12'h2c4;
			end
			7'h54: begin
				ori_digit_bound_1[11:0] = 12'h023;
				ori_digit_bound_2[11:0] = 12'h078;
				ori_digit_bound_3[11:0] = 12'h0cd;
				ori_digit_bound_4[11:0] = 12'h122;
				ori_digit_bound_5[11:0] = 12'h178;
				ori_digit_bound_6[11:0] = 12'h1cd;
				ori_digit_bound_7[11:0] = 12'h222;
				ori_digit_bound_8[11:0] = 12'h277;
				ori_digit_bound_9[11:0] = 12'h2cd;
			end
			7'h55: begin
				ori_digit_bound_1[11:0] = 12'h023;
				ori_digit_bound_2[11:0] = 12'h079;
				ori_digit_bound_3[11:0] = 12'h0d0;
				ori_digit_bound_4[11:0] = 12'h126;
				ori_digit_bound_5[11:0] = 12'h17c;
				ori_digit_bound_6[11:0] = 12'h1d2;
				ori_digit_bound_7[11:0] = 12'h229;
				ori_digit_bound_8[11:0] = 12'h27f;
				ori_digit_bound_9[11:0] = 12'h2d5;
			end
			7'h56: begin
				ori_digit_bound_1[11:0] = 12'h023;
				ori_digit_bound_2[11:0] = 12'h07b;
				ori_digit_bound_3[11:0] = 12'h0d2;
				ori_digit_bound_4[11:0] = 12'h129;
				ori_digit_bound_5[11:0] = 12'h180;
				ori_digit_bound_6[11:0] = 12'h1d8;
				ori_digit_bound_7[11:0] = 12'h22f;
				ori_digit_bound_8[11:0] = 12'h286;
				ori_digit_bound_9[11:0] = 12'h2de;
			end
			7'h57: begin
				ori_digit_bound_1[11:0] = 12'h024;
				ori_digit_bound_2[11:0] = 12'h07c;
				ori_digit_bound_3[11:0] = 12'h0d4;
				ori_digit_bound_4[11:0] = 12'h12d;
				ori_digit_bound_5[11:0] = 12'h185;
				ori_digit_bound_6[11:0] = 12'h1dd;
				ori_digit_bound_7[11:0] = 12'h235;
				ori_digit_bound_8[11:0] = 12'h28e;
				ori_digit_bound_9[11:0] = 12'h2e6;
			end
			7'h58: begin
				ori_digit_bound_1[11:0] = 12'h024;
				ori_digit_bound_2[11:0] = 12'h07d;
				ori_digit_bound_3[11:0] = 12'h0d7;
				ori_digit_bound_4[11:0] = 12'h130;
				ori_digit_bound_5[11:0] = 12'h189;
				ori_digit_bound_6[11:0] = 12'h1e3;
				ori_digit_bound_7[11:0] = 12'h23c;
				ori_digit_bound_8[11:0] = 12'h295;
				ori_digit_bound_9[11:0] = 12'h2ee;
			end
			7'h59: begin
				ori_digit_bound_1[11:0] = 12'h025;
				ori_digit_bound_2[11:0] = 12'h07f;
				ori_digit_bound_3[11:0] = 12'h0d9;
				ori_digit_bound_4[11:0] = 12'h133;
				ori_digit_bound_5[11:0] = 12'h18e;
				ori_digit_bound_6[11:0] = 12'h1e8;
				ori_digit_bound_7[11:0] = 12'h242;
				ori_digit_bound_8[11:0] = 12'h29c;
				ori_digit_bound_9[11:0] = 12'h2f7;
			end
			7'h5a: begin
				ori_digit_bound_1[11:0] = 12'h025;
				ori_digit_bound_2[11:0] = 12'h080;
				ori_digit_bound_3[11:0] = 12'h0dc;
				ori_digit_bound_4[11:0] = 12'h137;
				ori_digit_bound_5[11:0] = 12'h192;
				ori_digit_bound_6[11:0] = 12'h1ed;
				ori_digit_bound_7[11:0] = 12'h249;
				ori_digit_bound_8[11:0] = 12'h2a4;
				ori_digit_bound_9[11:0] = 12'h2ff;
			end
			7'h5b: begin
				ori_digit_bound_1[11:0] = 12'h025;
				ori_digit_bound_2[11:0] = 12'h082;
				ori_digit_bound_3[11:0] = 12'h0de;
				ori_digit_bound_4[11:0] = 12'h13a;
				ori_digit_bound_5[11:0] = 12'h196;
				ori_digit_bound_6[11:0] = 12'h1f3;
				ori_digit_bound_7[11:0] = 12'h24f;
				ori_digit_bound_8[11:0] = 12'h2ab;
				ori_digit_bound_9[11:0] = 12'h308;
			end
			7'h5c: begin
				ori_digit_bound_1[11:0] = 12'h026;
				ori_digit_bound_2[11:0] = 12'h083;
				ori_digit_bound_3[11:0] = 12'h0e0;
				ori_digit_bound_4[11:0] = 12'h13e;
				ori_digit_bound_5[11:0] = 12'h19b;
				ori_digit_bound_6[11:0] = 12'h1f8;
				ori_digit_bound_7[11:0] = 12'h255;
				ori_digit_bound_8[11:0] = 12'h2b3;
				ori_digit_bound_9[11:0] = 12'h310;
			end
			7'h5d: begin
				ori_digit_bound_1[11:0] = 12'h026;
				ori_digit_bound_2[11:0] = 12'h084;
				ori_digit_bound_3[11:0] = 12'h0e3;
				ori_digit_bound_4[11:0] = 12'h141;
				ori_digit_bound_5[11:0] = 12'h19f;
				ori_digit_bound_6[11:0] = 12'h1fe;
				ori_digit_bound_7[11:0] = 12'h25c;
				ori_digit_bound_8[11:0] = 12'h2ba;
				ori_digit_bound_9[11:0] = 12'h318;
			end
			7'h5e: begin
				ori_digit_bound_1[11:0] = 12'h027;
				ori_digit_bound_2[11:0] = 12'h086;
				ori_digit_bound_3[11:0] = 12'h0e5;
				ori_digit_bound_4[11:0] = 12'h144;
				ori_digit_bound_5[11:0] = 12'h1a4;
				ori_digit_bound_6[11:0] = 12'h203;
				ori_digit_bound_7[11:0] = 12'h262;
				ori_digit_bound_8[11:0] = 12'h2c1;
				ori_digit_bound_9[11:0] = 12'h321;
			end
			7'h5f: begin
				ori_digit_bound_1[11:0] = 12'h027;
				ori_digit_bound_2[11:0] = 12'h087;
				ori_digit_bound_3[11:0] = 12'h0e8;
				ori_digit_bound_4[11:0] = 12'h148;
				ori_digit_bound_5[11:0] = 12'h1a8;
				ori_digit_bound_6[11:0] = 12'h208;
				ori_digit_bound_7[11:0] = 12'h269;
				ori_digit_bound_8[11:0] = 12'h2c9;
				ori_digit_bound_9[11:0] = 12'h329;
			end
			7'h60: begin
				ori_digit_bound_1[11:0] = 12'h027;
				ori_digit_bound_2[11:0] = 12'h089;
				ori_digit_bound_3[11:0] = 12'h0ea;
				ori_digit_bound_4[11:0] = 12'h14b;
				ori_digit_bound_5[11:0] = 12'h1ac;
				ori_digit_bound_6[11:0] = 12'h20e;
				ori_digit_bound_7[11:0] = 12'h26f;
				ori_digit_bound_8[11:0] = 12'h2d0;
				ori_digit_bound_9[11:0] = 12'h332;
			end
			7'h61: begin
				ori_digit_bound_1[11:0] = 12'h028;
				ori_digit_bound_2[11:0] = 12'h08a;
				ori_digit_bound_3[11:0] = 12'h0ec;
				ori_digit_bound_4[11:0] = 12'h14f;
				ori_digit_bound_5[11:0] = 12'h1b1;
				ori_digit_bound_6[11:0] = 12'h213;
				ori_digit_bound_7[11:0] = 12'h275;
				ori_digit_bound_8[11:0] = 12'h2d8;
				ori_digit_bound_9[11:0] = 12'h33a;
			end
			7'h62: begin
				ori_digit_bound_1[11:0] = 12'h028;
				ori_digit_bound_2[11:0] = 12'h08b;
				ori_digit_bound_3[11:0] = 12'h0ef;
				ori_digit_bound_4[11:0] = 12'h152;
				ori_digit_bound_5[11:0] = 12'h1b5;
				ori_digit_bound_6[11:0] = 12'h219;
				ori_digit_bound_7[11:0] = 12'h27c;
				ori_digit_bound_8[11:0] = 12'h2df;
				ori_digit_bound_9[11:0] = 12'h342;
			end
			7'h63: begin
				ori_digit_bound_1[11:0] = 12'h029;
				ori_digit_bound_2[11:0] = 12'h08d;
				ori_digit_bound_3[11:0] = 12'h0f1;
				ori_digit_bound_4[11:0] = 12'h155;
				ori_digit_bound_5[11:0] = 12'h1ba;
				ori_digit_bound_6[11:0] = 12'h21e;
				ori_digit_bound_7[11:0] = 12'h282;
				ori_digit_bound_8[11:0] = 12'h2e6;
				ori_digit_bound_9[11:0] = 12'h34b;
			end
			7'h64: begin
				ori_digit_bound_1[11:0] = 12'h029;
				ori_digit_bound_2[11:0] = 12'h08e;
				ori_digit_bound_3[11:0] = 12'h0f4;
				ori_digit_bound_4[11:0] = 12'h159;
				ori_digit_bound_5[11:0] = 12'h1be;
				ori_digit_bound_6[11:0] = 12'h223;
				ori_digit_bound_7[11:0] = 12'h289;
				ori_digit_bound_8[11:0] = 12'h2ee;
				ori_digit_bound_9[11:0] = 12'h353;
			end
			7'h65: begin
				ori_digit_bound_1[11:0] = 12'h029;
				ori_digit_bound_2[11:0] = 12'h090;
				ori_digit_bound_3[11:0] = 12'h0f6;
				ori_digit_bound_4[11:0] = 12'h15c;
				ori_digit_bound_5[11:0] = 12'h1c2;
				ori_digit_bound_6[11:0] = 12'h229;
				ori_digit_bound_7[11:0] = 12'h28f;
				ori_digit_bound_8[11:0] = 12'h2f5;
				ori_digit_bound_9[11:0] = 12'h35c;
			end
			7'h66: begin
				ori_digit_bound_1[11:0] = 12'h02a;
				ori_digit_bound_2[11:0] = 12'h091;
				ori_digit_bound_3[11:0] = 12'h0f8;
				ori_digit_bound_4[11:0] = 12'h160;
				ori_digit_bound_5[11:0] = 12'h1c7;
				ori_digit_bound_6[11:0] = 12'h22e;
				ori_digit_bound_7[11:0] = 12'h295;
				ori_digit_bound_8[11:0] = 12'h2fd;
				ori_digit_bound_9[11:0] = 12'h364;
			end
			7'h67: begin
				ori_digit_bound_1[11:0] = 12'h02a;
				ori_digit_bound_2[11:0] = 12'h092;
				ori_digit_bound_3[11:0] = 12'h0fb;
				ori_digit_bound_4[11:0] = 12'h163;
				ori_digit_bound_5[11:0] = 12'h1cb;
				ori_digit_bound_6[11:0] = 12'h234;
				ori_digit_bound_7[11:0] = 12'h29c;
				ori_digit_bound_8[11:0] = 12'h304;
				ori_digit_bound_9[11:0] = 12'h36c;
			end
			7'h68: begin
				ori_digit_bound_1[11:0] = 12'h02b;
				ori_digit_bound_2[11:0] = 12'h094;
				ori_digit_bound_3[11:0] = 12'h0fd;
				ori_digit_bound_4[11:0] = 12'h166;
				ori_digit_bound_5[11:0] = 12'h1d0;
				ori_digit_bound_6[11:0] = 12'h239;
				ori_digit_bound_7[11:0] = 12'h2a2;
				ori_digit_bound_8[11:0] = 12'h30b;
				ori_digit_bound_9[11:0] = 12'h375;
			end
			7'h69: begin
				ori_digit_bound_1[11:0] = 12'h02b;
				ori_digit_bound_2[11:0] = 12'h095;
				ori_digit_bound_3[11:0] = 12'h100;
				ori_digit_bound_4[11:0] = 12'h16a;
				ori_digit_bound_5[11:0] = 12'h1d4;
				ori_digit_bound_6[11:0] = 12'h23e;
				ori_digit_bound_7[11:0] = 12'h2a9;
				ori_digit_bound_8[11:0] = 12'h313;
				ori_digit_bound_9[11:0] = 12'h37d;
			end
			7'h6a: begin
				ori_digit_bound_1[11:0] = 12'h02b;
				ori_digit_bound_2[11:0] = 12'h097;
				ori_digit_bound_3[11:0] = 12'h102;
				ori_digit_bound_4[11:0] = 12'h16d;
				ori_digit_bound_5[11:0] = 12'h1d8;
				ori_digit_bound_6[11:0] = 12'h244;
				ori_digit_bound_7[11:0] = 12'h2af;
				ori_digit_bound_8[11:0] = 12'h31a;
				ori_digit_bound_9[11:0] = 12'h386;
			end
			7'h6b: begin
				ori_digit_bound_1[11:0] = 12'h02c;
				ori_digit_bound_2[11:0] = 12'h098;
				ori_digit_bound_3[11:0] = 12'h104;
				ori_digit_bound_4[11:0] = 12'h171;
				ori_digit_bound_5[11:0] = 12'h1dd;
				ori_digit_bound_6[11:0] = 12'h249;
				ori_digit_bound_7[11:0] = 12'h2b5;
				ori_digit_bound_8[11:0] = 12'h322;
				ori_digit_bound_9[11:0] = 12'h38e;
			end
			7'h6c: begin
				ori_digit_bound_1[11:0] = 12'h02c;
				ori_digit_bound_2[11:0] = 12'h099;
				ori_digit_bound_3[11:0] = 12'h107;
				ori_digit_bound_4[11:0] = 12'h174;
				ori_digit_bound_5[11:0] = 12'h1e1;
				ori_digit_bound_6[11:0] = 12'h24f;
				ori_digit_bound_7[11:0] = 12'h2bc;
				ori_digit_bound_8[11:0] = 12'h329;
				ori_digit_bound_9[11:0] = 12'h396;
			end
			7'h6d: begin
				ori_digit_bound_1[11:0] = 12'h02d;
				ori_digit_bound_2[11:0] = 12'h09b;
				ori_digit_bound_3[11:0] = 12'h109;
				ori_digit_bound_4[11:0] = 12'h177;
				ori_digit_bound_5[11:0] = 12'h1e6;
				ori_digit_bound_6[11:0] = 12'h254;
				ori_digit_bound_7[11:0] = 12'h2c2;
				ori_digit_bound_8[11:0] = 12'h330;
				ori_digit_bound_9[11:0] = 12'h39f;
			end
			7'h6e: begin
				ori_digit_bound_1[11:0] = 12'h02d;
				ori_digit_bound_2[11:0] = 12'h09c;
				ori_digit_bound_3[11:0] = 12'h10c;
				ori_digit_bound_4[11:0] = 12'h17b;
				ori_digit_bound_5[11:0] = 12'h1ea;
				ori_digit_bound_6[11:0] = 12'h259;
				ori_digit_bound_7[11:0] = 12'h2c9;
				ori_digit_bound_8[11:0] = 12'h338;
				ori_digit_bound_9[11:0] = 12'h3a7;
			end
			7'h6f: begin
				ori_digit_bound_1[11:0] = 12'h02d;
				ori_digit_bound_2[11:0] = 12'h09e;
				ori_digit_bound_3[11:0] = 12'h10e;
				ori_digit_bound_4[11:0] = 12'h17e;
				ori_digit_bound_5[11:0] = 12'h1ee;
				ori_digit_bound_6[11:0] = 12'h25f;
				ori_digit_bound_7[11:0] = 12'h2cf;
				ori_digit_bound_8[11:0] = 12'h33f;
				ori_digit_bound_9[11:0] = 12'h3b0;
			end
			7'h70: begin
				ori_digit_bound_1[11:0] = 12'h02e;
				ori_digit_bound_2[11:0] = 12'h09f;
				ori_digit_bound_3[11:0] = 12'h110;
				ori_digit_bound_4[11:0] = 12'h182;
				ori_digit_bound_5[11:0] = 12'h1f3;
				ori_digit_bound_6[11:0] = 12'h264;
				ori_digit_bound_7[11:0] = 12'h2d5;
				ori_digit_bound_8[11:0] = 12'h347;
				ori_digit_bound_9[11:0] = 12'h3b8;
			end
			7'h71: begin
				ori_digit_bound_1[11:0] = 12'h02e;
				ori_digit_bound_2[11:0] = 12'h0a0;
				ori_digit_bound_3[11:0] = 12'h113;
				ori_digit_bound_4[11:0] = 12'h185;
				ori_digit_bound_5[11:0] = 12'h1f7;
				ori_digit_bound_6[11:0] = 12'h26a;
				ori_digit_bound_7[11:0] = 12'h2dc;
				ori_digit_bound_8[11:0] = 12'h34e;
				ori_digit_bound_9[11:0] = 12'h3c0;
			end
			7'h72: begin
				ori_digit_bound_1[11:0] = 12'h02f;
				ori_digit_bound_2[11:0] = 12'h0a2;
				ori_digit_bound_3[11:0] = 12'h115;
				ori_digit_bound_4[11:0] = 12'h188;
				ori_digit_bound_5[11:0] = 12'h1fc;
				ori_digit_bound_6[11:0] = 12'h26f;
				ori_digit_bound_7[11:0] = 12'h2e2;
				ori_digit_bound_8[11:0] = 12'h355;
				ori_digit_bound_9[11:0] = 12'h3c9;
			end
			7'h73: begin
				ori_digit_bound_1[11:0] = 12'h02f;
				ori_digit_bound_2[11:0] = 12'h0a3;
				ori_digit_bound_3[11:0] = 12'h118;
				ori_digit_bound_4[11:0] = 12'h18c;
				ori_digit_bound_5[11:0] = 12'h200;
				ori_digit_bound_6[11:0] = 12'h274;
				ori_digit_bound_7[11:0] = 12'h2e9;
				ori_digit_bound_8[11:0] = 12'h35d;
				ori_digit_bound_9[11:0] = 12'h3d1;
			end
			7'h74: begin
				ori_digit_bound_1[11:0] = 12'h02f;
				ori_digit_bound_2[11:0] = 12'h0a5;
				ori_digit_bound_3[11:0] = 12'h11a;
				ori_digit_bound_4[11:0] = 12'h18f;
				ori_digit_bound_5[11:0] = 12'h204;
				ori_digit_bound_6[11:0] = 12'h27a;
				ori_digit_bound_7[11:0] = 12'h2ef;
				ori_digit_bound_8[11:0] = 12'h364;
				ori_digit_bound_9[11:0] = 12'h3da;
			end
			7'h75: begin
				ori_digit_bound_1[11:0] = 12'h030;
				ori_digit_bound_2[11:0] = 12'h0a6;
				ori_digit_bound_3[11:0] = 12'h11c;
				ori_digit_bound_4[11:0] = 12'h193;
				ori_digit_bound_5[11:0] = 12'h209;
				ori_digit_bound_6[11:0] = 12'h27f;
				ori_digit_bound_7[11:0] = 12'h2f5;
				ori_digit_bound_8[11:0] = 12'h36c;
				ori_digit_bound_9[11:0] = 12'h3e2;
			end
			7'h76: begin
				ori_digit_bound_1[11:0] = 12'h030;
				ori_digit_bound_2[11:0] = 12'h0a7;
				ori_digit_bound_3[11:0] = 12'h11f;
				ori_digit_bound_4[11:0] = 12'h196;
				ori_digit_bound_5[11:0] = 12'h20d;
				ori_digit_bound_6[11:0] = 12'h285;
				ori_digit_bound_7[11:0] = 12'h2fc;
				ori_digit_bound_8[11:0] = 12'h373;
				ori_digit_bound_9[11:0] = 12'h3ea;
			end
			7'h77: begin
				ori_digit_bound_1[11:0] = 12'h031;
				ori_digit_bound_2[11:0] = 12'h0a9;
				ori_digit_bound_3[11:0] = 12'h121;
				ori_digit_bound_4[11:0] = 12'h199;
				ori_digit_bound_5[11:0] = 12'h212;
				ori_digit_bound_6[11:0] = 12'h28a;
				ori_digit_bound_7[11:0] = 12'h302;
				ori_digit_bound_8[11:0] = 12'h37a;
				ori_digit_bound_9[11:0] = 12'h3f3;
			end
			7'h78: begin
				ori_digit_bound_1[11:0] = 12'h031;
				ori_digit_bound_2[11:0] = 12'h0aa;
				ori_digit_bound_3[11:0] = 12'h124;
				ori_digit_bound_4[11:0] = 12'h19d;
				ori_digit_bound_5[11:0] = 12'h216;
				ori_digit_bound_6[11:0] = 12'h28f;
				ori_digit_bound_7[11:0] = 12'h309;
				ori_digit_bound_8[11:0] = 12'h382;
				ori_digit_bound_9[11:0] = 12'h3fb;
			end
			7'h79: begin
				ori_digit_bound_1[11:0] = 12'h031;
				ori_digit_bound_2[11:0] = 12'h0ac;
				ori_digit_bound_3[11:0] = 12'h126;
				ori_digit_bound_4[11:0] = 12'h1a0;
				ori_digit_bound_5[11:0] = 12'h21a;
				ori_digit_bound_6[11:0] = 12'h295;
				ori_digit_bound_7[11:0] = 12'h30f;
				ori_digit_bound_8[11:0] = 12'h389;
				ori_digit_bound_9[11:0] = 12'h404;
			end
			7'h7a: begin
				ori_digit_bound_1[11:0] = 12'h032;
				ori_digit_bound_2[11:0] = 12'h0ad;
				ori_digit_bound_3[11:0] = 12'h128;
				ori_digit_bound_4[11:0] = 12'h1a4;
				ori_digit_bound_5[11:0] = 12'h21f;
				ori_digit_bound_6[11:0] = 12'h29a;
				ori_digit_bound_7[11:0] = 12'h315;
				ori_digit_bound_8[11:0] = 12'h391;
				ori_digit_bound_9[11:0] = 12'h40c;
			end
			7'h7b: begin
				ori_digit_bound_1[11:0] = 12'h032;
				ori_digit_bound_2[11:0] = 12'h0ae;
				ori_digit_bound_3[11:0] = 12'h12b;
				ori_digit_bound_4[11:0] = 12'h1a7;
				ori_digit_bound_5[11:0] = 12'h223;
				ori_digit_bound_6[11:0] = 12'h2a0;
				ori_digit_bound_7[11:0] = 12'h31c;
				ori_digit_bound_8[11:0] = 12'h398;
				ori_digit_bound_9[11:0] = 12'h414;
			end
			7'h7c: begin
				ori_digit_bound_1[11:0] = 12'h033;
				ori_digit_bound_2[11:0] = 12'h0b0;
				ori_digit_bound_3[11:0] = 12'h12d;
				ori_digit_bound_4[11:0] = 12'h1aa;
				ori_digit_bound_5[11:0] = 12'h228;
				ori_digit_bound_6[11:0] = 12'h2a5;
				ori_digit_bound_7[11:0] = 12'h322;
				ori_digit_bound_8[11:0] = 12'h39f;
				ori_digit_bound_9[11:0] = 12'h41d;
			end
			7'h7d: begin
				ori_digit_bound_1[11:0] = 12'h033;
				ori_digit_bound_2[11:0] = 12'h0b1;
				ori_digit_bound_3[11:0] = 12'h130;
				ori_digit_bound_4[11:0] = 12'h1ae;
				ori_digit_bound_5[11:0] = 12'h22c;
				ori_digit_bound_6[11:0] = 12'h2aa;
				ori_digit_bound_7[11:0] = 12'h329;
				ori_digit_bound_8[11:0] = 12'h3a7;
				ori_digit_bound_9[11:0] = 12'h425;
			end
			7'h7e: begin
				ori_digit_bound_1[11:0] = 12'h033;
				ori_digit_bound_2[11:0] = 12'h0b3;
				ori_digit_bound_3[11:0] = 12'h132;
				ori_digit_bound_4[11:0] = 12'h1b1;
				ori_digit_bound_5[11:0] = 12'h230;
				ori_digit_bound_6[11:0] = 12'h2b0;
				ori_digit_bound_7[11:0] = 12'h32f;
				ori_digit_bound_8[11:0] = 12'h3ae;
				ori_digit_bound_9[11:0] = 12'h42e;
			end
			7'h7f: begin
				ori_digit_bound_1[11:0] = 12'h034;
				ori_digit_bound_2[11:0] = 12'h0b4;
				ori_digit_bound_3[11:0] = 12'h134;
				ori_digit_bound_4[11:0] = 12'h1b5;
				ori_digit_bound_5[11:0] = 12'h235;
				ori_digit_bound_6[11:0] = 12'h2b5;
				ori_digit_bound_7[11:0] = 12'h335;
				ori_digit_bound_8[11:0] = 12'h3b6;
				ori_digit_bound_9[11:0] = 12'h436;
			end
			7'h00: begin
				ori_digit_bound_1[11:0] = 12'h034;
				ori_digit_bound_2[11:0] = 12'h0b5;
				ori_digit_bound_3[11:0] = 12'h137;
				ori_digit_bound_4[11:0] = 12'h1b8;
				ori_digit_bound_5[11:0] = 12'h239;
				ori_digit_bound_6[11:0] = 12'h2bb;
				ori_digit_bound_7[11:0] = 12'h33c;
				ori_digit_bound_8[11:0] = 12'h3bd;
				ori_digit_bound_9[11:0] = 12'h43e;
			end
			default: begin
				ori_digit_bound_1[11:0] = {12 {1'bx}};
				ori_digit_bound_2[11:0] = {12 {1'bx}};
				ori_digit_bound_3[11:0] = {12 {1'bx}};
				ori_digit_bound_4[11:0] = {12 {1'bx}};
				ori_digit_bound_5[11:0] = {12 {1'bx}};
				ori_digit_bound_6[11:0] = {12 {1'bx}};
				ori_digit_bound_7[11:0] = {12 {1'bx}};
				ori_digit_bound_8[11:0] = {12 {1'bx}};
				ori_digit_bound_9[11:0] = {12 {1'bx}};
			end
		endcase
	always @(bound_sel[6:0])
		case (bound_sel[6:0])
			7'h40: begin
				sqrt_digit_boundp2_1[11:0] = 12'h021;
				sqrt_digit_boundp2_2[11:0] = 12'h062;
				sqrt_digit_boundp2_3[11:0] = 12'h0a4;
				sqrt_digit_boundp2_4[11:0] = 12'h0e7;
				sqrt_digit_boundp2_5[11:0] = 12'h12b;
				sqrt_digit_boundp2_6[11:0] = 12'h170;
				sqrt_digit_boundp2_7[11:0] = 12'h1b6;
				sqrt_digit_boundp2_8[11:0] = 12'h1fd;
				sqrt_digit_boundp2_9[11:0] = 12'h245;
			end
			7'h50: begin
				sqrt_digit_boundp2_1[11:0] = 12'h029;
				sqrt_digit_boundp2_2[11:0] = 12'h07a;
				sqrt_digit_boundp2_3[11:0] = 12'h0cc;
				sqrt_digit_boundp2_4[11:0] = 12'h11f;
				sqrt_digit_boundp2_5[11:0] = 12'h173;
				sqrt_digit_boundp2_6[11:0] = 12'h1c8;
				sqrt_digit_boundp2_7[11:0] = 12'h21e;
				sqrt_digit_boundp2_8[11:0] = 12'h275;
				sqrt_digit_boundp2_9[11:0] = 12'h2cd;
			end
			7'h60: begin
				sqrt_digit_boundp2_1[11:0] = 12'h031;
				sqrt_digit_boundp2_2[11:0] = 12'h092;
				sqrt_digit_boundp2_3[11:0] = 12'h0f4;
				sqrt_digit_boundp2_4[11:0] = 12'h157;
				sqrt_digit_boundp2_5[11:0] = 12'h1bb;
				sqrt_digit_boundp2_6[11:0] = 12'h220;
				sqrt_digit_boundp2_7[11:0] = 12'h286;
				sqrt_digit_boundp2_8[11:0] = 12'h2ed;
				sqrt_digit_boundp2_9[11:0] = 12'h355;
			end
			7'h70: begin
				sqrt_digit_boundp2_1[11:0] = 12'h039;
				sqrt_digit_boundp2_2[11:0] = 12'h0aa;
				sqrt_digit_boundp2_3[11:0] = 12'h11c;
				sqrt_digit_boundp2_4[11:0] = 12'h18f;
				sqrt_digit_boundp2_5[11:0] = 12'h203;
				sqrt_digit_boundp2_6[11:0] = 12'h278;
				sqrt_digit_boundp2_7[11:0] = 12'h2ee;
				sqrt_digit_boundp2_8[11:0] = 12'h365;
				sqrt_digit_boundp2_9[11:0] = 12'h3dd;
			end
			7'h00: begin
				sqrt_digit_boundp2_1[11:0] = 12'h041;
				sqrt_digit_boundp2_2[11:0] = 12'h0c2;
				sqrt_digit_boundp2_3[11:0] = 12'h144;
				sqrt_digit_boundp2_4[11:0] = 12'h1c7;
				sqrt_digit_boundp2_5[11:0] = 12'h24b;
				sqrt_digit_boundp2_6[11:0] = 12'h2d0;
				sqrt_digit_boundp2_7[11:0] = 12'h356;
				sqrt_digit_boundp2_8[11:0] = 12'h3dd;
				sqrt_digit_boundp2_9[11:0] = 12'h465;
			end
			default: begin
				sqrt_digit_boundp2_1[11:0] = {12 {1'bx}};
				sqrt_digit_boundp2_2[11:0] = {12 {1'bx}};
				sqrt_digit_boundp2_3[11:0] = {12 {1'bx}};
				sqrt_digit_boundp2_4[11:0] = {12 {1'bx}};
				sqrt_digit_boundp2_5[11:0] = {12 {1'bx}};
				sqrt_digit_boundp2_6[11:0] = {12 {1'bx}};
				sqrt_digit_boundp2_7[11:0] = {12 {1'bx}};
				sqrt_digit_boundp2_8[11:0] = {12 {1'bx}};
				sqrt_digit_boundp2_9[11:0] = {12 {1'bx}};
			end
		endcase
	always @(bound_sel[6:0])
		case (bound_sel[6:0])
			7'h40: begin
				sqrt_digit_boundm2_1[11:0] = 12'h020;
				sqrt_digit_boundm2_2[11:0] = 12'h05f;
				sqrt_digit_boundm2_3[11:0] = 12'h09d;
				sqrt_digit_boundm2_4[11:0] = 12'h0da;
				sqrt_digit_boundm2_5[11:0] = 12'h116;
				sqrt_digit_boundm2_6[11:0] = 12'h151;
				sqrt_digit_boundm2_7[11:0] = 12'h18b;
				sqrt_digit_boundm2_8[11:0] = 12'h1c4;
				sqrt_digit_boundm2_9[11:0] = 12'h1fc;
			end
			7'h50: begin
				sqrt_digit_boundm2_1[11:0] = 12'h028;
				sqrt_digit_boundm2_2[11:0] = 12'h077;
				sqrt_digit_boundm2_3[11:0] = 12'h0c5;
				sqrt_digit_boundm2_4[11:0] = 12'h112;
				sqrt_digit_boundm2_5[11:0] = 12'h15e;
				sqrt_digit_boundm2_6[11:0] = 12'h1a9;
				sqrt_digit_boundm2_7[11:0] = 12'h1f3;
				sqrt_digit_boundm2_8[11:0] = 12'h23c;
				sqrt_digit_boundm2_9[11:0] = 12'h284;
			end
			7'h60: begin
				sqrt_digit_boundm2_1[11:0] = 12'h030;
				sqrt_digit_boundm2_2[11:0] = 12'h08f;
				sqrt_digit_boundm2_3[11:0] = 12'h0ed;
				sqrt_digit_boundm2_4[11:0] = 12'h14a;
				sqrt_digit_boundm2_5[11:0] = 12'h1a6;
				sqrt_digit_boundm2_6[11:0] = 12'h201;
				sqrt_digit_boundm2_7[11:0] = 12'h25b;
				sqrt_digit_boundm2_8[11:0] = 12'h2b4;
				sqrt_digit_boundm2_9[11:0] = 12'h30c;
			end
			7'h70: begin
				sqrt_digit_boundm2_1[11:0] = 12'h038;
				sqrt_digit_boundm2_2[11:0] = 12'h0a7;
				sqrt_digit_boundm2_3[11:0] = 12'h115;
				sqrt_digit_boundm2_4[11:0] = 12'h182;
				sqrt_digit_boundm2_5[11:0] = 12'h1ee;
				sqrt_digit_boundm2_6[11:0] = 12'h259;
				sqrt_digit_boundm2_7[11:0] = 12'h2c3;
				sqrt_digit_boundm2_8[11:0] = 12'h32c;
				sqrt_digit_boundm2_9[11:0] = 12'h394;
			end
			7'h00: begin
				sqrt_digit_boundm2_1[11:0] = 12'h040;
				sqrt_digit_boundm2_2[11:0] = 12'h0bf;
				sqrt_digit_boundm2_3[11:0] = 12'h13d;
				sqrt_digit_boundm2_4[11:0] = 12'h1ba;
				sqrt_digit_boundm2_5[11:0] = 12'h236;
				sqrt_digit_boundm2_6[11:0] = 12'h2b1;
				sqrt_digit_boundm2_7[11:0] = 12'h32b;
				sqrt_digit_boundm2_8[11:0] = 12'h3a4;
				sqrt_digit_boundm2_9[11:0] = 12'h41c;
			end
			default: begin
				sqrt_digit_boundm2_1[11:0] = {12 {1'bx}};
				sqrt_digit_boundm2_2[11:0] = {12 {1'bx}};
				sqrt_digit_boundm2_3[11:0] = {12 {1'bx}};
				sqrt_digit_boundm2_4[11:0] = {12 {1'bx}};
				sqrt_digit_boundm2_5[11:0] = {12 {1'bx}};
				sqrt_digit_boundm2_6[11:0] = {12 {1'bx}};
				sqrt_digit_boundm2_7[11:0] = {12 {1'bx}};
				sqrt_digit_boundm2_8[11:0] = {12 {1'bx}};
				sqrt_digit_boundm2_9[11:0] = {12 {1'bx}};
			end
		endcase
	assign sqrt_digit_bound2_1[11:0] = (sqrt_secd_round_sign ? sqrt_digit_boundm2_1[11:0] : sqrt_digit_boundp2_1[11:0]);
	assign sqrt_digit_bound2_2[11:0] = (sqrt_secd_round_sign ? sqrt_digit_boundm2_2[11:0] : sqrt_digit_boundp2_2[11:0]);
	assign sqrt_digit_bound2_3[11:0] = (sqrt_secd_round_sign ? sqrt_digit_boundm2_3[11:0] : sqrt_digit_boundp2_3[11:0]);
	assign sqrt_digit_bound2_4[11:0] = (sqrt_secd_round_sign ? sqrt_digit_boundm2_4[11:0] : sqrt_digit_boundp2_4[11:0]);
	assign sqrt_digit_bound2_5[11:0] = (sqrt_secd_round_sign ? sqrt_digit_boundm2_5[11:0] : sqrt_digit_boundp2_5[11:0]);
	assign sqrt_digit_bound2_6[11:0] = (sqrt_secd_round_sign ? sqrt_digit_boundm2_6[11:0] : sqrt_digit_boundp2_6[11:0]);
	assign sqrt_digit_bound2_7[11:0] = (sqrt_secd_round_sign ? sqrt_digit_boundm2_7[11:0] : sqrt_digit_boundp2_7[11:0]);
	assign sqrt_digit_bound2_8[11:0] = (sqrt_secd_round_sign ? sqrt_digit_boundm2_8[11:0] : sqrt_digit_boundp2_8[11:0]);
	assign sqrt_digit_bound2_9[11:0] = (sqrt_secd_round_sign ? sqrt_digit_boundm2_9[11:0] : sqrt_digit_boundp2_9[11:0]);
	assign digit_bound_1[11:0] = (sqrt_first_round ? 12'h002 : (sqrt_secd_round ? sqrt_digit_bound2_1[11:0] : ori_digit_bound_1[11:0]));
	assign digit_bound_2[11:0] = (sqrt_first_round ? 12'h010 : (sqrt_secd_round ? sqrt_digit_bound2_2[11:0] : ori_digit_bound_2[11:0]));
	assign digit_bound_3[11:0] = (sqrt_first_round ? 12'h035 : (sqrt_secd_round ? sqrt_digit_bound2_3[11:0] : ori_digit_bound_3[11:0]));
	assign digit_bound_4[11:0] = (sqrt_first_round ? 12'h05f : (sqrt_secd_round ? sqrt_digit_bound2_4[11:0] : ori_digit_bound_4[11:0]));
	assign digit_bound_5[11:0] = (sqrt_first_round ? 12'h0a0 : (sqrt_secd_round ? sqrt_digit_bound2_5[11:0] : ori_digit_bound_5[11:0]));
	assign digit_bound_6[11:0] = (sqrt_first_round ? 12'h0f0 : (sqrt_secd_round ? sqrt_digit_bound2_6[11:0] : ori_digit_bound_6[11:0]));
	assign digit_bound_7[11:0] = (sqrt_first_round ? 12'h14f : (sqrt_secd_round ? sqrt_digit_bound2_7[11:0] : ori_digit_bound_7[11:0]));
	assign digit_bound_8[11:0] = (sqrt_first_round ? 12'h1c2 : (sqrt_secd_round ? sqrt_digit_bound2_8[11:0] : ori_digit_bound_8[11:0]));
	assign digit_bound_9[11:0] = (sqrt_first_round ? 12'h23a : (sqrt_secd_round ? sqrt_digit_bound2_9[11:0] : ori_digit_bound_9[11:0]));
endmodule
module ct_vfdsu_srt_radix16_with_sqrt (
	cp0_vfpu_icg_en,
	cp0_yy_clk_en,
	cpurst_b,
	forever_cpuclk,
	initial_bound_sel_in,
	initial_divisor_in,
	initial_remainder_in,
	initial_srt_en,
	initial_srt_sel_div_in,
	initial_srt_sel_sqrt_in,
	pad_yy_icg_scan_en,
	srt_first_round,
	srt_remainder,
	srt_remainder_out,
	srt_remainder_sign,
	srt_secd_round,
	srt_sm_on,
	total_qt_rt,
	vdiv_qt_rt
);
	input wire cp0_vfpu_icg_en;
	input wire cp0_yy_clk_en;
	input wire cpurst_b;
	input wire forever_cpuclk;
	input wire [6:0] initial_bound_sel_in;
	input wire [55:0] initial_divisor_in;
	input wire [60:0] initial_remainder_in;
	input wire initial_srt_en;
	input wire initial_srt_sel_div_in;
	input wire initial_srt_sel_sqrt_in;
	input wire pad_yy_icg_scan_en;
	input wire srt_first_round;
	input wire srt_secd_round;
	input wire srt_sm_on;
	output reg [60:0] srt_remainder;
	output wire [59:0] srt_remainder_out;
	output wire srt_remainder_sign;
	output reg [57:0] total_qt_rt;
	output wire [57:0] vdiv_qt_rt;
	reg [6:0] bound_sel;
	reg [60:0] cur_rem;
	reg [57:0] qt_rt_const_shift_std;
	reg [55:0] srt_divisor;
	reg [60:0] srt_remainder_minus;
	reg [60:0] srt_remainder_minus_nxt;
	reg srt_sel_div;
	reg srt_sel_sqrt;
	reg [57:0] total_qt_rt_minus;
	reg [57:0] total_qt_rt_minus_next;
	reg [57:0] total_qt_rt_next;
	wire bound1_cmp_sign;
	wire bound2_cmp_sign;
	wire bound3_cmp_sign;
	wire bound4_cmp_sign;
	wire bound5_cmp_sign;
	wire bound6_cmp_sign;
	wire bound7_cmp_sign;
	wire bound8_cmp_sign;
	wire bound9_cmp_sign;
	wire [8:0] bound_cmp_sign;
	wire [60:0] cur_rem_1;
	wire [60:0] cur_rem_2;
	wire [60:0] cur_rem_3;
	wire [60:0] cur_rem_4;
	wire [60:0] cur_rem_5;
	wire [60:0] cur_rem_6;
	wire [60:0] cur_rem_7;
	wire [60:0] cur_rem_8;
	wire [60:0] cur_rem_9;
	wire [11:0] digit_bound_1;
	wire [11:0] digit_bound_2;
	wire [11:0] digit_bound_3;
	wire [11:0] digit_bound_4;
	wire [11:0] digit_bound_5;
	wire [11:0] digit_bound_6;
	wire [11:0] digit_bound_7;
	wire [11:0] digit_bound_8;
	wire [11:0] digit_bound_9;
	wire [60:0] div_qt_1_rem_add_op1;
	wire [60:0] div_qt_2_rem_add_op1;
	wire [60:0] div_qt_3_rem_add_op1_0;
	wire [60:0] div_qt_3_rem_add_op1_1;
	wire [60:0] div_qt_4_rem_add_op1;
	wire [60:0] div_qt_5_rem_add_op1_0;
	wire [60:0] div_qt_5_rem_add_op1_1;
	wire [60:0] div_qt_6_rem_add_op1_0;
	wire [60:0] div_qt_6_rem_add_op1_1;
	wire [60:0] div_qt_7_rem_add_op1_0;
	wire [60:0] div_qt_7_rem_add_op1_1;
	wire [60:0] div_qt_8_rem_add_op1;
	wire [60:0] div_qt_9_rem_add_op1_0;
	wire [60:0] div_qt_9_rem_add_op1_1;
	wire [60:0] div_qt_r1_rem_add_op1;
	wire [60:0] div_qt_r2_rem_add_op1;
	wire [60:0] div_qt_r3_rem_add_op1_0;
	wire [60:0] div_qt_r3_rem_add_op1_1;
	wire [60:0] div_qt_r4_rem_add_op1;
	wire [60:0] div_qt_r5_rem_add_op1_0;
	wire [60:0] div_qt_r5_rem_add_op1_1;
	wire [60:0] div_qt_r6_rem_add_op1_0;
	wire [60:0] div_qt_r6_rem_add_op1_1;
	wire [60:0] div_qt_r7_rem_add_op1_0;
	wire [60:0] div_qt_r7_rem_add_op1_1;
	wire [60:0] div_qt_r8_rem_add_op1;
	wire [60:0] div_qt_r9_rem_add_op1_0;
	wire [60:0] div_qt_r9_rem_add_op1_1;
	wire [60:0] div_rem_add1_op1;
	wire [60:0] div_rem_add2_op1;
	wire [60:0] div_rem_add3_op1_0;
	wire [60:0] div_rem_add3_op1_1;
	wire [60:0] div_rem_add4_op1;
	wire [60:0] div_rem_add5_op1_0;
	wire [60:0] div_rem_add5_op1_1;
	wire [60:0] div_rem_add6_op1_0;
	wire [60:0] div_rem_add6_op1_1;
	wire [60:0] div_rem_add7_op1_0;
	wire [60:0] div_rem_add7_op1_1;
	wire [60:0] div_rem_add8_op1;
	wire [60:0] div_rem_add9_op1_0;
	wire [60:0] div_rem_add9_op1_1;
	wire [11:0] part_rem;
	wire [62:0] qt_rt_const_q1;
	wire [62:0] qt_rt_const_q10;
	wire [62:0] qt_rt_const_q11;
	wire [62:0] qt_rt_const_q112;
	wire [62:0] qt_rt_const_q12;
	wire [62:0] qt_rt_const_q128;
	wire [62:0] qt_rt_const_q13;
	wire [62:0] qt_rt_const_q14;
	wire [62:0] qt_rt_const_q15;
	wire [62:0] qt_rt_const_q16;
	wire [62:0] qt_rt_const_q17;
	wire [62:0] qt_rt_const_q192;
	wire [62:0] qt_rt_const_q2;
	wire [62:0] qt_rt_const_q23;
	wire [62:0] qt_rt_const_q24;
	wire [62:0] qt_rt_const_q27;
	wire [62:0] qt_rt_const_q3;
	wire [62:0] qt_rt_const_q31;
	wire [62:0] qt_rt_const_q32;
	wire [62:0] qt_rt_const_q4;
	wire [62:0] qt_rt_const_q44;
	wire [62:0] qt_rt_const_q5;
	wire [62:0] qt_rt_const_q56;
	wire [62:0] qt_rt_const_q6;
	wire [62:0] qt_rt_const_q60;
	wire [62:0] qt_rt_const_q64;
	wire [62:0] qt_rt_const_q7;
	wire [62:0] qt_rt_const_q8;
	wire [62:0] qt_rt_const_q80;
	wire [62:0] qt_rt_const_q9;
	wire [57:0] qt_rt_const_shift_std_next;
	wire [60:0] rem_add1_op1;
	wire [60:0] rem_add2_op1;
	wire [60:0] rem_add3_op1_0;
	wire [60:0] rem_add3_op1_1;
	wire [60:0] rem_add4_op1;
	wire [60:0] rem_add5_op1_0;
	wire [60:0] rem_add5_op1_1;
	wire [60:0] rem_add6_op1_0;
	wire [60:0] rem_add6_op1_1;
	wire [60:0] rem_add7_op1_0;
	wire [60:0] rem_add7_op1_1;
	wire [60:0] rem_add8_op1;
	wire [60:0] rem_add9_op1_0;
	wire [60:0] rem_add9_op1_1;
	wire [60:0] rem_minus_minus_6;
	wire rem_sign;
	wire [60:0] remainder_minus_nor_nxt_0;
	wire [60:0] remainder_minus_nor_nxt_1;
	wire [60:0] remainder_minus_nor_nxt_2;
	wire [60:0] remainder_minus_nor_nxt_3;
	wire [60:0] remainder_minus_nor_nxt_4;
	wire [60:0] remainder_minus_nor_nxt_5;
	wire [60:0] remainder_minus_nor_nxt_6;
	wire [60:0] remainder_minus_nor_nxt_7;
	wire [60:0] remainder_minus_nor_nxt_8;
	wire [60:0] remainder_minus_nor_nxt_9;
	wire [60:0] remainder_minus_shift;
	wire [60:0] remainder_shift;
	wire sqrt_first_round;
	wire [60:0] sqrt_qt_1_rem_add_op1;
	wire [60:0] sqrt_qt_2_rem_add_op1;
	wire [60:0] sqrt_qt_3_rem_add_op1_0;
	wire [60:0] sqrt_qt_3_rem_add_op1_1;
	wire [60:0] sqrt_qt_4_rem_add_op1;
	wire [60:0] sqrt_qt_5_rem_add_op1_0;
	wire [60:0] sqrt_qt_5_rem_add_op1_1;
	wire [60:0] sqrt_qt_6_rem_add_op1_0;
	wire [60:0] sqrt_qt_6_rem_add_op1_1;
	wire [60:0] sqrt_qt_7_rem_add_op1_0;
	wire [60:0] sqrt_qt_7_rem_add_op1_1;
	wire [60:0] sqrt_qt_8_rem_add_op1;
	wire [60:0] sqrt_qt_9_rem_add_op1_0;
	wire [60:0] sqrt_qt_9_rem_add_op1_1;
	wire [60:0] sqrt_qt_r1_rem_add_op1;
	wire [60:0] sqrt_qt_r2_rem_add_op1;
	wire [60:0] sqrt_qt_r3_rem_add_op1_0;
	wire [60:0] sqrt_qt_r3_rem_add_op1_1;
	wire [60:0] sqrt_qt_r4_rem_add_op1;
	wire [60:0] sqrt_qt_r5_rem_add_op1_0;
	wire [60:0] sqrt_qt_r5_rem_add_op1_1;
	wire [60:0] sqrt_qt_r6_rem_add_op1_0;
	wire [60:0] sqrt_qt_r6_rem_add_op1_1;
	wire [60:0] sqrt_qt_r7_rem_add_op1_0;
	wire [60:0] sqrt_qt_r7_rem_add_op1_1;
	wire [60:0] sqrt_qt_r8_rem_add_op1;
	wire [60:0] sqrt_qt_r9_rem_add_op1_0;
	wire [60:0] sqrt_qt_r9_rem_add_op1_1;
	wire [60:0] sqrt_rem_add1_op1;
	wire [60:0] sqrt_rem_add2_op1;
	wire [60:0] sqrt_rem_add3_op1_0;
	wire [60:0] sqrt_rem_add3_op1_1;
	wire [60:0] sqrt_rem_add4_op1;
	wire [60:0] sqrt_rem_add5_op1_0;
	wire [60:0] sqrt_rem_add5_op1_1;
	wire [60:0] sqrt_rem_add6_op1_0;
	wire [60:0] sqrt_rem_add6_op1_1;
	wire [60:0] sqrt_rem_add7_op1_0;
	wire [60:0] sqrt_rem_add7_op1_1;
	wire [60:0] sqrt_rem_add8_op1;
	wire [60:0] sqrt_rem_add9_op1_0;
	wire [60:0] sqrt_rem_add9_op1_1;
	wire sqrt_secd_round;
	wire sqrt_secd_round_sign;
	wire srt_div_clk;
	wire srt_div_clk_en;
	wire srt_qt_rem_clk;
	wire srt_qt_rem_clk_en;
	wire [60:0] srt_remainder_nxt;
	parameter DATA_WIDTH = 56;
	parameter REM_WIDTH = 61;
	parameter QT_WIDTH = 58;
	assign srt_qt_rem_clk_en = initial_srt_en || srt_sm_on;
	gated_clk_cell x_srt_qt_rem_clk(
		.clk_in(forever_cpuclk),
		.clk_out(srt_qt_rem_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(srt_qt_rem_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	assign srt_div_clk_en = initial_srt_en;
	gated_clk_cell x_srt_div_clk(
		.clk_in(forever_cpuclk),
		.clk_out(srt_div_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(srt_div_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	always @(posedge srt_qt_rem_clk or negedge cpurst_b)
		if (!cpurst_b)
			srt_remainder[REM_WIDTH - 1:0] <= {REM_WIDTH {1'b0}};
		else if (initial_srt_en)
			srt_remainder[REM_WIDTH - 1:0] <= initial_remainder_in[REM_WIDTH - 1:0];
		else if (srt_sm_on)
			srt_remainder[REM_WIDTH - 1:0] <= srt_remainder_nxt[REM_WIDTH - 1:0];
		else
			srt_remainder[REM_WIDTH - 1:0] <= srt_remainder[REM_WIDTH - 1:0];
	always @(posedge srt_div_clk or negedge cpurst_b)
		if (!cpurst_b)
			srt_divisor[DATA_WIDTH - 1:0] <= {DATA_WIDTH {1'b0}};
		else if (initial_srt_en)
			srt_divisor[DATA_WIDTH - 1:0] <= initial_divisor_in[DATA_WIDTH - 1:0];
		else
			srt_divisor[DATA_WIDTH - 1:0] <= srt_divisor[DATA_WIDTH - 1:0];
	always @(posedge srt_qt_rem_clk or negedge cpurst_b)
		if (!cpurst_b)
			bound_sel[6:0] <= {7 {1'b0}};
		else if (initial_srt_en)
			bound_sel[6:0] <= initial_bound_sel_in[6:0];
		else if (srt_sm_on && srt_sel_sqrt)
			bound_sel[6:0] <= total_qt_rt_next[QT_WIDTH - 2:QT_WIDTH - 8];
		else
			bound_sel[6:0] <= bound_sel[6:0];
	always @(posedge srt_div_clk or negedge cpurst_b)
		if (!cpurst_b)
			srt_sel_div <= 1'b0;
		else if (initial_srt_en)
			srt_sel_div <= initial_srt_sel_div_in;
		else
			srt_sel_div <= srt_sel_div;
	always @(posedge srt_div_clk or negedge cpurst_b)
		if (!cpurst_b)
			srt_sel_sqrt <= 1'b0;
		else if (initial_srt_en)
			srt_sel_sqrt <= initial_srt_sel_sqrt_in;
		else
			srt_sel_sqrt <= srt_sel_sqrt;
	always @(posedge srt_qt_rem_clk or negedge cpurst_b)
		if (!cpurst_b) begin
			qt_rt_const_shift_std[QT_WIDTH - 1:0] <= {QT_WIDTH {1'b0}};
			total_qt_rt[QT_WIDTH - 1:0] <= {QT_WIDTH {1'b0}};
			total_qt_rt_minus[QT_WIDTH - 1:0] <= {QT_WIDTH {1'b0}};
		end
		else if (initial_srt_en) begin
			qt_rt_const_shift_std[QT_WIDTH - 1:0] <= {4'b0001, {QT_WIDTH - 4 {1'b0}}};
			total_qt_rt[QT_WIDTH - 1:0] <= {QT_WIDTH {1'b0}};
			total_qt_rt_minus[QT_WIDTH - 1:0] <= {QT_WIDTH {1'b0}};
		end
		else if (srt_sm_on) begin
			qt_rt_const_shift_std[QT_WIDTH - 1:0] <= qt_rt_const_shift_std_next[QT_WIDTH - 1:0];
			total_qt_rt[QT_WIDTH - 1:0] <= total_qt_rt_next[QT_WIDTH - 1:0];
			total_qt_rt_minus[QT_WIDTH - 1:0] <= total_qt_rt_minus_next[QT_WIDTH - 1:0];
		end
		else begin
			qt_rt_const_shift_std[QT_WIDTH - 1:0] <= qt_rt_const_shift_std[QT_WIDTH - 1:0];
			total_qt_rt[QT_WIDTH - 1:0] <= total_qt_rt[QT_WIDTH - 1:0];
			total_qt_rt_minus[QT_WIDTH - 1:0] <= total_qt_rt_minus[QT_WIDTH - 1:0];
		end
	assign vdiv_qt_rt[QT_WIDTH - 1:0] = (srt_remainder[REM_WIDTH - 1] ? total_qt_rt_minus[QT_WIDTH - 1:0] : total_qt_rt[QT_WIDTH - 1:0]);
	assign qt_rt_const_shift_std_next[QT_WIDTH - 1:0] = {4'b0000, qt_rt_const_shift_std[QT_WIDTH - 1:4]};
	ct_vfdsu_srt_radix16_bound_table x_ct_vfdsu_srt_radix16_bound_table(
		.bound_sel(bound_sel),
		.digit_bound_1(digit_bound_1),
		.digit_bound_2(digit_bound_2),
		.digit_bound_3(digit_bound_3),
		.digit_bound_4(digit_bound_4),
		.digit_bound_5(digit_bound_5),
		.digit_bound_6(digit_bound_6),
		.digit_bound_7(digit_bound_7),
		.digit_bound_8(digit_bound_8),
		.digit_bound_9(digit_bound_9),
		.sqrt_first_round(sqrt_first_round),
		.sqrt_secd_round(sqrt_secd_round),
		.sqrt_secd_round_sign(sqrt_secd_round_sign)
	);
	assign sqrt_first_round = srt_sel_sqrt && srt_first_round;
	assign sqrt_secd_round = srt_sel_sqrt && srt_secd_round;
	assign sqrt_secd_round_sign = rem_sign;
	assign rem_sign = srt_remainder[REM_WIDTH - 1];
	assign part_rem[11:0] = (rem_sign ? ~srt_remainder[REM_WIDTH - 5:REM_WIDTH - 16] : srt_remainder[REM_WIDTH - 5:REM_WIDTH - 16]);
	assign bound1_cmp_sign = part_rem[11:0] < digit_bound_1[11:0];
	assign bound2_cmp_sign = part_rem[11:0] < digit_bound_2[11:0];
	assign bound3_cmp_sign = part_rem[11:0] < digit_bound_3[11:0];
	assign bound4_cmp_sign = part_rem[11:0] < digit_bound_4[11:0];
	assign bound5_cmp_sign = part_rem[11:0] < digit_bound_5[11:0];
	assign bound6_cmp_sign = part_rem[11:0] < digit_bound_6[11:0];
	assign bound7_cmp_sign = part_rem[11:0] < digit_bound_7[11:0];
	assign bound8_cmp_sign = part_rem[11:0] < digit_bound_8[11:0];
	assign bound9_cmp_sign = part_rem[11:0] < digit_bound_9[11:0];
	assign qt_rt_const_q1[REM_WIDTH + 1:0] = {5'b00000, qt_rt_const_shift_std[QT_WIDTH - 1:0]};
	assign qt_rt_const_q2[REM_WIDTH + 1:0] = {4'b0000, qt_rt_const_shift_std[QT_WIDTH - 1:0], 1'b0};
	assign qt_rt_const_q4[REM_WIDTH + 1:0] = {3'b000, qt_rt_const_shift_std[QT_WIDTH - 1:0], 2'b00};
	assign qt_rt_const_q8[REM_WIDTH + 1:0] = {2'b00, qt_rt_const_shift_std[QT_WIDTH - 1:0], 3'b000};
	assign qt_rt_const_q16[REM_WIDTH + 1:0] = {1'b0, qt_rt_const_shift_std[QT_WIDTH - 1:0], 4'b0000};
	assign qt_rt_const_q32[REM_WIDTH + 1:0] = {qt_rt_const_shift_std[QT_WIDTH - 1:0], 5'b00000};
	assign qt_rt_const_q64[REM_WIDTH + 1:0] = {qt_rt_const_shift_std[QT_WIDTH - 2:0], 6'b000000};
	assign qt_rt_const_q128[REM_WIDTH + 1:0] = {qt_rt_const_shift_std[QT_WIDTH - 3:0], 7'b0000000};
	assign qt_rt_const_q3[REM_WIDTH + 1:0] = qt_rt_const_q1[REM_WIDTH + 1:0] | qt_rt_const_q2[REM_WIDTH + 1:0];
	assign qt_rt_const_q5[REM_WIDTH + 1:0] = qt_rt_const_q1[REM_WIDTH + 1:0] | qt_rt_const_q4[REM_WIDTH + 1:0];
	assign qt_rt_const_q6[REM_WIDTH + 1:0] = qt_rt_const_q2[REM_WIDTH + 1:0] | qt_rt_const_q4[REM_WIDTH + 1:0];
	assign qt_rt_const_q7[REM_WIDTH + 1:0] = (qt_rt_const_q1[REM_WIDTH + 1:0] | qt_rt_const_q2[REM_WIDTH + 1:0]) | qt_rt_const_q4[REM_WIDTH + 1:0];
	assign qt_rt_const_q9[REM_WIDTH + 1:0] = qt_rt_const_q1[REM_WIDTH + 1:0] | qt_rt_const_q8[REM_WIDTH + 1:0];
	assign qt_rt_const_q10[REM_WIDTH + 1:0] = qt_rt_const_q2[REM_WIDTH + 1:0] | qt_rt_const_q8[REM_WIDTH + 1:0];
	assign qt_rt_const_q11[REM_WIDTH + 1:0] = (qt_rt_const_q1[REM_WIDTH + 1:0] | qt_rt_const_q2[REM_WIDTH + 1:0]) | qt_rt_const_q8[REM_WIDTH + 1:0];
	assign qt_rt_const_q12[REM_WIDTH + 1:0] = qt_rt_const_q4[REM_WIDTH + 1:0] | qt_rt_const_q8[REM_WIDTH + 1:0];
	assign qt_rt_const_q13[REM_WIDTH + 1:0] = (qt_rt_const_q1[REM_WIDTH + 1:0] | qt_rt_const_q4[REM_WIDTH + 1:0]) | qt_rt_const_q8[REM_WIDTH + 1:0];
	assign qt_rt_const_q14[REM_WIDTH + 1:0] = (qt_rt_const_q2[REM_WIDTH + 1:0] | qt_rt_const_q4[REM_WIDTH + 1:0]) | qt_rt_const_q8[REM_WIDTH + 1:0];
	assign qt_rt_const_q15[REM_WIDTH + 1:0] = ((qt_rt_const_q1[REM_WIDTH + 1:0] | qt_rt_const_q2[REM_WIDTH + 1:0]) | qt_rt_const_q4[REM_WIDTH + 1:0]) | qt_rt_const_q8[REM_WIDTH + 1:0];
	assign qt_rt_const_q17[REM_WIDTH + 1:0] = qt_rt_const_q1[REM_WIDTH + 1:0] | qt_rt_const_q16[REM_WIDTH + 1:0];
	assign qt_rt_const_q23[REM_WIDTH + 1:0] = ((qt_rt_const_q1[REM_WIDTH + 1:0] | qt_rt_const_q2[REM_WIDTH + 1:0]) | qt_rt_const_q4[REM_WIDTH + 1:0]) | qt_rt_const_q16[REM_WIDTH + 1:0];
	assign qt_rt_const_q24[REM_WIDTH + 1:0] = qt_rt_const_q8[REM_WIDTH + 1:0] | qt_rt_const_q16[REM_WIDTH + 1:0];
	assign qt_rt_const_q27[REM_WIDTH + 1:0] = ((qt_rt_const_q1[REM_WIDTH + 1:0] | qt_rt_const_q2[REM_WIDTH + 1:0]) | qt_rt_const_q8[REM_WIDTH + 1:0]) | qt_rt_const_q16[REM_WIDTH + 1:0];
	assign qt_rt_const_q31[REM_WIDTH + 1:0] = (((qt_rt_const_q1[REM_WIDTH + 1:0] | qt_rt_const_q2[REM_WIDTH + 1:0]) | qt_rt_const_q4[REM_WIDTH + 1:0]) | qt_rt_const_q8[REM_WIDTH + 1:0]) | qt_rt_const_q16[REM_WIDTH + 1:0];
	assign qt_rt_const_q44[REM_WIDTH + 1:0] = (qt_rt_const_q4[REM_WIDTH + 1:0] | qt_rt_const_q8[REM_WIDTH + 1:0]) | qt_rt_const_q32[REM_WIDTH + 1:0];
	assign qt_rt_const_q56[REM_WIDTH + 1:0] = (qt_rt_const_q8[REM_WIDTH + 1:0] | qt_rt_const_q16[REM_WIDTH + 1:0]) | qt_rt_const_q32[REM_WIDTH + 1:0];
	assign qt_rt_const_q60[REM_WIDTH + 1:0] = ((qt_rt_const_q4[REM_WIDTH + 1:0] | qt_rt_const_q8[REM_WIDTH + 1:0]) | qt_rt_const_q16[REM_WIDTH + 1:0]) | qt_rt_const_q32[REM_WIDTH + 1:0];
	assign qt_rt_const_q80[REM_WIDTH + 1:0] = qt_rt_const_q16[REM_WIDTH + 1:0] | qt_rt_const_q64[REM_WIDTH + 1:0];
	assign qt_rt_const_q112[REM_WIDTH + 1:0] = (qt_rt_const_q16[REM_WIDTH + 1:0] | qt_rt_const_q32[REM_WIDTH + 1:0]) | qt_rt_const_q64[REM_WIDTH + 1:0];
	assign qt_rt_const_q192[REM_WIDTH + 1:0] = qt_rt_const_q64[REM_WIDTH + 1:0] | qt_rt_const_q128[REM_WIDTH + 1:0];
	assign sqrt_qt_r1_rem_add_op1[REM_WIDTH - 1:0] = {4'b0000, total_qt_rt_minus[QT_WIDTH - 1:1]} | qt_rt_const_q31[REM_WIDTH + 1:2];
	assign sqrt_qt_r2_rem_add_op1[REM_WIDTH - 1:0] = {3'b000, total_qt_rt_minus[QT_WIDTH - 1:0]} | qt_rt_const_q60[REM_WIDTH + 1:2];
	assign sqrt_qt_r4_rem_add_op1[REM_WIDTH - 1:0] = {2'b00, total_qt_rt_minus[QT_WIDTH - 1:0], 1'b0} | qt_rt_const_q112[REM_WIDTH + 1:2];
	assign sqrt_qt_r8_rem_add_op1[REM_WIDTH - 1:0] = {1'b0, total_qt_rt_minus[QT_WIDTH - 1:0], 2'b00} | qt_rt_const_q192[REM_WIDTH + 1:2];
	assign sqrt_qt_r3_rem_add_op1_0[REM_WIDTH - 1:0] = sqrt_qt_r2_rem_add_op1[REM_WIDTH - 1:0];
	assign sqrt_qt_r3_rem_add_op1_1[REM_WIDTH - 1:0] = {4'b0000, total_qt_rt_minus[QT_WIDTH - 1:1]} | qt_rt_const_q27[REM_WIDTH + 1:2];
	assign sqrt_qt_r5_rem_add_op1_0[REM_WIDTH - 1:0] = sqrt_qt_r4_rem_add_op1[REM_WIDTH - 1:0];
	assign sqrt_qt_r5_rem_add_op1_1[REM_WIDTH - 1:0] = {4'b0000, total_qt_rt_minus[QT_WIDTH - 1:1]} | qt_rt_const_q23[REM_WIDTH + 1:2];
	assign sqrt_qt_r6_rem_add_op1_0[REM_WIDTH - 1:0] = sqrt_qt_r4_rem_add_op1[REM_WIDTH - 1:0];
	assign sqrt_qt_r6_rem_add_op1_1[REM_WIDTH - 1:0] = {3'b000, total_qt_rt_minus[QT_WIDTH - 1:0]} | qt_rt_const_q44[REM_WIDTH + 1:2];
	assign sqrt_qt_r7_rem_add_op1_0[REM_WIDTH - 1:0] = sqrt_qt_r8_rem_add_op1[REM_WIDTH - 1:0];
	assign sqrt_qt_r7_rem_add_op1_1[REM_WIDTH - 1:0] = ~({4'b0000, total_qt_rt_minus[QT_WIDTH - 1:1]} | qt_rt_const_q17[REM_WIDTH + 1:2]);
	assign sqrt_qt_r9_rem_add_op1_0[REM_WIDTH - 1:0] = sqrt_qt_r8_rem_add_op1[REM_WIDTH - 1:0];
	assign sqrt_qt_r9_rem_add_op1_1[REM_WIDTH - 1:0] = {4'b0000, total_qt_rt_minus[QT_WIDTH - 1:1]} | qt_rt_const_q15[REM_WIDTH + 1:2];
	assign sqrt_qt_1_rem_add_op1[REM_WIDTH - 1:0] = ~({4'b0000, total_qt_rt[QT_WIDTH - 1:1]} | qt_rt_const_q1[REM_WIDTH + 1:2]);
	assign sqrt_qt_2_rem_add_op1[REM_WIDTH - 1:0] = ~({3'b000, total_qt_rt[QT_WIDTH - 1:0]} | qt_rt_const_q4[REM_WIDTH + 1:2]);
	assign sqrt_qt_4_rem_add_op1[REM_WIDTH - 1:0] = ~({2'b00, total_qt_rt[QT_WIDTH - 1:0], 1'b0} | qt_rt_const_q16[REM_WIDTH + 1:2]);
	assign sqrt_qt_8_rem_add_op1[REM_WIDTH - 1:0] = ~({1'b0, total_qt_rt[QT_WIDTH - 1:0], 2'b00} | qt_rt_const_q64[REM_WIDTH + 1:2]);
	assign sqrt_qt_3_rem_add_op1_0[REM_WIDTH - 1:0] = ~({3'b000, total_qt_rt[QT_WIDTH - 1:0]} | qt_rt_const_q8[REM_WIDTH + 1:2]);
	assign sqrt_qt_3_rem_add_op1_1[REM_WIDTH - 1:0] = sqrt_qt_1_rem_add_op1[REM_WIDTH - 1:0];
	assign sqrt_qt_5_rem_add_op1_0[REM_WIDTH - 1:0] = ~({2'b00, total_qt_rt[QT_WIDTH - 1:0], 1'b0} | qt_rt_const_q24[REM_WIDTH + 1:2]);
	assign sqrt_qt_5_rem_add_op1_1[REM_WIDTH - 1:0] = sqrt_qt_1_rem_add_op1[REM_WIDTH - 1:0];
	assign sqrt_qt_6_rem_add_op1_0[REM_WIDTH - 1:0] = ~({2'b00, total_qt_rt[QT_WIDTH - 1:0], 1'b0} | qt_rt_const_q32[REM_WIDTH + 1:2]);
	assign sqrt_qt_6_rem_add_op1_1[REM_WIDTH - 1:0] = sqrt_qt_2_rem_add_op1[REM_WIDTH - 1:0];
	assign sqrt_qt_7_rem_add_op1_0[REM_WIDTH - 1:0] = ~({1'b0, total_qt_rt[QT_WIDTH - 1:0], 2'b00} | qt_rt_const_q56[REM_WIDTH + 1:2]);
	assign sqrt_qt_7_rem_add_op1_1[REM_WIDTH - 1:0] = {4'b0000, total_qt_rt[QT_WIDTH - 1:1]} | qt_rt_const_q7[REM_WIDTH + 1:2];
	assign sqrt_qt_9_rem_add_op1_0[REM_WIDTH - 1:0] = ~({1'b0, total_qt_rt[QT_WIDTH - 1:0], 2'b00} | qt_rt_const_q80[REM_WIDTH + 1:2]);
	assign sqrt_qt_9_rem_add_op1_1[REM_WIDTH - 1:0] = sqrt_qt_1_rem_add_op1[REM_WIDTH - 1:0];
	assign sqrt_rem_add1_op1[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r1_rem_add_op1[REM_WIDTH - 1:0] : sqrt_qt_1_rem_add_op1[REM_WIDTH - 1:0]);
	assign sqrt_rem_add2_op1[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r2_rem_add_op1[REM_WIDTH - 1:0] : sqrt_qt_2_rem_add_op1[REM_WIDTH - 1:0]);
	assign sqrt_rem_add4_op1[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r4_rem_add_op1[REM_WIDTH - 1:0] : sqrt_qt_4_rem_add_op1[REM_WIDTH - 1:0]);
	assign sqrt_rem_add8_op1[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r8_rem_add_op1[REM_WIDTH - 1:0] : sqrt_qt_8_rem_add_op1[REM_WIDTH - 1:0]);
	assign sqrt_rem_add3_op1_0[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r3_rem_add_op1_0[REM_WIDTH - 1:0] : sqrt_qt_3_rem_add_op1_0[REM_WIDTH - 1:0]);
	assign sqrt_rem_add3_op1_1[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r3_rem_add_op1_1[REM_WIDTH - 1:0] : sqrt_qt_3_rem_add_op1_1[REM_WIDTH - 1:0]);
	assign sqrt_rem_add5_op1_0[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r5_rem_add_op1_0[REM_WIDTH - 1:0] : sqrt_qt_5_rem_add_op1_0[REM_WIDTH - 1:0]);
	assign sqrt_rem_add5_op1_1[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r5_rem_add_op1_1[REM_WIDTH - 1:0] : sqrt_qt_5_rem_add_op1_1[REM_WIDTH - 1:0]);
	assign sqrt_rem_add6_op1_0[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r6_rem_add_op1_0[REM_WIDTH - 1:0] : sqrt_qt_6_rem_add_op1_0[REM_WIDTH - 1:0]);
	assign sqrt_rem_add6_op1_1[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r6_rem_add_op1_1[REM_WIDTH - 1:0] : sqrt_qt_6_rem_add_op1_1[REM_WIDTH - 1:0]);
	assign sqrt_rem_add7_op1_0[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r7_rem_add_op1_0[REM_WIDTH - 1:0] : sqrt_qt_7_rem_add_op1_0[REM_WIDTH - 1:0]);
	assign sqrt_rem_add7_op1_1[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r7_rem_add_op1_1[REM_WIDTH - 1:0] : sqrt_qt_7_rem_add_op1_1[REM_WIDTH - 1:0]);
	assign sqrt_rem_add9_op1_0[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r9_rem_add_op1_0[REM_WIDTH - 1:0] : sqrt_qt_9_rem_add_op1_0[REM_WIDTH - 1:0]);
	assign sqrt_rem_add9_op1_1[REM_WIDTH - 1:0] = (rem_sign ? sqrt_qt_r9_rem_add_op1_1[REM_WIDTH - 1:0] : sqrt_qt_9_rem_add_op1_1[REM_WIDTH - 1:0]);
	assign div_qt_r1_rem_add_op1[REM_WIDTH - 1:0] = {5'b00000, srt_divisor[DATA_WIDTH - 1:0]};
	assign div_qt_r2_rem_add_op1[REM_WIDTH - 1:0] = {4'b0000, srt_divisor[DATA_WIDTH - 1:0], 1'b0};
	assign div_qt_r4_rem_add_op1[REM_WIDTH - 1:0] = {3'b000, srt_divisor[DATA_WIDTH - 1:0], 2'b00};
	assign div_qt_r8_rem_add_op1[REM_WIDTH - 1:0] = {2'b00, srt_divisor[DATA_WIDTH - 1:0], 3'b000};
	assign div_qt_r3_rem_add_op1_0[REM_WIDTH - 1:0] = div_qt_r2_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_r3_rem_add_op1_1[REM_WIDTH - 1:0] = div_qt_r1_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_r5_rem_add_op1_0[REM_WIDTH - 1:0] = div_qt_r4_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_r5_rem_add_op1_1[REM_WIDTH - 1:0] = div_qt_r1_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_r6_rem_add_op1_0[REM_WIDTH - 1:0] = div_qt_r4_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_r6_rem_add_op1_1[REM_WIDTH - 1:0] = div_qt_r2_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_r7_rem_add_op1_0[REM_WIDTH - 1:0] = div_qt_r8_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_r7_rem_add_op1_1[REM_WIDTH - 1:0] = ~div_qt_r1_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_r9_rem_add_op1_0[REM_WIDTH - 1:0] = div_qt_r8_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_r9_rem_add_op1_1[REM_WIDTH - 1:0] = div_qt_r1_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_1_rem_add_op1[REM_WIDTH - 1:0] = ~div_qt_r1_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_2_rem_add_op1[REM_WIDTH - 1:0] = ~div_qt_r2_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_4_rem_add_op1[REM_WIDTH - 1:0] = ~div_qt_r4_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_8_rem_add_op1[REM_WIDTH - 1:0] = ~div_qt_r8_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_3_rem_add_op1_0[REM_WIDTH - 1:0] = div_qt_2_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_3_rem_add_op1_1[REM_WIDTH - 1:0] = div_qt_1_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_5_rem_add_op1_0[REM_WIDTH - 1:0] = div_qt_4_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_5_rem_add_op1_1[REM_WIDTH - 1:0] = div_qt_1_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_6_rem_add_op1_0[REM_WIDTH - 1:0] = div_qt_4_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_6_rem_add_op1_1[REM_WIDTH - 1:0] = div_qt_2_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_7_rem_add_op1_0[REM_WIDTH - 1:0] = div_qt_8_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_7_rem_add_op1_1[REM_WIDTH - 1:0] = ~div_qt_1_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_9_rem_add_op1_0[REM_WIDTH - 1:0] = div_qt_8_rem_add_op1[REM_WIDTH - 1:0];
	assign div_qt_9_rem_add_op1_1[REM_WIDTH - 1:0] = div_qt_1_rem_add_op1[REM_WIDTH - 1:0];
	assign div_rem_add1_op1[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r1_rem_add_op1[REM_WIDTH - 1:0] : div_qt_1_rem_add_op1[REM_WIDTH - 1:0]);
	assign div_rem_add2_op1[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r2_rem_add_op1[REM_WIDTH - 1:0] : div_qt_2_rem_add_op1[REM_WIDTH - 1:0]);
	assign div_rem_add4_op1[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r4_rem_add_op1[REM_WIDTH - 1:0] : div_qt_4_rem_add_op1[REM_WIDTH - 1:0]);
	assign div_rem_add8_op1[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r8_rem_add_op1[REM_WIDTH - 1:0] : div_qt_8_rem_add_op1[REM_WIDTH - 1:0]);
	assign div_rem_add3_op1_0[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r3_rem_add_op1_0[REM_WIDTH - 1:0] : div_qt_3_rem_add_op1_0[REM_WIDTH - 1:0]);
	assign div_rem_add3_op1_1[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r3_rem_add_op1_1[REM_WIDTH - 1:0] : div_qt_3_rem_add_op1_1[REM_WIDTH - 1:0]);
	assign div_rem_add5_op1_0[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r5_rem_add_op1_0[REM_WIDTH - 1:0] : div_qt_5_rem_add_op1_0[REM_WIDTH - 1:0]);
	assign div_rem_add5_op1_1[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r5_rem_add_op1_1[REM_WIDTH - 1:0] : div_qt_5_rem_add_op1_1[REM_WIDTH - 1:0]);
	assign div_rem_add6_op1_0[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r6_rem_add_op1_0[REM_WIDTH - 1:0] : div_qt_6_rem_add_op1_0[REM_WIDTH - 1:0]);
	assign div_rem_add6_op1_1[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r6_rem_add_op1_1[REM_WIDTH - 1:0] : div_qt_6_rem_add_op1_1[REM_WIDTH - 1:0]);
	assign div_rem_add7_op1_0[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r7_rem_add_op1_0[REM_WIDTH - 1:0] : div_qt_7_rem_add_op1_0[REM_WIDTH - 1:0]);
	assign div_rem_add7_op1_1[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r7_rem_add_op1_1[REM_WIDTH - 1:0] : div_qt_7_rem_add_op1_1[REM_WIDTH - 1:0]);
	assign div_rem_add9_op1_0[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r9_rem_add_op1_0[REM_WIDTH - 1:0] : div_qt_9_rem_add_op1_0[REM_WIDTH - 1:0]);
	assign div_rem_add9_op1_1[REM_WIDTH - 1:0] = (rem_sign ? div_qt_r9_rem_add_op1_1[REM_WIDTH - 1:0] : div_qt_9_rem_add_op1_1[REM_WIDTH - 1:0]);
	assign rem_add1_op1[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add1_op1[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add1_op1[REM_WIDTH - 1:0]);
	assign rem_add2_op1[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add2_op1[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add2_op1[REM_WIDTH - 1:0]);
	assign rem_add4_op1[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add4_op1[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add4_op1[REM_WIDTH - 1:0]);
	assign rem_add8_op1[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add8_op1[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add8_op1[REM_WIDTH - 1:0]);
	assign rem_add3_op1_0[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add3_op1_0[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add3_op1_0[REM_WIDTH - 1:0]);
	assign rem_add3_op1_1[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add3_op1_1[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add3_op1_1[REM_WIDTH - 1:0]);
	assign rem_add5_op1_0[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add5_op1_0[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add5_op1_0[REM_WIDTH - 1:0]);
	assign rem_add5_op1_1[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add5_op1_1[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add5_op1_1[REM_WIDTH - 1:0]);
	assign rem_add6_op1_0[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add6_op1_0[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add6_op1_0[REM_WIDTH - 1:0]);
	assign rem_add6_op1_1[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add6_op1_1[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add6_op1_1[REM_WIDTH - 1:0]);
	assign rem_add7_op1_0[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add7_op1_0[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add7_op1_0[REM_WIDTH - 1:0]);
	assign rem_add7_op1_1[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add7_op1_1[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add7_op1_1[REM_WIDTH - 1:0]);
	assign rem_add9_op1_0[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add9_op1_0[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add9_op1_0[REM_WIDTH - 1:0]);
	assign rem_add9_op1_1[REM_WIDTH - 1:0] = ({REM_WIDTH {srt_sel_div}} & div_rem_add9_op1_1[REM_WIDTH - 1:0]) | ({REM_WIDTH {srt_sel_sqrt}} & sqrt_rem_add9_op1_1[REM_WIDTH - 1:0]);
	assign remainder_shift[REM_WIDTH - 1:0] = {srt_remainder[REM_WIDTH - 5:0], 4'b0000};
	assign cur_rem_1[REM_WIDTH - 1:0] = $unsigned(($signed(remainder_shift[REM_WIDTH - 1:0]) + $signed(rem_add1_op1[REM_WIDTH - 1:0])) + $signed({{REM_WIDTH - 1 {1'b0}}, ~rem_sign}));
	assign cur_rem_2[REM_WIDTH - 1:0] = $unsigned(($signed(remainder_shift[REM_WIDTH - 1:0]) + $signed(rem_add2_op1[REM_WIDTH - 1:0])) + $signed({{REM_WIDTH - 1 {1'b0}}, ~rem_sign}));
	assign cur_rem_4[REM_WIDTH - 1:0] = $unsigned(($signed(remainder_shift[REM_WIDTH - 1:0]) + $signed(rem_add4_op1[REM_WIDTH - 1:0])) + $signed({{REM_WIDTH - 1 {1'b0}}, ~rem_sign}));
	assign cur_rem_8[REM_WIDTH - 1:0] = $unsigned(($signed(remainder_shift[REM_WIDTH - 1:0]) + $signed(rem_add8_op1[REM_WIDTH - 1:0])) + $signed({{REM_WIDTH - 1 {1'b0}}, ~rem_sign}));
	assign cur_rem_3[REM_WIDTH - 1:0] = $unsigned((($signed(remainder_shift[REM_WIDTH - 1:0]) + $signed(rem_add3_op1_0[REM_WIDTH - 1:0])) + $signed(rem_add3_op1_1[REM_WIDTH - 1:0])) + $signed({{REM_WIDTH - 2 {1'b0}}, ~rem_sign, 1'b0}));
	assign cur_rem_5[REM_WIDTH - 1:0] = $unsigned((($signed(remainder_shift[REM_WIDTH - 1:0]) + $signed(rem_add5_op1_0[REM_WIDTH - 1:0])) + $signed(rem_add5_op1_1[REM_WIDTH - 1:0])) + $signed({{REM_WIDTH - 2 {1'b0}}, ~rem_sign, 1'b0}));
	assign cur_rem_6[REM_WIDTH - 1:0] = $unsigned((($signed(remainder_shift[REM_WIDTH - 1:0]) + $signed(rem_add6_op1_0[REM_WIDTH - 1:0])) + $signed(rem_add6_op1_1[REM_WIDTH - 1:0])) + $signed({{REM_WIDTH - 2 {1'b0}}, ~rem_sign, 1'b0}));
	assign cur_rem_7[REM_WIDTH - 1:0] = $unsigned((($signed(remainder_shift[REM_WIDTH - 1:0]) + $signed(rem_add7_op1_0[REM_WIDTH - 1:0])) + $signed(rem_add7_op1_1[REM_WIDTH - 1:0])) + $signed({{REM_WIDTH - 1 {1'b0}}, 1'b1}));
	assign cur_rem_9[REM_WIDTH - 1:0] = $unsigned((($signed(remainder_shift[REM_WIDTH - 1:0]) + $signed(rem_add9_op1_0[REM_WIDTH - 1:0])) + $signed(rem_add9_op1_1[REM_WIDTH - 1:0])) + $signed({{REM_WIDTH - 2 {1'b0}}, ~rem_sign, 1'b0}));
	assign bound_cmp_sign[8:0] = {bound1_cmp_sign, bound2_cmp_sign, bound3_cmp_sign, bound4_cmp_sign, bound5_cmp_sign, bound6_cmp_sign, bound7_cmp_sign, bound8_cmp_sign, bound9_cmp_sign};
	always @(rem_sign or bound_cmp_sign[8:0] or qt_rt_const_q10[57:0] or qt_rt_const_q6[57:0] or qt_rt_const_q12[57:0] or qt_rt_const_q13[57:0] or qt_rt_const_q5[57:0] or qt_rt_const_q9[57:0] or qt_rt_const_q8[57:0] or total_qt_rt_minus[57:0] or qt_rt_const_q4[57:0] or qt_rt_const_q2[57:0] or qt_rt_const_q15[57:0] or qt_rt_const_q1[57:0] or qt_rt_const_q7[57:0] or qt_rt_const_q14[57:0] or qt_rt_const_q3[57:0] or qt_rt_const_q11[57:0] or total_qt_rt[57:0])
		case ({rem_sign, bound_cmp_sign[8:0]})
			10'b0111111111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q15[QT_WIDTH - 1:0];
			end
			10'b0011111111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q1[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0];
			end
			10'b0001111111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q2[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q1[QT_WIDTH - 1:0];
			end
			10'b0000111111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q3[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q2[QT_WIDTH - 1:0];
			end
			10'b0000011111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q4[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q3[QT_WIDTH - 1:0];
			end
			10'b0000001111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q5[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q4[QT_WIDTH - 1:0];
			end
			10'b0000000111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q6[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q5[QT_WIDTH - 1:0];
			end
			10'b0000000011: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q7[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q6[QT_WIDTH - 1:0];
			end
			10'b0000000001: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q8[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q7[QT_WIDTH - 1:0];
			end
			10'b0000000000: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q9[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0] | qt_rt_const_q8[QT_WIDTH - 1:0];
			end
			10'b1111111111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q15[QT_WIDTH - 1:0];
			end
			10'b1011111111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q15[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q14[QT_WIDTH - 1:0];
			end
			10'b1001111111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q14[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q13[QT_WIDTH - 1:0];
			end
			10'b1000111111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q13[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q12[QT_WIDTH - 1:0];
			end
			10'b1000011111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q12[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q11[QT_WIDTH - 1:0];
			end
			10'b1000001111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q11[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q10[QT_WIDTH - 1:0];
			end
			10'b1000000111: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q10[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q9[QT_WIDTH - 1:0];
			end
			10'b1000000011: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q9[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q8[QT_WIDTH - 1:0];
			end
			10'b1000000001: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q8[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q7[QT_WIDTH - 1:0];
			end
			10'b1000000000: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q7[QT_WIDTH - 1:0];
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = total_qt_rt_minus[QT_WIDTH - 1:0] | qt_rt_const_q6[QT_WIDTH - 1:0];
			end
			default: begin
				total_qt_rt_next[QT_WIDTH - 1:0] = {QT_WIDTH {1'bx}};
				total_qt_rt_minus_next[QT_WIDTH - 1:0] = {QT_WIDTH {1'bx}};
			end
		endcase
	always @(cur_rem_2[60:0] or remainder_shift[60:0] or bound_cmp_sign[8:0] or cur_rem_6[60:0] or cur_rem_8[60:0] or cur_rem_3[60:0] or cur_rem_7[60:0] or cur_rem_4[60:0] or cur_rem_5[60:0] or cur_rem_9[60:0] or cur_rem_1[60:0])
		case (bound_cmp_sign[8:0])
			9'b111111111: cur_rem[REM_WIDTH - 1:0] = remainder_shift[REM_WIDTH - 1:0];
			9'b011111111: cur_rem[REM_WIDTH - 1:0] = cur_rem_1[REM_WIDTH - 1:0];
			9'b001111111: cur_rem[REM_WIDTH - 1:0] = cur_rem_2[REM_WIDTH - 1:0];
			9'b000111111: cur_rem[REM_WIDTH - 1:0] = cur_rem_3[REM_WIDTH - 1:0];
			9'b000011111: cur_rem[REM_WIDTH - 1:0] = cur_rem_4[REM_WIDTH - 1:0];
			9'b000001111: cur_rem[REM_WIDTH - 1:0] = cur_rem_5[REM_WIDTH - 1:0];
			9'b000000111: cur_rem[REM_WIDTH - 1:0] = cur_rem_6[REM_WIDTH - 1:0];
			9'b000000011: cur_rem[REM_WIDTH - 1:0] = cur_rem_7[REM_WIDTH - 1:0];
			9'b000000001: cur_rem[REM_WIDTH - 1:0] = cur_rem_8[REM_WIDTH - 1:0];
			9'b000000000: cur_rem[REM_WIDTH - 1:0] = cur_rem_9[REM_WIDTH - 1:0];
			default: cur_rem[REM_WIDTH - 1:0] = {REM_WIDTH {1'bx}};
		endcase
	assign srt_remainder_nxt[REM_WIDTH - 1:0] = cur_rem[REM_WIDTH - 1:0];
	assign srt_remainder_sign = srt_remainder_nxt[REM_WIDTH - 1];
	always @(posedge srt_qt_rem_clk or negedge cpurst_b)
		if (!cpurst_b)
			srt_remainder_minus[REM_WIDTH - 1:0] <= {REM_WIDTH {1'b0}};
		else if (srt_sm_on)
			srt_remainder_minus[REM_WIDTH - 1:0] <= srt_remainder_minus_nxt[REM_WIDTH - 1:0];
		else
			srt_remainder_minus[REM_WIDTH - 1:0] <= srt_remainder_minus[REM_WIDTH - 1:0];
	assign srt_remainder_out[REM_WIDTH - 2:0] = (srt_remainder[REM_WIDTH - 1] ? srt_remainder_minus[REM_WIDTH - 2:0] : srt_remainder[REM_WIDTH - 2:0]);
	assign remainder_minus_shift[REM_WIDTH - 1:0] = {srt_remainder_minus[REM_WIDTH - 5:0], 4'b0000};
	assign rem_minus_minus_6[REM_WIDTH - 1:0] = $unsigned(($signed(remainder_minus_shift[REM_WIDTH - 1:0]) - $signed({div_qt_r4_rem_add_op1[REM_WIDTH - 1:0]})) - $signed({div_qt_r2_rem_add_op1[REM_WIDTH - 1:0]}));
	assign remainder_minus_nor_nxt_0[REM_WIDTH - 1:0] = (rem_sign ? cur_rem_1[REM_WIDTH - 1:0] : remainder_minus_shift[REM_WIDTH - 1:0]);
	assign remainder_minus_nor_nxt_1[REM_WIDTH - 1:0] = (rem_sign ? cur_rem_2[REM_WIDTH - 1:0] : remainder_shift[REM_WIDTH - 1:0]);
	assign remainder_minus_nor_nxt_2[REM_WIDTH - 1:0] = (rem_sign ? cur_rem_3[REM_WIDTH - 1:0] : cur_rem_1[REM_WIDTH - 1:0]);
	assign remainder_minus_nor_nxt_3[REM_WIDTH - 1:0] = (rem_sign ? cur_rem_4[REM_WIDTH - 1:0] : cur_rem_2[REM_WIDTH - 1:0]);
	assign remainder_minus_nor_nxt_4[REM_WIDTH - 1:0] = (rem_sign ? cur_rem_5[REM_WIDTH - 1:0] : cur_rem_3[REM_WIDTH - 1:0]);
	assign remainder_minus_nor_nxt_5[REM_WIDTH - 1:0] = (rem_sign ? cur_rem_6[REM_WIDTH - 1:0] : cur_rem_4[REM_WIDTH - 1:0]);
	assign remainder_minus_nor_nxt_6[REM_WIDTH - 1:0] = (rem_sign ? cur_rem_7[REM_WIDTH - 1:0] : cur_rem_5[REM_WIDTH - 1:0]);
	assign remainder_minus_nor_nxt_7[REM_WIDTH - 1:0] = (rem_sign ? cur_rem_8[REM_WIDTH - 1:0] : cur_rem_6[REM_WIDTH - 1:0]);
	assign remainder_minus_nor_nxt_8[REM_WIDTH - 1:0] = (rem_sign ? cur_rem_9[REM_WIDTH - 1:0] : cur_rem_7[REM_WIDTH - 1:0]);
	assign remainder_minus_nor_nxt_9[REM_WIDTH - 1:0] = (rem_sign ? rem_minus_minus_6[REM_WIDTH - 1:0] : cur_rem_8[REM_WIDTH - 1:0]);
	always @(bound_cmp_sign[8:0] or remainder_minus_nor_nxt_7[60:0] or remainder_minus_nor_nxt_1[60:0] or remainder_minus_nor_nxt_4[60:0] or remainder_minus_nor_nxt_5[60:0] or remainder_minus_nor_nxt_2[60:0] or remainder_minus_nor_nxt_9[60:0] or remainder_minus_nor_nxt_8[60:0] or remainder_minus_nor_nxt_0[60:0] or remainder_minus_nor_nxt_3[60:0] or remainder_minus_nor_nxt_6[60:0])
		case ({bound_cmp_sign[8:0]})
			9'b111111111: srt_remainder_minus_nxt[REM_WIDTH - 1:0] = remainder_minus_nor_nxt_0[REM_WIDTH - 1:0];
			9'b011111111: srt_remainder_minus_nxt[REM_WIDTH - 1:0] = remainder_minus_nor_nxt_1[REM_WIDTH - 1:0];
			9'b001111111: srt_remainder_minus_nxt[REM_WIDTH - 1:0] = remainder_minus_nor_nxt_2[REM_WIDTH - 1:0];
			9'b000111111: srt_remainder_minus_nxt[REM_WIDTH - 1:0] = remainder_minus_nor_nxt_3[REM_WIDTH - 1:0];
			9'b000011111: srt_remainder_minus_nxt[REM_WIDTH - 1:0] = remainder_minus_nor_nxt_4[REM_WIDTH - 1:0];
			9'b000001111: srt_remainder_minus_nxt[REM_WIDTH - 1:0] = remainder_minus_nor_nxt_5[REM_WIDTH - 1:0];
			9'b000000111: srt_remainder_minus_nxt[REM_WIDTH - 1:0] = remainder_minus_nor_nxt_6[REM_WIDTH - 1:0];
			9'b000000011: srt_remainder_minus_nxt[REM_WIDTH - 1:0] = remainder_minus_nor_nxt_7[REM_WIDTH - 1:0];
			9'b000000001: srt_remainder_minus_nxt[REM_WIDTH - 1:0] = remainder_minus_nor_nxt_8[REM_WIDTH - 1:0];
			9'b000000000: srt_remainder_minus_nxt[REM_WIDTH - 1:0] = remainder_minus_nor_nxt_9[REM_WIDTH - 1:0];
			default: srt_remainder_minus_nxt[REM_WIDTH - 1:0] = {REM_WIDTH {1'bx}};
		endcase
endmodule
module ct_vfdsu_srt (
	cp0_vfpu_icg_en,
	cp0_yy_clk_en,
	cpurst_b,
	ex1_div,
	ex1_divisor,
	ex1_pipedown,
	ex1_remainder,
	ex1_sqrt,
	ex2_pipedown,
	ex2_srt_first_round,
	forever_cpuclk,
	pad_yy_icg_scan_en,
	srt_ctrl_rem_zero,
	srt_ctrl_skip_srt,
	srt_secd_round,
	srt_sm_on,
	total_qt_rt_58,
	vfdsu_ex2_div,
	vfdsu_ex2_double,
	vfdsu_ex2_dz,
	vfdsu_ex2_expnt_add0,
	vfdsu_ex2_expnt_add1,
	vfdsu_ex2_nv,
	vfdsu_ex2_of_rm_lfn,
	vfdsu_ex2_op0_norm,
	vfdsu_ex2_op1_norm,
	vfdsu_ex2_qnan_f,
	vfdsu_ex2_qnan_sign,
	vfdsu_ex2_result_inf,
	vfdsu_ex2_result_qnan,
	vfdsu_ex2_result_sign,
	vfdsu_ex2_result_zero,
	vfdsu_ex2_rm,
	vfdsu_ex2_single,
	vfdsu_ex2_half,
	vfdsu_ex2_bfloat,
	vfdsu_ex2_sqrt,
	vfdsu_ex2_srt_skip,
	vfdsu_ex3_doub_expnt_rst,
	vfdsu_ex3_double,
	vfdsu_ex3_dz,
	vfdsu_ex3_half_expnt_rst,
	vfdsu_ex3_bfloat_expnt_rst,
	vfdsu_ex3_id_srt_skip,
	vfdsu_ex3_nv,
	vfdsu_ex3_of,
	vfdsu_ex3_potnt_of,
	vfdsu_ex3_potnt_uf,
	vfdsu_ex3_qnan_f,
	vfdsu_ex3_qnan_sign,
	vfdsu_ex3_rem_sign,
	vfdsu_ex3_rem_zero,
	vfdsu_ex3_result_denorm_round_add_num,
	vfdsu_ex3_result_inf,
	vfdsu_ex3_result_lfn,
	vfdsu_ex3_result_qnan,
	vfdsu_ex3_result_sign,
	vfdsu_ex3_result_zero,
	vfdsu_ex3_rm,
	vfdsu_ex3_rslt_denorm,
	vfdsu_ex3_sing_expnt_rst,
	vfdsu_ex3_single,
	vfdsu_ex3_half,
	vfdsu_ex3_bfloat,
	vfdsu_ex3_uf
);
	input wire cp0_vfpu_icg_en;
	input wire cp0_yy_clk_en;
	input wire cpurst_b;
	input wire ex1_div;
	input wire [52:0] ex1_divisor;
	input wire ex1_pipedown;
	input wire [59:0] ex1_remainder;
	input wire ex1_sqrt;
	input wire ex2_pipedown;
	input wire ex2_srt_first_round;
	input wire forever_cpuclk;
	input wire pad_yy_icg_scan_en;
	input wire srt_secd_round;
	input wire srt_sm_on;
	input wire vfdsu_ex2_div;
	input wire vfdsu_ex2_double;
	input wire vfdsu_ex2_dz;
	input wire [12:0] vfdsu_ex2_expnt_add0;
	input wire [12:0] vfdsu_ex2_expnt_add1;
	input wire vfdsu_ex2_nv;
	input wire vfdsu_ex2_of_rm_lfn;
	input wire vfdsu_ex2_op0_norm;
	input wire vfdsu_ex2_op1_norm;
	input wire [51:0] vfdsu_ex2_qnan_f;
	input wire vfdsu_ex2_qnan_sign;
	input wire vfdsu_ex2_result_inf;
	input wire vfdsu_ex2_result_qnan;
	input wire vfdsu_ex2_result_sign;
	input wire vfdsu_ex2_result_zero;
	input wire [2:0] vfdsu_ex2_rm;
	input wire vfdsu_ex2_single;
	input wire vfdsu_ex2_half;
	input wire vfdsu_ex2_bfloat;
	input wire vfdsu_ex2_sqrt;
	input wire vfdsu_ex2_srt_skip;
	output wire srt_ctrl_rem_zero;
	output wire srt_ctrl_skip_srt;
	output wire [57:0] total_qt_rt_58;
	output reg [12:0] vfdsu_ex3_doub_expnt_rst;
	output reg vfdsu_ex3_double;
	output reg vfdsu_ex3_dz;
	output reg [12:0] vfdsu_ex3_half_expnt_rst;
	output reg [12:0] vfdsu_ex3_bfloat_expnt_rst;
	output reg vfdsu_ex3_id_srt_skip;
	output reg vfdsu_ex3_nv;
	output reg vfdsu_ex3_of;
	output reg vfdsu_ex3_potnt_of;
	output reg vfdsu_ex3_potnt_uf;
	output reg [51:0] vfdsu_ex3_qnan_f;
	output reg vfdsu_ex3_qnan_sign;
	output reg vfdsu_ex3_rem_sign;
	output wire vfdsu_ex3_rem_zero;
	output reg [52:0] vfdsu_ex3_result_denorm_round_add_num;
	output reg vfdsu_ex3_result_inf;
	output reg vfdsu_ex3_result_lfn;
	output reg vfdsu_ex3_result_qnan;
	output reg vfdsu_ex3_result_sign;
	output reg vfdsu_ex3_result_zero;
	output reg [2:0] vfdsu_ex3_rm;
	output reg vfdsu_ex3_rslt_denorm;
	output reg [8:0] vfdsu_ex3_sing_expnt_rst;
	output reg vfdsu_ex3_single;
	output reg vfdsu_ex3_half;
	output reg vfdsu_ex3_bfloat;
	output reg vfdsu_ex3_uf;
	reg [52:0] ex2_result_double_denorm_round_add_num;
	reg [52:0] ex2_result_half_denorm_round_add_num;
	reg [52:0] ex2_result_single_denorm_round_add_num;
	reg [52:0] ex2_result_bfloat_denorm_round_add_num;
	wire ex2_div_of;
	wire ex2_div_uf;
	wire ex2_doub_expnt_of;
	wire ex2_doub_expnt_uf;
	wire ex2_doub_potnt_of;
	wire ex2_doub_potnt_uf;
	wire ex2_double_id_nor_srt_skip;
	wire ex2_expnt_of;
	wire [12:0] ex2_expnt_result;
	wire ex2_expnt_uf;
	wire ex2_half_expnt_of;
	wire ex2_half_expnt_uf;
	wire ex2_half_id_nor_srt_skip;
	wire ex2_half_potnt_of;
	wire ex2_half_potnt_uf;
	wire ex2_bfloat_expnt_of;
	wire ex2_bfloat_expnt_uf;
	wire ex2_bfloat_id_nor_srt_skip;
	wire ex2_bfloat_potnt_of;
	wire ex2_bfloat_potnt_uf;
	wire ex2_id_nor_srt_skip;
	wire ex2_of;
	wire ex2_of_plus;
	wire ex2_pipe_clk;
	wire ex2_pipe_clk_en;
	wire ex2_potnt_of;
	wire ex2_potnt_of_pre;
	wire ex2_potnt_uf;
	wire ex2_potnt_uf_pre;
	wire [52:0] ex2_result_denorm_round_add_num;
	wire ex2_result_inf;
	wire ex2_result_lfn;
	wire ex2_result_qnan;
	wire ex2_result_zero;
	wire ex2_rslt_denorm;
	wire ex2_sing_expnt_of;
	wire ex2_sing_expnt_uf;
	wire ex2_sing_potnt_of;
	wire ex2_sing_potnt_uf;
	wire ex2_single_id_nor_srt_skip;
	wire [12:0] ex2_sqrt_expnt_result;
	wire ex2_uf;
	wire ex2_uf_plus;
	wire [6:0] initial_bound_sel_in;
	wire [55:0] initial_divisor_in;
	wire [60:0] initial_remainder_in;
	wire initial_srt_en;
	wire initial_srt_sel_div_in;
	wire initial_srt_sel_sqrt_in;
	wire srt_first_round;
	wire [60:0] srt_remainder;
	wire [59:0] srt_remainder_out;
	wire srt_remainder_sign;
	wire [57:0] total_qt_rt;
	wire [57:0] vdiv_qt_rt;
	wire [12:0] vfdsu_ex2_expnt_rst;
	assign vfdsu_ex2_expnt_rst[12:0] = (vfdsu_ex2_sqrt ? ex2_sqrt_expnt_result[12:0] : ex2_expnt_result[12:0]);
	assign ex2_sqrt_expnt_result[12:0] = {ex2_expnt_result[12], ex2_expnt_result[12:1]};
	assign ex2_expnt_result[12:0] = vfdsu_ex2_expnt_add0[12:0] - vfdsu_ex2_expnt_add1[12:0];
	assign ex2_doub_expnt_of = ~vfdsu_ex2_expnt_rst[12] && (vfdsu_ex2_expnt_rst[11] || (vfdsu_ex2_expnt_rst[10] && |vfdsu_ex2_expnt_rst[9:0]));
	assign ex2_sing_expnt_of = ~vfdsu_ex2_expnt_rst[9] && (vfdsu_ex2_expnt_rst[8] || (vfdsu_ex2_expnt_rst[7] && |vfdsu_ex2_expnt_rst[6:0]));
	assign ex2_half_expnt_of = ~vfdsu_ex2_expnt_rst[6] && (vfdsu_ex2_expnt_rst[5] || (vfdsu_ex2_expnt_rst[4] && |vfdsu_ex2_expnt_rst[3:0]));
	assign ex2_bfloat_expnt_of = ~vfdsu_ex2_expnt_rst[9] && (vfdsu_ex2_expnt_rst[8] || (vfdsu_ex2_expnt_rst[7] && |vfdsu_ex2_expnt_rst[6:0]));
	assign ex2_expnt_of = (vfdsu_ex2_double ? ex2_doub_expnt_of : (vfdsu_ex2_single ? ex2_sing_expnt_of : (vfdsu_ex2_half ? ex2_half_expnt_of : ex2_bfloat_expnt_of)));
	assign ex2_potnt_of_pre = (vfdsu_ex2_double ? ex2_doub_potnt_of : (vfdsu_ex2_single ? ex2_sing_potnt_of : (vfdsu_ex2_half ? ex2_half_potnt_of : ex2_bfloat_potnt_of)));
	assign ex2_potnt_uf_pre = (vfdsu_ex2_double ? ex2_doub_potnt_uf : (vfdsu_ex2_single ? ex2_sing_potnt_uf : (vfdsu_ex2_half ? ex2_half_potnt_uf : ex2_bfloat_potnt_uf)));
	assign ex2_expnt_uf = (vfdsu_ex2_double ? ex2_doub_expnt_uf : (vfdsu_ex2_single ? ex2_sing_expnt_uf : (vfdsu_ex2_half ? ex2_half_expnt_uf : ex2_bfloat_expnt_uf)));
	assign ex2_id_nor_srt_skip = (vfdsu_ex2_double ? ex2_double_id_nor_srt_skip : (vfdsu_ex2_single ? ex2_single_id_nor_srt_skip : (vfdsu_ex2_half ? ex2_half_id_nor_srt_skip : ex2_bfloat_id_nor_srt_skip)));
	assign ex2_result_denorm_round_add_num[52:0] = (vfdsu_ex2_double ? ex2_result_double_denorm_round_add_num[52:0] : (vfdsu_ex2_single ? ex2_result_single_denorm_round_add_num[52:0] : (vfdsu_ex2_half ? ex2_result_half_denorm_round_add_num[52:0] : ex2_result_bfloat_denorm_round_add_num[52:0])));
	assign ex2_doub_potnt_of = ((~vfdsu_ex2_expnt_rst[12] && ~vfdsu_ex2_expnt_rst[11]) && vfdsu_ex2_expnt_rst[10]) && ~|vfdsu_ex2_expnt_rst[9:0];
	assign ex2_sing_potnt_of = ((~vfdsu_ex2_expnt_rst[9] && ~vfdsu_ex2_expnt_rst[8]) && vfdsu_ex2_expnt_rst[7]) && ~|vfdsu_ex2_expnt_rst[6:0];
	assign ex2_half_potnt_of = ((~vfdsu_ex2_expnt_rst[6] && ~vfdsu_ex2_expnt_rst[5]) && vfdsu_ex2_expnt_rst[4]) && ~|vfdsu_ex2_expnt_rst[3:0];
	assign ex2_bfloat_potnt_of = ((~vfdsu_ex2_expnt_rst[9] && ~vfdsu_ex2_expnt_rst[8]) && vfdsu_ex2_expnt_rst[7]) && ~|vfdsu_ex2_expnt_rst[6:0];
	assign ex2_potnt_of = ((ex2_potnt_of_pre && vfdsu_ex2_op0_norm) && vfdsu_ex2_op1_norm) && vfdsu_ex2_div;
	assign ex2_doub_expnt_uf = vfdsu_ex2_expnt_rst[12] && (vfdsu_ex2_expnt_rst[11:0] <= 12'hc01);
	assign ex2_sing_expnt_uf = vfdsu_ex2_expnt_rst[12] && (vfdsu_ex2_expnt_rst[11:0] <= 12'hf81);
	assign ex2_bfloat_expnt_uf = vfdsu_ex2_expnt_rst[12] && (vfdsu_ex2_expnt_rst[11:0] <= 12'hf81);
	assign ex2_half_expnt_uf = vfdsu_ex2_expnt_rst[12] && (vfdsu_ex2_expnt_rst[11:0] <= 12'hff1);
	assign ex2_half_potnt_uf = ((&vfdsu_ex2_expnt_rst[6:4] && ~|vfdsu_ex2_expnt_rst[3:2]) && vfdsu_ex2_expnt_rst[1]) && !vfdsu_ex2_expnt_rst[0];
	assign ex2_doub_potnt_uf = ((&vfdsu_ex2_expnt_rst[12:10] && ~|vfdsu_ex2_expnt_rst[9:2]) && vfdsu_ex2_expnt_rst[1]) && !vfdsu_ex2_expnt_rst[0];
	assign ex2_sing_potnt_uf = ((&vfdsu_ex2_expnt_rst[9:7] && ~|vfdsu_ex2_expnt_rst[6:2]) && vfdsu_ex2_expnt_rst[1]) && !vfdsu_ex2_expnt_rst[0];
	assign ex2_bfloat_potnt_uf = ((&vfdsu_ex2_expnt_rst[9:7] && ~|vfdsu_ex2_expnt_rst[6:2]) && vfdsu_ex2_expnt_rst[1]) && !vfdsu_ex2_expnt_rst[0];
	assign ex2_potnt_uf = (((ex2_potnt_uf_pre && vfdsu_ex2_op0_norm) && vfdsu_ex2_op1_norm) && vfdsu_ex2_div) || (ex2_potnt_uf_pre && vfdsu_ex2_op0_norm);
	assign ex2_of = ex2_of_plus;
	assign ex2_of_plus = ex2_div_of && vfdsu_ex2_div;
	assign ex2_div_of = (vfdsu_ex2_op0_norm && vfdsu_ex2_op1_norm) && ex2_expnt_of;
	assign ex2_uf = ex2_uf_plus;
	assign ex2_uf_plus = ex2_div_uf && vfdsu_ex2_div;
	assign ex2_div_uf = (vfdsu_ex2_op0_norm && vfdsu_ex2_op1_norm) && ex2_expnt_uf;
	assign ex2_double_id_nor_srt_skip = vfdsu_ex2_expnt_rst[12] && (vfdsu_ex2_expnt_rst[11:0] < 12'hbcd);
	assign ex2_single_id_nor_srt_skip = vfdsu_ex2_expnt_rst[12] && (vfdsu_ex2_expnt_rst[11:0] < 12'hf6a);
	assign ex2_half_id_nor_srt_skip = vfdsu_ex2_expnt_rst[12] && (vfdsu_ex2_expnt_rst[11:0] < 12'hfe7);
	assign ex2_bfloat_id_nor_srt_skip = vfdsu_ex2_expnt_rst[12] && (vfdsu_ex2_expnt_rst[11:0] < 12'hf6a);
	assign ex2_rslt_denorm = ex2_uf;
	assign srt_ctrl_skip_srt = (ex2_of || ex2_id_nor_srt_skip) || vfdsu_ex2_srt_skip;
	always @(vfdsu_ex2_expnt_rst[12:0])
		case (vfdsu_ex2_expnt_rst[12:0])
			13'h1c02: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000001;
			13'h1c01: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000002;
			13'h1c00: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000004;
			13'h1bff: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000008;
			13'h1bfe: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000010;
			13'h1bfd: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000020;
			13'h1bfc: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000040;
			13'h1bfb: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000080;
			13'h1bfa: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000100;
			13'h1bf9: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000200;
			13'h1bf8: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000400;
			13'h1bf7: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000800;
			13'h1bf6: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000001000;
			13'h1bf5: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000002000;
			13'h1bf4: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000004000;
			13'h1bf3: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000008000;
			13'h1bf2: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000010000;
			13'h1bf1: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000020000;
			13'h1bf0: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000040000;
			13'h1bef: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000080000;
			13'h1bee: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000100000;
			13'h1bed: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000200000;
			13'h1bec: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000400000;
			13'h1beb: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000800000;
			13'h1bea: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000001000000;
			13'h1be9: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000002000000;
			13'h1be8: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000004000000;
			13'h1be7: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000008000000;
			13'h1be6: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000010000000;
			13'h1be5: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000020000000;
			13'h1be4: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000040000000;
			13'h1be3: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000080000000;
			13'h1be2: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000100000000;
			13'h1be1: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000200000000;
			13'h1be0: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000400000000;
			13'h1bdf: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000800000000;
			13'h1bde: ex2_result_double_denorm_round_add_num[52:0] = 53'h00001000000000;
			13'h1bdd: ex2_result_double_denorm_round_add_num[52:0] = 53'h00002000000000;
			13'h1bdc: ex2_result_double_denorm_round_add_num[52:0] = 53'h00004000000000;
			13'h1bdb: ex2_result_double_denorm_round_add_num[52:0] = 53'h00008000000000;
			13'h1bda: ex2_result_double_denorm_round_add_num[52:0] = 53'h00010000000000;
			13'h1bd9: ex2_result_double_denorm_round_add_num[52:0] = 53'h00020000000000;
			13'h1bd8: ex2_result_double_denorm_round_add_num[52:0] = 53'h00040000000000;
			13'h1bd7: ex2_result_double_denorm_round_add_num[52:0] = 53'h00080000000000;
			13'h1bd6: ex2_result_double_denorm_round_add_num[52:0] = 53'h00100000000000;
			13'h1bd5: ex2_result_double_denorm_round_add_num[52:0] = 53'h00200000000000;
			13'h1bd4: ex2_result_double_denorm_round_add_num[52:0] = 53'h00400000000000;
			13'h1bd3: ex2_result_double_denorm_round_add_num[52:0] = 53'h00800000000000;
			13'h1bd2: ex2_result_double_denorm_round_add_num[52:0] = 53'h01000000000000;
			13'h1bd1: ex2_result_double_denorm_round_add_num[52:0] = 53'h02000000000000;
			13'h1bd0: ex2_result_double_denorm_round_add_num[52:0] = 53'h04000000000000;
			13'h1bcf: ex2_result_double_denorm_round_add_num[52:0] = 53'h08000000000000;
			13'h1bce: ex2_result_double_denorm_round_add_num[52:0] = 53'h10000000000000;
			default: ex2_result_double_denorm_round_add_num[52:0] = 53'h00000000000000;
		endcase
	always @(vfdsu_ex2_expnt_rst[12:0])
		case (vfdsu_ex2_expnt_rst[12:0])
			13'h1f82: ex2_result_single_denorm_round_add_num[52:0] = 53'h00000020000000;
			13'h1f81: ex2_result_single_denorm_round_add_num[52:0] = 53'h00000040000000;
			13'h1f80: ex2_result_single_denorm_round_add_num[52:0] = 53'h00000080000000;
			13'h1f7f: ex2_result_single_denorm_round_add_num[52:0] = 53'h00000100000000;
			13'h1f7e: ex2_result_single_denorm_round_add_num[52:0] = 53'h00000200000000;
			13'h1f7d: ex2_result_single_denorm_round_add_num[52:0] = 53'h00000400000000;
			13'h1f7c: ex2_result_single_denorm_round_add_num[52:0] = 53'h00000800000000;
			13'h1f7b: ex2_result_single_denorm_round_add_num[52:0] = 53'h00001000000000;
			13'h1f7a: ex2_result_single_denorm_round_add_num[52:0] = 53'h00002000000000;
			13'h1f79: ex2_result_single_denorm_round_add_num[52:0] = 53'h00004000000000;
			13'h1f78: ex2_result_single_denorm_round_add_num[52:0] = 53'h00008000000000;
			13'h1f77: ex2_result_single_denorm_round_add_num[52:0] = 53'h00010000000000;
			13'h1f76: ex2_result_single_denorm_round_add_num[52:0] = 53'h00020000000000;
			13'h1f75: ex2_result_single_denorm_round_add_num[52:0] = 53'h00040000000000;
			13'h1f74: ex2_result_single_denorm_round_add_num[52:0] = 53'h00080000000000;
			13'h1f73: ex2_result_single_denorm_round_add_num[52:0] = 53'h00100000000000;
			13'h1f72: ex2_result_single_denorm_round_add_num[52:0] = 53'h00200000000000;
			13'h1f71: ex2_result_single_denorm_round_add_num[52:0] = 53'h00400000000000;
			13'h1f70: ex2_result_single_denorm_round_add_num[52:0] = 53'h00800000000000;
			13'h1f6f: ex2_result_single_denorm_round_add_num[52:0] = 53'h01000000000000;
			13'h1f6e: ex2_result_single_denorm_round_add_num[52:0] = 53'h02000000000000;
			13'h1f6d: ex2_result_single_denorm_round_add_num[52:0] = 53'h04000000000000;
			13'h1f6c: ex2_result_single_denorm_round_add_num[52:0] = 53'h08000000000000;
			13'h1f6b: ex2_result_single_denorm_round_add_num[52:0] = 53'h10000000000000;
			default: ex2_result_single_denorm_round_add_num[52:0] = 53'h00000000000000;
		endcase
	always @(vfdsu_ex2_expnt_rst[12:0])
		case (vfdsu_ex2_expnt_rst[12:0])
			13'h1ff2: ex2_result_half_denorm_round_add_num[52:0] = 53'h00040000000000;
			13'h1ff1: ex2_result_half_denorm_round_add_num[52:0] = 53'h00080000000000;
			13'h1ff0: ex2_result_half_denorm_round_add_num[52:0] = 53'h00100000000000;
			13'h1fef: ex2_result_half_denorm_round_add_num[52:0] = 53'h00200000000000;
			13'h1fee: ex2_result_half_denorm_round_add_num[52:0] = 53'h00400000000000;
			13'h1fed: ex2_result_half_denorm_round_add_num[52:0] = 53'h00800000000000;
			13'h1fec: ex2_result_half_denorm_round_add_num[52:0] = 53'h01000000000000;
			13'h1feb: ex2_result_half_denorm_round_add_num[52:0] = 53'h02000000000000;
			13'h1fea: ex2_result_half_denorm_round_add_num[52:0] = 53'h04000000000000;
			13'h1fe9: ex2_result_half_denorm_round_add_num[52:0] = 53'h08000000000000;
			13'h1fe8: ex2_result_half_denorm_round_add_num[52:0] = 53'h10000000000000;
			default: ex2_result_half_denorm_round_add_num[52:0] = 53'h00000000000000;
		endcase
	always @(vfdsu_ex2_expnt_rst[12:0])
		case (vfdsu_ex2_expnt_rst[12:0])
			13'h1f82: ex2_result_bfloat_denorm_round_add_num[52:0] = 53'h00200000000000;
			13'h1f81: ex2_result_bfloat_denorm_round_add_num[52:0] = 53'h00400000000000;
			13'h1f80: ex2_result_bfloat_denorm_round_add_num[52:0] = 53'h00800000000000;
			13'h1f7f: ex2_result_bfloat_denorm_round_add_num[52:0] = 53'h01000000000000;
			13'h1f7e: ex2_result_bfloat_denorm_round_add_num[52:0] = 53'h02000000000000;
			13'h1f7d: ex2_result_bfloat_denorm_round_add_num[52:0] = 53'h04000000000000;
			13'h1f7c: ex2_result_bfloat_denorm_round_add_num[52:0] = 53'h08000000000000;
			13'h1f7b: ex2_result_bfloat_denorm_round_add_num[52:0] = 53'h10000000000000;
			default: ex2_result_bfloat_denorm_round_add_num[52:0] = 53'h00000000000000;
		endcase
	assign ex2_result_zero = vfdsu_ex2_result_zero;
	assign ex2_result_qnan = vfdsu_ex2_result_qnan;
	assign ex2_result_inf = vfdsu_ex2_result_inf || (ex2_of_plus && !vfdsu_ex2_of_rm_lfn);
	assign ex2_result_lfn = ex2_of_plus && vfdsu_ex2_of_rm_lfn;
	gated_clk_cell x_ex2_pipe_clk(
		.clk_in(forever_cpuclk),
		.clk_out(ex2_pipe_clk),
		.external_en(1'b0),
		.global_en(cp0_yy_clk_en),
		.local_en(ex2_pipe_clk_en),
		.module_en(cp0_vfpu_icg_en),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en)
	);
	assign ex2_pipe_clk_en = ex2_pipedown;
	always @(posedge ex2_pipe_clk or negedge cpurst_b)
		if (!cpurst_b) begin
			vfdsu_ex3_result_zero <= 1'b0;
			vfdsu_ex3_result_qnan <= 1'b0;
			vfdsu_ex3_result_inf <= 1'b0;
			vfdsu_ex3_result_lfn <= 1'b0;
			vfdsu_ex3_of <= 1'b0;
			vfdsu_ex3_uf <= 1'b0;
			vfdsu_ex3_nv <= 1'b0;
			vfdsu_ex3_dz <= 1'b0;
			vfdsu_ex3_potnt_of <= 1'b0;
			vfdsu_ex3_potnt_uf <= 1'b0;
			vfdsu_ex3_rem_sign <= 1'b0;
			vfdsu_ex3_doub_expnt_rst[12:0] <= 13'b0000000000000;
			vfdsu_ex3_sing_expnt_rst[8:0] <= 9'b000000000;
			vfdsu_ex3_half_expnt_rst[12:0] <= 13'b0000000000000;
			vfdsu_ex3_bfloat_expnt_rst[12:0] <= 13'b0000000000000;
			vfdsu_ex3_result_sign <= 1'b0;
			vfdsu_ex3_qnan_sign <= 1'b0;
			vfdsu_ex3_qnan_f[51:0] <= 52'b0000000000000000000000000000000000000000000000000000;
			vfdsu_ex3_rm[2:0] <= 3'b000;
			vfdsu_ex3_result_denorm_round_add_num[52:0] <= 53'b00000000000000000000000000000000000000000000000000000;
			vfdsu_ex3_rslt_denorm <= 1'b0;
			vfdsu_ex3_id_srt_skip <= 1'b0;
			vfdsu_ex3_double <= 1'b0;
			vfdsu_ex3_single <= 1'b0;
			vfdsu_ex3_half <= 1'b0;
			vfdsu_ex3_bfloat <= 1'b0;
		end
		else if (ex2_pipedown) begin
			vfdsu_ex3_result_zero <= ex2_result_zero;
			vfdsu_ex3_result_qnan <= ex2_result_qnan;
			vfdsu_ex3_result_inf <= ex2_result_inf;
			vfdsu_ex3_result_lfn <= ex2_result_lfn;
			vfdsu_ex3_of <= ex2_of;
			vfdsu_ex3_uf <= ex2_uf;
			vfdsu_ex3_nv <= vfdsu_ex2_nv;
			vfdsu_ex3_dz <= vfdsu_ex2_dz;
			vfdsu_ex3_potnt_of <= ex2_potnt_of;
			vfdsu_ex3_potnt_uf <= ex2_potnt_uf;
			vfdsu_ex3_rem_sign <= srt_remainder_sign;
			vfdsu_ex3_doub_expnt_rst[12:0] <= vfdsu_ex2_expnt_rst[12:0];
			vfdsu_ex3_sing_expnt_rst[8:0] <= vfdsu_ex2_expnt_rst[8:0];
			vfdsu_ex3_half_expnt_rst[12:0] <= vfdsu_ex2_expnt_rst[12:0];
			vfdsu_ex3_bfloat_expnt_rst[12:0] <= vfdsu_ex2_expnt_rst[12:0];
			vfdsu_ex3_result_sign <= vfdsu_ex2_result_sign;
			vfdsu_ex3_qnan_sign <= vfdsu_ex2_qnan_sign;
			vfdsu_ex3_qnan_f[51:0] <= vfdsu_ex2_qnan_f[51:0];
			vfdsu_ex3_rm[2:0] <= vfdsu_ex2_rm[2:0];
			vfdsu_ex3_result_denorm_round_add_num[52:0] <= ex2_result_denorm_round_add_num[52:0];
			vfdsu_ex3_rslt_denorm <= ex2_rslt_denorm;
			vfdsu_ex3_id_srt_skip <= ex2_id_nor_srt_skip;
			vfdsu_ex3_double <= vfdsu_ex2_double;
			vfdsu_ex3_single <= vfdsu_ex2_single;
			vfdsu_ex3_half <= vfdsu_ex2_half;
			vfdsu_ex3_bfloat <= vfdsu_ex2_bfloat;
		end
		else begin
			vfdsu_ex3_result_zero <= vfdsu_ex3_result_zero;
			vfdsu_ex3_result_qnan <= vfdsu_ex3_result_qnan;
			vfdsu_ex3_result_inf <= vfdsu_ex3_result_inf;
			vfdsu_ex3_result_lfn <= vfdsu_ex3_result_lfn;
			vfdsu_ex3_of <= vfdsu_ex3_of;
			vfdsu_ex3_uf <= vfdsu_ex3_uf;
			vfdsu_ex3_nv <= vfdsu_ex3_nv;
			vfdsu_ex3_dz <= vfdsu_ex3_dz;
			vfdsu_ex3_potnt_of <= vfdsu_ex3_potnt_of;
			vfdsu_ex3_potnt_uf <= vfdsu_ex3_potnt_uf;
			vfdsu_ex3_rem_sign <= vfdsu_ex3_rem_sign;
			vfdsu_ex3_doub_expnt_rst[12:0] <= vfdsu_ex3_doub_expnt_rst[12:0];
			vfdsu_ex3_sing_expnt_rst[8:0] <= vfdsu_ex3_sing_expnt_rst[8:0];
			vfdsu_ex3_half_expnt_rst[12:0] <= vfdsu_ex3_half_expnt_rst[12:0];
			vfdsu_ex3_bfloat_expnt_rst[12:0] <= vfdsu_ex3_bfloat_expnt_rst[12:0];
			vfdsu_ex3_result_sign <= vfdsu_ex3_result_sign;
			vfdsu_ex3_qnan_sign <= vfdsu_ex3_qnan_sign;
			vfdsu_ex3_qnan_f[51:0] <= vfdsu_ex3_qnan_f[51:0];
			vfdsu_ex3_rm[2:0] <= vfdsu_ex3_rm[2:0];
			vfdsu_ex3_result_denorm_round_add_num[52:0] <= vfdsu_ex3_result_denorm_round_add_num[52:0];
			vfdsu_ex3_rslt_denorm <= vfdsu_ex3_rslt_denorm;
			vfdsu_ex3_id_srt_skip <= vfdsu_ex3_id_srt_skip;
			vfdsu_ex3_double <= vfdsu_ex3_double;
			vfdsu_ex3_single <= vfdsu_ex3_single;
			vfdsu_ex3_half <= vfdsu_ex3_half;
			vfdsu_ex3_bfloat <= vfdsu_ex3_bfloat;
		end
	assign vfdsu_ex3_rem_zero = ~|srt_remainder[60:0];
	assign srt_ctrl_rem_zero = vfdsu_ex3_rem_zero;
	assign initial_divisor_in[55:0] = {ex1_divisor[52:0], 3'b000};
	assign initial_remainder_in[60:0] = {2'b00, ex1_remainder[59:1]};
	assign initial_bound_sel_in[6:0] = (ex1_div ? initial_divisor_in[55:49] : {7 {1'b0}});
	assign initial_srt_en = ex1_pipedown;
	assign initial_srt_sel_div_in = ex1_div;
	assign initial_srt_sel_sqrt_in = ex1_sqrt;
	assign srt_first_round = ex2_srt_first_round;
	ct_vfdsu_srt_radix16_with_sqrt x_ct_vfdsu_srt_radix16_with_sqrt(
		.cp0_vfpu_icg_en(cp0_vfpu_icg_en),
		.cp0_yy_clk_en(cp0_yy_clk_en),
		.cpurst_b(cpurst_b),
		.forever_cpuclk(forever_cpuclk),
		.initial_bound_sel_in(initial_bound_sel_in),
		.initial_divisor_in(initial_divisor_in),
		.initial_remainder_in(initial_remainder_in),
		.initial_srt_en(initial_srt_en),
		.initial_srt_sel_div_in(initial_srt_sel_div_in),
		.initial_srt_sel_sqrt_in(initial_srt_sel_sqrt_in),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en),
		.srt_first_round(srt_first_round),
		.srt_remainder(srt_remainder),
		.srt_remainder_out(srt_remainder_out),
		.srt_remainder_sign(srt_remainder_sign),
		.srt_secd_round(srt_secd_round),
		.srt_sm_on(srt_sm_on),
		.total_qt_rt(total_qt_rt),
		.vdiv_qt_rt(vdiv_qt_rt)
	);
	assign total_qt_rt_58[57:0] = {total_qt_rt[57:2], 2'b00};
endmodule
module ct_vfdsu_top (
	cp0_vfpu_icg_en,
	cp0_yy_clk_en,
	cpurst_b,
	dp_vfdsu_ex1_pipex_dst_ereg,
	dp_vfdsu_ex1_pipex_dst_vreg,
	dp_vfdsu_ex1_pipex_iid,
	dp_vfdsu_ex1_pipex_imm0,
	dp_vfdsu_ex1_pipex_sel,
	dp_vfdsu_ex1_pipex_srcf0,
	dp_vfdsu_ex1_pipex_srcf1,
	dp_vfdsu_fdiv_gateclk_issue,
	dp_vfdsu_idu_fdiv_issue,
	forever_cpuclk,
	idu_vfpu_rf_pipex_func,
	idu_vfpu_rf_pipex_gateclk_sel,
	pad_yy_icg_scan_en,
	pipex_dp_vfdsu_ereg,
	pipex_dp_vfdsu_ereg_data,
	pipex_dp_vfdsu_freg_data,
	pipex_dp_vfdsu_inst_vld,
	pipex_dp_vfdsu_vreg,
	rtu_yy_xx_flush,
	vfdsu_dp_fdiv_busy,
	vfdsu_dp_inst_wb_req,
	vfdsu_ifu_debug_ex2_wait,
	vfdsu_ifu_debug_idle,
	vfdsu_ifu_debug_pipe_busy,
	vfpu_yy_xx_dqnan,
	vfpu_yy_xx_rm
);
	input wire cp0_vfpu_icg_en;
	input wire cp0_yy_clk_en;
	input wire cpurst_b;
	input wire [4:0] dp_vfdsu_ex1_pipex_dst_ereg;
	input wire [6:0] dp_vfdsu_ex1_pipex_dst_vreg;
	input wire [6:0] dp_vfdsu_ex1_pipex_iid;
	input wire [2:0] dp_vfdsu_ex1_pipex_imm0;
	input wire dp_vfdsu_ex1_pipex_sel;
	input wire [63:0] dp_vfdsu_ex1_pipex_srcf0;
	input wire [63:0] dp_vfdsu_ex1_pipex_srcf1;
	input wire dp_vfdsu_fdiv_gateclk_issue;
	input wire dp_vfdsu_idu_fdiv_issue;
	input wire forever_cpuclk;
	input wire [19:0] idu_vfpu_rf_pipex_func;
	input wire idu_vfpu_rf_pipex_gateclk_sel;
	input wire pad_yy_icg_scan_en;
	input wire rtu_yy_xx_flush;
	input wire vfpu_yy_xx_dqnan;
	input wire [2:0] vfpu_yy_xx_rm;
	output wire [4:0] pipex_dp_vfdsu_ereg;
	output wire [4:0] pipex_dp_vfdsu_ereg_data;
	output wire [63:0] pipex_dp_vfdsu_freg_data;
	output wire pipex_dp_vfdsu_inst_vld;
	output wire [6:0] pipex_dp_vfdsu_vreg;
	output wire vfdsu_dp_fdiv_busy;
	output wire vfdsu_dp_inst_wb_req;
	output wire vfdsu_ifu_debug_ex2_wait;
	output wire vfdsu_ifu_debug_idle;
	output wire vfdsu_ifu_debug_pipe_busy;
	wire ex1_data_clk;
	wire ex1_div;
	wire ex1_double;
	wire ex1_pipedown;
	wire ex1_scalar;
	wire ex1_single;
	wire ex1_half;
	wire ex1_bfloat;
	wire ex1_sqrt;
	wire [63:0] ex1_src0;
	wire [63:0] ex1_src1;
	wire [2:0] ex1_static_rm;
	wire ex2_data_clk;
	wire ex2_pipedown;
	wire ex2_srt_first_round;
	wire ex3_data_clk;
	wire ex3_pipedown;
	wire [4:0] ex4_out_expt;
	wire [63:0] ex4_out_result;
	wire srt_ctrl_rem_zero;
	wire srt_ctrl_skip_srt;
	wire srt_secd_round;
	wire srt_sm_on;
	wire vfdsu_ex2_double;
	wire vfdsu_ex2_single;
	wire vfdsu_ex2_half;
	wire vfdsu_ex2_bfloat;
	ct_vfdsu_ctrl x_ct_vfdsu_ctrl(
		.cp0_vfpu_icg_en(cp0_vfpu_icg_en),
		.cp0_yy_clk_en(cp0_yy_clk_en),
		.cpurst_b(cpurst_b),
		.dp_vfdsu_ex1_pipex_sel(dp_vfdsu_ex1_pipex_sel),
		.dp_vfdsu_fdiv_gateclk_issue(dp_vfdsu_fdiv_gateclk_issue),
		.dp_vfdsu_idu_fdiv_issue(dp_vfdsu_idu_fdiv_issue),
		.ex1_data_clk(ex1_data_clk),
		.ex1_double(ex1_double),
		.ex1_pipedown(ex1_pipedown),
		.ex1_single(ex1_single),
		.ex1_half(ex1_half),
		.ex1_bfloat(ex1_bfloat),
		.ex2_data_clk(ex2_data_clk),
		.ex2_pipedown(ex2_pipedown),
		.ex2_srt_first_round(ex2_srt_first_round),
		.ex3_data_clk(ex3_data_clk),
		.ex3_pipedown(ex3_pipedown),
		.forever_cpuclk(forever_cpuclk),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en),
		.pipex_dp_vfdsu_inst_vld(pipex_dp_vfdsu_inst_vld),
		.rtu_yy_xx_flush(rtu_yy_xx_flush),
		.srt_ctrl_rem_zero(srt_ctrl_rem_zero),
		.srt_ctrl_skip_srt(srt_ctrl_skip_srt),
		.srt_secd_round(srt_secd_round),
		.srt_sm_on(srt_sm_on),
		.vfdsu_dp_fdiv_busy(vfdsu_dp_fdiv_busy),
		.vfdsu_dp_inst_wb_req(vfdsu_dp_inst_wb_req),
		.vfdsu_ex2_double(vfdsu_ex2_double),
		.vfdsu_ex2_single(vfdsu_ex2_single),
		.vfdsu_ex2_half(vfdsu_ex2_half),
		.vfdsu_ex2_bfloat(vfdsu_ex2_bfloat),
		.vfdsu_ifu_debug_ex2_wait(vfdsu_ifu_debug_ex2_wait),
		.vfdsu_ifu_debug_idle(vfdsu_ifu_debug_idle),
		.vfdsu_ifu_debug_pipe_busy(vfdsu_ifu_debug_pipe_busy)
	);
	ct_vfdsu_double x_ct_vfdsu_double(
		.cp0_vfpu_icg_en(cp0_vfpu_icg_en),
		.cp0_yy_clk_en(cp0_yy_clk_en),
		.cpurst_b(cpurst_b),
		.ex1_div(ex1_div),
		.ex1_double(ex1_double),
		.ex1_pipedown(ex1_pipedown),
		.ex1_scalar(ex1_scalar),
		.ex1_single(ex1_single),
		.ex1_half(ex1_half),
		.ex1_bfloat(ex1_bfloat),
		.ex1_sqrt(ex1_sqrt),
		.ex1_src0(ex1_src0),
		.ex1_src1(ex1_src1),
		.ex1_static_rm(ex1_static_rm),
		.ex2_pipedown(ex2_pipedown),
		.ex2_srt_first_round(ex2_srt_first_round),
		.ex3_pipedown(ex3_pipedown),
		.ex4_out_expt(ex4_out_expt),
		.ex4_out_result(ex4_out_result),
		.forever_cpuclk(forever_cpuclk),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en),
		.srt_ctrl_rem_zero(srt_ctrl_rem_zero),
		.srt_ctrl_skip_srt(srt_ctrl_skip_srt),
		.srt_secd_round(srt_secd_round),
		.srt_sm_on(srt_sm_on),
		.vfpu_yy_xx_dqnan(vfpu_yy_xx_dqnan),
		.vfpu_yy_xx_rm(vfpu_yy_xx_rm)
	);
	ct_vfdsu_scalar_dp x_ct_vfdsu_scalar_dp(
		.cp0_vfpu_icg_en(cp0_vfpu_icg_en),
		.cp0_yy_clk_en(cp0_yy_clk_en),
		.cpurst_b(cpurst_b),
		.dp_vfdsu_ex1_pipex_dst_ereg(dp_vfdsu_ex1_pipex_dst_ereg),
		.dp_vfdsu_ex1_pipex_dst_vreg(dp_vfdsu_ex1_pipex_dst_vreg),
		.dp_vfdsu_ex1_pipex_iid(dp_vfdsu_ex1_pipex_iid),
		.dp_vfdsu_ex1_pipex_imm0(dp_vfdsu_ex1_pipex_imm0),
		.dp_vfdsu_ex1_pipex_srcf0(dp_vfdsu_ex1_pipex_srcf0),
		.dp_vfdsu_ex1_pipex_srcf1(dp_vfdsu_ex1_pipex_srcf1),
		.ex1_data_clk(ex1_data_clk),
		.ex1_div(ex1_div),
		.ex1_double(ex1_double),
		.ex1_pipedown(ex1_pipedown),
		.ex1_scalar(ex1_scalar),
		.ex1_single(ex1_single),
		.ex1_half(ex1_half),
		.ex1_bfloat(ex1_bfloat),
		.ex1_sqrt(ex1_sqrt),
		.ex1_src0(ex1_src0),
		.ex1_src1(ex1_src1),
		.ex1_static_rm(ex1_static_rm),
		.ex2_data_clk(ex2_data_clk),
		.ex2_pipedown(ex2_pipedown),
		.ex3_data_clk(ex3_data_clk),
		.ex3_pipedown(ex3_pipedown),
		.ex4_out_expt(ex4_out_expt),
		.ex4_out_result(ex4_out_result),
		.forever_cpuclk(forever_cpuclk),
		.idu_vfpu_rf_pipex_func(idu_vfpu_rf_pipex_func),
		.idu_vfpu_rf_pipex_gateclk_sel(idu_vfpu_rf_pipex_gateclk_sel),
		.pad_yy_icg_scan_en(pad_yy_icg_scan_en),
		.pipex_dp_vfdsu_ereg(pipex_dp_vfdsu_ereg),
		.pipex_dp_vfdsu_ereg_data(pipex_dp_vfdsu_ereg_data),
		.pipex_dp_vfdsu_freg_data(pipex_dp_vfdsu_freg_data),
		.pipex_dp_vfdsu_vreg(pipex_dp_vfdsu_vreg),
		.vfdsu_ex2_double(vfdsu_ex2_double),
		.vfdsu_ex2_single(vfdsu_ex2_single),
		.vfdsu_ex2_half(vfdsu_ex2_half),
		.vfdsu_ex2_bfloat(vfdsu_ex2_bfloat)
	);
endmodule
module gated_clk_cell (
	clk_in,
	global_en,
	module_en,
	local_en,
	external_en,
	pad_yy_icg_scan_en,
	clk_out
);
	input clk_in;
	input global_en;
	input module_en;
	input local_en;
	input external_en;
	input pad_yy_icg_scan_en;
	output wire clk_out;
	wire clk_en_bf_latch;
	wire SE;
	assign clk_en_bf_latch = (global_en && (module_en || local_en)) || external_en;
	assign SE = pad_yy_icg_scan_en;
	assign clk_out = clk_in;
endmodule
module fpnew_cast_multi_2E827_67072 (
	clk_i,
	rst_ni,
	operands_i,
	is_boxed_i,
	rnd_mode_i,
	op_i,
	op_mod_i,
	src_fmt_i,
	dst_fmt_i,
	int_fmt_i,
	tag_i,
	mask_i,
	aux_i,
	in_valid_i,
	in_ready_o,
	flush_i,
	result_o,
	status_o,
	extension_bit_o,
	tag_o,
	mask_o,
	aux_o,
	out_valid_o,
	out_ready_i,
	busy_o,
	reg_ena_i,
	early_out_valid_o
);
	parameter [31:0] AuxType_AUX_BITS = 0;
	reg _sv2v_0;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	parameter [0:4] FpFmtConfig = 1'sb1;
	localparam [31:0] fpnew_pkg_NUM_INT_FORMATS = 4;
	parameter [0:3] IntFmtConfig = 1'sb1;
	parameter [31:0] NumPipeRegs = 0;
	parameter [1:0] PipeConfig = 2'd0;
	localparam [31:0] fpnew_pkg_FP_FORMAT_BITS = 3;
	localparam [319:0] fpnew_pkg_FP_ENCODINGS = 320'h8000000170000000b00000034000000050000000a00000005000000020000000800000007;
	function automatic [31:0] fpnew_pkg_fp_width;
		input reg [2:0] fmt;
		fpnew_pkg_fp_width = (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] + fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32]) + 1;
	endfunction
	function automatic signed [31:0] fpnew_pkg_maximum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		fpnew_pkg_maximum = (a > b ? a : b);
	endfunction
	function automatic [2:0] sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_cast_5D882 = inp;
	endfunction
	function automatic [31:0] fpnew_pkg_max_fp_width;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = 0;
			begin : sv2v_autoblock_1
				reg [31:0] i;
				for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i])
						res = $unsigned(fpnew_pkg_maximum(res, fpnew_pkg_fp_width(sv2v_cast_5D882(i))));
			end
			fpnew_pkg_max_fp_width = res;
		end
	endfunction
	localparam [31:0] fpnew_pkg_INT_FORMAT_BITS = 2;
	function automatic [1:0] sv2v_cast_CDB06;
		input reg [1:0] inp;
		sv2v_cast_CDB06 = inp;
	endfunction
	function automatic [31:0] fpnew_pkg_int_width;
		input reg [1:0] ifmt;
		(* full_case, parallel_case *)
		case (ifmt)
			sv2v_cast_CDB06(0): fpnew_pkg_int_width = 8;
			sv2v_cast_CDB06(1): fpnew_pkg_int_width = 16;
			sv2v_cast_CDB06(2): fpnew_pkg_int_width = 32;
			sv2v_cast_CDB06(3): fpnew_pkg_int_width = 64;
			default: begin
				$display("Fatal [%0t] merged.sv:14841:9 - fpnew_cast_multi.fpnew_pkg_int_width.<unnamed_block>\n msg: ", $time, "Invalid INT format supplied");
				//$finish(1);
				fpnew_pkg_int_width = sv2v_cast_CDB06(0);
			end
		endcase
	endfunction
	function automatic [31:0] fpnew_pkg_max_int_width;
		input reg [0:3] cfg;
		reg [31:0] res;
		begin
			res = 0;
			begin : sv2v_autoblock_2
				reg signed [31:0] ifmt;
				for (ifmt = 0; ifmt < fpnew_pkg_NUM_INT_FORMATS; ifmt = ifmt + 1)
					if (cfg[ifmt])
						res = fpnew_pkg_maximum(res, fpnew_pkg_int_width(sv2v_cast_CDB06(ifmt)));
			end
			fpnew_pkg_max_int_width = res;
		end
	endfunction
	localparam [31:0] WIDTH = fpnew_pkg_maximum(fpnew_pkg_max_fp_width(FpFmtConfig), fpnew_pkg_max_int_width(IntFmtConfig));
	localparam [31:0] NUM_FORMATS = fpnew_pkg_NUM_FP_FORMATS;
	localparam [31:0] ExtRegEnaWidth = (NumPipeRegs == 0 ? 1 : NumPipeRegs);
	input wire clk_i;
	input wire rst_ni;
	input wire [WIDTH - 1:0] operands_i;
	input wire [4:0] is_boxed_i;
	input wire [2:0] rnd_mode_i;
	localparam [31:0] fpnew_pkg_OP_BITS = 4;
	input wire [3:0] op_i;
	input wire op_mod_i;
	input wire [2:0] src_fmt_i;
	input wire [2:0] dst_fmt_i;
	input wire [1:0] int_fmt_i;
	input wire tag_i;
	input wire mask_i;
	input wire [AuxType_AUX_BITS - 1:0] aux_i;
	input wire in_valid_i;
	output wire in_ready_o;
	input wire flush_i;
	output wire [WIDTH - 1:0] result_o;
	output wire [4:0] status_o;
	output wire extension_bit_o;
	output wire tag_o;
	output wire mask_o;
	output wire [AuxType_AUX_BITS - 1:0] aux_o;
	output wire out_valid_o;
	input wire out_ready_i;
	output wire busy_o;
	input wire [ExtRegEnaWidth - 1:0] reg_ena_i;
	output wire early_out_valid_o;
	localparam [31:0] NUM_INT_FORMATS = fpnew_pkg_NUM_INT_FORMATS;
	localparam [31:0] MAX_INT_WIDTH = fpnew_pkg_max_int_width(IntFmtConfig);
	function automatic [31:0] fpnew_pkg_exp_bits;
		input reg [2:0] fmt;
		fpnew_pkg_exp_bits = fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32];
	endfunction
	function automatic [31:0] fpnew_pkg_man_bits;
		input reg [2:0] fmt;
		fpnew_pkg_man_bits = fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32];
	endfunction
	function automatic [63:0] fpnew_pkg_super_format;
		input reg [0:4] cfg;
		reg [63:0] res;
		begin
			res = 1'sb0;
			begin : sv2v_autoblock_3
				reg [31:0] fmt;
				for (fmt = 0; fmt < fpnew_pkg_NUM_FP_FORMATS; fmt = fmt + 1)
					if (cfg[fmt]) begin
						res[63-:32] = $unsigned(fpnew_pkg_maximum(res[63-:32], fpnew_pkg_exp_bits(sv2v_cast_5D882(fmt))));
						res[31-:32] = $unsigned(fpnew_pkg_maximum(res[31-:32], fpnew_pkg_man_bits(sv2v_cast_5D882(fmt))));
					end
			end
			fpnew_pkg_super_format = res;
		end
	endfunction
	localparam [63:0] SUPER_FORMAT = fpnew_pkg_super_format(FpFmtConfig);
	localparam [31:0] SUPER_EXP_BITS = SUPER_FORMAT[63-:32];
	localparam [31:0] SUPER_MAN_BITS = SUPER_FORMAT[31-:32];
	localparam [31:0] SUPER_BIAS = (2 ** (SUPER_EXP_BITS - 1)) - 1;
	localparam [31:0] INT_MAN_WIDTH = fpnew_pkg_maximum(SUPER_MAN_BITS + 1, MAX_INT_WIDTH);
	localparam [31:0] LZC_RESULT_WIDTH = $clog2(INT_MAN_WIDTH);
	localparam [31:0] INT_EXP_WIDTH = fpnew_pkg_maximum($clog2(MAX_INT_WIDTH), fpnew_pkg_maximum(SUPER_EXP_BITS, $clog2(SUPER_BIAS + SUPER_MAN_BITS))) + 1;
	localparam NUM_INP_REGS = (PipeConfig == 2'd0 ? NumPipeRegs : (PipeConfig == 2'd3 ? (NumPipeRegs + 1) / 3 : 0));
	localparam NUM_MID_REGS = (PipeConfig == 2'd2 ? NumPipeRegs : (PipeConfig == 2'd3 ? (NumPipeRegs + 2) / 3 : 0));
	localparam NUM_OUT_REGS = (PipeConfig == 2'd1 ? NumPipeRegs : (PipeConfig == 2'd3 ? NumPipeRegs / 3 : 0));
	wire [WIDTH - 1:0] operands_q;
	wire [4:0] is_boxed_q;
	wire op_mod_q;
	wire [2:0] src_fmt_q;
	wire [2:0] dst_fmt_q;
	wire [1:0] int_fmt_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * WIDTH) + ((NUM_INP_REGS * WIDTH) - 1) : ((NUM_INP_REGS + 1) * WIDTH) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * WIDTH : 0)] inp_pipe_operands_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0)] inp_pipe_is_boxed_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0)] inp_pipe_rnd_mode_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_OP_BITS) + ((NUM_INP_REGS * fpnew_pkg_OP_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_OP_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_OP_BITS : 0)] inp_pipe_op_q;
	reg [0:NUM_INP_REGS] inp_pipe_op_mod_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS) + ((NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_FP_FORMAT_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS : 0)] inp_pipe_src_fmt_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS) + ((NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_FP_FORMAT_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS : 0)] inp_pipe_dst_fmt_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_INT_FORMAT_BITS) + ((NUM_INP_REGS * fpnew_pkg_INT_FORMAT_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_INT_FORMAT_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_INT_FORMAT_BITS : 0)] inp_pipe_int_fmt_q;
	reg [0:NUM_INP_REGS] inp_pipe_tag_q;
	reg [0:NUM_INP_REGS] inp_pipe_mask_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * AuxType_AUX_BITS) + ((NUM_INP_REGS * AuxType_AUX_BITS) - 1) : ((NUM_INP_REGS + 1) * AuxType_AUX_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * AuxType_AUX_BITS : 0)] inp_pipe_aux_q;
	reg [0:NUM_INP_REGS] inp_pipe_valid_q;
	wire [0:NUM_INP_REGS] inp_pipe_ready;
	wire [WIDTH * 1:1] sv2v_tmp_933AE;
	assign sv2v_tmp_933AE = operands_i;
	always @(*) inp_pipe_operands_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * WIDTH+:WIDTH] = sv2v_tmp_933AE;
	wire [5:1] sv2v_tmp_7038A;
	assign sv2v_tmp_7038A = is_boxed_i;
	always @(*) inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * NUM_FORMATS+:NUM_FORMATS] = sv2v_tmp_7038A;
	wire [3:1] sv2v_tmp_AA272;
	assign sv2v_tmp_AA272 = rnd_mode_i;
	always @(*) inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3+:3] = sv2v_tmp_AA272;
	wire [4:1] sv2v_tmp_14A3A;
	assign sv2v_tmp_14A3A = op_i;
	always @(*) inp_pipe_op_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] = sv2v_tmp_14A3A;
	wire [1:1] sv2v_tmp_72E02;
	assign sv2v_tmp_72E02 = op_mod_i;
	always @(*) inp_pipe_op_mod_q[0] = sv2v_tmp_72E02;
	wire [3:1] sv2v_tmp_8EF42;
	assign sv2v_tmp_8EF42 = src_fmt_i;
	always @(*) inp_pipe_src_fmt_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] = sv2v_tmp_8EF42;
	wire [3:1] sv2v_tmp_B0F12;
	assign sv2v_tmp_B0F12 = dst_fmt_i;
	always @(*) inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] = sv2v_tmp_B0F12;
	wire [2:1] sv2v_tmp_C9BC4;
	assign sv2v_tmp_C9BC4 = int_fmt_i;
	always @(*) inp_pipe_int_fmt_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_INT_FORMAT_BITS+:fpnew_pkg_INT_FORMAT_BITS] = sv2v_tmp_C9BC4;
	wire [1:1] sv2v_tmp_DE624;
	assign sv2v_tmp_DE624 = tag_i;
	always @(*) inp_pipe_tag_q[0] = sv2v_tmp_DE624;
	wire [1:1] sv2v_tmp_AE6A6;
	assign sv2v_tmp_AE6A6 = mask_i;
	always @(*) inp_pipe_mask_q[0] = sv2v_tmp_AE6A6;
	wire [AuxType_AUX_BITS * 1:1] sv2v_tmp_47FF6;
	assign sv2v_tmp_47FF6 = aux_i;
	always @(*) inp_pipe_aux_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] = sv2v_tmp_47FF6;
	wire [1:1] sv2v_tmp_CFC25;
	assign sv2v_tmp_CFC25 = in_valid_i;
	always @(*) inp_pipe_valid_q[0] = sv2v_tmp_CFC25;
	assign in_ready_o = inp_pipe_ready[0];
	genvar _gv_i_1;
	function automatic [3:0] sv2v_cast_4CD2E;
		input reg [3:0] inp;
		sv2v_cast_4CD2E = inp;
	endfunction
	function automatic [AuxType_AUX_BITS - 1:0] sv2v_cast_533F1;
		input reg [AuxType_AUX_BITS - 1:0] inp;
		sv2v_cast_533F1 = inp;
	endfunction
	generate
		for (_gv_i_1 = 0; _gv_i_1 < NUM_INP_REGS; _gv_i_1 = _gv_i_1 + 1) begin : gen_input_pipeline
			localparam i = _gv_i_1;
			wire reg_ena;
			assign inp_pipe_ready[i] = inp_pipe_ready[i + 1] | ~inp_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_valid_q[i + 1] <= 1'b0;
				else
					inp_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (inp_pipe_ready[i] ? inp_pipe_valid_q[i] : inp_pipe_valid_q[i + 1]));
			assign reg_ena = (inp_pipe_ready[i] & inp_pipe_valid_q[i]) | reg_ena_i[i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_operands_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * WIDTH+:WIDTH] <= 1'sb0;
				else
					inp_pipe_operands_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * WIDTH+:WIDTH] <= (reg_ena ? inp_pipe_operands_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * WIDTH+:WIDTH] : inp_pipe_operands_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * WIDTH+:WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS+:NUM_FORMATS] <= 1'sb0;
				else
					inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS+:NUM_FORMATS] <= (reg_ena ? inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * NUM_FORMATS+:NUM_FORMATS] : inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS+:NUM_FORMATS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= 3'b000;
				else
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= (reg_ena ? inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3+:3] : inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= sv2v_cast_4CD2E(0);
				else
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= (reg_ena ? inp_pipe_op_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] : inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_op_mod_q[i + 1] <= 1'sb0;
				else
					inp_pipe_op_mod_q[i + 1] <= (reg_ena ? inp_pipe_op_mod_q[i] : inp_pipe_op_mod_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_src_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= sv2v_cast_5D882(0);
				else
					inp_pipe_src_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= (reg_ena ? inp_pipe_src_fmt_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] : inp_pipe_src_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= sv2v_cast_5D882(0);
				else
					inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= (reg_ena ? inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] : inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_int_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_INT_FORMAT_BITS+:fpnew_pkg_INT_FORMAT_BITS] <= sv2v_cast_CDB06(0);
				else
					inp_pipe_int_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_INT_FORMAT_BITS+:fpnew_pkg_INT_FORMAT_BITS] <= (reg_ena ? inp_pipe_int_fmt_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_INT_FORMAT_BITS+:fpnew_pkg_INT_FORMAT_BITS] : inp_pipe_int_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_INT_FORMAT_BITS+:fpnew_pkg_INT_FORMAT_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_tag_q[i + 1] <= 1'b0;
				else
					inp_pipe_tag_q[i + 1] <= (reg_ena ? inp_pipe_tag_q[i] : inp_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_mask_q[i + 1] <= 1'sb0;
				else
					inp_pipe_mask_q[i + 1] <= (reg_ena ? inp_pipe_mask_q[i] : inp_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= sv2v_cast_533F1(1'sb0);
				else
					inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= (reg_ena ? inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS]);
		end
	endgenerate
	assign operands_q = inp_pipe_operands_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * WIDTH+:WIDTH];
	assign is_boxed_q = inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * NUM_FORMATS+:NUM_FORMATS];
	assign op_mod_q = inp_pipe_op_mod_q[NUM_INP_REGS];
	assign src_fmt_q = inp_pipe_src_fmt_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS];
	assign dst_fmt_q = inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS];
	assign int_fmt_q = inp_pipe_int_fmt_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_INT_FORMAT_BITS+:fpnew_pkg_INT_FORMAT_BITS];
	wire src_is_int;
	wire dst_is_int;
	assign src_is_int = inp_pipe_op_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] == sv2v_cast_4CD2E(12);
	assign dst_is_int = inp_pipe_op_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] == sv2v_cast_4CD2E(11);
	wire [INT_MAN_WIDTH - 1:0] encoded_mant;
	wire [4:0] fmt_sign;
	wire signed [(NUM_FORMATS * INT_EXP_WIDTH) - 1:0] fmt_exponent;
	wire [(NUM_FORMATS * INT_MAN_WIDTH) - 1:0] fmt_mantissa;
	wire signed [(NUM_FORMATS * INT_EXP_WIDTH) - 1:0] fmt_shift_compensation;
	wire [39:0] info;
	reg [(NUM_INT_FORMATS * INT_MAN_WIDTH) - 1:0] ifmt_input_val;
	wire int_sign;
	wire [INT_MAN_WIDTH - 1:0] int_value;
	wire [INT_MAN_WIDTH - 1:0] int_mantissa;
	genvar _gv_fmt_1;
	localparam [0:0] fpnew_pkg_DONT_CARE = 1'b1;
	function automatic signed [0:0] sv2v_cast_1_signed;
		input reg signed [0:0] inp;
		sv2v_cast_1_signed = inp;
	endfunction
	function automatic signed [31:0] sv2v_cast_32_signed;
		input reg signed [31:0] inp;
		sv2v_cast_32_signed = inp;
	endfunction
	generate
		for (_gv_fmt_1 = 0; _gv_fmt_1 < sv2v_cast_32_signed(NUM_FORMATS); _gv_fmt_1 = _gv_fmt_1 + 1) begin : fmt_init_inputs
			localparam fmt = _gv_fmt_1;
			localparam [31:0] FP_WIDTH = fpnew_pkg_fp_width(sv2v_cast_5D882(fmt));
			localparam [31:0] EXP_BITS = fpnew_pkg_exp_bits(sv2v_cast_5D882(fmt));
			localparam [31:0] MAN_BITS = fpnew_pkg_man_bits(sv2v_cast_5D882(fmt));
			if (FpFmtConfig[fmt]) begin : active_format
				localparam [2:0] FpFormat = sv2v_cast_5D882(fmt);
				fpnew_classifier #(
					.FpFormat(FpFormat),
					.NumOperands(1)
				) i_fpnew_classifier(
					.operands_i(operands_q[FP_WIDTH - 1:0]),
					.is_boxed_i(is_boxed_q[fmt]),
					.info_o(info[fmt * 8+:8])
				);
				assign fmt_sign[fmt] = operands_q[FP_WIDTH - 1];
				assign fmt_exponent[fmt * INT_EXP_WIDTH+:INT_EXP_WIDTH] = $signed({1'b0, operands_q[MAN_BITS+:EXP_BITS]});
				assign fmt_mantissa[fmt * INT_MAN_WIDTH+:INT_MAN_WIDTH] = {info[(fmt * 8) + 7], operands_q[MAN_BITS - 1:0]};
				assign fmt_shift_compensation[fmt * INT_EXP_WIDTH+:INT_EXP_WIDTH] = $signed((INT_MAN_WIDTH - 1) - MAN_BITS);
			end
			else begin : inactive_format
				assign info[fmt * 8+:8] = {fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE};
				assign fmt_sign[fmt] = fpnew_pkg_DONT_CARE;
				assign fmt_exponent[fmt * INT_EXP_WIDTH+:INT_EXP_WIDTH] = {INT_EXP_WIDTH {sv2v_cast_1_signed(fpnew_pkg_DONT_CARE)}};
				assign fmt_mantissa[fmt * INT_MAN_WIDTH+:INT_MAN_WIDTH] = {INT_MAN_WIDTH {fpnew_pkg_DONT_CARE}};
				assign fmt_shift_compensation[fmt * INT_EXP_WIDTH+:INT_EXP_WIDTH] = {INT_EXP_WIDTH {sv2v_cast_1_signed(fpnew_pkg_DONT_CARE)}};
			end
		end
	endgenerate
	genvar _gv_ifmt_1;
	function automatic [0:0] sv2v_cast_1;
		input reg [0:0] inp;
		sv2v_cast_1 = inp;
	endfunction
	generate
		for (_gv_ifmt_1 = 0; _gv_ifmt_1 < sv2v_cast_32_signed(NUM_INT_FORMATS); _gv_ifmt_1 = _gv_ifmt_1 + 1) begin : gen_sign_extend_int
			localparam ifmt = _gv_ifmt_1;
			localparam [31:0] INT_WIDTH = fpnew_pkg_int_width(sv2v_cast_CDB06(ifmt));
			if (IntFmtConfig[ifmt]) begin : active_format
				always @(*) begin : sign_ext_input
					if (_sv2v_0)
						;
					ifmt_input_val[ifmt * INT_MAN_WIDTH+:INT_MAN_WIDTH] = {INT_MAN_WIDTH {sv2v_cast_1(operands_q[INT_WIDTH - 1] & ~op_mod_q)}};
					ifmt_input_val[(ifmt * INT_MAN_WIDTH) + (INT_WIDTH - 1)-:INT_WIDTH] = operands_q[INT_WIDTH - 1:0];
				end
			end
			else begin : inactive_format
				wire [INT_MAN_WIDTH * 1:1] sv2v_tmp_F208D;
				assign sv2v_tmp_F208D = {INT_MAN_WIDTH {fpnew_pkg_DONT_CARE}};
				always @(*) ifmt_input_val[ifmt * INT_MAN_WIDTH+:INT_MAN_WIDTH] = sv2v_tmp_F208D;
			end
		end
	endgenerate
	assign int_value = ifmt_input_val[int_fmt_q * INT_MAN_WIDTH+:INT_MAN_WIDTH];
	assign int_sign = int_value[INT_MAN_WIDTH - 1] & ~op_mod_q;
	assign int_mantissa = (int_sign ? $unsigned(-int_value) : int_value);
	assign encoded_mant = (src_is_int ? int_mantissa : fmt_mantissa[src_fmt_q * INT_MAN_WIDTH+:INT_MAN_WIDTH]);
	wire signed [INT_EXP_WIDTH - 1:0] src_bias;
	wire signed [INT_EXP_WIDTH - 1:0] src_exp;
	wire signed [INT_EXP_WIDTH - 1:0] src_subnormal;
	wire signed [INT_EXP_WIDTH - 1:0] src_offset;
	function automatic [31:0] fpnew_pkg_bias;
		input reg [2:0] fmt;
		fpnew_pkg_bias = $unsigned((2 ** (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] - 1)) - 1);
	endfunction
	assign src_bias = $signed(fpnew_pkg_bias(src_fmt_q));
	assign src_exp = fmt_exponent[src_fmt_q * INT_EXP_WIDTH+:INT_EXP_WIDTH];
	assign src_subnormal = $signed({1'b0, info[(src_fmt_q * 8) + 6]});
	assign src_offset = fmt_shift_compensation[src_fmt_q * INT_EXP_WIDTH+:INT_EXP_WIDTH];
	wire input_sign;
	wire signed [INT_EXP_WIDTH - 1:0] input_exp;
	wire [INT_MAN_WIDTH - 1:0] input_mant;
	wire mant_is_zero;
	wire signed [INT_EXP_WIDTH - 1:0] fp_input_exp;
	wire signed [INT_EXP_WIDTH - 1:0] int_input_exp;
	wire [LZC_RESULT_WIDTH - 1:0] renorm_shamt;
	wire [LZC_RESULT_WIDTH:0] renorm_shamt_sgn;
	lzc #(
		.WIDTH(INT_MAN_WIDTH),
		.MODE(1)
	) i_lzc(
		.in_i(encoded_mant),
		.cnt_o(renorm_shamt),
		.empty_o(mant_is_zero)
	);
	assign renorm_shamt_sgn = $signed({1'b0, renorm_shamt});
	assign input_sign = (src_is_int ? int_sign : fmt_sign[src_fmt_q]);
	assign input_mant = encoded_mant << renorm_shamt;
	assign fp_input_exp = $signed((((src_exp + src_subnormal) - src_bias) - renorm_shamt_sgn) + src_offset);
	assign int_input_exp = $signed((INT_MAN_WIDTH - 1) - renorm_shamt_sgn);
	assign input_exp = (src_is_int ? int_input_exp : fp_input_exp);
	wire signed [INT_EXP_WIDTH - 1:0] destination_exp;
	assign destination_exp = input_exp + $signed(fpnew_pkg_bias(dst_fmt_q));
	wire input_sign_q;
	wire signed [INT_EXP_WIDTH - 1:0] input_exp_q;
	wire [INT_MAN_WIDTH - 1:0] input_mant_q;
	wire signed [INT_EXP_WIDTH - 1:0] destination_exp_q;
	wire src_is_int_q;
	wire dst_is_int_q;
	wire [7:0] info_q;
	wire mant_is_zero_q;
	wire op_mod_q2;
	wire [2:0] rnd_mode_q;
	wire [2:0] src_fmt_q2;
	wire [2:0] dst_fmt_q2;
	wire [1:0] int_fmt_q2;
	reg [0:NUM_MID_REGS] mid_pipe_input_sign_q;
	reg signed [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * INT_EXP_WIDTH) + ((NUM_MID_REGS * INT_EXP_WIDTH) - 1) : ((NUM_MID_REGS + 1) * INT_EXP_WIDTH) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * INT_EXP_WIDTH : 0)] mid_pipe_input_exp_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * INT_MAN_WIDTH) + ((NUM_MID_REGS * INT_MAN_WIDTH) - 1) : ((NUM_MID_REGS + 1) * INT_MAN_WIDTH) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * INT_MAN_WIDTH : 0)] mid_pipe_input_mant_q;
	reg signed [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * INT_EXP_WIDTH) + ((NUM_MID_REGS * INT_EXP_WIDTH) - 1) : ((NUM_MID_REGS + 1) * INT_EXP_WIDTH) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * INT_EXP_WIDTH : 0)] mid_pipe_dest_exp_q;
	reg [0:NUM_MID_REGS] mid_pipe_src_is_int_q;
	reg [0:NUM_MID_REGS] mid_pipe_dst_is_int_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * 8) + ((NUM_MID_REGS * 8) - 1) : ((NUM_MID_REGS + 1) * 8) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * 8 : 0)] mid_pipe_info_q;
	reg [0:NUM_MID_REGS] mid_pipe_mant_zero_q;
	reg [0:NUM_MID_REGS] mid_pipe_op_mod_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * 3) + ((NUM_MID_REGS * 3) - 1) : ((NUM_MID_REGS + 1) * 3) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * 3 : 0)] mid_pipe_rnd_mode_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * fpnew_pkg_FP_FORMAT_BITS) + ((NUM_MID_REGS * fpnew_pkg_FP_FORMAT_BITS) - 1) : ((NUM_MID_REGS + 1) * fpnew_pkg_FP_FORMAT_BITS) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * fpnew_pkg_FP_FORMAT_BITS : 0)] mid_pipe_src_fmt_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * fpnew_pkg_FP_FORMAT_BITS) + ((NUM_MID_REGS * fpnew_pkg_FP_FORMAT_BITS) - 1) : ((NUM_MID_REGS + 1) * fpnew_pkg_FP_FORMAT_BITS) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * fpnew_pkg_FP_FORMAT_BITS : 0)] mid_pipe_dst_fmt_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * fpnew_pkg_INT_FORMAT_BITS) + ((NUM_MID_REGS * fpnew_pkg_INT_FORMAT_BITS) - 1) : ((NUM_MID_REGS + 1) * fpnew_pkg_INT_FORMAT_BITS) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * fpnew_pkg_INT_FORMAT_BITS : 0)] mid_pipe_int_fmt_q;
	reg [0:NUM_MID_REGS] mid_pipe_tag_q;
	reg [0:NUM_MID_REGS] mid_pipe_mask_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * AuxType_AUX_BITS) + ((NUM_MID_REGS * AuxType_AUX_BITS) - 1) : ((NUM_MID_REGS + 1) * AuxType_AUX_BITS) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * AuxType_AUX_BITS : 0)] mid_pipe_aux_q;
	reg [0:NUM_MID_REGS] mid_pipe_valid_q;
	wire [0:NUM_MID_REGS] mid_pipe_ready;
	wire [1:1] sv2v_tmp_73C39;
	assign sv2v_tmp_73C39 = input_sign;
	always @(*) mid_pipe_input_sign_q[0] = sv2v_tmp_73C39;
	wire [INT_EXP_WIDTH * 1:1] sv2v_tmp_D63AF;
	assign sv2v_tmp_D63AF = input_exp;
	always @(*) mid_pipe_input_exp_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * INT_EXP_WIDTH+:INT_EXP_WIDTH] = sv2v_tmp_D63AF;
	wire [INT_MAN_WIDTH * 1:1] sv2v_tmp_CED01;
	assign sv2v_tmp_CED01 = input_mant;
	always @(*) mid_pipe_input_mant_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * INT_MAN_WIDTH+:INT_MAN_WIDTH] = sv2v_tmp_CED01;
	wire [INT_EXP_WIDTH * 1:1] sv2v_tmp_5026E;
	assign sv2v_tmp_5026E = destination_exp;
	always @(*) mid_pipe_dest_exp_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * INT_EXP_WIDTH+:INT_EXP_WIDTH] = sv2v_tmp_5026E;
	wire [1:1] sv2v_tmp_6F1F9;
	assign sv2v_tmp_6F1F9 = src_is_int;
	always @(*) mid_pipe_src_is_int_q[0] = sv2v_tmp_6F1F9;
	wire [1:1] sv2v_tmp_202B9;
	assign sv2v_tmp_202B9 = dst_is_int;
	always @(*) mid_pipe_dst_is_int_q[0] = sv2v_tmp_202B9;
	wire [8:1] sv2v_tmp_C577A;
	assign sv2v_tmp_C577A = info[src_fmt_q * 8+:8];
	always @(*) mid_pipe_info_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * 8+:8] = sv2v_tmp_C577A;
	wire [1:1] sv2v_tmp_CCDAF;
	assign sv2v_tmp_CCDAF = mant_is_zero;
	always @(*) mid_pipe_mant_zero_q[0] = sv2v_tmp_CCDAF;
	wire [1:1] sv2v_tmp_0DC3D;
	assign sv2v_tmp_0DC3D = op_mod_q;
	always @(*) mid_pipe_op_mod_q[0] = sv2v_tmp_0DC3D;
	wire [3:1] sv2v_tmp_EC44B;
	assign sv2v_tmp_EC44B = inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3];
	always @(*) mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * 3+:3] = sv2v_tmp_EC44B;
	wire [3:1] sv2v_tmp_8D32D;
	assign sv2v_tmp_8D32D = src_fmt_q;
	always @(*) mid_pipe_src_fmt_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] = sv2v_tmp_8D32D;
	wire [3:1] sv2v_tmp_9DD7D;
	assign sv2v_tmp_9DD7D = dst_fmt_q;
	always @(*) mid_pipe_dst_fmt_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] = sv2v_tmp_9DD7D;
	wire [2:1] sv2v_tmp_5CA4B;
	assign sv2v_tmp_5CA4B = int_fmt_q;
	always @(*) mid_pipe_int_fmt_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * fpnew_pkg_INT_FORMAT_BITS+:fpnew_pkg_INT_FORMAT_BITS] = sv2v_tmp_5CA4B;
	wire [1:1] sv2v_tmp_7259D;
	assign sv2v_tmp_7259D = inp_pipe_tag_q[NUM_INP_REGS];
	always @(*) mid_pipe_tag_q[0] = sv2v_tmp_7259D;
	wire [1:1] sv2v_tmp_FAFEF;
	assign sv2v_tmp_FAFEF = inp_pipe_mask_q[NUM_INP_REGS];
	always @(*) mid_pipe_mask_q[0] = sv2v_tmp_FAFEF;
	wire [AuxType_AUX_BITS * 1:1] sv2v_tmp_E40B9;
	assign sv2v_tmp_E40B9 = inp_pipe_aux_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS];
	always @(*) mid_pipe_aux_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] = sv2v_tmp_E40B9;
	wire [1:1] sv2v_tmp_C7159;
	assign sv2v_tmp_C7159 = inp_pipe_valid_q[NUM_INP_REGS];
	always @(*) mid_pipe_valid_q[0] = sv2v_tmp_C7159;
	assign inp_pipe_ready[NUM_INP_REGS] = mid_pipe_ready[0];
	genvar _gv_i_2;
	generate
		for (_gv_i_2 = 0; _gv_i_2 < NUM_MID_REGS; _gv_i_2 = _gv_i_2 + 1) begin : gen_inside_pipeline
			localparam i = _gv_i_2;
			wire reg_ena;
			assign mid_pipe_ready[i] = mid_pipe_ready[i + 1] | ~mid_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_valid_q[i + 1] <= 1'b0;
				else
					mid_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (mid_pipe_ready[i] ? mid_pipe_valid_q[i] : mid_pipe_valid_q[i + 1]));
			assign reg_ena = (mid_pipe_ready[i] & mid_pipe_valid_q[i]) | reg_ena_i[NUM_INP_REGS + i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_input_sign_q[i + 1] <= 1'sb0;
				else
					mid_pipe_input_sign_q[i + 1] <= (reg_ena ? mid_pipe_input_sign_q[i] : mid_pipe_input_sign_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_input_exp_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * INT_EXP_WIDTH+:INT_EXP_WIDTH] <= 1'sb0;
				else
					mid_pipe_input_exp_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * INT_EXP_WIDTH+:INT_EXP_WIDTH] <= (reg_ena ? mid_pipe_input_exp_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * INT_EXP_WIDTH+:INT_EXP_WIDTH] : mid_pipe_input_exp_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * INT_EXP_WIDTH+:INT_EXP_WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_input_mant_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * INT_MAN_WIDTH+:INT_MAN_WIDTH] <= 1'sb0;
				else
					mid_pipe_input_mant_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * INT_MAN_WIDTH+:INT_MAN_WIDTH] <= (reg_ena ? mid_pipe_input_mant_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * INT_MAN_WIDTH+:INT_MAN_WIDTH] : mid_pipe_input_mant_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * INT_MAN_WIDTH+:INT_MAN_WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_dest_exp_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * INT_EXP_WIDTH+:INT_EXP_WIDTH] <= 1'sb0;
				else
					mid_pipe_dest_exp_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * INT_EXP_WIDTH+:INT_EXP_WIDTH] <= (reg_ena ? mid_pipe_dest_exp_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * INT_EXP_WIDTH+:INT_EXP_WIDTH] : mid_pipe_dest_exp_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * INT_EXP_WIDTH+:INT_EXP_WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_src_is_int_q[i + 1] <= 1'sb0;
				else
					mid_pipe_src_is_int_q[i + 1] <= (reg_ena ? mid_pipe_src_is_int_q[i] : mid_pipe_src_is_int_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_dst_is_int_q[i + 1] <= 1'sb0;
				else
					mid_pipe_dst_is_int_q[i + 1] <= (reg_ena ? mid_pipe_dst_is_int_q[i] : mid_pipe_dst_is_int_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_info_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 8+:8] <= 1'sb0;
				else
					mid_pipe_info_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 8+:8] <= (reg_ena ? mid_pipe_info_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * 8+:8] : mid_pipe_info_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 8+:8]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_mant_zero_q[i + 1] <= 1'sb0;
				else
					mid_pipe_mant_zero_q[i + 1] <= (reg_ena ? mid_pipe_mant_zero_q[i] : mid_pipe_mant_zero_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_op_mod_q[i + 1] <= 1'sb0;
				else
					mid_pipe_op_mod_q[i + 1] <= (reg_ena ? mid_pipe_op_mod_q[i] : mid_pipe_op_mod_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 3+:3] <= 3'b000;
				else
					mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 3+:3] <= (reg_ena ? mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * 3+:3] : mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 3+:3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_src_fmt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= sv2v_cast_5D882(0);
				else
					mid_pipe_src_fmt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= (reg_ena ? mid_pipe_src_fmt_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] : mid_pipe_src_fmt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_dst_fmt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= sv2v_cast_5D882(0);
				else
					mid_pipe_dst_fmt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= (reg_ena ? mid_pipe_dst_fmt_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] : mid_pipe_dst_fmt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_int_fmt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * fpnew_pkg_INT_FORMAT_BITS+:fpnew_pkg_INT_FORMAT_BITS] <= sv2v_cast_CDB06(0);
				else
					mid_pipe_int_fmt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * fpnew_pkg_INT_FORMAT_BITS+:fpnew_pkg_INT_FORMAT_BITS] <= (reg_ena ? mid_pipe_int_fmt_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * fpnew_pkg_INT_FORMAT_BITS+:fpnew_pkg_INT_FORMAT_BITS] : mid_pipe_int_fmt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * fpnew_pkg_INT_FORMAT_BITS+:fpnew_pkg_INT_FORMAT_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_tag_q[i + 1] <= 1'b0;
				else
					mid_pipe_tag_q[i + 1] <= (reg_ena ? mid_pipe_tag_q[i] : mid_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_mask_q[i + 1] <= 1'sb0;
				else
					mid_pipe_mask_q[i + 1] <= (reg_ena ? mid_pipe_mask_q[i] : mid_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_aux_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= sv2v_cast_533F1(1'sb0);
				else
					mid_pipe_aux_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= (reg_ena ? mid_pipe_aux_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : mid_pipe_aux_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS]);
		end
	endgenerate
	assign input_sign_q = mid_pipe_input_sign_q[NUM_MID_REGS];
	assign input_exp_q = mid_pipe_input_exp_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * INT_EXP_WIDTH+:INT_EXP_WIDTH];
	assign input_mant_q = mid_pipe_input_mant_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * INT_MAN_WIDTH+:INT_MAN_WIDTH];
	assign destination_exp_q = mid_pipe_dest_exp_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * INT_EXP_WIDTH+:INT_EXP_WIDTH];
	assign src_is_int_q = mid_pipe_src_is_int_q[NUM_MID_REGS];
	assign dst_is_int_q = mid_pipe_dst_is_int_q[NUM_MID_REGS];
	assign info_q = mid_pipe_info_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * 8+:8];
	assign mant_is_zero_q = mid_pipe_mant_zero_q[NUM_MID_REGS];
	assign op_mod_q2 = mid_pipe_op_mod_q[NUM_MID_REGS];
	assign rnd_mode_q = mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * 3+:3];
	assign src_fmt_q2 = mid_pipe_src_fmt_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS];
	assign dst_fmt_q2 = mid_pipe_dst_fmt_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS];
	assign int_fmt_q2 = mid_pipe_int_fmt_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * fpnew_pkg_INT_FORMAT_BITS+:fpnew_pkg_INT_FORMAT_BITS];
	reg [INT_EXP_WIDTH - 1:0] final_exp;
	reg [2 * INT_MAN_WIDTH:0] preshift_mant;
	wire [2 * INT_MAN_WIDTH:0] destination_mant;
	wire [SUPER_MAN_BITS - 1:0] final_mant;
	wire [MAX_INT_WIDTH - 1:0] final_int;
	reg [$clog2(INT_MAN_WIDTH + 1) - 1:0] denorm_shamt;
	wire [1:0] fp_round_sticky_bits;
	wire [1:0] int_round_sticky_bits;
	wire [1:0] round_sticky_bits;
	reg of_before_round;
	reg uf_before_round;
	always @(*) begin : cast_value
		if (_sv2v_0)
			;
		final_exp = $unsigned(destination_exp_q);
		preshift_mant = 1'sb0;
		denorm_shamt = SUPER_MAN_BITS - fpnew_pkg_man_bits(dst_fmt_q2);
		of_before_round = 1'b0;
		uf_before_round = 1'b0;
		preshift_mant = input_mant_q << (INT_MAN_WIDTH + 1);
		if (dst_is_int_q) begin
			denorm_shamt = $unsigned((MAX_INT_WIDTH - 1) - input_exp_q);
			if ((input_exp_q >= $signed((fpnew_pkg_int_width(int_fmt_q2) - 1) + op_mod_q2)) && !(((!op_mod_q2 && input_sign_q) && (input_exp_q == $signed(fpnew_pkg_int_width(int_fmt_q2) - 1))) && (input_mant_q == {1'b1, {INT_MAN_WIDTH - 1 {1'b0}}}))) begin
				denorm_shamt = 1'sb0;
				of_before_round = 1'b1;
			end
			else if (input_exp_q < -1) begin
				denorm_shamt = MAX_INT_WIDTH + 1;
				uf_before_round = 1'b1;
			end
		end
		else if (~src_is_int_q && info_q[4]) begin
			final_exp = $unsigned((2 ** fpnew_pkg_exp_bits(dst_fmt_q2)) - 1);
			preshift_mant = 1'sb0;
		end
		else if (destination_exp_q >= ($signed(2 ** fpnew_pkg_exp_bits(dst_fmt_q2)) - 1)) begin
			final_exp = $unsigned((2 ** fpnew_pkg_exp_bits(dst_fmt_q2)) - 2);
			preshift_mant = 1'sb1;
			of_before_round = 1'b1;
		end
		else if ((destination_exp_q < 1) && (destination_exp_q >= -$signed(fpnew_pkg_man_bits(dst_fmt_q2)))) begin
			final_exp = 1'sb0;
			denorm_shamt = $unsigned((denorm_shamt + 1) - destination_exp_q);
			uf_before_round = 1'b1;
		end
		else if (destination_exp_q < -$signed(fpnew_pkg_man_bits(dst_fmt_q2))) begin
			final_exp = 1'sb0;
			denorm_shamt = $unsigned((denorm_shamt + 2) + fpnew_pkg_man_bits(dst_fmt_q2));
			uf_before_round = 1'b1;
		end
	end
	localparam NUM_FP_STICKY = ((2 * INT_MAN_WIDTH) - SUPER_MAN_BITS) - 1;
	localparam NUM_INT_STICKY = (2 * INT_MAN_WIDTH) - MAX_INT_WIDTH;
	assign destination_mant = preshift_mant >> denorm_shamt;
	assign {final_mant, fp_round_sticky_bits[1]} = destination_mant[(2 * INT_MAN_WIDTH) - 1-:SUPER_MAN_BITS + 1];
	assign {final_int, int_round_sticky_bits[1]} = destination_mant[2 * INT_MAN_WIDTH-:MAX_INT_WIDTH + 1];
	assign fp_round_sticky_bits[0] = |{destination_mant[NUM_FP_STICKY - 1:0]};
	assign int_round_sticky_bits[0] = |{destination_mant[NUM_INT_STICKY - 1:0]};
	assign round_sticky_bits = (dst_is_int_q ? int_round_sticky_bits : fp_round_sticky_bits);
	wire [WIDTH - 1:0] pre_round_abs;
	wire of_after_round;
	wire uf_after_round;
	reg [(NUM_FORMATS * WIDTH) - 1:0] fmt_pre_round_abs;
	reg [4:0] fmt_of_after_round;
	reg [4:0] fmt_uf_after_round;
	reg [(NUM_INT_FORMATS * WIDTH) - 1:0] ifmt_pre_round_abs;
	reg [(NUM_INT_FORMATS * WIDTH) - 1:0] ifmt_rounded_signed_res;
	reg [3:0] ifmt_of_after_round;
	wire rounded_sign;
	wire [WIDTH - 1:0] rounded_abs;
	wire result_true_zero;
	wire [WIDTH - 1:0] rounded_uint_res;
	wire [WIDTH - 1:0] rounded_int_res;
	wire rounded_int_res_zero;
	genvar _gv_fmt_2;
	generate
		for (_gv_fmt_2 = 0; _gv_fmt_2 < sv2v_cast_32_signed(NUM_FORMATS); _gv_fmt_2 = _gv_fmt_2 + 1) begin : gen_res_assemble
			localparam fmt = _gv_fmt_2;
			localparam [31:0] EXP_BITS = fpnew_pkg_exp_bits(sv2v_cast_5D882(fmt));
			localparam [31:0] MAN_BITS = fpnew_pkg_man_bits(sv2v_cast_5D882(fmt));
			if (FpFmtConfig[fmt]) begin : active_format
				always @(*) begin : assemble_result
					if (_sv2v_0)
						;
					fmt_pre_round_abs[fmt * WIDTH+:WIDTH] = {final_exp[EXP_BITS - 1:0], final_mant[MAN_BITS - 1:0]};
				end
			end
			else begin : inactive_format
				wire [WIDTH * 1:1] sv2v_tmp_DA55D;
				assign sv2v_tmp_DA55D = {WIDTH {fpnew_pkg_DONT_CARE}};
				always @(*) fmt_pre_round_abs[fmt * WIDTH+:WIDTH] = sv2v_tmp_DA55D;
			end
		end
	endgenerate
	genvar _gv_ifmt_2;
	generate
		for (_gv_ifmt_2 = 0; _gv_ifmt_2 < sv2v_cast_32_signed(NUM_INT_FORMATS); _gv_ifmt_2 = _gv_ifmt_2 + 1) begin : gen_int_res_zero_ext
			localparam ifmt = _gv_ifmt_2;
			localparam [31:0] INT_WIDTH = fpnew_pkg_int_width(sv2v_cast_CDB06(ifmt));
			if (IntFmtConfig[ifmt]) begin : active_format
				always @(*) begin : assemble_result
					if (_sv2v_0)
						;
					ifmt_pre_round_abs[ifmt * WIDTH+:WIDTH] = 1'sb0;
					ifmt_pre_round_abs[(ifmt * WIDTH) + (INT_WIDTH - 1)-:INT_WIDTH] = final_int[INT_WIDTH - 1:0];
				end
			end
			else begin : inactive_format
				wire [WIDTH * 1:1] sv2v_tmp_7C8AF;
				assign sv2v_tmp_7C8AF = {WIDTH {fpnew_pkg_DONT_CARE}};
				always @(*) ifmt_pre_round_abs[ifmt * WIDTH+:WIDTH] = sv2v_tmp_7C8AF;
			end
		end
	endgenerate
	assign pre_round_abs = (dst_is_int_q ? ifmt_pre_round_abs[int_fmt_q2 * WIDTH+:WIDTH] : fmt_pre_round_abs[dst_fmt_q2 * WIDTH+:WIDTH]);
	fpnew_rounding #(.AbsWidth(WIDTH)) i_fpnew_rounding(
		.abs_value_i(pre_round_abs),
		.sign_i(input_sign_q),
		.round_sticky_bits_i(round_sticky_bits),
		.rnd_mode_i(rnd_mode_q),
		.effective_subtraction_i(1'b0),
		.abs_rounded_o(rounded_abs),
		.sign_o(rounded_sign),
		.exact_zero_o(result_true_zero)
	);
	reg [(NUM_FORMATS * WIDTH) - 1:0] fmt_result;
	genvar _gv_fmt_3;
	generate
		for (_gv_fmt_3 = 0; _gv_fmt_3 < sv2v_cast_32_signed(NUM_FORMATS); _gv_fmt_3 = _gv_fmt_3 + 1) begin : gen_sign_inject
			localparam fmt = _gv_fmt_3;
			localparam [31:0] FP_WIDTH = fpnew_pkg_fp_width(sv2v_cast_5D882(fmt));
			localparam [31:0] EXP_BITS = fpnew_pkg_exp_bits(sv2v_cast_5D882(fmt));
			localparam [31:0] MAN_BITS = fpnew_pkg_man_bits(sv2v_cast_5D882(fmt));
			if (FpFmtConfig[fmt]) begin : active_format
				always @(*) begin : post_process
					if (_sv2v_0)
						;
					fmt_uf_after_round[fmt] = rounded_abs[(EXP_BITS + MAN_BITS) - 1:MAN_BITS] == {(((EXP_BITS + MAN_BITS) - 1) >= MAN_BITS ? (((EXP_BITS + MAN_BITS) - 1) - MAN_BITS) + 1 : (MAN_BITS - ((EXP_BITS + MAN_BITS) - 1)) + 1) * 1 {1'sb0}};
					fmt_of_after_round[fmt] = rounded_abs[(EXP_BITS + MAN_BITS) - 1:MAN_BITS] == {(((EXP_BITS + MAN_BITS) - 1) >= MAN_BITS ? (((EXP_BITS + MAN_BITS) - 1) - MAN_BITS) + 1 : (MAN_BITS - ((EXP_BITS + MAN_BITS) - 1)) + 1) * 1 {1'sb1}};
					fmt_result[fmt * WIDTH+:WIDTH] = 1'sb1;
					fmt_result[(fmt * WIDTH) + (FP_WIDTH - 1)-:FP_WIDTH] = (src_is_int_q & mant_is_zero_q ? {FP_WIDTH * 1 {1'sb0}} : {rounded_sign, rounded_abs[(EXP_BITS + MAN_BITS) - 1:0]});
				end
			end
			else begin : inactive_format
				wire [1:1] sv2v_tmp_4C394;
				assign sv2v_tmp_4C394 = fpnew_pkg_DONT_CARE;
				always @(*) fmt_uf_after_round[fmt] = sv2v_tmp_4C394;
				wire [1:1] sv2v_tmp_5852E;
				assign sv2v_tmp_5852E = fpnew_pkg_DONT_CARE;
				always @(*) fmt_of_after_round[fmt] = sv2v_tmp_5852E;
				wire [WIDTH * 1:1] sv2v_tmp_F321A;
				assign sv2v_tmp_F321A = {WIDTH {fpnew_pkg_DONT_CARE}};
				always @(*) fmt_result[fmt * WIDTH+:WIDTH] = sv2v_tmp_F321A;
			end
		end
	endgenerate
	assign rounded_uint_res = (rounded_sign ? $unsigned(-rounded_abs) : rounded_abs);
	genvar _gv_ifmt_3;
	generate
		for (_gv_ifmt_3 = 0; _gv_ifmt_3 < sv2v_cast_32_signed(NUM_INT_FORMATS); _gv_ifmt_3 = _gv_ifmt_3 + 1) begin : gen_int_res_sign_ext
			localparam ifmt = _gv_ifmt_3;
			localparam [31:0] INT_WIDTH = fpnew_pkg_int_width(sv2v_cast_CDB06(ifmt));
			if (IntFmtConfig[ifmt]) begin : active_format
				always @(*) begin : assemble_result
					if (_sv2v_0)
						;
					ifmt_rounded_signed_res[ifmt * WIDTH+:WIDTH] = {WIDTH {rounded_uint_res[INT_WIDTH - 1]}};
					ifmt_rounded_signed_res[(ifmt * WIDTH) + (INT_WIDTH - 1)-:INT_WIDTH] = rounded_uint_res[INT_WIDTH - 1:0];
				end
			end
			else begin : inactive_format
				wire [WIDTH * 1:1] sv2v_tmp_79864;
				assign sv2v_tmp_79864 = {WIDTH {fpnew_pkg_DONT_CARE}};
				always @(*) ifmt_rounded_signed_res[ifmt * WIDTH+:WIDTH] = sv2v_tmp_79864;
			end
		end
	endgenerate
	assign rounded_int_res = ifmt_rounded_signed_res[int_fmt_q2 * WIDTH+:WIDTH];
	assign rounded_int_res_zero = rounded_int_res == {WIDTH {1'sb0}};
	genvar _gv_ifmt_4;
	generate
		for (_gv_ifmt_4 = 0; _gv_ifmt_4 < sv2v_cast_32_signed(NUM_INT_FORMATS); _gv_ifmt_4 = _gv_ifmt_4 + 1) begin : gen_int_overflow
			localparam ifmt = _gv_ifmt_4;
			localparam [31:0] INT_WIDTH = fpnew_pkg_int_width(sv2v_cast_CDB06(ifmt));
			if (IntFmtConfig[ifmt]) begin : active_format
				always @(*) begin : detect_overflow
					if (_sv2v_0)
						;
					ifmt_of_after_round[ifmt] = 1'b0;
					if (!rounded_sign && (input_exp_q == $signed((INT_WIDTH - 2) + op_mod_q2)))
						ifmt_of_after_round[ifmt] = ~rounded_int_res[(INT_WIDTH - 2) + op_mod_q2];
				end
			end
			else begin : inactive_format
				wire [1:1] sv2v_tmp_13A6C;
				assign sv2v_tmp_13A6C = fpnew_pkg_DONT_CARE;
				always @(*) ifmt_of_after_round[ifmt] = sv2v_tmp_13A6C;
			end
		end
	endgenerate
	assign uf_after_round = fmt_uf_after_round[dst_fmt_q2];
	assign of_after_round = (dst_is_int_q ? ifmt_of_after_round[int_fmt_q2] : fmt_of_after_round[dst_fmt_q2]);
	wire [WIDTH - 1:0] fp_special_result;
	wire [4:0] fp_special_status;
	wire fp_result_is_special;
	reg [(NUM_FORMATS * WIDTH) - 1:0] fmt_special_result;
	genvar _gv_fmt_4;
	generate
		for (_gv_fmt_4 = 0; _gv_fmt_4 < sv2v_cast_32_signed(NUM_FORMATS); _gv_fmt_4 = _gv_fmt_4 + 1) begin : gen_special_results
			localparam fmt = _gv_fmt_4;
			localparam [31:0] FP_WIDTH = fpnew_pkg_fp_width(sv2v_cast_5D882(fmt));
			localparam [31:0] EXP_BITS = fpnew_pkg_exp_bits(sv2v_cast_5D882(fmt));
			localparam [31:0] MAN_BITS = fpnew_pkg_man_bits(sv2v_cast_5D882(fmt));
			localparam [EXP_BITS - 1:0] QNAN_EXPONENT = 1'sb1;
			localparam [MAN_BITS - 1:0] QNAN_MANTISSA = 2 ** (MAN_BITS - 1);
			if (FpFmtConfig[fmt]) begin : active_format
				always @(*) begin : special_results
					reg [FP_WIDTH - 1:0] special_res;
					if (_sv2v_0)
						;
					special_res = (info_q[5] ? input_sign_q << (FP_WIDTH - 1) : {1'b0, QNAN_EXPONENT, QNAN_MANTISSA});
					fmt_special_result[fmt * WIDTH+:WIDTH] = 1'sb1;
					fmt_special_result[(fmt * WIDTH) + (FP_WIDTH - 1)-:FP_WIDTH] = special_res;
				end
			end
			else begin : inactive_format
				wire [WIDTH * 1:1] sv2v_tmp_294DC;
				assign sv2v_tmp_294DC = {WIDTH {fpnew_pkg_DONT_CARE}};
				always @(*) fmt_special_result[fmt * WIDTH+:WIDTH] = sv2v_tmp_294DC;
			end
		end
	endgenerate
	assign fp_result_is_special = ~src_is_int_q & ((info_q[5] | info_q[3]) | ~info_q[0]);
	assign fp_special_status = {info_q[2], 4'b0000};
	assign fp_special_result = fmt_special_result[dst_fmt_q2 * WIDTH+:WIDTH];
	wire [WIDTH - 1:0] int_special_result;
	wire [4:0] int_special_status;
	wire int_result_is_special;
	reg [(NUM_INT_FORMATS * WIDTH) - 1:0] ifmt_special_result;
	genvar _gv_ifmt_5;
	generate
		for (_gv_ifmt_5 = 0; _gv_ifmt_5 < sv2v_cast_32_signed(NUM_INT_FORMATS); _gv_ifmt_5 = _gv_ifmt_5 + 1) begin : gen_special_results_int
			localparam ifmt = _gv_ifmt_5;
			localparam [31:0] INT_WIDTH = fpnew_pkg_int_width(sv2v_cast_CDB06(ifmt));
			if (IntFmtConfig[ifmt]) begin : active_format
				always @(*) begin : special_results
					reg [INT_WIDTH - 1:0] special_res;
					if (_sv2v_0)
						;
					special_res[INT_WIDTH - 2:0] = 1'sb1;
					special_res[INT_WIDTH - 1] = op_mod_q2;
					if (input_sign_q && !info_q[3])
						special_res = ~special_res;
					ifmt_special_result[ifmt * WIDTH+:WIDTH] = {WIDTH {special_res[INT_WIDTH - 1]}};
					ifmt_special_result[(ifmt * WIDTH) + (INT_WIDTH - 1)-:INT_WIDTH] = special_res;
				end
			end
			else begin : inactive_format
				wire [WIDTH * 1:1] sv2v_tmp_577FA;
				assign sv2v_tmp_577FA = {WIDTH {fpnew_pkg_DONT_CARE}};
				always @(*) ifmt_special_result[ifmt * WIDTH+:WIDTH] = sv2v_tmp_577FA;
			end
		end
	endgenerate
	assign int_result_is_special = ((((info_q[3] | info_q[4]) | of_before_round) | of_after_round) | ~info_q[0]) | ((input_sign_q & op_mod_q2) & ~rounded_int_res_zero);
	assign int_special_status = 5'b10000;
	assign int_special_result = ifmt_special_result[int_fmt_q2 * WIDTH+:WIDTH];
	wire [4:0] int_regular_status;
	wire [4:0] fp_regular_status;
	wire [WIDTH - 1:0] fp_result;
	wire [WIDTH - 1:0] int_result;
	wire [4:0] fp_status;
	wire [4:0] int_status;
	assign fp_regular_status[4] = 1'b0;
	assign fp_regular_status[3] = 1'b0;
	assign fp_regular_status[2] = (src_is_int_q | ~info_q[4]) & (of_before_round | of_after_round);
	assign fp_regular_status[1] = uf_after_round & fp_regular_status[0];
	assign fp_regular_status[0] = |fp_round_sticky_bits | ((src_is_int_q | ~info_q[4]) & (of_before_round | of_after_round));
	assign int_regular_status = {of_before_round | of_after_round, 3'b000, |int_round_sticky_bits};
	assign fp_result = (fp_result_is_special ? fp_special_result : fmt_result[dst_fmt_q2 * WIDTH+:WIDTH]);
	assign fp_status = (fp_result_is_special ? fp_special_status : fp_regular_status);
	assign int_result = (int_result_is_special ? int_special_result : rounded_int_res);
	assign int_status = (int_result_is_special ? int_special_status : int_regular_status);
	wire [WIDTH - 1:0] result_d;
	wire [4:0] status_d;
	wire extension_bit;
	assign result_d = (dst_is_int_q ? int_result : fp_result);
	assign status_d = (dst_is_int_q ? int_status : fp_status);
	assign extension_bit = (dst_is_int_q ? int_result[WIDTH - 1] : 1'b1);
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * WIDTH) + ((NUM_OUT_REGS * WIDTH) - 1) : ((NUM_OUT_REGS + 1) * WIDTH) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * WIDTH : 0)] out_pipe_result_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * 5) + ((NUM_OUT_REGS * 5) - 1) : ((NUM_OUT_REGS + 1) * 5) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * 5 : 0)] out_pipe_status_q;
	reg [0:NUM_OUT_REGS] out_pipe_ext_bit_q;
	reg [0:NUM_OUT_REGS] out_pipe_tag_q;
	reg [0:NUM_OUT_REGS] out_pipe_mask_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * AuxType_AUX_BITS) + ((NUM_OUT_REGS * AuxType_AUX_BITS) - 1) : ((NUM_OUT_REGS + 1) * AuxType_AUX_BITS) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * AuxType_AUX_BITS : 0)] out_pipe_aux_q;
	reg [0:NUM_OUT_REGS] out_pipe_valid_q;
	wire [0:NUM_OUT_REGS] out_pipe_ready;
	wire [WIDTH * 1:1] sv2v_tmp_6C5BE;
	assign sv2v_tmp_6C5BE = result_d;
	always @(*) out_pipe_result_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * WIDTH+:WIDTH] = sv2v_tmp_6C5BE;
	wire [5:1] sv2v_tmp_D9FFA;
	assign sv2v_tmp_D9FFA = status_d;
	always @(*) out_pipe_status_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * 5+:5] = sv2v_tmp_D9FFA;
	wire [1:1] sv2v_tmp_F04C7;
	assign sv2v_tmp_F04C7 = extension_bit;
	always @(*) out_pipe_ext_bit_q[0] = sv2v_tmp_F04C7;
	wire [1:1] sv2v_tmp_1CCC3;
	assign sv2v_tmp_1CCC3 = mid_pipe_tag_q[NUM_MID_REGS];
	always @(*) out_pipe_tag_q[0] = sv2v_tmp_1CCC3;
	wire [1:1] sv2v_tmp_D6E81;
	assign sv2v_tmp_D6E81 = mid_pipe_mask_q[NUM_MID_REGS];
	always @(*) out_pipe_mask_q[0] = sv2v_tmp_D6E81;
	wire [AuxType_AUX_BITS * 1:1] sv2v_tmp_77E30;
	assign sv2v_tmp_77E30 = mid_pipe_aux_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS];
	always @(*) out_pipe_aux_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] = sv2v_tmp_77E30;
	wire [1:1] sv2v_tmp_E45E7;
	assign sv2v_tmp_E45E7 = mid_pipe_valid_q[NUM_MID_REGS];
	always @(*) out_pipe_valid_q[0] = sv2v_tmp_E45E7;
	assign mid_pipe_ready[NUM_MID_REGS] = out_pipe_ready[0];
	genvar _gv_i_3;
	generate
		for (_gv_i_3 = 0; _gv_i_3 < NUM_OUT_REGS; _gv_i_3 = _gv_i_3 + 1) begin : gen_output_pipeline
			localparam i = _gv_i_3;
			wire reg_ena;
			assign out_pipe_ready[i] = out_pipe_ready[i + 1] | ~out_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_valid_q[i + 1] <= 1'b0;
				else
					out_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (out_pipe_ready[i] ? out_pipe_valid_q[i] : out_pipe_valid_q[i + 1]));
			assign reg_ena = (out_pipe_ready[i] & out_pipe_valid_q[i]) | reg_ena_i[(NUM_INP_REGS + NUM_MID_REGS) + i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH] <= 1'sb0;
				else
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH] <= (reg_ena ? out_pipe_result_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * WIDTH+:WIDTH] : out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= 1'sb0;
				else
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= (reg_ena ? out_pipe_status_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * 5+:5] : out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_ext_bit_q[i + 1] <= 1'sb0;
				else
					out_pipe_ext_bit_q[i + 1] <= (reg_ena ? out_pipe_ext_bit_q[i] : out_pipe_ext_bit_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_tag_q[i + 1] <= 1'b0;
				else
					out_pipe_tag_q[i + 1] <= (reg_ena ? out_pipe_tag_q[i] : out_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_mask_q[i + 1] <= 1'sb0;
				else
					out_pipe_mask_q[i + 1] <= (reg_ena ? out_pipe_mask_q[i] : out_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= sv2v_cast_533F1(1'sb0);
				else
					out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= (reg_ena ? out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS]);
		end
	endgenerate
	assign out_pipe_ready[NUM_OUT_REGS] = out_ready_i;
	assign result_o = out_pipe_result_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * WIDTH+:WIDTH];
	assign status_o = out_pipe_status_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * 5+:5];
	assign extension_bit_o = out_pipe_ext_bit_q[NUM_OUT_REGS];
	assign tag_o = out_pipe_tag_q[NUM_OUT_REGS];
	assign mask_o = out_pipe_mask_q[NUM_OUT_REGS];
	assign aux_o = out_pipe_aux_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS];
	assign out_valid_o = out_pipe_valid_q[NUM_OUT_REGS];
	assign busy_o = |{inp_pipe_valid_q, mid_pipe_valid_q, out_pipe_valid_q};
	generate
		if (NUM_OUT_REGS > 0) begin : genblk13
			assign early_out_valid_o = |{out_pipe_valid_q[NUM_OUT_REGS] & ~out_pipe_ready[NUM_OUT_REGS], out_pipe_valid_q[NUM_OUT_REGS - 1]};
		end
		else if (NUM_MID_REGS > 0) begin : genblk13
			assign early_out_valid_o = |{mid_pipe_valid_q[NUM_MID_REGS] & ~mid_pipe_ready[NUM_OUT_REGS], mid_pipe_valid_q[NUM_MID_REGS - 1]};
		end
		else if (NUM_INP_REGS > 0) begin : genblk13
			assign early_out_valid_o = |{inp_pipe_valid_q[NUM_INP_REGS] & ~inp_pipe_ready[NUM_INP_REGS], inp_pipe_valid_q[NUM_INP_REGS - 1]};
		end
		else begin : genblk13
			assign early_out_valid_o = 1'b0;
		end
	endgenerate
	initial _sv2v_0 = 0;
endmodule
module fpnew_classifier (
	operands_i,
	is_boxed_i,
	info_o
);
	reg _sv2v_0;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	localparam [31:0] fpnew_pkg_FP_FORMAT_BITS = 3;
	function automatic [2:0] sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_cast_5D882 = inp;
	endfunction
	parameter [2:0] FpFormat = sv2v_cast_5D882(0);
	parameter [31:0] NumOperands = 1;
	localparam [319:0] fpnew_pkg_FP_ENCODINGS = 320'h8000000170000000b00000034000000050000000a00000005000000020000000800000007;
	function automatic [31:0] fpnew_pkg_fp_width;
		input reg [2:0] fmt;
		fpnew_pkg_fp_width = (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] + fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32]) + 1;
	endfunction
	localparam [31:0] WIDTH = fpnew_pkg_fp_width(FpFormat);
	input wire [(NumOperands * WIDTH) - 1:0] operands_i;
	input wire [NumOperands - 1:0] is_boxed_i;
	output reg [(NumOperands * 8) - 1:0] info_o;
	function automatic [31:0] fpnew_pkg_exp_bits;
		input reg [2:0] fmt;
		fpnew_pkg_exp_bits = fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32];
	endfunction
	localparam [31:0] EXP_BITS = fpnew_pkg_exp_bits(FpFormat);
	function automatic [31:0] fpnew_pkg_man_bits;
		input reg [2:0] fmt;
		fpnew_pkg_man_bits = fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32];
	endfunction
	localparam [31:0] MAN_BITS = fpnew_pkg_man_bits(FpFormat);
	genvar _gv_op_1;
	function automatic signed [31:0] sv2v_cast_32_signed;
		input reg signed [31:0] inp;
		sv2v_cast_32_signed = inp;
	endfunction
	generate
		for (_gv_op_1 = 0; _gv_op_1 < sv2v_cast_32_signed(NumOperands); _gv_op_1 = _gv_op_1 + 1) begin : gen_num_values
			localparam op = _gv_op_1;
			reg [((1 + EXP_BITS) + MAN_BITS) - 1:0] value;
			reg is_boxed;
			reg is_normal;
			reg is_inf;
			reg is_nan;
			reg is_signalling;
			reg is_quiet;
			reg is_zero;
			reg is_subnormal;
			always @(*) begin : classify_input
				if (_sv2v_0)
					;
				value = operands_i[op * WIDTH+:WIDTH];
				is_boxed = is_boxed_i[op];
				is_normal = (is_boxed && (value[EXP_BITS + (MAN_BITS - 1)-:((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1)] != {((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1) * 1 {1'sb0}})) && (value[EXP_BITS + (MAN_BITS - 1)-:((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1)] != {((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1) * 1 {1'sb1}});
				is_zero = (is_boxed && (value[EXP_BITS + (MAN_BITS - 1)-:((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1)] == {((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1) * 1 {1'sb0}})) && (value[MAN_BITS - 1-:MAN_BITS] == {MAN_BITS * 1 {1'sb0}});
				is_subnormal = (is_boxed && (value[EXP_BITS + (MAN_BITS - 1)-:((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1)] == {((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1) * 1 {1'sb0}})) && !is_zero;
				is_inf = is_boxed && ((value[EXP_BITS + (MAN_BITS - 1)-:((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1)] == {((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1) * 1 {1'sb1}}) && (value[MAN_BITS - 1-:MAN_BITS] == {MAN_BITS * 1 {1'sb0}}));
				is_nan = !is_boxed || ((value[EXP_BITS + (MAN_BITS - 1)-:((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1)] == {((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1) * 1 {1'sb1}}) && (value[MAN_BITS - 1-:MAN_BITS] != {MAN_BITS * 1 {1'sb0}}));
				is_signalling = (is_boxed && is_nan) && (value[(MAN_BITS - 1) - ((MAN_BITS - 1) - (MAN_BITS - 1))] == 1'b0);
				is_quiet = is_nan && !is_signalling;
				info_o[(op * 8) + 7] = is_normal;
				info_o[(op * 8) + 6] = is_subnormal;
				info_o[(op * 8) + 5] = is_zero;
				info_o[(op * 8) + 4] = is_inf;
				info_o[(op * 8) + 3] = is_nan;
				info_o[(op * 8) + 2] = is_signalling;
				info_o[(op * 8) + 1] = is_quiet;
				info_o[op * 8] = is_boxed;
			end
		end
	endgenerate
	initial _sv2v_0 = 0;
endmodule
module fpnew_divsqrt_multi_E225A_B8CF6 (
	clk_i,
	rst_ni,
	operands_i,
	is_boxed_i,
	rnd_mode_i,
	op_i,
	dst_fmt_i,
	tag_i,
	mask_i,
	aux_i,
	vectorial_op_i,
	in_valid_i,
	in_ready_o,
	divsqrt_done_o,
	simd_synch_done_i,
	divsqrt_ready_o,
	simd_synch_rdy_i,
	flush_i,
	result_o,
	status_o,
	extension_bit_o,
	tag_o,
	mask_o,
	aux_o,
	out_valid_o,
	out_ready_i,
	busy_o,
	reg_ena_i,
	early_out_valid_o
);
	parameter [31:0] AuxType_AUX_BITS = 0;
	reg _sv2v_0;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	parameter [0:4] FpFmtConfig = 1'sb1;
	parameter [31:0] NumPipeRegs = 0;
	parameter [1:0] PipeConfig = 2'd1;
	localparam [31:0] fpnew_pkg_FP_FORMAT_BITS = 3;
	localparam [319:0] fpnew_pkg_FP_ENCODINGS = 320'h8000000170000000b00000034000000050000000a00000005000000020000000800000007;
	function automatic [31:0] fpnew_pkg_fp_width;
		input reg [2:0] fmt;
		fpnew_pkg_fp_width = (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] + fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32]) + 1;
	endfunction
	function automatic signed [31:0] fpnew_pkg_maximum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		fpnew_pkg_maximum = (a > b ? a : b);
	endfunction
	function automatic [2:0] sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_cast_5D882 = inp;
	endfunction
	function automatic [31:0] fpnew_pkg_max_fp_width;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = 0;
			begin : sv2v_autoblock_1
				reg [31:0] i;
				for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i])
						res = $unsigned(fpnew_pkg_maximum(res, fpnew_pkg_fp_width(sv2v_cast_5D882(i))));
			end
			fpnew_pkg_max_fp_width = res;
		end
	endfunction
	localparam [31:0] WIDTH = fpnew_pkg_max_fp_width(FpFmtConfig);
	localparam [31:0] NUM_FORMATS = fpnew_pkg_NUM_FP_FORMATS;
	localparam [31:0] ExtRegEnaWidth = (NumPipeRegs == 0 ? 1 : NumPipeRegs);
	input wire clk_i;
	input wire rst_ni;
	input wire [(2 * WIDTH) - 1:0] operands_i;
	input wire [9:0] is_boxed_i;
	input wire [2:0] rnd_mode_i;
	localparam [31:0] fpnew_pkg_OP_BITS = 4;
	input wire [3:0] op_i;
	input wire [2:0] dst_fmt_i;
	input wire tag_i;
	input wire mask_i;
	input wire [AuxType_AUX_BITS - 1:0] aux_i;
	input wire vectorial_op_i;
	input wire in_valid_i;
	output wire in_ready_o;
	output wire divsqrt_done_o;
	input wire simd_synch_done_i;
	output wire divsqrt_ready_o;
	input wire simd_synch_rdy_i;
	input wire flush_i;
	output wire [WIDTH - 1:0] result_o;
	output wire [4:0] status_o;
	output wire extension_bit_o;
	output wire tag_o;
	output wire mask_o;
	output wire [AuxType_AUX_BITS - 1:0] aux_o;
	output wire out_valid_o;
	input wire out_ready_i;
	output wire busy_o;
	input wire [ExtRegEnaWidth - 1:0] reg_ena_i;
	output wire early_out_valid_o;
	localparam NUM_INP_REGS = (PipeConfig == 2'd0 ? NumPipeRegs : (PipeConfig == 2'd3 ? NumPipeRegs / 2 : 0));
	localparam NUM_OUT_REGS = ((PipeConfig == 2'd1) || (PipeConfig == 2'd2) ? NumPipeRegs : (PipeConfig == 2'd3 ? (NumPipeRegs + 1) / 2 : 0));
	wire [(2 * WIDTH) - 1:0] operands_q;
	wire [2:0] rnd_mode_q;
	wire [3:0] op_q;
	wire [2:0] dst_fmt_q;
	wire in_valid_q;
	reg [((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) - (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0)) + 1) * WIDTH) + (((0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) * WIDTH) - 1) : ((((0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)) + 1) * WIDTH) + (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) * WIDTH) - 1)):((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) * WIDTH : (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) * WIDTH)] inp_pipe_operands_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0)] inp_pipe_rnd_mode_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_OP_BITS) + ((NUM_INP_REGS * fpnew_pkg_OP_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_OP_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_OP_BITS : 0)] inp_pipe_op_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS) + ((NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_FP_FORMAT_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS : 0)] inp_pipe_dst_fmt_q;
	reg [0:NUM_INP_REGS] inp_pipe_tag_q;
	reg [0:NUM_INP_REGS] inp_pipe_mask_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * AuxType_AUX_BITS) + ((NUM_INP_REGS * AuxType_AUX_BITS) - 1) : ((NUM_INP_REGS + 1) * AuxType_AUX_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * AuxType_AUX_BITS : 0)] inp_pipe_aux_q;
	reg [0:NUM_INP_REGS] inp_pipe_vec_op_q;
	reg [0:NUM_INP_REGS] inp_pipe_valid_q;
	wire [0:NUM_INP_REGS] inp_pipe_ready;
	wire [2 * WIDTH:1] sv2v_tmp_44D18;
	assign sv2v_tmp_44D18 = operands_i;
	always @(*) inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2] = sv2v_tmp_44D18;
	wire [3:1] sv2v_tmp_27FE8;
	assign sv2v_tmp_27FE8 = rnd_mode_i;
	always @(*) inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3+:3] = sv2v_tmp_27FE8;
	wire [4:1] sv2v_tmp_72726;
	assign sv2v_tmp_72726 = op_i;
	always @(*) inp_pipe_op_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] = sv2v_tmp_72726;
	wire [3:1] sv2v_tmp_014AE;
	assign sv2v_tmp_014AE = dst_fmt_i;
	always @(*) inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] = sv2v_tmp_014AE;
	wire [1:1] sv2v_tmp_DE624;
	assign sv2v_tmp_DE624 = tag_i;
	always @(*) inp_pipe_tag_q[0] = sv2v_tmp_DE624;
	wire [1:1] sv2v_tmp_AE6A6;
	assign sv2v_tmp_AE6A6 = mask_i;
	always @(*) inp_pipe_mask_q[0] = sv2v_tmp_AE6A6;
	wire [AuxType_AUX_BITS * 1:1] sv2v_tmp_AD642;
	assign sv2v_tmp_AD642 = aux_i;
	always @(*) inp_pipe_aux_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] = sv2v_tmp_AD642;
	wire [1:1] sv2v_tmp_8F475;
	assign sv2v_tmp_8F475 = vectorial_op_i;
	always @(*) inp_pipe_vec_op_q[0] = sv2v_tmp_8F475;
	wire [1:1] sv2v_tmp_CFC25;
	assign sv2v_tmp_CFC25 = in_valid_i;
	always @(*) inp_pipe_valid_q[0] = sv2v_tmp_CFC25;
	assign in_ready_o = inp_pipe_ready[0];
	genvar _gv_i_4;
	function automatic [3:0] sv2v_cast_4CD2E;
		input reg [3:0] inp;
		sv2v_cast_4CD2E = inp;
	endfunction
	function automatic [AuxType_AUX_BITS - 1:0] sv2v_cast_533F1;
		input reg [AuxType_AUX_BITS - 1:0] inp;
		sv2v_cast_533F1 = inp;
	endfunction
	generate
		for (_gv_i_4 = 0; _gv_i_4 < NUM_INP_REGS; _gv_i_4 = _gv_i_4 + 1) begin : gen_input_pipeline
			localparam i = _gv_i_4;
			wire reg_ena;
			assign inp_pipe_ready[i] = inp_pipe_ready[i + 1] | ~inp_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_valid_q[i + 1] <= 1'b0;
				else
					inp_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (inp_pipe_ready[i] ? inp_pipe_valid_q[i] : inp_pipe_valid_q[i + 1]));
			assign reg_ena = (inp_pipe_ready[i] & inp_pipe_valid_q[i]) | reg_ena_i[i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2] <= 1'sb0;
				else
					inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2] <= (reg_ena ? inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2 : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2 : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2] : inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= 3'b000;
				else
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= (reg_ena ? inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3+:3] : inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= sv2v_cast_4CD2E(0);
				else
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= (reg_ena ? inp_pipe_op_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] : inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= sv2v_cast_5D882(0);
				else
					inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= (reg_ena ? inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] : inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_tag_q[i + 1] <= 1'b0;
				else
					inp_pipe_tag_q[i + 1] <= (reg_ena ? inp_pipe_tag_q[i] : inp_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_mask_q[i + 1] <= 1'sb0;
				else
					inp_pipe_mask_q[i + 1] <= (reg_ena ? inp_pipe_mask_q[i] : inp_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= sv2v_cast_533F1(1'sb0);
				else
					inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= (reg_ena ? inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_vec_op_q[i + 1] <= sv2v_cast_533F1(1'sb0);
				else
					inp_pipe_vec_op_q[i + 1] <= (reg_ena ? inp_pipe_vec_op_q[i] : inp_pipe_vec_op_q[i + 1]);
		end
	endgenerate
	assign operands_q = inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2];
	assign rnd_mode_q = inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3];
	assign op_q = inp_pipe_op_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS];
	assign dst_fmt_q = inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS];
	assign in_valid_q = inp_pipe_valid_q[NUM_INP_REGS];
	reg ext_op_start_q;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			ext_op_start_q <= 1'b0;
		else
			ext_op_start_q <= reg_ena_i[NUM_INP_REGS - 1];
	reg [1:0] divsqrt_fmt;
	reg [127:0] divsqrt_operands;
	reg input_is_fp8;
	always @(*) begin : translate_fmt
		if (_sv2v_0)
			;
		(* full_case, parallel_case *)
		case (dst_fmt_q)
			sv2v_cast_5D882('d0): divsqrt_fmt = 2'b00;
			sv2v_cast_5D882('d1): divsqrt_fmt = 2'b01;
			sv2v_cast_5D882('d2): divsqrt_fmt = 2'b10;
			sv2v_cast_5D882('d4): divsqrt_fmt = 2'b11;
			default: divsqrt_fmt = 2'b10;
		endcase
		input_is_fp8 = FpFmtConfig[sv2v_cast_5D882('d3)] & (dst_fmt_q == sv2v_cast_5D882('d3));
		divsqrt_operands[0+:64] = (input_is_fp8 ? operands_q[0+:WIDTH] << 8 : operands_q[0+:WIDTH]);
		divsqrt_operands[64+:64] = (input_is_fp8 ? operands_q[WIDTH+:WIDTH] << 8 : operands_q[WIDTH+:WIDTH]);
	end
	reg in_ready;
	wire div_valid;
	wire sqrt_valid;
	wire unit_ready;
	wire unit_done;
	reg unit_done_q;
	wire op_starting;
	reg out_valid;
	wire out_ready;
	reg unit_busy;
	wire simd_synch_done;
	reg [1:0] state_q;
	reg [1:0] state_d;
	assign div_valid = (((in_valid_q & in_ready) & ~flush_i) | ext_op_start_q) & (op_q == sv2v_cast_4CD2E(4));
	assign sqrt_valid = (((in_valid_q & in_ready) & ~flush_i) | ext_op_start_q) & (op_q != sv2v_cast_4CD2E(4));
	assign op_starting = div_valid | sqrt_valid;
	reg result_is_fp8_q;
	reg result_tag_q;
	reg result_mask_q;
	reg [AuxType_AUX_BITS - 1:0] result_aux_q;
	reg result_vec_op_q;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			result_is_fp8_q <= 1'sb0;
		else
			result_is_fp8_q <= (op_starting ? input_is_fp8 : result_is_fp8_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			result_tag_q <= 1'sb0;
		else
			result_tag_q <= (op_starting ? inp_pipe_tag_q[NUM_INP_REGS] : result_tag_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			result_mask_q <= 1'sb0;
		else
			result_mask_q <= (op_starting ? inp_pipe_mask_q[NUM_INP_REGS] : result_mask_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			result_aux_q <= 1'sb0;
		else
			result_aux_q <= (op_starting ? inp_pipe_aux_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : result_aux_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			result_vec_op_q <= 1'sb0;
		else
			result_vec_op_q <= (op_starting ? inp_pipe_vec_op_q[NUM_INP_REGS] : result_vec_op_q);
	assign simd_synch_done = simd_synch_done_i || ~result_vec_op_q;
	wire unit_done_clear;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			unit_done_q <= 1'b0;
		else
			unit_done_q <= (unit_done_clear ? 1'b0 : (unit_done ? unit_done : unit_done_q));
	assign unit_done_clear = simd_synch_done | reg_ena_i[NUM_INP_REGS - 1];
	assign divsqrt_done_o = (unit_done_q | unit_done) & result_vec_op_q;
	assign divsqrt_ready_o = in_ready;
	assign inp_pipe_ready[NUM_INP_REGS] = (result_vec_op_q ? simd_synch_rdy_i : in_ready);
	always @(*) begin : flag_fsm
		if (_sv2v_0)
			;
		in_ready = 1'b0;
		out_valid = 1'b0;
		unit_busy = 1'b0;
		state_d = state_q;
		(* full_case, parallel_case *)
		case (state_q)
			2'd0: begin
				in_ready = 1'b1;
				if (in_valid_q && unit_ready)
					state_d = 2'd1;
			end
			2'd1: begin
				unit_busy = 1'b1;
				if (simd_synch_done_i || (~result_vec_op_q && unit_done)) begin
					out_valid = 1'b1;
					if (out_ready) begin
						state_d = 2'd0;
						in_ready = 1'b1;
						if (in_valid_q && unit_ready)
							state_d = 2'd1;
					end
					else
						state_d = 2'd2;
				end
			end
			2'd2: begin
				unit_busy = 1'b1;
				out_valid = 1'b1;
				if (out_ready) begin
					state_d = 2'd0;
					if (in_valid_q && unit_ready) begin
						in_ready = 1'b1;
						state_d = 2'd1;
					end
				end
			end
			default: state_d = 2'd0;
		endcase
		if (flush_i) begin
			unit_busy = 1'b0;
			out_valid = 1'b0;
			state_d = 2'd0;
		end
	end
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			state_q <= 2'd0;
		else
			state_q <= state_d;
	wire [63:0] unit_result;
	wire [WIDTH - 1:0] adjusted_result;
	reg [WIDTH - 1:0] held_result_q;
	wire [4:0] unit_status;
	reg [4:0] held_status_q;
	wire hold_en;
	div_sqrt_top_mvp i_divsqrt_lei(
		.Clk_CI(clk_i),
		.Rst_RBI(rst_ni),
		.Div_start_SI(div_valid),
		.Sqrt_start_SI(sqrt_valid),
		.Operand_a_DI(divsqrt_operands[0+:64]),
		.Operand_b_DI(divsqrt_operands[64+:64]),
		.RM_SI(rnd_mode_q),
		.Precision_ctl_SI(1'sb0),
		.Format_sel_SI(divsqrt_fmt),
		.Kill_SI(flush_i | reg_ena_i[NUM_INP_REGS - 1]),
		.Result_DO(unit_result),
		.Fflags_SO(unit_status),
		.Ready_SO(unit_ready),
		.Done_SO(unit_done)
	);
	assign adjusted_result = (result_is_fp8_q ? unit_result >> 8 : unit_result);
	assign hold_en = (unit_done & (~simd_synch_done_i | ~out_ready)) & ~(~result_vec_op_q & out_ready);
	always @(posedge clk_i) held_result_q <= (hold_en ? adjusted_result : held_result_q);
	always @(posedge clk_i) held_status_q <= (hold_en ? unit_status : held_status_q);
	wire [WIDTH - 1:0] result_d;
	wire [4:0] status_d;
	assign result_d = (unit_done_q ? held_result_q : adjusted_result);
	assign status_d = (unit_done_q ? held_status_q : unit_status);
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * WIDTH) + ((NUM_OUT_REGS * WIDTH) - 1) : ((NUM_OUT_REGS + 1) * WIDTH) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * WIDTH : 0)] out_pipe_result_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * 5) + ((NUM_OUT_REGS * 5) - 1) : ((NUM_OUT_REGS + 1) * 5) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * 5 : 0)] out_pipe_status_q;
	reg [0:NUM_OUT_REGS] out_pipe_tag_q;
	reg [0:NUM_OUT_REGS] out_pipe_mask_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * AuxType_AUX_BITS) + ((NUM_OUT_REGS * AuxType_AUX_BITS) - 1) : ((NUM_OUT_REGS + 1) * AuxType_AUX_BITS) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * AuxType_AUX_BITS : 0)] out_pipe_aux_q;
	reg [0:NUM_OUT_REGS] out_pipe_valid_q;
	wire [0:NUM_OUT_REGS] out_pipe_ready;
	wire [WIDTH * 1:1] sv2v_tmp_8E412;
	assign sv2v_tmp_8E412 = result_d;
	always @(*) out_pipe_result_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * WIDTH+:WIDTH] = sv2v_tmp_8E412;
	wire [5:1] sv2v_tmp_F3F80;
	assign sv2v_tmp_F3F80 = status_d;
	always @(*) out_pipe_status_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * 5+:5] = sv2v_tmp_F3F80;
	wire [1:1] sv2v_tmp_AFEEA;
	assign sv2v_tmp_AFEEA = result_tag_q;
	always @(*) out_pipe_tag_q[0] = sv2v_tmp_AFEEA;
	wire [1:1] sv2v_tmp_0A048;
	assign sv2v_tmp_0A048 = result_mask_q;
	always @(*) out_pipe_mask_q[0] = sv2v_tmp_0A048;
	wire [AuxType_AUX_BITS * 1:1] sv2v_tmp_A6ECC;
	assign sv2v_tmp_A6ECC = result_aux_q;
	always @(*) out_pipe_aux_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] = sv2v_tmp_A6ECC;
	wire [1:1] sv2v_tmp_F96BC;
	assign sv2v_tmp_F96BC = out_valid;
	always @(*) out_pipe_valid_q[0] = sv2v_tmp_F96BC;
	assign out_ready = out_pipe_ready[0];
	genvar _gv_i_5;
	generate
		for (_gv_i_5 = 0; _gv_i_5 < NUM_OUT_REGS; _gv_i_5 = _gv_i_5 + 1) begin : gen_output_pipeline
			localparam i = _gv_i_5;
			wire reg_ena;
			assign out_pipe_ready[i] = out_pipe_ready[i + 1] | ~out_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_valid_q[i + 1] <= 1'b0;
				else
					out_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (out_pipe_ready[i] ? out_pipe_valid_q[i] : out_pipe_valid_q[i + 1]));
			assign reg_ena = (out_pipe_ready[i] & out_pipe_valid_q[i]) | reg_ena_i[NUM_INP_REGS + i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH] <= 1'sb0;
				else
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH] <= (reg_ena ? out_pipe_result_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * WIDTH+:WIDTH] : out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= 1'sb0;
				else
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= (reg_ena ? out_pipe_status_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * 5+:5] : out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_tag_q[i + 1] <= 1'b0;
				else
					out_pipe_tag_q[i + 1] <= (reg_ena ? out_pipe_tag_q[i] : out_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_mask_q[i + 1] <= 1'sb0;
				else
					out_pipe_mask_q[i + 1] <= (reg_ena ? out_pipe_mask_q[i] : out_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= sv2v_cast_533F1(1'sb0);
				else
					out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= (reg_ena ? out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS]);
		end
	endgenerate
	assign out_pipe_ready[NUM_OUT_REGS] = out_ready_i;
	assign result_o = out_pipe_result_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * WIDTH+:WIDTH];
	assign status_o = out_pipe_status_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * 5+:5];
	assign extension_bit_o = 1'b1;
	assign tag_o = out_pipe_tag_q[NUM_OUT_REGS];
	assign mask_o = out_pipe_mask_q[NUM_OUT_REGS];
	assign aux_o = out_pipe_aux_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS];
	assign out_valid_o = out_pipe_valid_q[NUM_OUT_REGS];
	assign busy_o = |{inp_pipe_valid_q, unit_busy, out_pipe_valid_q};
	generate
		if (NUM_OUT_REGS > 0) begin : genblk3
			assign early_out_valid_o = |{out_pipe_valid_q[NUM_OUT_REGS] & ~out_pipe_ready[NUM_OUT_REGS], out_pipe_valid_q[NUM_OUT_REGS - 1]};
		end
		else if (NUM_INP_REGS > 0) begin : genblk3
			assign early_out_valid_o = |{inp_pipe_valid_q[NUM_INP_REGS] & ~inp_pipe_ready[NUM_INP_REGS], inp_pipe_valid_q[NUM_INP_REGS - 1]};
		end
		else begin : genblk3
			assign early_out_valid_o = 1'b0;
		end
	endgenerate
	initial _sv2v_0 = 0;
endmodule
module fpnew_divsqrt_th_32_3DF01_FC8AC (
	clk_i,
	rst_ni,
	operands_i,
	is_boxed_i,
	rnd_mode_i,
	op_i,
	tag_i,
	mask_i,
	aux_i,
	in_valid_i,
	in_ready_o,
	flush_i,
	result_o,
	status_o,
	extension_bit_o,
	tag_o,
	mask_o,
	aux_o,
	out_valid_o,
	out_ready_i,
	busy_o,
	reg_ena_i,
	early_out_valid_o
);
	parameter [31:0] AuxType_AUX_BITS = 0;
	reg _sv2v_0;
	parameter [31:0] NumPipeRegs = 0;
	parameter [1:0] PipeConfig = 2'd0;
	localparam [31:0] WIDTH = 32;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	localparam [31:0] NUM_FORMATS = fpnew_pkg_NUM_FP_FORMATS;
	localparam [31:0] ExtRegEnaWidth = (NumPipeRegs == 0 ? 1 : NumPipeRegs);
	input wire clk_i;
	input wire rst_ni;
	input wire [63:0] operands_i;
	input wire [9:0] is_boxed_i;
	input wire [2:0] rnd_mode_i;
	localparam [31:0] fpnew_pkg_OP_BITS = 4;
	input wire [3:0] op_i;
	input wire tag_i;
	input wire mask_i;
	input wire [AuxType_AUX_BITS - 1:0] aux_i;
	input wire in_valid_i;
	output wire in_ready_o;
	input wire flush_i;
	output wire [31:0] result_o;
	output wire [4:0] status_o;
	output wire extension_bit_o;
	output wire tag_o;
	output wire mask_o;
	output wire [AuxType_AUX_BITS - 1:0] aux_o;
	output wire out_valid_o;
	input wire out_ready_i;
	output wire busy_o;
	input wire [ExtRegEnaWidth - 1:0] reg_ena_i;
	output wire early_out_valid_o;
	localparam NUM_INP_REGS = (PipeConfig == 2'd0 ? NumPipeRegs : (PipeConfig == 2'd3 ? NumPipeRegs / 2 : 0));
	localparam NUM_OUT_REGS = ((PipeConfig == 2'd1) || (PipeConfig == 2'd2) ? NumPipeRegs : (PipeConfig == 2'd3 ? (NumPipeRegs + 1) / 2 : 0));
	wire [63:0] operands_q;
	wire [2:0] rnd_mode_q;
	wire [3:0] op_q;
	wire in_valid_q;
	reg [((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) - (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0)) + 1) * 32) + (((0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) * 32) - 1) : ((((0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)) + 1) * 32) + (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) * 32) - 1)):((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) * 32 : (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) * 32)] inp_pipe_operands_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0)] inp_pipe_rnd_mode_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_OP_BITS) + ((NUM_INP_REGS * fpnew_pkg_OP_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_OP_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_OP_BITS : 0)] inp_pipe_op_q;
	reg [0:NUM_INP_REGS] inp_pipe_tag_q;
	reg [0:NUM_INP_REGS] inp_pipe_mask_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * AuxType_AUX_BITS) + ((NUM_INP_REGS * AuxType_AUX_BITS) - 1) : ((NUM_INP_REGS + 1) * AuxType_AUX_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * AuxType_AUX_BITS : 0)] inp_pipe_aux_q;
	reg [0:NUM_INP_REGS] inp_pipe_valid_q;
	reg [0:NUM_INP_REGS] inp_pipe_ready;
	wire [64:1] sv2v_tmp_D1F38;
	assign sv2v_tmp_D1F38 = operands_i;
	always @(*) inp_pipe_operands_q[32 * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:64] = sv2v_tmp_D1F38;
	wire [3:1] sv2v_tmp_A5988;
	assign sv2v_tmp_A5988 = rnd_mode_i;
	always @(*) inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3+:3] = sv2v_tmp_A5988;
	wire [4:1] sv2v_tmp_76106;
	assign sv2v_tmp_76106 = op_i;
	always @(*) inp_pipe_op_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] = sv2v_tmp_76106;
	wire [1:1] sv2v_tmp_DE624;
	assign sv2v_tmp_DE624 = tag_i;
	always @(*) inp_pipe_tag_q[0] = sv2v_tmp_DE624;
	wire [1:1] sv2v_tmp_AE6A6;
	assign sv2v_tmp_AE6A6 = mask_i;
	always @(*) inp_pipe_mask_q[0] = sv2v_tmp_AE6A6;
	wire [AuxType_AUX_BITS * 1:1] sv2v_tmp_B1FC2;
	assign sv2v_tmp_B1FC2 = aux_i;
	always @(*) inp_pipe_aux_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] = sv2v_tmp_B1FC2;
	wire [1:1] sv2v_tmp_CFC25;
	assign sv2v_tmp_CFC25 = in_valid_i;
	always @(*) inp_pipe_valid_q[0] = sv2v_tmp_CFC25;
	assign in_ready_o = inp_pipe_ready[0];
	genvar _gv_i_6;
	function automatic [3:0] sv2v_cast_4CD2E;
		input reg [3:0] inp;
		sv2v_cast_4CD2E = inp;
	endfunction
	function automatic [AuxType_AUX_BITS - 1:0] sv2v_cast_533F1;
		input reg [AuxType_AUX_BITS - 1:0] inp;
		sv2v_cast_533F1 = inp;
	endfunction
	generate
		for (_gv_i_6 = 0; _gv_i_6 < NUM_INP_REGS; _gv_i_6 = _gv_i_6 + 1) begin : gen_input_pipeline
			localparam i = _gv_i_6;
			wire reg_ena;
			wire [1:1] sv2v_tmp_FF0D2;
			assign sv2v_tmp_FF0D2 = inp_pipe_ready[i + 1] | ~inp_pipe_valid_q[i + 1];
			always @(*) inp_pipe_ready[i] = sv2v_tmp_FF0D2;
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_valid_q[i + 1] <= 1'b0;
				else
					inp_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (inp_pipe_ready[i] ? inp_pipe_valid_q[i] : inp_pipe_valid_q[i + 1]));
			assign reg_ena = (inp_pipe_ready[i] & inp_pipe_valid_q[i]) | reg_ena_i[i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_operands_q[32 * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:64] <= 1'sb0;
				else
					inp_pipe_operands_q[32 * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:64] <= (reg_ena ? inp_pipe_operands_q[32 * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2 : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2 : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:64] : inp_pipe_operands_q[32 * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:64]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= 3'b000;
				else
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= (reg_ena ? inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3+:3] : inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= sv2v_cast_4CD2E(0);
				else
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= (reg_ena ? inp_pipe_op_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] : inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_tag_q[i + 1] <= 1'b0;
				else
					inp_pipe_tag_q[i + 1] <= (reg_ena ? inp_pipe_tag_q[i] : inp_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_mask_q[i + 1] <= 1'sb0;
				else
					inp_pipe_mask_q[i + 1] <= (reg_ena ? inp_pipe_mask_q[i] : inp_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= sv2v_cast_533F1(1'sb0);
				else
					inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= (reg_ena ? inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS]);
		end
	endgenerate
	assign operands_q = inp_pipe_operands_q[32 * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:64];
	assign rnd_mode_q = inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3];
	assign op_q = inp_pipe_op_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS];
	assign in_valid_q = inp_pipe_valid_q[NUM_INP_REGS];
	reg in_ready;
	wire div_op;
	wire sqrt_op;
	reg unit_ready_q;
	reg unit_done;
	wire op_starting;
	reg out_valid;
	wire out_ready;
	reg hold_result;
	reg data_is_held;
	reg unit_busy;
	reg [1:0] state_q;
	reg [1:0] state_d;
	assign div_op = ((in_valid_q & (op_q == sv2v_cast_4CD2E(4))) & in_ready) & ~flush_i;
	assign sqrt_op = ((in_valid_q & (op_q == sv2v_cast_4CD2E(5))) & in_ready) & ~flush_i;
	assign op_starting = div_op | sqrt_op;
	wire fdsu_fpu_ex1_stall;
	reg fdsu_fpu_ex1_stall_q;
	wire div_op_d;
	reg div_op_q;
	wire sqrt_op_d;
	reg sqrt_op_q;
	assign div_op_d = (fdsu_fpu_ex1_stall ? div_op : 1'b0);
	assign sqrt_op_d = (fdsu_fpu_ex1_stall ? sqrt_op : 1'b0);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			fdsu_fpu_ex1_stall_q <= 1'sb0;
		else
			fdsu_fpu_ex1_stall_q <= fdsu_fpu_ex1_stall;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			div_op_q <= 1'sb0;
		else
			div_op_q <= div_op_d;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			sqrt_op_q <= 1'sb0;
		else
			sqrt_op_q <= sqrt_op_d;
	always @(*) begin : flag_fsm
		if (_sv2v_0)
			;
		in_ready = 1'b0;
		out_valid = 1'b0;
		hold_result = 1'b0;
		data_is_held = 1'b0;
		unit_busy = 1'b0;
		state_d = state_q;
		inp_pipe_ready[NUM_INP_REGS] = unit_ready_q;
		(* full_case, parallel_case *)
		case (state_q)
			2'd0: begin
				in_ready = unit_ready_q;
				if (in_valid_q && unit_ready_q) begin
					inp_pipe_ready[NUM_INP_REGS] = unit_ready_q && !fdsu_fpu_ex1_stall;
					state_d = 2'd1;
				end
			end
			2'd1: begin
				inp_pipe_ready[NUM_INP_REGS] = fdsu_fpu_ex1_stall_q;
				unit_busy = 1'b1;
				if (unit_done) begin
					out_valid = 1'b1;
					if (out_ready) begin
						state_d = 2'd0;
						if (in_valid_q && unit_ready_q) begin
							in_ready = 1'b1;
							state_d = 2'd1;
						end
					end
					else begin
						hold_result = 1'b1;
						state_d = 2'd2;
					end
				end
			end
			2'd2: begin
				unit_busy = 1'b1;
				data_is_held = 1'b1;
				out_valid = 1'b1;
				if (out_ready) begin
					state_d = 2'd0;
					if (in_valid_q && unit_ready_q) begin
						in_ready = 1'b1;
						state_d = 2'd1;
					end
				end
			end
			default: state_d = 2'd0;
		endcase
		if (flush_i) begin
			unit_busy = 1'b0;
			out_valid = 1'b0;
			state_d = 2'd0;
		end
	end
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			state_q <= 2'd0;
		else
			state_q <= state_d;
	reg result_tag_q;
	reg [AuxType_AUX_BITS - 1:0] result_aux_q;
	reg result_mask_q;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			result_tag_q <= 1'sb0;
		else
			result_tag_q <= (op_starting ? inp_pipe_tag_q[NUM_INP_REGS] : result_tag_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			result_mask_q <= 1'sb0;
		else
			result_mask_q <= (op_starting ? inp_pipe_mask_q[NUM_INP_REGS] : result_mask_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			result_aux_q <= 1'sb0;
		else
			result_aux_q <= (op_starting ? inp_pipe_aux_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : result_aux_q);
	reg [31:0] unit_result;
	reg [31:0] held_result_q;
	reg [4:0] unit_status;
	reg [4:0] held_status_q;
	reg ctrl_fdsu_ex1_sel;
	wire fdsu_fpu_ex1_cmplt;
	wire [4:0] fdsu_fpu_ex1_fflags;
	wire [7:0] fdsu_fpu_ex1_special_sel;
	wire [3:0] fdsu_fpu_ex1_special_sign;
	wire fdsu_fpu_no_op;
	reg [2:0] idu_fpu_ex1_eu_sel;
	wire [31:0] fdsu_frbus_data;
	wire [4:0] fdsu_frbus_fflags;
	wire fdsu_frbus_wb_vld;
	wire [31:0] dp_frbus_ex2_data;
	wire [4:0] dp_frbus_ex2_fflags;
	wire [2:0] dp_xx_ex1_cnan;
	wire [2:0] dp_xx_ex1_id;
	wire [2:0] dp_xx_ex1_inf;
	wire [2:0] dp_xx_ex1_norm;
	wire [2:0] dp_xx_ex1_qnan;
	wire [2:0] dp_xx_ex1_snan;
	wire [2:0] dp_xx_ex1_zero;
	wire ex2_inst_wb;
	wire ex2_inst_wb_vld_d;
	reg ex2_inst_wb_vld_q;
	wire [31:0] fpu_idu_fwd_data;
	wire [4:0] fpu_idu_fwd_fflags;
	wire fpu_idu_fwd_vld;
	reg unit_ready_d;
	always @(*) begin
		if (_sv2v_0)
			;
		if (op_starting && unit_ready_q) begin
			if (ex2_inst_wb && ex2_inst_wb_vld_q)
				unit_ready_d = 1'b1;
			else
				unit_ready_d = 1'b0;
		end
		else if (fpu_idu_fwd_vld | flush_i)
			unit_ready_d = 1'b1;
		else
			unit_ready_d = unit_ready_q;
	end
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			unit_ready_q <= 1'b1;
		else
			unit_ready_q <= unit_ready_d;
	always @(*) begin
		if (_sv2v_0)
			;
		ctrl_fdsu_ex1_sel = 1'b0;
		idu_fpu_ex1_eu_sel = 3'h0;
		if (op_starting) begin
			ctrl_fdsu_ex1_sel = 1'b1;
			idu_fpu_ex1_eu_sel = 3'h4;
		end
		else if (fdsu_fpu_ex1_stall_q) begin
			ctrl_fdsu_ex1_sel = 1'b1;
			idu_fpu_ex1_eu_sel = 3'h4;
		end
		else begin
			ctrl_fdsu_ex1_sel = 1'b0;
			idu_fpu_ex1_eu_sel = 3'h0;
		end
	end
	pa_fdsu_top i_divsqrt_thead(
		.cp0_fpu_icg_en(1'b0),
		.cp0_fpu_xx_dqnan(1'b0),
		.cp0_yy_clk_en(1'b1),
		.cpurst_b(rst_ni),
		.ctrl_fdsu_ex1_sel(ctrl_fdsu_ex1_sel),
		.ctrl_xx_ex1_cmplt_dp(ctrl_fdsu_ex1_sel),
		.ctrl_xx_ex1_inst_vld(ctrl_fdsu_ex1_sel),
		.ctrl_xx_ex1_stall(fdsu_fpu_ex1_stall),
		.ctrl_xx_ex1_warm_up(1'b0),
		.ctrl_xx_ex2_warm_up(1'b0),
		.ctrl_xx_ex3_warm_up(1'b0),
		.dp_xx_ex1_cnan(dp_xx_ex1_cnan),
		.dp_xx_ex1_id(dp_xx_ex1_id),
		.dp_xx_ex1_inf(dp_xx_ex1_inf),
		.dp_xx_ex1_qnan(dp_xx_ex1_qnan),
		.dp_xx_ex1_rm(rnd_mode_q),
		.dp_xx_ex1_snan(dp_xx_ex1_snan),
		.dp_xx_ex1_zero(dp_xx_ex1_zero),
		.fdsu_fpu_debug_info(),
		.fdsu_fpu_ex1_cmplt(fdsu_fpu_ex1_cmplt),
		.fdsu_fpu_ex1_cmplt_dp(),
		.fdsu_fpu_ex1_fflags(fdsu_fpu_ex1_fflags),
		.fdsu_fpu_ex1_special_sel(fdsu_fpu_ex1_special_sel),
		.fdsu_fpu_ex1_special_sign(fdsu_fpu_ex1_special_sign),
		.fdsu_fpu_ex1_stall(fdsu_fpu_ex1_stall),
		.fdsu_fpu_no_op(fdsu_fpu_no_op),
		.fdsu_frbus_data(fdsu_frbus_data),
		.fdsu_frbus_fflags(fdsu_frbus_fflags),
		.fdsu_frbus_freg(),
		.fdsu_frbus_wb_vld(fdsu_frbus_wb_vld),
		.forever_cpuclk(clk_i),
		.frbus_fdsu_wb_grant(fdsu_frbus_wb_vld),
		.idu_fpu_ex1_dst_freg(5'h0f),
		.idu_fpu_ex1_eu_sel(idu_fpu_ex1_eu_sel),
		.idu_fpu_ex1_func({8'b00000000, div_op | div_op_q, sqrt_op | sqrt_op_q}),
		.idu_fpu_ex1_srcf0(operands_q[31-:32]),
		.idu_fpu_ex1_srcf1(operands_q[63-:32]),
		.pad_yy_icg_scan_en(1'b0),
		.rtu_xx_ex1_cancel(1'b0),
		.rtu_xx_ex2_cancel(1'b0),
		.rtu_yy_xx_async_flush(flush_i),
		.rtu_yy_xx_flush(1'b0)
	);
	pa_fpu_dp x_pa_fpu_dp(
		.cp0_fpu_icg_en(1'b0),
		.cp0_fpu_xx_rm(rnd_mode_q),
		.cp0_yy_clk_en(1'b1),
		.ctrl_xx_ex1_inst_vld(ctrl_fdsu_ex1_sel),
		.ctrl_xx_ex1_stall(1'b0),
		.ctrl_xx_ex1_warm_up(1'b0),
		.dp_frbus_ex2_data(dp_frbus_ex2_data),
		.dp_frbus_ex2_fflags(dp_frbus_ex2_fflags),
		.dp_xx_ex1_cnan(dp_xx_ex1_cnan),
		.dp_xx_ex1_id(dp_xx_ex1_id),
		.dp_xx_ex1_inf(dp_xx_ex1_inf),
		.dp_xx_ex1_norm(dp_xx_ex1_norm),
		.dp_xx_ex1_qnan(dp_xx_ex1_qnan),
		.dp_xx_ex1_snan(dp_xx_ex1_snan),
		.dp_xx_ex1_zero(dp_xx_ex1_zero),
		.ex2_inst_wb(ex2_inst_wb),
		.fdsu_fpu_ex1_fflags(fdsu_fpu_ex1_fflags),
		.fdsu_fpu_ex1_special_sel(fdsu_fpu_ex1_special_sel),
		.fdsu_fpu_ex1_special_sign(fdsu_fpu_ex1_special_sign),
		.forever_cpuclk(clk_i),
		.idu_fpu_ex1_eu_sel(idu_fpu_ex1_eu_sel),
		.idu_fpu_ex1_func({8'b00000000, div_op, sqrt_op}),
		.idu_fpu_ex1_gateclk_vld(fdsu_fpu_ex1_cmplt),
		.idu_fpu_ex1_rm(rnd_mode_q),
		.idu_fpu_ex1_srcf0(operands_q[31-:32]),
		.idu_fpu_ex1_srcf1(operands_q[63-:32]),
		.idu_fpu_ex1_srcf2(1'sb0),
		.pad_yy_icg_scan_en(1'b0)
	);
	assign ex2_inst_wb_vld_d = ctrl_fdsu_ex1_sel;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			ex2_inst_wb_vld_q <= 1'sb0;
		else
			ex2_inst_wb_vld_q <= ex2_inst_wb_vld_d;
	pa_fpu_frbus x_pa_fpu_frbus(
		.ctrl_frbus_ex2_wb_req(ex2_inst_wb & ex2_inst_wb_vld_q),
		.dp_frbus_ex2_data(dp_frbus_ex2_data),
		.dp_frbus_ex2_fflags(dp_frbus_ex2_fflags),
		.fdsu_frbus_data(fdsu_frbus_data),
		.fdsu_frbus_fflags(fdsu_frbus_fflags),
		.fdsu_frbus_wb_vld(fdsu_frbus_wb_vld),
		.fpu_idu_fwd_data(fpu_idu_fwd_data),
		.fpu_idu_fwd_fflags(fpu_idu_fwd_fflags),
		.fpu_idu_fwd_vld(fpu_idu_fwd_vld)
	);
	always @(*) begin
		if (_sv2v_0)
			;
		unit_result[31:0] = fpu_idu_fwd_data[31:0];
		unit_status[4:0] = fpu_idu_fwd_fflags[4:0];
		unit_done = fpu_idu_fwd_vld;
	end
	always @(posedge clk_i) held_result_q <= (hold_result ? unit_result : held_result_q);
	always @(posedge clk_i) held_status_q <= (hold_result ? unit_status : held_status_q);
	wire [31:0] result_d;
	wire [4:0] status_d;
	assign result_d = (data_is_held ? held_result_q : unit_result);
	assign status_d = (data_is_held ? held_status_q : unit_status);
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * WIDTH) + ((NUM_OUT_REGS * WIDTH) - 1) : ((NUM_OUT_REGS + 1) * WIDTH) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * WIDTH : 0)] out_pipe_result_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * 5) + ((NUM_OUT_REGS * 5) - 1) : ((NUM_OUT_REGS + 1) * 5) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * 5 : 0)] out_pipe_status_q;
	reg [0:NUM_OUT_REGS] out_pipe_tag_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * AuxType_AUX_BITS) + ((NUM_OUT_REGS * AuxType_AUX_BITS) - 1) : ((NUM_OUT_REGS + 1) * AuxType_AUX_BITS) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * AuxType_AUX_BITS : 0)] out_pipe_aux_q;
	reg [0:NUM_OUT_REGS] out_pipe_mask_q;
	reg [0:NUM_OUT_REGS] out_pipe_valid_q;
	wire [0:NUM_OUT_REGS] out_pipe_ready;
	wire [32:1] sv2v_tmp_F1632;
	assign sv2v_tmp_F1632 = result_d;
	always @(*) out_pipe_result_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * WIDTH+:WIDTH] = sv2v_tmp_F1632;
	wire [5:1] sv2v_tmp_03440;
	assign sv2v_tmp_03440 = status_d;
	always @(*) out_pipe_status_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * 5+:5] = sv2v_tmp_03440;
	wire [1:1] sv2v_tmp_AFEEA;
	assign sv2v_tmp_AFEEA = result_tag_q;
	always @(*) out_pipe_tag_q[0] = sv2v_tmp_AFEEA;
	wire [1:1] sv2v_tmp_0A048;
	assign sv2v_tmp_0A048 = result_mask_q;
	always @(*) out_pipe_mask_q[0] = sv2v_tmp_0A048;
	wire [AuxType_AUX_BITS * 1:1] sv2v_tmp_EB2CC;
	assign sv2v_tmp_EB2CC = result_aux_q;
	always @(*) out_pipe_aux_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] = sv2v_tmp_EB2CC;
	wire [1:1] sv2v_tmp_F96BC;
	assign sv2v_tmp_F96BC = out_valid;
	always @(*) out_pipe_valid_q[0] = sv2v_tmp_F96BC;
	assign out_ready = out_pipe_ready[0];
	genvar _gv_i_7;
	generate
		for (_gv_i_7 = 0; _gv_i_7 < NUM_OUT_REGS; _gv_i_7 = _gv_i_7 + 1) begin : gen_output_pipeline
			localparam i = _gv_i_7;
			wire reg_ena;
			assign out_pipe_ready[i] = out_pipe_ready[i + 1] | ~out_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_valid_q[i + 1] <= 1'b0;
				else
					out_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (out_pipe_ready[i] ? out_pipe_valid_q[i] : out_pipe_valid_q[i + 1]));
			assign reg_ena = (out_pipe_ready[i] & out_pipe_valid_q[i]) | reg_ena_i[NUM_INP_REGS + i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH] <= 1'sb0;
				else
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH] <= (reg_ena ? out_pipe_result_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * WIDTH+:WIDTH] : out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= 1'sb0;
				else
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= (reg_ena ? out_pipe_status_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * 5+:5] : out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_tag_q[i + 1] <= 1'b0;
				else
					out_pipe_tag_q[i + 1] <= (reg_ena ? out_pipe_tag_q[i] : out_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_mask_q[i + 1] <= 1'sb0;
				else
					out_pipe_mask_q[i + 1] <= (reg_ena ? out_pipe_mask_q[i] : out_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= sv2v_cast_533F1(1'sb0);
				else
					out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= (reg_ena ? out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS]);
		end
	endgenerate
	assign out_pipe_ready[NUM_OUT_REGS] = out_ready_i;
	assign result_o = out_pipe_result_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * WIDTH+:WIDTH];
	assign status_o = out_pipe_status_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * 5+:5];
	assign extension_bit_o = 1'b1;
	assign tag_o = out_pipe_tag_q[NUM_OUT_REGS];
	assign mask_o = out_pipe_mask_q[NUM_OUT_REGS];
	assign aux_o = out_pipe_aux_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS];
	assign out_valid_o = out_pipe_valid_q[NUM_OUT_REGS];
	assign busy_o = |{inp_pipe_valid_q, unit_busy, out_pipe_valid_q};
	generate
		if (NUM_OUT_REGS > 0) begin : genblk3
			assign early_out_valid_o = |{out_pipe_valid_q[NUM_OUT_REGS] & ~out_pipe_ready[NUM_OUT_REGS], out_pipe_valid_q[NUM_OUT_REGS - 1]};
		end
		else if (NUM_INP_REGS > 0) begin : genblk3
			assign early_out_valid_o = |{inp_pipe_valid_q[NUM_INP_REGS] & ~inp_pipe_ready[NUM_INP_REGS], inp_pipe_valid_q[NUM_INP_REGS - 1]};
		end
		else begin : genblk3
			assign early_out_valid_o = 1'b0;
		end
	endgenerate
	initial _sv2v_0 = 0;
endmodule
module fpnew_divsqrt_th_64_multi_6575A_19233 (
	clk_i,
	rst_ni,
	operands_i,
	is_boxed_i,
	rnd_mode_i,
	op_i,
	dst_fmt_i,
	tag_i,
	mask_i,
	aux_i,
	vectorial_op_i,
	in_valid_i,
	in_ready_o,
	divsqrt_done_o,
	simd_synch_done_i,
	divsqrt_ready_o,
	simd_synch_rdy_i,
	flush_i,
	result_o,
	status_o,
	extension_bit_o,
	tag_o,
	mask_o,
	aux_o,
	out_valid_o,
	out_ready_i,
	busy_o,
	reg_ena_i,
	early_out_valid_o
);
	parameter [31:0] AuxType_AUX_BITS = 0;
	reg _sv2v_0;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	parameter [0:4] FpFmtConfig = 1'sb1;
	parameter [31:0] NumPipeRegs = 0;
	parameter [1:0] PipeConfig = 2'd1;
	localparam [31:0] fpnew_pkg_FP_FORMAT_BITS = 3;
	localparam [319:0] fpnew_pkg_FP_ENCODINGS = 320'h8000000170000000b00000034000000050000000a00000005000000020000000800000007;
	function automatic [31:0] fpnew_pkg_fp_width;
		input reg [2:0] fmt;
		fpnew_pkg_fp_width = (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] + fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32]) + 1;
	endfunction
	function automatic signed [31:0] fpnew_pkg_maximum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		fpnew_pkg_maximum = (a > b ? a : b);
	endfunction
	function automatic [2:0] sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_cast_5D882 = inp;
	endfunction
	function automatic [31:0] fpnew_pkg_max_fp_width;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = 0;
			begin : sv2v_autoblock_1
				reg [31:0] i;
				for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i])
						res = $unsigned(fpnew_pkg_maximum(res, fpnew_pkg_fp_width(sv2v_cast_5D882(i))));
			end
			fpnew_pkg_max_fp_width = res;
		end
	endfunction
	localparam [31:0] WIDTH = fpnew_pkg_max_fp_width(FpFmtConfig);
	localparam [31:0] NUM_FORMATS = fpnew_pkg_NUM_FP_FORMATS;
	localparam [31:0] ExtRegEnaWidth = (NumPipeRegs == 0 ? 1 : NumPipeRegs);
	input wire clk_i;
	input wire rst_ni;
	input wire [(2 * WIDTH) - 1:0] operands_i;
	input wire [9:0] is_boxed_i;
	input wire [2:0] rnd_mode_i;
	localparam [31:0] fpnew_pkg_OP_BITS = 4;
	input wire [3:0] op_i;
	input wire [2:0] dst_fmt_i;
	input wire tag_i;
	input wire mask_i;
	input wire [AuxType_AUX_BITS - 1:0] aux_i;
	input wire vectorial_op_i;
	input wire in_valid_i;
	output wire in_ready_o;
	output wire divsqrt_done_o;
	input wire simd_synch_done_i;
	output wire divsqrt_ready_o;
	input wire simd_synch_rdy_i;
	input wire flush_i;
	output wire [WIDTH - 1:0] result_o;
	output wire [4:0] status_o;
	output wire extension_bit_o;
	output wire tag_o;
	output wire mask_o;
	output wire [AuxType_AUX_BITS - 1:0] aux_o;
	output wire out_valid_o;
	input wire out_ready_i;
	output wire busy_o;
	input wire [ExtRegEnaWidth - 1:0] reg_ena_i;
	output wire early_out_valid_o;
	localparam NUM_INP_REGS = (PipeConfig == 2'd0 ? NumPipeRegs : (PipeConfig == 2'd3 ? NumPipeRegs / 2 : 0));
	localparam NUM_OUT_REGS = ((PipeConfig == 2'd1) || (PipeConfig == 2'd2) ? NumPipeRegs : (PipeConfig == 2'd3 ? (NumPipeRegs + 1) / 2 : 0));
	wire [(2 * WIDTH) - 1:0] operands_q;
	wire [2:0] rnd_mode_q;
	wire [3:0] op_q;
	wire [2:0] dst_fmt_q;
	wire in_valid_q;
	reg [((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) - (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0)) + 1) * WIDTH) + (((0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) * WIDTH) - 1) : ((((0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)) + 1) * WIDTH) + (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) * WIDTH) - 1)):((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) * WIDTH : (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) * WIDTH)] inp_pipe_operands_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0)] inp_pipe_rnd_mode_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_OP_BITS) + ((NUM_INP_REGS * fpnew_pkg_OP_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_OP_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_OP_BITS : 0)] inp_pipe_op_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS) + ((NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_FP_FORMAT_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS : 0)] inp_pipe_dst_fmt_q;
	reg [0:NUM_INP_REGS] inp_pipe_tag_q;
	reg [0:NUM_INP_REGS] inp_pipe_mask_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * AuxType_AUX_BITS) + ((NUM_INP_REGS * AuxType_AUX_BITS) - 1) : ((NUM_INP_REGS + 1) * AuxType_AUX_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * AuxType_AUX_BITS : 0)] inp_pipe_aux_q;
	reg [0:NUM_INP_REGS] inp_pipe_vec_op_q;
	reg [0:NUM_INP_REGS] inp_pipe_valid_q;
	wire [0:NUM_INP_REGS] inp_pipe_ready;
	wire [2 * WIDTH:1] sv2v_tmp_232C4;
	assign sv2v_tmp_232C4 = operands_i;
	always @(*) inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2] = sv2v_tmp_232C4;
	wire [3:1] sv2v_tmp_E1734;
	assign sv2v_tmp_E1734 = rnd_mode_i;
	always @(*) inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3+:3] = sv2v_tmp_E1734;
	wire [4:1] sv2v_tmp_B87DE;
	assign sv2v_tmp_B87DE = op_i;
	always @(*) inp_pipe_op_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] = sv2v_tmp_B87DE;
	wire [3:1] sv2v_tmp_43006;
	assign sv2v_tmp_43006 = dst_fmt_i;
	always @(*) inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] = sv2v_tmp_43006;
	wire [1:1] sv2v_tmp_DE624;
	assign sv2v_tmp_DE624 = tag_i;
	always @(*) inp_pipe_tag_q[0] = sv2v_tmp_DE624;
	wire [1:1] sv2v_tmp_AE6A6;
	assign sv2v_tmp_AE6A6 = mask_i;
	always @(*) inp_pipe_mask_q[0] = sv2v_tmp_AE6A6;
	wire [AuxType_AUX_BITS * 1:1] sv2v_tmp_B26BA;
	assign sv2v_tmp_B26BA = aux_i;
	always @(*) inp_pipe_aux_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] = sv2v_tmp_B26BA;
	wire [1:1] sv2v_tmp_8F475;
	assign sv2v_tmp_8F475 = vectorial_op_i;
	always @(*) inp_pipe_vec_op_q[0] = sv2v_tmp_8F475;
	wire [1:1] sv2v_tmp_CFC25;
	assign sv2v_tmp_CFC25 = in_valid_i;
	always @(*) inp_pipe_valid_q[0] = sv2v_tmp_CFC25;
	assign in_ready_o = inp_pipe_ready[0];
	genvar _gv_i_8;
	function automatic [3:0] sv2v_cast_4CD2E;
		input reg [3:0] inp;
		sv2v_cast_4CD2E = inp;
	endfunction
	function automatic [AuxType_AUX_BITS - 1:0] sv2v_cast_533F1;
		input reg [AuxType_AUX_BITS - 1:0] inp;
		sv2v_cast_533F1 = inp;
	endfunction
	generate
		for (_gv_i_8 = 0; _gv_i_8 < NUM_INP_REGS; _gv_i_8 = _gv_i_8 + 1) begin : gen_input_pipeline
			localparam i = _gv_i_8;
			wire reg_ena;
			assign inp_pipe_ready[i] = inp_pipe_ready[i + 1] | ~inp_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_valid_q[i + 1] <= 1'b0;
				else
					inp_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (inp_pipe_ready[i] ? inp_pipe_valid_q[i] : inp_pipe_valid_q[i + 1]));
			assign reg_ena = (inp_pipe_ready[i] & inp_pipe_valid_q[i]) | reg_ena_i[i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2] <= 1'sb0;
				else
					inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2] <= (reg_ena ? inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2 : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2 : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2] : inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= 3'b000;
				else
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= (reg_ena ? inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3+:3] : inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= sv2v_cast_4CD2E(0);
				else
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= (reg_ena ? inp_pipe_op_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] : inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= sv2v_cast_5D882(0);
				else
					inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= (reg_ena ? inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] : inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_tag_q[i + 1] <= 1'b0;
				else
					inp_pipe_tag_q[i + 1] <= (reg_ena ? inp_pipe_tag_q[i] : inp_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_mask_q[i + 1] <= 1'sb0;
				else
					inp_pipe_mask_q[i + 1] <= (reg_ena ? inp_pipe_mask_q[i] : inp_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= sv2v_cast_533F1(1'sb0);
				else
					inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= (reg_ena ? inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_vec_op_q[i + 1] <= sv2v_cast_533F1(1'sb0);
				else
					inp_pipe_vec_op_q[i + 1] <= (reg_ena ? inp_pipe_vec_op_q[i] : inp_pipe_vec_op_q[i + 1]);
		end
	endgenerate
	assign operands_q = inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2];
	assign rnd_mode_q = inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3];
	assign op_q = inp_pipe_op_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS];
	assign dst_fmt_q = inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS];
	assign in_valid_q = inp_pipe_valid_q[NUM_INP_REGS];
	wire last_inp_reg_ena;
	generate
		if (NUM_INP_REGS >= 1) begin : gen_last_inp_reg_ena_valid
			assign last_inp_reg_ena = reg_ena_i[NUM_INP_REGS - 1];
		end
		else begin : gen_last_inp_reg_ena_zero
			assign last_inp_reg_ena = 1'b0;
		end
	endgenerate
	reg ext_op_start_q;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			ext_op_start_q <= 1'b0;
		else
			ext_op_start_q <= last_inp_reg_ena;
	reg [3:0] divsqrt_fmt;
	generate
		if (WIDTH == 64) begin : translate_fmt_64_bits
			always @(*) begin : translate_fmt
				if (_sv2v_0)
					;
				(* full_case, parallel_case *)
				case (dst_fmt_q)
					sv2v_cast_5D882('d1): divsqrt_fmt = 4'b1000;
					sv2v_cast_5D882('d0): divsqrt_fmt = 4'b0100;
					sv2v_cast_5D882('d2): divsqrt_fmt = 4'b0010;
					sv2v_cast_5D882('d4): divsqrt_fmt = 4'b0001;
					default: divsqrt_fmt = 4'b1000;
				endcase
			end
		end
		else if (WIDTH == 32) begin : translate_fmt_32_bits
			always @(*) begin : translate_fmt
				if (_sv2v_0)
					;
				(* full_case, parallel_case *)
				case (dst_fmt_q)
					sv2v_cast_5D882('d0): divsqrt_fmt = 4'b0100;
					sv2v_cast_5D882('d2): divsqrt_fmt = 4'b0010;
					sv2v_cast_5D882('d4): divsqrt_fmt = 4'b0001;
					default: divsqrt_fmt = 4'b0100;
				endcase
			end
		end
		else if (WIDTH == 16) begin : translate_fmt_16_bits
			always @(*) begin : translate_fmt
				if (_sv2v_0)
					;
				(* full_case, parallel_case *)
				case (dst_fmt_q)
					sv2v_cast_5D882('d2): divsqrt_fmt = 4'b0010;
					sv2v_cast_5D882('d4): divsqrt_fmt = 4'b0001;
					default: divsqrt_fmt = 4'b0010;
				endcase
			end
		end
		else begin : genblk3
			initial begin
				$display("Fatal [elaboration] merged.sv:10443:5 - fpnew_divsqrt_th_64_multi.genblk3\n msg: ", "DivSqrt THMULTI: Unsupported WIDTH (the supported width are 64, 32, 16)");
				$finish(1);
			end
		end
	endgenerate
	reg in_ready;
	wire div_valid;
	wire sqrt_valid;
	wire unit_ready;
	wire unit_done;
	reg unit_done_q;
	wire op_starting;
	reg out_valid;
	wire out_ready;
	reg unit_busy;
	wire simd_synch_done;
	reg [1:0] state_q;
	reg [1:0] state_d;
	assign div_valid = (((in_valid_q & in_ready) & ~flush_i) | ext_op_start_q) & (op_q == sv2v_cast_4CD2E(4));
	assign sqrt_valid = (((in_valid_q & in_ready) & ~flush_i) | ext_op_start_q) & (op_q != sv2v_cast_4CD2E(4));
	assign op_starting = div_valid | sqrt_valid;
	reg result_tag_q;
	reg result_mask_q;
	reg [AuxType_AUX_BITS - 1:0] result_aux_q;
	reg result_vec_op_q;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			result_tag_q <= 1'sb0;
		else
			result_tag_q <= (op_starting ? inp_pipe_tag_q[NUM_INP_REGS] : result_tag_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			result_mask_q <= 1'sb0;
		else
			result_mask_q <= (op_starting ? inp_pipe_mask_q[NUM_INP_REGS] : result_mask_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			result_aux_q <= 1'sb0;
		else
			result_aux_q <= (op_starting ? inp_pipe_aux_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : result_aux_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			result_vec_op_q <= 1'sb0;
		else
			result_vec_op_q <= (op_starting ? inp_pipe_vec_op_q[NUM_INP_REGS] : result_vec_op_q);
	assign simd_synch_done = simd_synch_done_i || ~result_vec_op_q;
	wire unit_done_clear;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			unit_done_q <= 1'b0;
		else
			unit_done_q <= (unit_done_clear ? 1'b0 : (unit_done ? unit_done : unit_done_q));
	assign unit_done_clear = simd_synch_done | last_inp_reg_ena;
	assign divsqrt_done_o = (unit_done_q | unit_done) & result_vec_op_q;
	assign divsqrt_ready_o = in_ready;
	assign inp_pipe_ready[NUM_INP_REGS] = (result_vec_op_q ? simd_synch_rdy_i : in_ready);
	always @(*) begin : flag_fsm
		if (_sv2v_0)
			;
		in_ready = 1'b0;
		out_valid = 1'b0;
		unit_busy = 1'b0;
		state_d = state_q;
		(* full_case, parallel_case *)
		case (state_q)
			2'd0: begin
				in_ready = 1'b1;
				if (in_valid_q && unit_ready)
					state_d = 2'd1;
			end
			2'd1: begin
				unit_busy = 1'b1;
				if (simd_synch_done_i || (~result_vec_op_q && unit_done)) begin
					out_valid = 1'b1;
					if (out_ready) begin
						state_d = 2'd0;
						in_ready = 1'b1;
						if (in_valid_q && unit_ready)
							state_d = 2'd1;
					end
					else
						state_d = 2'd2;
				end
			end
			2'd2: begin
				unit_busy = 1'b1;
				out_valid = 1'b1;
				if (out_ready) begin
					state_d = 2'd0;
					if (in_valid_q && unit_ready) begin
						in_ready = 1'b1;
						state_d = 2'd1;
					end
				end
			end
			default: state_d = 2'd0;
		endcase
		if (flush_i) begin
			unit_busy = 1'b0;
			out_valid = 1'b0;
			state_d = 2'd0;
		end
	end
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			state_q <= 2'd0;
		else
			state_q <= state_d;
	wire [63:0] unit_result;
	reg [63:0] held_result_q;
	wire [4:0] unit_status;
	reg [4:0] held_status_q;
	wire hold_en;
	wire vfdsu_dp_fdiv_busy;
	reg [2:0] rm_q;
	reg [3:0] divsqrt_fmt_q;
	reg [3:0] divsqrt_op_q;
	wire div_op;
	wire sqrt_op;
	reg [WIDTH - 1:0] srcf0_q;
	reg [WIDTH - 1:0] srcf1_q;
	reg [63:0] srcf0;
	reg [63:0] srcf1;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			rm_q <= 3'b000;
		else
			rm_q <= (op_starting ? rnd_mode_q : rm_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			divsqrt_fmt_q <= 1'sb0;
		else
			divsqrt_fmt_q <= (op_starting ? divsqrt_fmt : divsqrt_fmt_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			divsqrt_op_q <= sv2v_cast_4CD2E(4);
		else
			divsqrt_op_q <= (op_starting ? op_q : divsqrt_op_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			srcf0_q <= 1'sb0;
		else
			srcf0_q <= (op_starting ? operands_q[0+:WIDTH] : srcf0_q);
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			srcf1_q <= 1'sb0;
		else
			srcf1_q <= (op_starting ? operands_q[WIDTH+:WIDTH] : srcf1_q);
	generate
		if (WIDTH == 64) begin : gen_fmt_64_bits
			always @(*) begin : NaN_box_inputs
				if (_sv2v_0)
					;
				if (divsqrt_fmt_q == 4'b1000) begin
					srcf0[63:0] = srcf0_q[63:0];
					srcf1[63:0] = srcf1_q[63:0];
				end
				else if (divsqrt_fmt_q == 4'b0100) begin
					srcf0[63:32] = 1'sb1;
					srcf1[63:32] = 1'sb1;
					srcf0[31:0] = srcf0_q[31:0];
					srcf1[31:0] = srcf1_q[31:0];
				end
				else if ((divsqrt_fmt_q == 4'b0010) || (divsqrt_fmt_q == 4'b0001)) begin
					srcf0[63:16] = 1'sb1;
					srcf1[63:16] = 1'sb1;
					srcf0[15:0] = srcf0_q[15:0];
					srcf1[15:0] = srcf1_q[15:0];
				end
				else begin
					srcf0[63:0] = 1'sb1;
					srcf1[63:0] = 1'sb1;
				end
			end
		end
		else if (WIDTH == 32) begin : gen_fmt_32_bits
			always @(*) begin : NaN_box_inputs
				if (_sv2v_0)
					;
				if (divsqrt_fmt_q == 4'b0100) begin
					srcf0[63:32] = 1'sb1;
					srcf1[63:32] = 1'sb1;
					srcf0[31:0] = srcf0_q[31:0];
					srcf1[31:0] = srcf1_q[31:0];
				end
				else if ((divsqrt_fmt_q == 4'b0010) || (divsqrt_fmt_q == 4'b0001)) begin
					srcf0[63:16] = 1'sb1;
					srcf1[63:16] = 1'sb1;
					srcf0[15:0] = srcf0_q[15:0];
					srcf1[15:0] = srcf1_q[15:0];
				end
				else begin
					srcf0[63:0] = 1'sb1;
					srcf1[63:0] = 1'sb1;
				end
			end
		end
		else if (WIDTH == 16) begin : gen_fmt_16_bits
			always @(*) begin : NaN_box_inputs
				if (_sv2v_0)
					;
				if ((divsqrt_fmt_q == 4'b0010) || (divsqrt_fmt_q == 4'b0001)) begin
					srcf0[63:16] = 1'sb1;
					srcf1[63:16] = 1'sb1;
					srcf0[15:0] = srcf0_q[15:0];
					srcf1[15:0] = srcf1_q[15:0];
				end
				else begin
					srcf0[63:0] = 1'sb1;
					srcf1[63:0] = 1'sb1;
				end
			end
		end
		else begin : genblk4
			initial begin
				$display("Fatal [elaboration] merged.sv:10715:5 - fpnew_divsqrt_th_64_multi.genblk4\n msg: ", "DivSqrt THMULTI: Unsupported WIDTH (the supported width are 64, 32, 16)");
				$finish(1);
			end
		end
	endgenerate
	assign div_op = (divsqrt_op_q == sv2v_cast_4CD2E(4) ? 1'b1 : 1'b0);
	assign sqrt_op = (divsqrt_op_q != sv2v_cast_4CD2E(4) ? 1'b1 : 1'b0);
	reg func_sel;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			func_sel <= 1'b0;
		else
			func_sel <= (func_sel ? 1'b0 : (op_starting ? 1'b1 : func_sel));
	reg op_sel;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			op_sel <= 1'b0;
		else
			op_sel <= (op_sel ? 1'b0 : (func_sel ? 1'b1 : op_sel));
	localparam [4:0] sv2v_uu_i_ct_vfdsu_top_ext_dp_vfdsu_ex1_pipex_dst_ereg_0 = 1'sb0;
	localparam [6:0] sv2v_uu_i_ct_vfdsu_top_ext_dp_vfdsu_ex1_pipex_dst_vreg_0 = 1'sb0;
	localparam [6:0] sv2v_uu_i_ct_vfdsu_top_ext_dp_vfdsu_ex1_pipex_iid_0 = 1'sb0;
	ct_vfdsu_top i_ct_vfdsu_top(
		.cp0_vfpu_icg_en(1'b0),
		.cp0_yy_clk_en(1'b1),
		.cpurst_b(rst_ni),
		.dp_vfdsu_ex1_pipex_dst_ereg(sv2v_uu_i_ct_vfdsu_top_ext_dp_vfdsu_ex1_pipex_dst_ereg_0),
		.dp_vfdsu_ex1_pipex_dst_vreg(sv2v_uu_i_ct_vfdsu_top_ext_dp_vfdsu_ex1_pipex_dst_vreg_0),
		.dp_vfdsu_ex1_pipex_iid(sv2v_uu_i_ct_vfdsu_top_ext_dp_vfdsu_ex1_pipex_iid_0),
		.dp_vfdsu_ex1_pipex_imm0(3'b111),
		.dp_vfdsu_ex1_pipex_sel(op_sel),
		.dp_vfdsu_ex1_pipex_srcf0(srcf0),
		.dp_vfdsu_ex1_pipex_srcf1(srcf1),
		.dp_vfdsu_fdiv_gateclk_issue(1'b1),
		.dp_vfdsu_idu_fdiv_issue(op_starting),
		.forever_cpuclk(clk_i),
		.idu_vfpu_rf_pipex_func({3'b000, divsqrt_fmt_q, 11'b00000000000, sqrt_op, div_op}),
		.idu_vfpu_rf_pipex_gateclk_sel(func_sel),
		.pad_yy_icg_scan_en(1'b0),
		.rtu_yy_xx_flush(flush_i | last_inp_reg_ena),
		.vfpu_yy_xx_dqnan(1'b0),
		.vfpu_yy_xx_rm(rm_q),
		.pipex_dp_vfdsu_ereg(),
		.pipex_dp_vfdsu_ereg_data(unit_status),
		.pipex_dp_vfdsu_freg_data(unit_result),
		.pipex_dp_vfdsu_inst_vld(unit_done),
		.pipex_dp_vfdsu_vreg(),
		.vfdsu_dp_fdiv_busy(vfdsu_dp_fdiv_busy),
		.vfdsu_dp_inst_wb_req(),
		.vfdsu_ifu_debug_ex2_wait(),
		.vfdsu_ifu_debug_idle(),
		.vfdsu_ifu_debug_pipe_busy()
	);
	assign unit_ready = !vfdsu_dp_fdiv_busy;
	assign hold_en = (unit_done & (~simd_synch_done_i | ~out_ready)) & ~(~result_vec_op_q & out_ready);
	always @(posedge clk_i) held_result_q <= (hold_en ? unit_result : held_result_q);
	always @(posedge clk_i) held_status_q <= (hold_en ? unit_status : held_status_q);
	wire [WIDTH - 1:0] result_d;
	wire [4:0] status_d;
	assign result_d[WIDTH - 1:0] = (unit_done_q ? held_result_q[WIDTH - 1:0] : unit_result[WIDTH - 1:0]);
	assign status_d = (unit_done_q ? held_status_q : unit_status);
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * WIDTH) + ((NUM_OUT_REGS * WIDTH) - 1) : ((NUM_OUT_REGS + 1) * WIDTH) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * WIDTH : 0)] out_pipe_result_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * 5) + ((NUM_OUT_REGS * 5) - 1) : ((NUM_OUT_REGS + 1) * 5) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * 5 : 0)] out_pipe_status_q;
	reg [0:NUM_OUT_REGS] out_pipe_tag_q;
	reg [0:NUM_OUT_REGS] out_pipe_mask_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * AuxType_AUX_BITS) + ((NUM_OUT_REGS * AuxType_AUX_BITS) - 1) : ((NUM_OUT_REGS + 1) * AuxType_AUX_BITS) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * AuxType_AUX_BITS : 0)] out_pipe_aux_q;
	reg [0:NUM_OUT_REGS] out_pipe_valid_q;
	wire [0:NUM_OUT_REGS] out_pipe_ready;
	wire [WIDTH * 1:1] sv2v_tmp_B3E4A;
	assign sv2v_tmp_B3E4A = result_d;
	always @(*) out_pipe_result_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * WIDTH+:WIDTH] = sv2v_tmp_B3E4A;
	wire [5:1] sv2v_tmp_CE094;
	assign sv2v_tmp_CE094 = status_d;
	always @(*) out_pipe_status_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * 5+:5] = sv2v_tmp_CE094;
	wire [1:1] sv2v_tmp_AFEEA;
	assign sv2v_tmp_AFEEA = result_tag_q;
	always @(*) out_pipe_tag_q[0] = sv2v_tmp_AFEEA;
	wire [1:1] sv2v_tmp_0A048;
	assign sv2v_tmp_0A048 = result_mask_q;
	always @(*) out_pipe_mask_q[0] = sv2v_tmp_0A048;
	wire [AuxType_AUX_BITS * 1:1] sv2v_tmp_39624;
	assign sv2v_tmp_39624 = result_aux_q;
	always @(*) out_pipe_aux_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] = sv2v_tmp_39624;
	wire [1:1] sv2v_tmp_F96BC;
	assign sv2v_tmp_F96BC = out_valid;
	always @(*) out_pipe_valid_q[0] = sv2v_tmp_F96BC;
	assign out_ready = out_pipe_ready[0];
	genvar _gv_i_9;
	generate
		for (_gv_i_9 = 0; _gv_i_9 < NUM_OUT_REGS; _gv_i_9 = _gv_i_9 + 1) begin : gen_output_pipeline
			localparam i = _gv_i_9;
			wire reg_ena;
			assign out_pipe_ready[i] = out_pipe_ready[i + 1] | ~out_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_valid_q[i + 1] <= 1'b0;
				else
					out_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (out_pipe_ready[i] ? out_pipe_valid_q[i] : out_pipe_valid_q[i + 1]));
			assign reg_ena = (out_pipe_ready[i] & out_pipe_valid_q[i]) | reg_ena_i[NUM_INP_REGS + i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH] <= 1'sb0;
				else
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH] <= (reg_ena ? out_pipe_result_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * WIDTH+:WIDTH] : out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= 1'sb0;
				else
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= (reg_ena ? out_pipe_status_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * 5+:5] : out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_tag_q[i + 1] <= 1'b0;
				else
					out_pipe_tag_q[i + 1] <= (reg_ena ? out_pipe_tag_q[i] : out_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_mask_q[i + 1] <= 1'sb0;
				else
					out_pipe_mask_q[i + 1] <= (reg_ena ? out_pipe_mask_q[i] : out_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= sv2v_cast_533F1(1'sb0);
				else
					out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= (reg_ena ? out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS]);
		end
	endgenerate
	assign out_pipe_ready[NUM_OUT_REGS] = out_ready_i;
	assign result_o = out_pipe_result_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * WIDTH+:WIDTH];
	assign status_o = out_pipe_status_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * 5+:5];
	assign extension_bit_o = 1'b1;
	assign tag_o = out_pipe_tag_q[NUM_OUT_REGS];
	assign mask_o = out_pipe_mask_q[NUM_OUT_REGS];
	assign aux_o = out_pipe_aux_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS];
	assign out_valid_o = out_pipe_valid_q[NUM_OUT_REGS];
	assign busy_o = |{inp_pipe_valid_q, unit_busy, out_pipe_valid_q};
	generate
		if (NUM_OUT_REGS > 0) begin : genblk6
			assign early_out_valid_o = |{out_pipe_valid_q[NUM_OUT_REGS] & ~out_pipe_ready[NUM_OUT_REGS], out_pipe_valid_q[NUM_OUT_REGS - 1]};
		end
		else if (NUM_INP_REGS > 0) begin : genblk6
			assign early_out_valid_o = |{inp_pipe_valid_q[NUM_INP_REGS] & ~inp_pipe_ready[NUM_INP_REGS], inp_pipe_valid_q[NUM_INP_REGS - 1]};
		end
		else begin : genblk6
			assign early_out_valid_o = 1'b0;
		end
	endgenerate
	initial _sv2v_0 = 0;
endmodule
module fpnew_fma_multi_B5D6B_2D261 (
	clk_i,
	rst_ni,
	operands_i,
	is_boxed_i,
	rnd_mode_i,
	op_i,
	op_mod_i,
	src_fmt_i,
	src2_fmt_i,
	dst_fmt_i,
	tag_i,
	mask_i,
	aux_i,
	in_valid_i,
	in_ready_o,
	flush_i,
	result_o,
	status_o,
	extension_bit_o,
	tag_o,
	mask_o,
	aux_o,
	out_valid_o,
	out_ready_i,
	busy_o,
	reg_ena_i,
	early_out_valid_o
);
	parameter [31:0] AuxType_AUX_BITS = 0;
	reg _sv2v_0;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	parameter [0:4] FpFmtConfig = 1'sb1;
	parameter [31:0] NumPipeRegs = 0;
	parameter [1:0] PipeConfig = 2'd0;
	localparam [31:0] fpnew_pkg_FP_FORMAT_BITS = 3;
	localparam [319:0] fpnew_pkg_FP_ENCODINGS = 320'h8000000170000000b00000034000000050000000a00000005000000020000000800000007;
	function automatic [31:0] fpnew_pkg_fp_width;
		input reg [2:0] fmt;
		fpnew_pkg_fp_width = (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] + fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32]) + 1;
	endfunction
	function automatic signed [31:0] fpnew_pkg_maximum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		fpnew_pkg_maximum = (a > b ? a : b);
	endfunction
	function automatic [2:0] sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_cast_5D882 = inp;
	endfunction
	function automatic [31:0] fpnew_pkg_max_fp_width;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = 0;
			begin : sv2v_autoblock_1
				reg [31:0] i;
				for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i])
						res = $unsigned(fpnew_pkg_maximum(res, fpnew_pkg_fp_width(sv2v_cast_5D882(i))));
			end
			fpnew_pkg_max_fp_width = res;
		end
	endfunction
	localparam [31:0] WIDTH = fpnew_pkg_max_fp_width(FpFmtConfig);
	localparam [31:0] NUM_FORMATS = fpnew_pkg_NUM_FP_FORMATS;
	localparam [31:0] ExtRegEnaWidth = (NumPipeRegs == 0 ? 1 : NumPipeRegs);
	input wire clk_i;
	input wire rst_ni;
	input wire [(3 * WIDTH) - 1:0] operands_i;
	input wire [14:0] is_boxed_i;
	input wire [2:0] rnd_mode_i;
	localparam [31:0] fpnew_pkg_OP_BITS = 4;
	input wire [3:0] op_i;
	input wire op_mod_i;
	input wire [2:0] src_fmt_i;
	input wire [2:0] src2_fmt_i;
	input wire [2:0] dst_fmt_i;
	input wire tag_i;
	input wire mask_i;
	input wire [AuxType_AUX_BITS - 1:0] aux_i;
	input wire in_valid_i;
	output wire in_ready_o;
	input wire flush_i;
	output wire [WIDTH - 1:0] result_o;
	output wire [4:0] status_o;
	output wire extension_bit_o;
	output wire tag_o;
	output wire mask_o;
	output wire [AuxType_AUX_BITS - 1:0] aux_o;
	output wire out_valid_o;
	input wire out_ready_i;
	output wire busy_o;
	input wire [ExtRegEnaWidth - 1:0] reg_ena_i;
	output wire early_out_valid_o;
	function automatic [31:0] fpnew_pkg_exp_bits;
		input reg [2:0] fmt;
		fpnew_pkg_exp_bits = fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32];
	endfunction
	function automatic [31:0] fpnew_pkg_man_bits;
		input reg [2:0] fmt;
		fpnew_pkg_man_bits = fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32];
	endfunction
	function automatic [63:0] fpnew_pkg_super_format;
		input reg [0:4] cfg;
		reg [63:0] res;
		begin
			res = 1'sb0;
			begin : sv2v_autoblock_2
				reg [31:0] fmt;
				for (fmt = 0; fmt < fpnew_pkg_NUM_FP_FORMATS; fmt = fmt + 1)
					if (cfg[fmt]) begin
						res[63-:32] = $unsigned(fpnew_pkg_maximum(res[63-:32], fpnew_pkg_exp_bits(sv2v_cast_5D882(fmt))));
						res[31-:32] = $unsigned(fpnew_pkg_maximum(res[31-:32], fpnew_pkg_man_bits(sv2v_cast_5D882(fmt))));
					end
			end
			fpnew_pkg_super_format = res;
		end
	endfunction
	localparam [63:0] SUPER_FORMAT = fpnew_pkg_super_format(FpFmtConfig);
	localparam [31:0] SUPER_EXP_BITS = SUPER_FORMAT[63-:32];
	localparam [31:0] SUPER_MAN_BITS = SUPER_FORMAT[31-:32];
	localparam [31:0] PRECISION_BITS = SUPER_MAN_BITS + 1;
	localparam [31:0] LOWER_SUM_WIDTH = (2 * PRECISION_BITS) + 3;
	localparam [31:0] LZC_RESULT_WIDTH = $clog2(LOWER_SUM_WIDTH);
	localparam [31:0] EXP_WIDTH = fpnew_pkg_maximum(SUPER_EXP_BITS + 2, LZC_RESULT_WIDTH);
	localparam [31:0] SHIFT_AMOUNT_WIDTH = $clog2((3 * PRECISION_BITS) + 5);
	localparam NUM_INP_REGS = (PipeConfig == 2'd0 ? NumPipeRegs : (PipeConfig == 2'd3 ? (NumPipeRegs + 1) / 3 : 0));
	localparam NUM_MID_REGS = (PipeConfig == 2'd2 ? NumPipeRegs : (PipeConfig == 2'd3 ? (NumPipeRegs + 2) / 3 : 0));
	localparam NUM_OUT_REGS = (PipeConfig == 2'd1 ? NumPipeRegs : (PipeConfig == 2'd3 ? NumPipeRegs / 3 : 0));
	wire [(3 * WIDTH) - 1:0] operands_q;
	wire [2:0] src_fmt_q;
	wire [2:0] src2_fmt_q;
	wire [2:0] dst_fmt_q;
	reg [((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) - (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0)) + 1) * WIDTH) + (((0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) * WIDTH) - 1) : ((((0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)) + 1) * WIDTH) + (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) * WIDTH) - 1)):((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) * WIDTH : (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) * WIDTH)] inp_pipe_operands_q;
	reg [((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? ((((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) - (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0)) + 1) * 3) + (((0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) * 3) - 1) : ((((0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1)) + 1) * 3) + (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) * 3) - 1)):((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) * 3 : (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) * 3)] inp_pipe_is_boxed_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0)] inp_pipe_rnd_mode_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_OP_BITS) + ((NUM_INP_REGS * fpnew_pkg_OP_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_OP_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_OP_BITS : 0)] inp_pipe_op_q;
	reg [0:NUM_INP_REGS] inp_pipe_op_mod_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS) + ((NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_FP_FORMAT_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS : 0)] inp_pipe_src_fmt_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS) + ((NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_FP_FORMAT_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS : 0)] inp_pipe_src2_fmt_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS) + ((NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_FP_FORMAT_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_FP_FORMAT_BITS : 0)] inp_pipe_dst_fmt_q;
	reg [0:NUM_INP_REGS] inp_pipe_tag_q;
	reg [0:NUM_INP_REGS] inp_pipe_mask_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * AuxType_AUX_BITS) + ((NUM_INP_REGS * AuxType_AUX_BITS) - 1) : ((NUM_INP_REGS + 1) * AuxType_AUX_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * AuxType_AUX_BITS : 0)] inp_pipe_aux_q;
	reg [0:NUM_INP_REGS] inp_pipe_valid_q;
	wire [0:NUM_INP_REGS] inp_pipe_ready;
	wire [3 * WIDTH:1] sv2v_tmp_2F660;
	assign sv2v_tmp_2F660 = operands_i;
	always @(*) inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3 : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3) + 2) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3 : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)))+:WIDTH * 3] = sv2v_tmp_2F660;
	wire [15:1] sv2v_tmp_F6596;
	assign sv2v_tmp_F6596 = is_boxed_i;
	always @(*) inp_pipe_is_boxed_q[3 * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * NUM_FORMATS : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * NUM_FORMATS) + 4) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * NUM_FORMATS : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * NUM_FORMATS) + 4) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1)))+:15] = sv2v_tmp_F6596;
	wire [3:1] sv2v_tmp_D6AA0;
	assign sv2v_tmp_D6AA0 = rnd_mode_i;
	always @(*) inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3+:3] = sv2v_tmp_D6AA0;
	wire [4:1] sv2v_tmp_99256;
	assign sv2v_tmp_99256 = op_i;
	always @(*) inp_pipe_op_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] = sv2v_tmp_99256;
	wire [1:1] sv2v_tmp_72E02;
	assign sv2v_tmp_72E02 = op_mod_i;
	always @(*) inp_pipe_op_mod_q[0] = sv2v_tmp_72E02;
	wire [3:1] sv2v_tmp_97D9E;
	assign sv2v_tmp_97D9E = src_fmt_i;
	always @(*) inp_pipe_src_fmt_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] = sv2v_tmp_97D9E;
	wire [3:1] sv2v_tmp_64EC0;
	assign sv2v_tmp_64EC0 = src2_fmt_i;
	always @(*) inp_pipe_src2_fmt_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] = sv2v_tmp_64EC0;
	wire [3:1] sv2v_tmp_C878E;
	assign sv2v_tmp_C878E = dst_fmt_i;
	always @(*) inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] = sv2v_tmp_C878E;
	wire [1:1] sv2v_tmp_DE624;
	assign sv2v_tmp_DE624 = tag_i;
	always @(*) inp_pipe_tag_q[0] = sv2v_tmp_DE624;
	wire [1:1] sv2v_tmp_AE6A6;
	assign sv2v_tmp_AE6A6 = mask_i;
	always @(*) inp_pipe_mask_q[0] = sv2v_tmp_AE6A6;
	wire [AuxType_AUX_BITS * 1:1] sv2v_tmp_0E322;
	assign sv2v_tmp_0E322 = aux_i;
	always @(*) inp_pipe_aux_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] = sv2v_tmp_0E322;
	wire [1:1] sv2v_tmp_CFC25;
	assign sv2v_tmp_CFC25 = in_valid_i;
	always @(*) inp_pipe_valid_q[0] = sv2v_tmp_CFC25;
	assign in_ready_o = inp_pipe_ready[0];
	genvar _gv_i_10;
	function automatic [3:0] sv2v_cast_4CD2E;
		input reg [3:0] inp;
		sv2v_cast_4CD2E = inp;
	endfunction
	function automatic [AuxType_AUX_BITS - 1:0] sv2v_cast_533F1;
		input reg [AuxType_AUX_BITS - 1:0] inp;
		sv2v_cast_533F1 = inp;
	endfunction
	generate
		for (_gv_i_10 = 0; _gv_i_10 < NUM_INP_REGS; _gv_i_10 = _gv_i_10 + 1) begin : gen_input_pipeline
			localparam i = _gv_i_10;
			wire reg_ena;
			assign inp_pipe_ready[i] = inp_pipe_ready[i + 1] | ~inp_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_valid_q[i + 1] <= 1'b0;
				else
					inp_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (inp_pipe_ready[i] ? inp_pipe_valid_q[i] : inp_pipe_valid_q[i + 1]));
			assign reg_ena = (inp_pipe_ready[i] & inp_pipe_valid_q[i]) | reg_ena_i[i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3) + 2) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)))+:WIDTH * 3] <= 1'sb0;
				else
					inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3) + 2) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)))+:WIDTH * 3] <= (reg_ena ? inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3 : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3) + 2) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3 : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)))+:WIDTH * 3] : inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3) + 2) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)))+:WIDTH * 3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_is_boxed_q[3 * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS) + 4) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS) + 4) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1)))+:15] <= 1'sb0;
				else
					inp_pipe_is_boxed_q[3 * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS) + 4) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS) + 4) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1)))+:15] <= (reg_ena ? inp_pipe_is_boxed_q[3 * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * NUM_FORMATS : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * NUM_FORMATS) + 4) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * NUM_FORMATS : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * NUM_FORMATS) + 4) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1)))+:15] : inp_pipe_is_boxed_q[3 * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS) + 4) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * NUM_FORMATS) + 4) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1)))+:15]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= 3'b000;
				else
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= (reg_ena ? inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3+:3] : inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= sv2v_cast_4CD2E(0);
				else
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= (reg_ena ? inp_pipe_op_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] : inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_op_mod_q[i + 1] <= 1'sb0;
				else
					inp_pipe_op_mod_q[i + 1] <= (reg_ena ? inp_pipe_op_mod_q[i] : inp_pipe_op_mod_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_src_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= sv2v_cast_5D882(0);
				else
					inp_pipe_src_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= (reg_ena ? inp_pipe_src_fmt_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] : inp_pipe_src_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_src2_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= sv2v_cast_5D882(0);
				else
					inp_pipe_src2_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= (reg_ena ? inp_pipe_src2_fmt_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] : inp_pipe_src2_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= sv2v_cast_5D882(0);
				else
					inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= (reg_ena ? inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] : inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_tag_q[i + 1] <= 1'b0;
				else
					inp_pipe_tag_q[i + 1] <= (reg_ena ? inp_pipe_tag_q[i] : inp_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_mask_q[i + 1] <= 1'sb0;
				else
					inp_pipe_mask_q[i + 1] <= (reg_ena ? inp_pipe_mask_q[i] : inp_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= sv2v_cast_533F1(1'sb0);
				else
					inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= (reg_ena ? inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : inp_pipe_aux_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS]);
		end
	endgenerate
	assign operands_q = inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3 : ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3) + 2) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3 : ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)))+:WIDTH * 3];
	assign src_fmt_q = inp_pipe_src_fmt_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS];
	assign src2_fmt_q = inp_pipe_src2_fmt_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS];
	assign dst_fmt_q = inp_pipe_dst_fmt_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS];
	wire [14:0] fmt_sign;
	wire signed [(15 * SUPER_EXP_BITS) - 1:0] fmt_exponent;
	wire [(15 * SUPER_MAN_BITS) - 1:0] fmt_mantissa;
	wire [119:0] info_q;
	genvar _gv_fmt_5;
	localparam [0:0] fpnew_pkg_DONT_CARE = 1'b1;
	function automatic [7:0] sv2v_cast_8;
		input reg [7:0] inp;
		sv2v_cast_8 = inp;
	endfunction
	function automatic signed [SUPER_EXP_BITS - 1:0] sv2v_cast_994BB_signed;
		input reg signed [SUPER_EXP_BITS - 1:0] inp;
		sv2v_cast_994BB_signed = inp;
	endfunction
	function automatic [SUPER_MAN_BITS - 1:0] sv2v_cast_3FC64;
		input reg [SUPER_MAN_BITS - 1:0] inp;
		sv2v_cast_3FC64 = inp;
	endfunction
	function automatic signed [31:0] sv2v_cast_32_signed;
		input reg signed [31:0] inp;
		sv2v_cast_32_signed = inp;
	endfunction
	generate
		for (_gv_fmt_5 = 0; _gv_fmt_5 < sv2v_cast_32_signed(NUM_FORMATS); _gv_fmt_5 = _gv_fmt_5 + 1) begin : fmt_init_inputs
			localparam fmt = _gv_fmt_5;
			localparam [31:0] FP_WIDTH = fpnew_pkg_fp_width(sv2v_cast_5D882(fmt));
			localparam [31:0] EXP_BITS = fpnew_pkg_exp_bits(sv2v_cast_5D882(fmt));
			localparam [31:0] MAN_BITS = fpnew_pkg_man_bits(sv2v_cast_5D882(fmt));
			if (FpFmtConfig[fmt]) begin : active_format
				localparam [2:0] FpFormat = sv2v_cast_5D882(fmt);
				wire [(3 * FP_WIDTH) - 1:0] trimmed_ops;
				fpnew_classifier #(
					.FpFormat(FpFormat),
					.NumOperands(3)
				) i_fpnew_classifier(
					.operands_i(trimmed_ops),
					.is_boxed_i(inp_pipe_is_boxed_q[((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) ? ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * NUM_FORMATS) + fmt : (0 >= NUM_INP_REGS ? NUM_INP_REGS * NUM_FORMATS : 0) - ((((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * NUM_FORMATS) + fmt) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * NUM_FORMATS) + ((NUM_INP_REGS * NUM_FORMATS) - 1) : ((NUM_INP_REGS + 1) * NUM_FORMATS) - 1))) * 3+:3]),
					.info_o(info_q[8 * (fmt * 3)+:24])
				);
				genvar _gv_op_2;
				for (_gv_op_2 = 0; _gv_op_2 < 3; _gv_op_2 = _gv_op_2 + 1) begin : gen_operands
					localparam op = _gv_op_2;
					assign trimmed_ops[op * fpnew_pkg_fp_width(sv2v_cast_5D882(_gv_fmt_5))+:fpnew_pkg_fp_width(sv2v_cast_5D882(_gv_fmt_5))] = operands_q[(op * WIDTH) + (FP_WIDTH - 1)-:FP_WIDTH];
					assign fmt_sign[(fmt * 3) + op] = operands_q[(op * WIDTH) + (FP_WIDTH - 1)];
					assign fmt_exponent[((fmt * 3) + op) * SUPER_EXP_BITS+:SUPER_EXP_BITS] = $signed({1'b0, operands_q[(op * WIDTH) + MAN_BITS+:EXP_BITS]});
					assign fmt_mantissa[((fmt * 3) + op) * SUPER_MAN_BITS+:SUPER_MAN_BITS] = {info_q[(((fmt * 3) + op) * 8) + 7], operands_q[(op * WIDTH) + (MAN_BITS - 1)-:MAN_BITS]} << (SUPER_MAN_BITS - MAN_BITS);
				end
			end
			else begin : inactive_format
				assign info_q[8 * (fmt * 3)+:24] = {3 {sv2v_cast_8(fpnew_pkg_DONT_CARE)}};
				assign fmt_sign[fmt * 3+:3] = fpnew_pkg_DONT_CARE;
				assign fmt_exponent[SUPER_EXP_BITS * (fmt * 3)+:SUPER_EXP_BITS * 3] = {3 {sv2v_cast_994BB_signed(fpnew_pkg_DONT_CARE)}};
				assign fmt_mantissa[SUPER_MAN_BITS * (fmt * 3)+:SUPER_MAN_BITS * 3] = {3 {sv2v_cast_3FC64(fpnew_pkg_DONT_CARE)}};
			end
		end
	endgenerate
	reg [((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS) - 1:0] operand_a;
	reg [((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS) - 1:0] operand_b;
	reg [((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS) - 1:0] operand_c;
	reg [7:0] info_a;
	reg [7:0] info_b;
	reg [7:0] info_c;
	function automatic [31:0] fpnew_pkg_bias;
		input reg [2:0] fmt;
		fpnew_pkg_bias = $unsigned((2 ** (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] - 1)) - 1);
	endfunction
	function automatic [SUPER_EXP_BITS - 1:0] sv2v_cast_994BB;
		input reg [SUPER_EXP_BITS - 1:0] inp;
		sv2v_cast_994BB = inp;
	endfunction
	function automatic [SUPER_MAN_BITS - 1:0] sv2v_cast_2F96C;
		input reg [SUPER_MAN_BITS - 1:0] inp;
		sv2v_cast_2F96C = inp;
	endfunction
	function automatic [SUPER_EXP_BITS - 1:0] sv2v_cast_1FC93;
		input reg [SUPER_EXP_BITS - 1:0] inp;
		sv2v_cast_1FC93 = inp;
	endfunction
	always @(*) begin : op_select
		if (_sv2v_0)
			;
		operand_a = {fmt_sign[src_fmt_q * 3], fmt_exponent[(src_fmt_q * 3) * SUPER_EXP_BITS+:SUPER_EXP_BITS], fmt_mantissa[(src_fmt_q * 3) * SUPER_MAN_BITS+:SUPER_MAN_BITS]};
		operand_b = {fmt_sign[(src_fmt_q * 3) + 1], fmt_exponent[((src_fmt_q * 3) + 1) * SUPER_EXP_BITS+:SUPER_EXP_BITS], fmt_mantissa[((src_fmt_q * 3) + 1) * SUPER_MAN_BITS+:SUPER_MAN_BITS]};
		operand_c = {fmt_sign[(src2_fmt_q * 3) + 2], fmt_exponent[((src2_fmt_q * 3) + 2) * SUPER_EXP_BITS+:SUPER_EXP_BITS], fmt_mantissa[((src2_fmt_q * 3) + 2) * SUPER_MAN_BITS+:SUPER_MAN_BITS]};
		info_a = info_q[(src_fmt_q * 3) * 8+:8];
		info_b = info_q[((src_fmt_q * 3) + 1) * 8+:8];
		info_c = info_q[((src2_fmt_q * 3) + 2) * 8+:8];
		operand_c[1 + (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))] = operand_c[1 + (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))] ^ inp_pipe_op_mod_q[NUM_INP_REGS];
		(* full_case, parallel_case *)
		case (inp_pipe_op_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS])
			sv2v_cast_4CD2E(0):
				;
			sv2v_cast_4CD2E(1): operand_a[1 + (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))] = ~operand_a[1 + (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))];
			sv2v_cast_4CD2E(2), sv2v_cast_4CD2E(15): begin
				operand_a = {1'b0, sv2v_cast_994BB(fpnew_pkg_bias(src_fmt_q)), sv2v_cast_2F96C(1'sb0)};
				info_a = 8'b10000001;
			end
			sv2v_cast_4CD2E(3): begin
				if (inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3] == 3'b010)
					operand_c = {1'b0, sv2v_cast_1FC93(1'sb0), sv2v_cast_2F96C(1'sb0)};
				else
					operand_c = {1'b1, sv2v_cast_1FC93(1'sb0), sv2v_cast_2F96C(1'sb0)};
				info_c = 8'b00100001;
			end
			default: begin
				operand_a = {fpnew_pkg_DONT_CARE, sv2v_cast_994BB(fpnew_pkg_DONT_CARE), sv2v_cast_3FC64(fpnew_pkg_DONT_CARE)};
				operand_b = {fpnew_pkg_DONT_CARE, sv2v_cast_994BB(fpnew_pkg_DONT_CARE), sv2v_cast_3FC64(fpnew_pkg_DONT_CARE)};
				operand_c = {fpnew_pkg_DONT_CARE, sv2v_cast_994BB(fpnew_pkg_DONT_CARE), sv2v_cast_3FC64(fpnew_pkg_DONT_CARE)};
				info_a = {fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE};
				info_b = {fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE};
				info_c = {fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE};
			end
		endcase
	end
	wire any_operand_inf;
	wire any_operand_nan;
	wire signalling_nan;
	wire effective_subtraction;
	wire tentative_sign;
	assign any_operand_inf = |{info_a[4], info_b[4], info_c[4]};
	assign any_operand_nan = |{info_a[3], info_b[3], info_c[3]};
	assign signalling_nan = |{info_a[2], info_b[2], info_c[2]};
	assign effective_subtraction = (operand_a[1 + (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))] ^ operand_b[1 + (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))]) ^ operand_c[1 + (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))];
	assign tentative_sign = operand_a[1 + (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))] ^ operand_b[1 + (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))];
	wire [WIDTH - 1:0] special_result;
	wire [4:0] special_status;
	wire result_is_special;
	reg [(NUM_FORMATS * WIDTH) - 1:0] fmt_special_result;
	reg [24:0] fmt_special_status;
	reg [4:0] fmt_result_is_special;
	genvar _gv_fmt_6;
	generate
		for (_gv_fmt_6 = 0; _gv_fmt_6 < sv2v_cast_32_signed(NUM_FORMATS); _gv_fmt_6 = _gv_fmt_6 + 1) begin : gen_special_results
			localparam fmt = _gv_fmt_6;
			localparam [31:0] FP_WIDTH = fpnew_pkg_fp_width(sv2v_cast_5D882(fmt));
			localparam [31:0] EXP_BITS = fpnew_pkg_exp_bits(sv2v_cast_5D882(fmt));
			localparam [31:0] MAN_BITS = fpnew_pkg_man_bits(sv2v_cast_5D882(fmt));
			localparam [EXP_BITS - 1:0] QNAN_EXPONENT = 1'sb1;
			localparam [MAN_BITS - 1:0] QNAN_MANTISSA = 2 ** (MAN_BITS - 1);
			localparam [MAN_BITS - 1:0] ZERO_MANTISSA = 1'sb0;
			if (FpFmtConfig[fmt]) begin : active_format
				always @(*) begin : special_results
					reg [FP_WIDTH - 1:0] special_res;
					if (_sv2v_0)
						;
					special_res = {1'b0, QNAN_EXPONENT, QNAN_MANTISSA};
					fmt_special_status[fmt * 5+:5] = 1'sb0;
					fmt_result_is_special[fmt] = 1'b0;
					if ((info_a[4] && info_b[5]) || (info_a[5] && info_b[4])) begin
						fmt_result_is_special[fmt] = 1'b1;
						fmt_special_status[(fmt * 5) + 4] = 1'b1;
					end
					else if (any_operand_nan) begin
						fmt_result_is_special[fmt] = 1'b1;
						fmt_special_status[(fmt * 5) + 4] = signalling_nan;
					end
					else if (any_operand_inf) begin
						fmt_result_is_special[fmt] = 1'b1;
						if (((info_a[4] || info_b[4]) && info_c[4]) && effective_subtraction)
							fmt_special_status[(fmt * 5) + 4] = 1'b1;
						else if (info_a[4] || info_b[4])
							special_res = {operand_a[1 + (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))] ^ operand_b[1 + (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))], QNAN_EXPONENT, ZERO_MANTISSA};
						else if (info_c[4])
							special_res = {operand_c[1 + (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))], QNAN_EXPONENT, ZERO_MANTISSA};
					end
					fmt_special_result[fmt * WIDTH+:WIDTH] = 1'sb1;
					fmt_special_result[(fmt * WIDTH) + (FP_WIDTH - 1)-:FP_WIDTH] = special_res;
				end
			end
			else begin : inactive_format
				wire [WIDTH * 1:1] sv2v_tmp_D05EE;
				assign sv2v_tmp_D05EE = {WIDTH {fpnew_pkg_DONT_CARE}};
				always @(*) fmt_special_result[fmt * WIDTH+:WIDTH] = sv2v_tmp_D05EE;
				wire [5:1] sv2v_tmp_0AFA1;
				assign sv2v_tmp_0AFA1 = 1'sb0;
				always @(*) fmt_special_status[fmt * 5+:5] = sv2v_tmp_0AFA1;
				wire [1:1] sv2v_tmp_EE036;
				assign sv2v_tmp_EE036 = 1'b0;
				always @(*) fmt_result_is_special[fmt] = sv2v_tmp_EE036;
			end
		end
	endgenerate
	assign result_is_special = fmt_result_is_special[dst_fmt_q];
	assign special_status = fmt_special_status[dst_fmt_q * 5+:5];
	assign special_result = fmt_special_result[dst_fmt_q * WIDTH+:WIDTH];
	wire signed [EXP_WIDTH - 1:0] exponent_a;
	wire signed [EXP_WIDTH - 1:0] exponent_b;
	wire signed [EXP_WIDTH - 1:0] exponent_c;
	wire signed [EXP_WIDTH - 1:0] exponent_addend;
	wire signed [EXP_WIDTH - 1:0] exponent_product;
	wire signed [EXP_WIDTH - 1:0] exponent_difference;
	wire signed [EXP_WIDTH - 1:0] tentative_exponent;
	assign exponent_a = $signed({1'b0, operand_a[SUPER_EXP_BITS + (SUPER_MAN_BITS - 1)-:((SUPER_EXP_BITS + (SUPER_MAN_BITS - 1)) >= (SUPER_MAN_BITS + 0) ? ((SUPER_EXP_BITS + (SUPER_MAN_BITS - 1)) - (SUPER_MAN_BITS + 0)) + 1 : ((SUPER_MAN_BITS + 0) - (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))) + 1)]});
	assign exponent_b = $signed({1'b0, operand_b[SUPER_EXP_BITS + (SUPER_MAN_BITS - 1)-:((SUPER_EXP_BITS + (SUPER_MAN_BITS - 1)) >= (SUPER_MAN_BITS + 0) ? ((SUPER_EXP_BITS + (SUPER_MAN_BITS - 1)) - (SUPER_MAN_BITS + 0)) + 1 : ((SUPER_MAN_BITS + 0) - (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))) + 1)]});
	assign exponent_c = $signed({1'b0, operand_c[SUPER_EXP_BITS + (SUPER_MAN_BITS - 1)-:((SUPER_EXP_BITS + (SUPER_MAN_BITS - 1)) >= (SUPER_MAN_BITS + 0) ? ((SUPER_EXP_BITS + (SUPER_MAN_BITS - 1)) - (SUPER_MAN_BITS + 0)) + 1 : ((SUPER_MAN_BITS + 0) - (SUPER_EXP_BITS + (SUPER_MAN_BITS - 1))) + 1)]});
	assign exponent_addend = (info_c[5] ? 1 : $signed(((exponent_c + $signed({1'b0, ~info_c[7]})) - $signed(fpnew_pkg_bias(src2_fmt_q))) + $signed(fpnew_pkg_bias(dst_fmt_q))));
	assign exponent_product = (info_a[5] || info_b[5] ? 2 - $signed(fpnew_pkg_bias(dst_fmt_q)) : $signed(((((exponent_a + info_a[6]) + exponent_b) + info_b[6]) - (2 * $signed(fpnew_pkg_bias(src_fmt_q)))) + $signed(fpnew_pkg_bias(dst_fmt_q))));
	assign exponent_difference = exponent_addend - exponent_product;
	reg [SHIFT_AMOUNT_WIDTH - 1:0] addend_shamt;
	always @(*) begin : addend_shift_amount
		if (_sv2v_0)
			;
		if (exponent_difference <= $signed((-2 * PRECISION_BITS) - 1))
			addend_shamt = (3 * PRECISION_BITS) + 4;
		else if (exponent_difference <= $signed(PRECISION_BITS + 2))
			addend_shamt = $unsigned(($signed(PRECISION_BITS) + 3) - exponent_difference);
		else
			addend_shamt = 0;
	end
	wire [$clog2(SUPER_MAN_BITS) - 1:0] addend_lzc_count;
	wire [$clog2(SUPER_MAN_BITS):0] addend_lzc_count_sgn;
	reg [SHIFT_AMOUNT_WIDTH - 1:0] addend_normalize_shamt;
	lzc #(
		.WIDTH(SUPER_MAN_BITS),
		.MODE(1)
	) i_addend_lzc(
		.in_i(operand_c[SUPER_MAN_BITS - 1-:SUPER_MAN_BITS]),
		.cnt_o(addend_lzc_count),
		.empty_o()
	);
	assign addend_lzc_count_sgn = $signed({1'b0, addend_lzc_count});
	always @(*) begin
		if (_sv2v_0)
			;
		if (info_c[7] || info_c[5])
			addend_normalize_shamt = 0;
		else if (exponent_addend <= 1)
			addend_normalize_shamt = 0;
		else if ((addend_lzc_count_sgn + 1) < exponent_addend)
			addend_normalize_shamt = addend_lzc_count + 1;
		else
			addend_normalize_shamt = exponent_addend - 1;
	end
	assign tentative_exponent = (exponent_difference > 0 ? exponent_addend - addend_normalize_shamt : exponent_product);
	wire [PRECISION_BITS - 1:0] mantissa_a;
	wire [PRECISION_BITS - 1:0] mantissa_b;
	wire [PRECISION_BITS - 1:0] mantissa_c;
	wire [(2 * PRECISION_BITS) - 1:0] product;
	wire [(3 * PRECISION_BITS) + 3:0] product_shifted;
	assign mantissa_a = {info_a[7], operand_a[SUPER_MAN_BITS - 1-:SUPER_MAN_BITS]};
	assign mantissa_b = {info_b[7], operand_b[SUPER_MAN_BITS - 1-:SUPER_MAN_BITS]};
	assign mantissa_c = {info_c[7], operand_c[SUPER_MAN_BITS - 1-:SUPER_MAN_BITS]};
	assign product = mantissa_a * mantissa_b;
	assign product_shifted = product << 2;
	wire [(3 * PRECISION_BITS) + 3:0] addend_after_shift;
	wire [PRECISION_BITS - 1:0] addend_sticky_bits;
	wire sticky_before_add;
	wire [(3 * PRECISION_BITS) + 3:0] addend_shifted;
	wire inject_carry_in;
	assign {addend_after_shift, addend_sticky_bits} = (mantissa_c << ((3 * PRECISION_BITS) + 4)) >> addend_shamt;
	assign sticky_before_add = |addend_sticky_bits;
	assign addend_shifted = (effective_subtraction ? ~addend_after_shift : addend_after_shift);
	assign inject_carry_in = effective_subtraction & ~sticky_before_add;
	wire [(3 * PRECISION_BITS) + 4:0] sum_pos;
	wire [(3 * PRECISION_BITS) + 4:0] sum_neg;
	wire sum_carry;
	wire [(3 * PRECISION_BITS) + 3:0] sum;
	wire final_sign;
	assign sum_pos = (product_shifted + addend_shifted) + inject_carry_in;
	assign sum_carry = sum_pos[(3 * PRECISION_BITS) + 4];
	assign sum_neg = addend_after_shift - product_shifted;
	assign sum = (effective_subtraction && ~sum_carry ? sum_neg : sum_pos);
	assign final_sign = (effective_subtraction && (sum_carry == tentative_sign) ? 1'b1 : (effective_subtraction ? 1'b0 : tentative_sign));
	wire effective_subtraction_q;
	wire signed [EXP_WIDTH - 1:0] exponent_product_q;
	wire signed [EXP_WIDTH - 1:0] exponent_difference_q;
	wire signed [EXP_WIDTH - 1:0] tentative_exponent_q;
	wire [SHIFT_AMOUNT_WIDTH - 1:0] addend_shamt_q;
	wire sticky_before_add_q;
	wire [(3 * PRECISION_BITS) + 3:0] sum_q;
	wire final_sign_q;
	wire [2:0] dst_fmt_q2;
	wire [2:0] rnd_mode_q;
	wire result_is_special_q;
	wire [((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS) - 1:0] special_result_q;
	wire [4:0] special_status_q;
	reg [0:NUM_MID_REGS] mid_pipe_eff_sub_q;
	reg signed [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * EXP_WIDTH) + ((NUM_MID_REGS * EXP_WIDTH) - 1) : ((NUM_MID_REGS + 1) * EXP_WIDTH) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * EXP_WIDTH : 0)] mid_pipe_exp_prod_q;
	reg signed [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * EXP_WIDTH) + ((NUM_MID_REGS * EXP_WIDTH) - 1) : ((NUM_MID_REGS + 1) * EXP_WIDTH) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * EXP_WIDTH : 0)] mid_pipe_exp_diff_q;
	reg signed [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * EXP_WIDTH) + ((NUM_MID_REGS * EXP_WIDTH) - 1) : ((NUM_MID_REGS + 1) * EXP_WIDTH) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * EXP_WIDTH : 0)] mid_pipe_tent_exp_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * SHIFT_AMOUNT_WIDTH) + ((NUM_MID_REGS * SHIFT_AMOUNT_WIDTH) - 1) : ((NUM_MID_REGS + 1) * SHIFT_AMOUNT_WIDTH) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * SHIFT_AMOUNT_WIDTH : 0)] mid_pipe_add_shamt_q;
	reg [0:NUM_MID_REGS] mid_pipe_sticky_q;
	reg [(0 >= NUM_MID_REGS ? (((3 * PRECISION_BITS) + 3) >= 0 ? ((1 - NUM_MID_REGS) * ((3 * PRECISION_BITS) + 4)) + ((NUM_MID_REGS * ((3 * PRECISION_BITS) + 4)) - 1) : ((1 - NUM_MID_REGS) * (1 - ((3 * PRECISION_BITS) + 3))) + ((((3 * PRECISION_BITS) + 3) + (NUM_MID_REGS * (1 - ((3 * PRECISION_BITS) + 3)))) - 1)) : (((3 * PRECISION_BITS) + 3) >= 0 ? ((NUM_MID_REGS + 1) * ((3 * PRECISION_BITS) + 4)) - 1 : ((NUM_MID_REGS + 1) * (1 - ((3 * PRECISION_BITS) + 3))) + ((3 * PRECISION_BITS) + 2))):(0 >= NUM_MID_REGS ? (((3 * PRECISION_BITS) + 3) >= 0 ? NUM_MID_REGS * ((3 * PRECISION_BITS) + 4) : ((3 * PRECISION_BITS) + 3) + (NUM_MID_REGS * (1 - ((3 * PRECISION_BITS) + 3)))) : (((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3))] mid_pipe_sum_q;
	reg [0:NUM_MID_REGS] mid_pipe_final_sign_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * 3) + ((NUM_MID_REGS * 3) - 1) : ((NUM_MID_REGS + 1) * 3) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * 3 : 0)] mid_pipe_rnd_mode_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * fpnew_pkg_FP_FORMAT_BITS) + ((NUM_MID_REGS * fpnew_pkg_FP_FORMAT_BITS) - 1) : ((NUM_MID_REGS + 1) * fpnew_pkg_FP_FORMAT_BITS) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * fpnew_pkg_FP_FORMAT_BITS : 0)] mid_pipe_dst_fmt_q;
	reg [0:NUM_MID_REGS] mid_pipe_res_is_spec_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * ((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS)) + ((NUM_MID_REGS * ((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS)) - 1) : ((NUM_MID_REGS + 1) * ((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS)) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * ((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS) : 0)] mid_pipe_spec_res_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * 5) + ((NUM_MID_REGS * 5) - 1) : ((NUM_MID_REGS + 1) * 5) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * 5 : 0)] mid_pipe_spec_stat_q;
	reg [0:NUM_MID_REGS] mid_pipe_tag_q;
	reg [0:NUM_MID_REGS] mid_pipe_mask_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * AuxType_AUX_BITS) + ((NUM_MID_REGS * AuxType_AUX_BITS) - 1) : ((NUM_MID_REGS + 1) * AuxType_AUX_BITS) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * AuxType_AUX_BITS : 0)] mid_pipe_aux_q;
	reg [0:NUM_MID_REGS] mid_pipe_valid_q;
	wire [0:NUM_MID_REGS] mid_pipe_ready;
	wire [1:1] sv2v_tmp_301F1;
	assign sv2v_tmp_301F1 = effective_subtraction;
	always @(*) mid_pipe_eff_sub_q[0] = sv2v_tmp_301F1;
	wire [EXP_WIDTH * 1:1] sv2v_tmp_C29F5;
	assign sv2v_tmp_C29F5 = exponent_product;
	always @(*) mid_pipe_exp_prod_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * EXP_WIDTH+:EXP_WIDTH] = sv2v_tmp_C29F5;
	wire [EXP_WIDTH * 1:1] sv2v_tmp_24DD8;
	assign sv2v_tmp_24DD8 = exponent_difference;
	always @(*) mid_pipe_exp_diff_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * EXP_WIDTH+:EXP_WIDTH] = sv2v_tmp_24DD8;
	wire [EXP_WIDTH * 1:1] sv2v_tmp_6091A;
	assign sv2v_tmp_6091A = tentative_exponent;
	always @(*) mid_pipe_tent_exp_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * EXP_WIDTH+:EXP_WIDTH] = sv2v_tmp_6091A;
	wire [SHIFT_AMOUNT_WIDTH * 1:1] sv2v_tmp_25D5D;
	assign sv2v_tmp_25D5D = addend_shamt + addend_normalize_shamt;
	always @(*) mid_pipe_add_shamt_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * SHIFT_AMOUNT_WIDTH+:SHIFT_AMOUNT_WIDTH] = sv2v_tmp_25D5D;
	wire [1:1] sv2v_tmp_6A24C;
	assign sv2v_tmp_6A24C = sticky_before_add;
	always @(*) mid_pipe_sticky_q[0] = sv2v_tmp_6A24C;
	wire [(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)) * 1:1] sv2v_tmp_6ABE6;
	assign sv2v_tmp_6ABE6 = sum;
	always @(*) mid_pipe_sum_q[(((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3) + ((0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * (((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)))+:(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3))] = sv2v_tmp_6ABE6;
	wire [1:1] sv2v_tmp_9C379;
	assign sv2v_tmp_9C379 = final_sign;
	always @(*) mid_pipe_final_sign_q[0] = sv2v_tmp_9C379;
	wire [3:1] sv2v_tmp_68647;
	assign sv2v_tmp_68647 = inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3];
	always @(*) mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * 3+:3] = sv2v_tmp_68647;
	wire [3:1] sv2v_tmp_59791;
	assign sv2v_tmp_59791 = dst_fmt_q;
	always @(*) mid_pipe_dst_fmt_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] = sv2v_tmp_59791;
	wire [1:1] sv2v_tmp_08378;
	assign sv2v_tmp_08378 = result_is_special;
	always @(*) mid_pipe_res_is_spec_q[0] = sv2v_tmp_08378;
	wire [((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS) * 1:1] sv2v_tmp_3E0BB;
	assign sv2v_tmp_3E0BB = special_result;
	always @(*) mid_pipe_spec_res_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * ((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS)+:(1 + SUPER_EXP_BITS) + SUPER_MAN_BITS] = sv2v_tmp_3E0BB;
	wire [5:1] sv2v_tmp_80D24;
	assign sv2v_tmp_80D24 = special_status;
	always @(*) mid_pipe_spec_stat_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * 5+:5] = sv2v_tmp_80D24;
	wire [1:1] sv2v_tmp_7259D;
	assign sv2v_tmp_7259D = inp_pipe_tag_q[NUM_INP_REGS];
	always @(*) mid_pipe_tag_q[0] = sv2v_tmp_7259D;
	wire [1:1] sv2v_tmp_FAFEF;
	assign sv2v_tmp_FAFEF = inp_pipe_mask_q[NUM_INP_REGS];
	always @(*) mid_pipe_mask_q[0] = sv2v_tmp_FAFEF;
	wire [AuxType_AUX_BITS * 1:1] sv2v_tmp_45511;
	assign sv2v_tmp_45511 = inp_pipe_aux_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS];
	always @(*) mid_pipe_aux_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] = sv2v_tmp_45511;
	wire [1:1] sv2v_tmp_C7159;
	assign sv2v_tmp_C7159 = inp_pipe_valid_q[NUM_INP_REGS];
	always @(*) mid_pipe_valid_q[0] = sv2v_tmp_C7159;
	assign inp_pipe_ready[NUM_INP_REGS] = mid_pipe_ready[0];
	genvar _gv_i_11;
	generate
		for (_gv_i_11 = 0; _gv_i_11 < NUM_MID_REGS; _gv_i_11 = _gv_i_11 + 1) begin : gen_inside_pipeline
			localparam i = _gv_i_11;
			wire reg_ena;
			assign mid_pipe_ready[i] = mid_pipe_ready[i + 1] | ~mid_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_valid_q[i + 1] <= 1'b0;
				else
					mid_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (mid_pipe_ready[i] ? mid_pipe_valid_q[i] : mid_pipe_valid_q[i + 1]));
			assign reg_ena = (mid_pipe_ready[i] & mid_pipe_valid_q[i]) | reg_ena_i[NUM_INP_REGS + i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_eff_sub_q[i + 1] <= 1'sb0;
				else
					mid_pipe_eff_sub_q[i + 1] <= (reg_ena ? mid_pipe_eff_sub_q[i] : mid_pipe_eff_sub_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_exp_prod_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH] <= 1'sb0;
				else
					mid_pipe_exp_prod_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH] <= (reg_ena ? mid_pipe_exp_prod_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * EXP_WIDTH+:EXP_WIDTH] : mid_pipe_exp_prod_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_exp_diff_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH] <= 1'sb0;
				else
					mid_pipe_exp_diff_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH] <= (reg_ena ? mid_pipe_exp_diff_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * EXP_WIDTH+:EXP_WIDTH] : mid_pipe_exp_diff_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_tent_exp_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH] <= 1'sb0;
				else
					mid_pipe_tent_exp_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH] <= (reg_ena ? mid_pipe_tent_exp_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * EXP_WIDTH+:EXP_WIDTH] : mid_pipe_tent_exp_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_add_shamt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * SHIFT_AMOUNT_WIDTH+:SHIFT_AMOUNT_WIDTH] <= 1'sb0;
				else
					mid_pipe_add_shamt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * SHIFT_AMOUNT_WIDTH+:SHIFT_AMOUNT_WIDTH] <= (reg_ena ? mid_pipe_add_shamt_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * SHIFT_AMOUNT_WIDTH+:SHIFT_AMOUNT_WIDTH] : mid_pipe_add_shamt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * SHIFT_AMOUNT_WIDTH+:SHIFT_AMOUNT_WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_sticky_q[i + 1] <= 1'sb0;
				else
					mid_pipe_sticky_q[i + 1] <= (reg_ena ? mid_pipe_sticky_q[i] : mid_pipe_sticky_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_sum_q[(((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3) + ((0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * (((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)))+:(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3))] <= 1'sb0;
				else
					mid_pipe_sum_q[(((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3) + ((0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * (((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)))+:(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3))] <= (reg_ena ? mid_pipe_sum_q[(((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3) + ((0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * (((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)))+:(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3))] : mid_pipe_sum_q[(((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3) + ((0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * (((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)))+:(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3))]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_final_sign_q[i + 1] <= 1'sb0;
				else
					mid_pipe_final_sign_q[i + 1] <= (reg_ena ? mid_pipe_final_sign_q[i] : mid_pipe_final_sign_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 3+:3] <= 3'b000;
				else
					mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 3+:3] <= (reg_ena ? mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * 3+:3] : mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 3+:3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_dst_fmt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= sv2v_cast_5D882(0);
				else
					mid_pipe_dst_fmt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] <= (reg_ena ? mid_pipe_dst_fmt_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS] : mid_pipe_dst_fmt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_res_is_spec_q[i + 1] <= 1'sb0;
				else
					mid_pipe_res_is_spec_q[i + 1] <= (reg_ena ? mid_pipe_res_is_spec_q[i] : mid_pipe_res_is_spec_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_spec_res_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * ((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS)+:(1 + SUPER_EXP_BITS) + SUPER_MAN_BITS] <= 1'sb0;
				else
					mid_pipe_spec_res_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * ((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS)+:(1 + SUPER_EXP_BITS) + SUPER_MAN_BITS] <= (reg_ena ? mid_pipe_spec_res_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * ((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS)+:(1 + SUPER_EXP_BITS) + SUPER_MAN_BITS] : mid_pipe_spec_res_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * ((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS)+:(1 + SUPER_EXP_BITS) + SUPER_MAN_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_spec_stat_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 5+:5] <= 1'sb0;
				else
					mid_pipe_spec_stat_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 5+:5] <= (reg_ena ? mid_pipe_spec_stat_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * 5+:5] : mid_pipe_spec_stat_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 5+:5]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_tag_q[i + 1] <= 1'b0;
				else
					mid_pipe_tag_q[i + 1] <= (reg_ena ? mid_pipe_tag_q[i] : mid_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_mask_q[i + 1] <= 1'sb0;
				else
					mid_pipe_mask_q[i + 1] <= (reg_ena ? mid_pipe_mask_q[i] : mid_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_aux_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= sv2v_cast_533F1(1'sb0);
				else
					mid_pipe_aux_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= (reg_ena ? mid_pipe_aux_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : mid_pipe_aux_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS]);
		end
	endgenerate
	assign effective_subtraction_q = mid_pipe_eff_sub_q[NUM_MID_REGS];
	assign exponent_product_q = mid_pipe_exp_prod_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * EXP_WIDTH+:EXP_WIDTH];
	assign exponent_difference_q = mid_pipe_exp_diff_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * EXP_WIDTH+:EXP_WIDTH];
	assign tentative_exponent_q = mid_pipe_tent_exp_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * EXP_WIDTH+:EXP_WIDTH];
	assign addend_shamt_q = mid_pipe_add_shamt_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * SHIFT_AMOUNT_WIDTH+:SHIFT_AMOUNT_WIDTH];
	assign sticky_before_add_q = mid_pipe_sticky_q[NUM_MID_REGS];
	assign sum_q = mid_pipe_sum_q[(((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3) + ((0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * (((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)))+:(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3))];
	assign final_sign_q = mid_pipe_final_sign_q[NUM_MID_REGS];
	assign rnd_mode_q = mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * 3+:3];
	assign dst_fmt_q2 = mid_pipe_dst_fmt_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * fpnew_pkg_FP_FORMAT_BITS+:fpnew_pkg_FP_FORMAT_BITS];
	assign result_is_special_q = mid_pipe_res_is_spec_q[NUM_MID_REGS];
	assign special_result_q = mid_pipe_spec_res_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * ((1 + SUPER_EXP_BITS) + SUPER_MAN_BITS)+:(1 + SUPER_EXP_BITS) + SUPER_MAN_BITS];
	assign special_status_q = mid_pipe_spec_stat_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * 5+:5];
	wire [LOWER_SUM_WIDTH - 1:0] sum_lower;
	wire [LZC_RESULT_WIDTH - 1:0] leading_zero_count;
	wire signed [LZC_RESULT_WIDTH:0] leading_zero_count_sgn;
	wire lzc_zeroes;
	reg [SHIFT_AMOUNT_WIDTH - 1:0] norm_shamt;
	reg signed [EXP_WIDTH - 1:0] normalized_exponent;
	wire [(3 * PRECISION_BITS) + 4:0] sum_shifted;
	reg [PRECISION_BITS:0] final_mantissa;
	reg [(2 * PRECISION_BITS) + 2:0] sum_sticky_bits;
	wire sticky_after_norm;
	reg signed [EXP_WIDTH - 1:0] final_exponent;
	assign sum_lower = sum_q[LOWER_SUM_WIDTH - 1:0];
	lzc #(
		.WIDTH(LOWER_SUM_WIDTH),
		.MODE(1)
	) i_lzc(
		.in_i(sum_lower),
		.cnt_o(leading_zero_count),
		.empty_o(lzc_zeroes)
	);
	assign leading_zero_count_sgn = $signed({1'b0, leading_zero_count});
	always @(*) begin : norm_shift_amount
		if (_sv2v_0)
			;
		if ((exponent_difference_q <= 0) || (effective_subtraction_q && (exponent_difference_q <= 2))) begin
			if ((((exponent_product_q - leading_zero_count_sgn) + 1) >= 0) && !lzc_zeroes) begin
				norm_shamt = (PRECISION_BITS + 2) + leading_zero_count;
				normalized_exponent = (exponent_product_q - leading_zero_count_sgn) + 1;
			end
			else begin
				norm_shamt = $unsigned($signed((PRECISION_BITS + 2) + exponent_product_q));
				normalized_exponent = 0;
			end
		end
		else begin
			norm_shamt = addend_shamt_q;
			normalized_exponent = tentative_exponent_q;
		end
	end
	assign sum_shifted = sum_q << norm_shamt;
	always @(*) begin : small_norm
		if (_sv2v_0)
			;
		{final_mantissa, sum_sticky_bits} = sum_shifted;
		final_exponent = normalized_exponent;
		if (sum_shifted[(3 * PRECISION_BITS) + 4]) begin
			{final_mantissa, sum_sticky_bits} = sum_shifted >> 1;
			final_exponent = normalized_exponent + 1;
		end
		else if (sum_shifted[(3 * PRECISION_BITS) + 3])
			;
		else if (normalized_exponent > 1) begin
			{final_mantissa, sum_sticky_bits} = sum_shifted << 1;
			final_exponent = normalized_exponent - 1;
		end
		else
			final_exponent = 1'sb0;
	end
	assign sticky_after_norm = |{sum_sticky_bits} | sticky_before_add_q;
	wire pre_round_sign;
	wire [(SUPER_EXP_BITS + SUPER_MAN_BITS) - 1:0] pre_round_abs;
	wire [1:0] round_sticky_bits;
	wire of_before_round;
	wire of_after_round;
	wire uf_before_round;
	wire uf_after_round;
	wire [(NUM_FORMATS * (SUPER_EXP_BITS + SUPER_MAN_BITS)) - 1:0] fmt_pre_round_abs;
	wire [9:0] fmt_round_sticky_bits;
	reg [4:0] fmt_of_after_round;
	reg [4:0] fmt_uf_after_round;
	wire rounded_sign;
	wire [(SUPER_EXP_BITS + SUPER_MAN_BITS) - 1:0] rounded_abs;
	wire result_zero;
	assign of_before_round = final_exponent >= ((2 ** fpnew_pkg_exp_bits(dst_fmt_q2)) - 1);
	assign uf_before_round = final_exponent == 0;
	genvar _gv_fmt_7;
	generate
		for (_gv_fmt_7 = 0; _gv_fmt_7 < sv2v_cast_32_signed(NUM_FORMATS); _gv_fmt_7 = _gv_fmt_7 + 1) begin : gen_res_assemble
			localparam fmt = _gv_fmt_7;
			localparam [31:0] EXP_BITS = fpnew_pkg_exp_bits(sv2v_cast_5D882(fmt));
			localparam [31:0] MAN_BITS = fpnew_pkg_man_bits(sv2v_cast_5D882(fmt));
			wire [EXP_BITS - 1:0] pre_round_exponent;
			wire [MAN_BITS - 1:0] pre_round_mantissa;
			if (FpFmtConfig[fmt]) begin : active_format
				assign pre_round_exponent = (of_before_round ? (2 ** EXP_BITS) - 2 : final_exponent[EXP_BITS - 1:0]);
				assign pre_round_mantissa = (of_before_round ? {fpnew_pkg_man_bits(sv2v_cast_5D882(_gv_fmt_7)) {1'sb1}} : final_mantissa[SUPER_MAN_BITS-:MAN_BITS]);
				assign fmt_pre_round_abs[fmt * (SUPER_EXP_BITS + SUPER_MAN_BITS)+:SUPER_EXP_BITS + SUPER_MAN_BITS] = {pre_round_exponent, pre_round_mantissa};
				assign fmt_round_sticky_bits[(fmt * 2) + 1] = final_mantissa[SUPER_MAN_BITS - MAN_BITS] | of_before_round;
				if (MAN_BITS < SUPER_MAN_BITS) begin : narrow_sticky
					assign fmt_round_sticky_bits[fmt * 2] = (|final_mantissa[(SUPER_MAN_BITS - MAN_BITS) - 1:0] | sticky_after_norm) | of_before_round;
				end
				else begin : normal_sticky
					assign fmt_round_sticky_bits[fmt * 2] = sticky_after_norm | of_before_round;
				end
			end
			else begin : inactive_format
				assign fmt_pre_round_abs[fmt * (SUPER_EXP_BITS + SUPER_MAN_BITS)+:SUPER_EXP_BITS + SUPER_MAN_BITS] = {SUPER_EXP_BITS + SUPER_MAN_BITS {fpnew_pkg_DONT_CARE}};
				assign fmt_round_sticky_bits[fmt * 2+:2] = {2 {fpnew_pkg_DONT_CARE}};
			end
		end
	endgenerate
	assign pre_round_sign = final_sign_q;
	assign pre_round_abs = fmt_pre_round_abs[dst_fmt_q2 * (SUPER_EXP_BITS + SUPER_MAN_BITS)+:SUPER_EXP_BITS + SUPER_MAN_BITS];
	assign round_sticky_bits = fmt_round_sticky_bits[dst_fmt_q2 * 2+:2];
	fpnew_rounding #(.AbsWidth(SUPER_EXP_BITS + SUPER_MAN_BITS)) i_fpnew_rounding(
		.abs_value_i(pre_round_abs),
		.sign_i(pre_round_sign),
		.round_sticky_bits_i(round_sticky_bits),
		.rnd_mode_i(rnd_mode_q),
		.effective_subtraction_i(effective_subtraction_q),
		.abs_rounded_o(rounded_abs),
		.sign_o(rounded_sign),
		.exact_zero_o(result_zero)
	);
	reg [(NUM_FORMATS * WIDTH) - 1:0] fmt_result;
	genvar _gv_fmt_8;
	generate
		for (_gv_fmt_8 = 0; _gv_fmt_8 < sv2v_cast_32_signed(NUM_FORMATS); _gv_fmt_8 = _gv_fmt_8 + 1) begin : gen_sign_inject
			localparam fmt = _gv_fmt_8;
			localparam [31:0] FP_WIDTH = fpnew_pkg_fp_width(sv2v_cast_5D882(fmt));
			localparam [31:0] EXP_BITS = fpnew_pkg_exp_bits(sv2v_cast_5D882(fmt));
			localparam [31:0] MAN_BITS = fpnew_pkg_man_bits(sv2v_cast_5D882(fmt));
			if (FpFmtConfig[fmt]) begin : active_format
				always @(*) begin : post_process
					if (_sv2v_0)
						;
					fmt_uf_after_round[fmt] = (rounded_abs[(EXP_BITS + MAN_BITS) - 1:MAN_BITS] == {(((EXP_BITS + MAN_BITS) - 1) >= MAN_BITS ? (((EXP_BITS + MAN_BITS) - 1) - MAN_BITS) + 1 : (MAN_BITS - ((EXP_BITS + MAN_BITS) - 1)) + 1) * 1 {1'sb0}}) || (((pre_round_abs[(EXP_BITS + MAN_BITS) - 1:MAN_BITS] == {(((EXP_BITS + MAN_BITS) - 1) >= MAN_BITS ? (((EXP_BITS + MAN_BITS) - 1) - MAN_BITS) + 1 : (MAN_BITS - ((EXP_BITS + MAN_BITS) - 1)) + 1) * 1 {1'sb0}}) && (rounded_abs[(EXP_BITS + MAN_BITS) - 1:MAN_BITS] == 1)) && ((round_sticky_bits != 2'b11) || (!sum_sticky_bits[(MAN_BITS * 2) + 4] && ((rnd_mode_q == 3'b000) || (rnd_mode_q == 3'b100)))));
					fmt_of_after_round[fmt] = rounded_abs[(EXP_BITS + MAN_BITS) - 1:MAN_BITS] == {(((EXP_BITS + MAN_BITS) - 1) >= MAN_BITS ? (((EXP_BITS + MAN_BITS) - 1) - MAN_BITS) + 1 : (MAN_BITS - ((EXP_BITS + MAN_BITS) - 1)) + 1) * 1 {1'sb1}};
					fmt_result[fmt * WIDTH+:WIDTH] = 1'sb1;
					fmt_result[(fmt * WIDTH) + (FP_WIDTH - 1)-:FP_WIDTH] = {rounded_sign, rounded_abs[(EXP_BITS + MAN_BITS) - 1:0]};
				end
			end
			else begin : inactive_format
				wire [1:1] sv2v_tmp_4C394;
				assign sv2v_tmp_4C394 = fpnew_pkg_DONT_CARE;
				always @(*) fmt_uf_after_round[fmt] = sv2v_tmp_4C394;
				wire [1:1] sv2v_tmp_5852E;
				assign sv2v_tmp_5852E = fpnew_pkg_DONT_CARE;
				always @(*) fmt_of_after_round[fmt] = sv2v_tmp_5852E;
				wire [WIDTH * 1:1] sv2v_tmp_49668;
				assign sv2v_tmp_49668 = {WIDTH {fpnew_pkg_DONT_CARE}};
				always @(*) fmt_result[fmt * WIDTH+:WIDTH] = sv2v_tmp_49668;
			end
		end
	endgenerate
	assign uf_after_round = fmt_uf_after_round[dst_fmt_q2];
	assign of_after_round = fmt_of_after_round[dst_fmt_q2];
	wire [WIDTH - 1:0] regular_result;
	wire [4:0] regular_status;
	assign regular_result = fmt_result[dst_fmt_q2 * WIDTH+:WIDTH];
	assign regular_status[4] = 1'b0;
	assign regular_status[3] = 1'b0;
	assign regular_status[2] = of_before_round | of_after_round;
	assign regular_status[1] = uf_after_round & regular_status[0];
	assign regular_status[0] = (|round_sticky_bits | of_before_round) | of_after_round;
	wire [WIDTH - 1:0] result_d;
	wire [4:0] status_d;
	assign result_d = (result_is_special_q ? special_result_q : regular_result);
	assign status_d = (result_is_special_q ? special_status_q : regular_status);
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * WIDTH) + ((NUM_OUT_REGS * WIDTH) - 1) : ((NUM_OUT_REGS + 1) * WIDTH) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * WIDTH : 0)] out_pipe_result_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * 5) + ((NUM_OUT_REGS * 5) - 1) : ((NUM_OUT_REGS + 1) * 5) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * 5 : 0)] out_pipe_status_q;
	reg [0:NUM_OUT_REGS] out_pipe_tag_q;
	reg [0:NUM_OUT_REGS] out_pipe_mask_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * AuxType_AUX_BITS) + ((NUM_OUT_REGS * AuxType_AUX_BITS) - 1) : ((NUM_OUT_REGS + 1) * AuxType_AUX_BITS) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * AuxType_AUX_BITS : 0)] out_pipe_aux_q;
	reg [0:NUM_OUT_REGS] out_pipe_valid_q;
	wire [0:NUM_OUT_REGS] out_pipe_ready;
	wire [WIDTH * 1:1] sv2v_tmp_469C2;
	assign sv2v_tmp_469C2 = result_d;
	always @(*) out_pipe_result_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * WIDTH+:WIDTH] = sv2v_tmp_469C2;
	wire [5:1] sv2v_tmp_A6238;
	assign sv2v_tmp_A6238 = status_d;
	always @(*) out_pipe_status_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * 5+:5] = sv2v_tmp_A6238;
	wire [1:1] sv2v_tmp_1CCC3;
	assign sv2v_tmp_1CCC3 = mid_pipe_tag_q[NUM_MID_REGS];
	always @(*) out_pipe_tag_q[0] = sv2v_tmp_1CCC3;
	wire [1:1] sv2v_tmp_D6E81;
	assign sv2v_tmp_D6E81 = mid_pipe_mask_q[NUM_MID_REGS];
	always @(*) out_pipe_mask_q[0] = sv2v_tmp_D6E81;
	wire [AuxType_AUX_BITS * 1:1] sv2v_tmp_1BC38;
	assign sv2v_tmp_1BC38 = mid_pipe_aux_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS];
	always @(*) out_pipe_aux_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS] = sv2v_tmp_1BC38;
	wire [1:1] sv2v_tmp_E45E7;
	assign sv2v_tmp_E45E7 = mid_pipe_valid_q[NUM_MID_REGS];
	always @(*) out_pipe_valid_q[0] = sv2v_tmp_E45E7;
	assign mid_pipe_ready[NUM_MID_REGS] = out_pipe_ready[0];
	genvar _gv_i_12;
	generate
		for (_gv_i_12 = 0; _gv_i_12 < NUM_OUT_REGS; _gv_i_12 = _gv_i_12 + 1) begin : gen_output_pipeline
			localparam i = _gv_i_12;
			wire reg_ena;
			assign out_pipe_ready[i] = out_pipe_ready[i + 1] | ~out_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_valid_q[i + 1] <= 1'b0;
				else
					out_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (out_pipe_ready[i] ? out_pipe_valid_q[i] : out_pipe_valid_q[i + 1]));
			assign reg_ena = (out_pipe_ready[i] & out_pipe_valid_q[i]) | reg_ena_i[(NUM_INP_REGS + NUM_MID_REGS) + i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH] <= 1'sb0;
				else
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH] <= (reg_ena ? out_pipe_result_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * WIDTH+:WIDTH] : out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * WIDTH+:WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= 1'sb0;
				else
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= (reg_ena ? out_pipe_status_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * 5+:5] : out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_tag_q[i + 1] <= 1'b0;
				else
					out_pipe_tag_q[i + 1] <= (reg_ena ? out_pipe_tag_q[i] : out_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_mask_q[i + 1] <= 1'sb0;
				else
					out_pipe_mask_q[i + 1] <= (reg_ena ? out_pipe_mask_q[i] : out_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= sv2v_cast_533F1(1'sb0);
				else
					out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS] <= (reg_ena ? out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * AuxType_AUX_BITS+:AuxType_AUX_BITS] : out_pipe_aux_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * AuxType_AUX_BITS+:AuxType_AUX_BITS]);
		end
	endgenerate
	assign out_pipe_ready[NUM_OUT_REGS] = out_ready_i;
	assign result_o = out_pipe_result_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * WIDTH+:WIDTH];
	assign status_o = out_pipe_status_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * 5+:5];
	assign extension_bit_o = 1'b1;
	assign tag_o = out_pipe_tag_q[NUM_OUT_REGS];
	assign mask_o = out_pipe_mask_q[NUM_OUT_REGS];
	assign aux_o = out_pipe_aux_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * AuxType_AUX_BITS+:AuxType_AUX_BITS];
	assign out_valid_o = out_pipe_valid_q[NUM_OUT_REGS];
	assign busy_o = |{inp_pipe_valid_q, mid_pipe_valid_q, out_pipe_valid_q};
	generate
		if (NUM_OUT_REGS > 0) begin : genblk8
			assign early_out_valid_o = |{out_pipe_valid_q[NUM_OUT_REGS] & ~out_pipe_ready[NUM_OUT_REGS], out_pipe_valid_q[NUM_OUT_REGS - 1]};
		end
		else if (NUM_MID_REGS > 0) begin : genblk8
			assign early_out_valid_o = |{mid_pipe_valid_q[NUM_MID_REGS] & ~mid_pipe_ready[NUM_OUT_REGS], mid_pipe_valid_q[NUM_MID_REGS - 1]};
		end
		else if (NUM_INP_REGS > 0) begin : genblk8
			assign early_out_valid_o = |{inp_pipe_valid_q[NUM_INP_REGS] & ~inp_pipe_ready[NUM_INP_REGS], inp_pipe_valid_q[NUM_INP_REGS - 1]};
		end
		else begin : genblk8
			assign early_out_valid_o = 1'b0;
		end
	endgenerate
	initial _sv2v_0 = 0;
endmodule
module fpnew_fma_EA93F (
	clk_i,
	rst_ni,
	operands_i,
	is_boxed_i,
	rnd_mode_i,
	op_i,
	op_mod_i,
	tag_i,
	mask_i,
	aux_i,
	in_valid_i,
	in_ready_o,
	flush_i,
	result_o,
	status_o,
	extension_bit_o,
	tag_o,
	mask_o,
	aux_o,
	out_valid_o,
	out_ready_i,
	busy_o,
	reg_ena_i,
	early_out_valid_o
);
	reg _sv2v_0;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	localparam [31:0] fpnew_pkg_FP_FORMAT_BITS = 3;
	function automatic [2:0] sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_cast_5D882 = inp;
	endfunction
	parameter [2:0] FpFormat = sv2v_cast_5D882(0);
	parameter [31:0] NumPipeRegs = 0;
	parameter [1:0] PipeConfig = 2'd0;
	localparam [319:0] fpnew_pkg_FP_ENCODINGS = 320'h8000000170000000b00000034000000050000000a00000005000000020000000800000007;
	function automatic [31:0] fpnew_pkg_fp_width;
		input reg [2:0] fmt;
		fpnew_pkg_fp_width = (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] + fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32]) + 1;
	endfunction
	localparam [31:0] WIDTH = fpnew_pkg_fp_width(FpFormat);
	localparam [31:0] ExtRegEnaWidth = (NumPipeRegs == 0 ? 1 : NumPipeRegs);
	input wire clk_i;
	input wire rst_ni;
	input wire [(3 * WIDTH) - 1:0] operands_i;
	input wire [2:0] is_boxed_i;
	input wire [2:0] rnd_mode_i;
	localparam [31:0] fpnew_pkg_OP_BITS = 4;
	input wire [3:0] op_i;
	input wire op_mod_i;
	input wire tag_i;
	input wire mask_i;
	input wire aux_i;
	input wire in_valid_i;
	output wire in_ready_o;
	input wire flush_i;
	output wire [WIDTH - 1:0] result_o;
	output wire [4:0] status_o;
	output wire extension_bit_o;
	output wire tag_o;
	output wire mask_o;
	output wire aux_o;
	output wire out_valid_o;
	input wire out_ready_i;
	output wire busy_o;
	input wire [ExtRegEnaWidth - 1:0] reg_ena_i;
	output wire early_out_valid_o;
	function automatic [31:0] fpnew_pkg_exp_bits;
		input reg [2:0] fmt;
		fpnew_pkg_exp_bits = fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32];
	endfunction
	localparam [31:0] EXP_BITS = fpnew_pkg_exp_bits(FpFormat);
	function automatic [31:0] fpnew_pkg_man_bits;
		input reg [2:0] fmt;
		fpnew_pkg_man_bits = fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32];
	endfunction
	localparam [31:0] MAN_BITS = fpnew_pkg_man_bits(FpFormat);
	function automatic [31:0] fpnew_pkg_bias;
		input reg [2:0] fmt;
		fpnew_pkg_bias = $unsigned((2 ** (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] - 1)) - 1);
	endfunction
	localparam [31:0] BIAS = fpnew_pkg_bias(FpFormat);
	localparam [31:0] PRECISION_BITS = MAN_BITS + 1;
	localparam [31:0] LOWER_SUM_WIDTH = (2 * PRECISION_BITS) + 3;
	localparam [31:0] LZC_RESULT_WIDTH = $clog2(LOWER_SUM_WIDTH);
	function automatic signed [31:0] fpnew_pkg_maximum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		fpnew_pkg_maximum = (a > b ? a : b);
	endfunction
	localparam [31:0] EXP_WIDTH = $unsigned(fpnew_pkg_maximum(EXP_BITS + 2, LZC_RESULT_WIDTH));
	localparam [31:0] SHIFT_AMOUNT_WIDTH = $clog2((3 * PRECISION_BITS) + 5);
	localparam NUM_INP_REGS = (PipeConfig == 2'd0 ? NumPipeRegs : (PipeConfig == 2'd3 ? (NumPipeRegs + 1) / 3 : 0));
	localparam NUM_MID_REGS = (PipeConfig == 2'd2 ? NumPipeRegs : (PipeConfig == 2'd3 ? (NumPipeRegs + 2) / 3 : 0));
	localparam NUM_OUT_REGS = (PipeConfig == 2'd1 ? NumPipeRegs : (PipeConfig == 2'd3 ? NumPipeRegs / 3 : 0));
	reg [((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) - (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0)) + 1) * WIDTH) + (((0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) * WIDTH) - 1) : ((((0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)) + 1) * WIDTH) + (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) * WIDTH) - 1)):((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) * WIDTH : (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) * WIDTH)] inp_pipe_operands_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0)] inp_pipe_is_boxed_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0)] inp_pipe_rnd_mode_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_OP_BITS) + ((NUM_INP_REGS * fpnew_pkg_OP_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_OP_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_OP_BITS : 0)] inp_pipe_op_q;
	reg [0:NUM_INP_REGS] inp_pipe_op_mod_q;
	reg [0:NUM_INP_REGS] inp_pipe_tag_q;
	reg [0:NUM_INP_REGS] inp_pipe_mask_q;
	reg [0:NUM_INP_REGS] inp_pipe_aux_q;
	reg [0:NUM_INP_REGS] inp_pipe_valid_q;
	wire [0:NUM_INP_REGS] inp_pipe_ready;
	wire [3 * WIDTH:1] sv2v_tmp_15914;
	assign sv2v_tmp_15914 = operands_i;
	always @(*) inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3 : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3) + 2) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3 : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)))+:WIDTH * 3] = sv2v_tmp_15914;
	wire [3:1] sv2v_tmp_3D994;
	assign sv2v_tmp_3D994 = is_boxed_i;
	always @(*) inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3+:3] = sv2v_tmp_3D994;
	wire [3:1] sv2v_tmp_85314;
	assign sv2v_tmp_85314 = rnd_mode_i;
	always @(*) inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3+:3] = sv2v_tmp_85314;
	wire [4:1] sv2v_tmp_D905E;
	assign sv2v_tmp_D905E = op_i;
	always @(*) inp_pipe_op_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] = sv2v_tmp_D905E;
	wire [1:1] sv2v_tmp_72E02;
	assign sv2v_tmp_72E02 = op_mod_i;
	always @(*) inp_pipe_op_mod_q[0] = sv2v_tmp_72E02;
	wire [1:1] sv2v_tmp_DE624;
	assign sv2v_tmp_DE624 = tag_i;
	always @(*) inp_pipe_tag_q[0] = sv2v_tmp_DE624;
	wire [1:1] sv2v_tmp_AE6A6;
	assign sv2v_tmp_AE6A6 = mask_i;
	always @(*) inp_pipe_mask_q[0] = sv2v_tmp_AE6A6;
	wire [1:1] sv2v_tmp_683C4;
	assign sv2v_tmp_683C4 = aux_i;
	always @(*) inp_pipe_aux_q[0] = sv2v_tmp_683C4;
	wire [1:1] sv2v_tmp_CFC25;
	assign sv2v_tmp_CFC25 = in_valid_i;
	always @(*) inp_pipe_valid_q[0] = sv2v_tmp_CFC25;
	assign in_ready_o = inp_pipe_ready[0];
	genvar _gv_i_13;
	function automatic [3:0] sv2v_cast_4CD2E;
		input reg [3:0] inp;
		sv2v_cast_4CD2E = inp;
	endfunction
	generate
		for (_gv_i_13 = 0; _gv_i_13 < NUM_INP_REGS; _gv_i_13 = _gv_i_13 + 1) begin : gen_input_pipeline
			localparam i = _gv_i_13;
			wire reg_ena;
			assign inp_pipe_ready[i] = inp_pipe_ready[i + 1] | ~inp_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_valid_q[i + 1] <= 1'b0;
				else
					inp_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (inp_pipe_ready[i] ? inp_pipe_valid_q[i] : inp_pipe_valid_q[i + 1]));
			assign reg_ena = (inp_pipe_ready[i] & inp_pipe_valid_q[i]) | reg_ena_i[i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3) + 2) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)))+:WIDTH * 3] <= 1'sb0;
				else
					inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3) + 2) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)))+:WIDTH * 3] <= (reg_ena ? inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3 : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3) + 2) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3 : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)))+:WIDTH * 3] : inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3) + 2) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)))+:WIDTH * 3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= 1'sb0;
				else
					inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= (reg_ena ? inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3+:3] : inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= 3'b000;
				else
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= (reg_ena ? inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3+:3] : inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= sv2v_cast_4CD2E(0);
				else
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= (reg_ena ? inp_pipe_op_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] : inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_op_mod_q[i + 1] <= 1'sb0;
				else
					inp_pipe_op_mod_q[i + 1] <= (reg_ena ? inp_pipe_op_mod_q[i] : inp_pipe_op_mod_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_tag_q[i + 1] <= 1'b0;
				else
					inp_pipe_tag_q[i + 1] <= (reg_ena ? inp_pipe_tag_q[i] : inp_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_mask_q[i + 1] <= 1'sb0;
				else
					inp_pipe_mask_q[i + 1] <= (reg_ena ? inp_pipe_mask_q[i] : inp_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_aux_q[i + 1] <= 1'b0;
				else
					inp_pipe_aux_q[i + 1] <= (reg_ena ? inp_pipe_aux_q[i] : inp_pipe_aux_q[i + 1]);
		end
	endgenerate
	wire [23:0] info_q;
	fpnew_classifier #(
		.FpFormat(FpFormat),
		.NumOperands(3)
	) i_class_inputs(
		.operands_i(inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3 : ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3) + 2) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3 : ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1)))+:WIDTH * 3]),
		.is_boxed_i(inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3]),
		.info_o(info_q)
	);
	reg [((1 + EXP_BITS) + MAN_BITS) - 1:0] operand_a;
	reg [((1 + EXP_BITS) + MAN_BITS) - 1:0] operand_b;
	reg [((1 + EXP_BITS) + MAN_BITS) - 1:0] operand_c;
	reg [7:0] info_a;
	reg [7:0] info_b;
	reg [7:0] info_c;
	localparam [0:0] fpnew_pkg_DONT_CARE = 1'b1;
	function automatic [EXP_BITS - 1:0] sv2v_cast_51E93;
		input reg [EXP_BITS - 1:0] inp;
		sv2v_cast_51E93 = inp;
	endfunction
	function automatic [MAN_BITS - 1:0] sv2v_cast_78D38;
		input reg [MAN_BITS - 1:0] inp;
		sv2v_cast_78D38 = inp;
	endfunction
	function automatic [EXP_BITS - 1:0] sv2v_cast_89227;
		input reg [EXP_BITS - 1:0] inp;
		sv2v_cast_89227 = inp;
	endfunction
	function automatic [MAN_BITS - 1:0] sv2v_cast_D5F4C;
		input reg [MAN_BITS - 1:0] inp;
		sv2v_cast_D5F4C = inp;
	endfunction
	always @(*) begin : op_select
		if (_sv2v_0)
			;
		operand_a = inp_pipe_operands_q[((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3 : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - (((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1))) * WIDTH+:WIDTH];
		operand_b = inp_pipe_operands_q[((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3) + 1 : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - ((((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1))) * WIDTH+:WIDTH];
		operand_c = inp_pipe_operands_q[((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) ? ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3) + 2 : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0) - ((((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3) + 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1))) * WIDTH+:WIDTH];
		info_a = info_q[0+:8];
		info_b = info_q[8+:8];
		info_c = info_q[16+:8];
		operand_c[1 + (EXP_BITS + (MAN_BITS - 1))] = operand_c[1 + (EXP_BITS + (MAN_BITS - 1))] ^ inp_pipe_op_mod_q[NUM_INP_REGS];
		(* full_case, parallel_case *)
		case (inp_pipe_op_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS])
			sv2v_cast_4CD2E(0):
				;
			sv2v_cast_4CD2E(1): operand_a[1 + (EXP_BITS + (MAN_BITS - 1))] = ~operand_a[1 + (EXP_BITS + (MAN_BITS - 1))];
			sv2v_cast_4CD2E(2), sv2v_cast_4CD2E(15): begin
				operand_a = {1'b0, sv2v_cast_51E93(BIAS), sv2v_cast_78D38(1'sb0)};
				info_a = 8'b10000001;
			end
			sv2v_cast_4CD2E(3): begin
				if (inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3] == 3'b010)
					operand_c = {1'b0, sv2v_cast_89227(1'sb0), sv2v_cast_78D38(1'sb0)};
				else
					operand_c = {1'b1, sv2v_cast_89227(1'sb0), sv2v_cast_78D38(1'sb0)};
				info_c = 8'b00100001;
			end
			default: begin
				operand_a = {fpnew_pkg_DONT_CARE, sv2v_cast_51E93(fpnew_pkg_DONT_CARE), sv2v_cast_D5F4C(fpnew_pkg_DONT_CARE)};
				operand_b = {fpnew_pkg_DONT_CARE, sv2v_cast_51E93(fpnew_pkg_DONT_CARE), sv2v_cast_D5F4C(fpnew_pkg_DONT_CARE)};
				operand_c = {fpnew_pkg_DONT_CARE, sv2v_cast_51E93(fpnew_pkg_DONT_CARE), sv2v_cast_D5F4C(fpnew_pkg_DONT_CARE)};
				info_a = {fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE};
				info_b = {fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE};
				info_c = {fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE};
			end
		endcase
	end
	wire any_operand_inf;
	wire any_operand_nan;
	wire signalling_nan;
	wire effective_subtraction;
	wire tentative_sign;
	assign any_operand_inf = |{info_a[4], info_b[4], info_c[4]};
	assign any_operand_nan = |{info_a[3], info_b[3], info_c[3]};
	assign signalling_nan = |{info_a[2], info_b[2], info_c[2]};
	assign effective_subtraction = (operand_a[1 + (EXP_BITS + (MAN_BITS - 1))] ^ operand_b[1 + (EXP_BITS + (MAN_BITS - 1))]) ^ operand_c[1 + (EXP_BITS + (MAN_BITS - 1))];
	assign tentative_sign = operand_a[1 + (EXP_BITS + (MAN_BITS - 1))] ^ operand_b[1 + (EXP_BITS + (MAN_BITS - 1))];
	reg [((1 + EXP_BITS) + MAN_BITS) - 1:0] special_result;
	reg [4:0] special_status;
	reg result_is_special;
	always @(*) begin : special_cases
		if (_sv2v_0)
			;
		special_result = {1'b0, sv2v_cast_89227(1'sb1), sv2v_cast_D5F4C(2 ** (MAN_BITS - 1))};
		special_status = 1'sb0;
		result_is_special = 1'b0;
		if ((info_a[4] && info_b[5]) || (info_a[5] && info_b[4])) begin
			result_is_special = 1'b1;
			special_status[4] = 1'b1;
		end
		else if (any_operand_nan) begin
			result_is_special = 1'b1;
			special_status[4] = signalling_nan;
		end
		else if (any_operand_inf) begin
			result_is_special = 1'b1;
			if (((info_a[4] || info_b[4]) && info_c[4]) && effective_subtraction)
				special_status[4] = 1'b1;
			else if (info_a[4] || info_b[4])
				special_result = {operand_a[1 + (EXP_BITS + (MAN_BITS - 1))] ^ operand_b[1 + (EXP_BITS + (MAN_BITS - 1))], sv2v_cast_89227(1'sb1), sv2v_cast_78D38(1'sb0)};
			else if (info_c[4])
				special_result = {operand_c[1 + (EXP_BITS + (MAN_BITS - 1))], sv2v_cast_89227(1'sb1), sv2v_cast_78D38(1'sb0)};
		end
	end
	wire signed [EXP_WIDTH - 1:0] exponent_a;
	wire signed [EXP_WIDTH - 1:0] exponent_b;
	wire signed [EXP_WIDTH - 1:0] exponent_c;
	wire signed [EXP_WIDTH - 1:0] exponent_addend;
	wire signed [EXP_WIDTH - 1:0] exponent_product;
	wire signed [EXP_WIDTH - 1:0] exponent_difference;
	wire signed [EXP_WIDTH - 1:0] tentative_exponent;
	assign exponent_a = $signed({1'b0, operand_a[EXP_BITS + (MAN_BITS - 1)-:((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1)]});
	assign exponent_b = $signed({1'b0, operand_b[EXP_BITS + (MAN_BITS - 1)-:((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1)]});
	assign exponent_c = $signed({1'b0, operand_c[EXP_BITS + (MAN_BITS - 1)-:((EXP_BITS + (MAN_BITS - 1)) >= (MAN_BITS + 0) ? ((EXP_BITS + (MAN_BITS - 1)) - (MAN_BITS + 0)) + 1 : ((MAN_BITS + 0) - (EXP_BITS + (MAN_BITS - 1))) + 1)]});
	assign exponent_addend = $signed(exponent_c + $signed({1'b0, ~info_c[7]}));
	assign exponent_product = (info_a[5] || info_b[5] ? 2 - $signed(BIAS) : $signed((((exponent_a + info_a[6]) + exponent_b) + info_b[6]) - $signed(BIAS)));
	assign exponent_difference = exponent_addend - exponent_product;
	assign tentative_exponent = (exponent_difference > 0 ? exponent_addend : exponent_product);
	reg [SHIFT_AMOUNT_WIDTH - 1:0] addend_shamt;
	always @(*) begin : addend_shift_amount
		if (_sv2v_0)
			;
		if (exponent_difference <= $signed((-2 * PRECISION_BITS) - 1))
			addend_shamt = (3 * PRECISION_BITS) + 4;
		else if (exponent_difference <= $signed(PRECISION_BITS + 2))
			addend_shamt = $unsigned(($signed(PRECISION_BITS) + 3) - exponent_difference);
		else
			addend_shamt = 0;
	end
	wire [PRECISION_BITS - 1:0] mantissa_a;
	wire [PRECISION_BITS - 1:0] mantissa_b;
	wire [PRECISION_BITS - 1:0] mantissa_c;
	wire [(2 * PRECISION_BITS) - 1:0] product;
	wire [(3 * PRECISION_BITS) + 3:0] product_shifted;
	assign mantissa_a = {info_a[7], operand_a[MAN_BITS - 1-:MAN_BITS]};
	assign mantissa_b = {info_b[7], operand_b[MAN_BITS - 1-:MAN_BITS]};
	assign mantissa_c = {info_c[7], operand_c[MAN_BITS - 1-:MAN_BITS]};
	assign product = mantissa_a * mantissa_b;
	assign product_shifted = product << 2;
	wire [(3 * PRECISION_BITS) + 3:0] addend_after_shift;
	wire [PRECISION_BITS - 1:0] addend_sticky_bits;
	wire sticky_before_add;
	wire [(3 * PRECISION_BITS) + 3:0] addend_shifted;
	wire inject_carry_in;
	assign {addend_after_shift, addend_sticky_bits} = (mantissa_c << ((3 * PRECISION_BITS) + 4)) >> addend_shamt;
	assign sticky_before_add = |addend_sticky_bits;
	assign addend_shifted = (effective_subtraction ? ~addend_after_shift : addend_after_shift);
	assign inject_carry_in = effective_subtraction & ~sticky_before_add;
	wire [(3 * PRECISION_BITS) + 4:0] sum_pos;
	wire [(3 * PRECISION_BITS) + 4:0] sum_neg;
	wire sum_carry;
	wire [(3 * PRECISION_BITS) + 3:0] sum;
	wire final_sign;
	assign sum_pos = (product_shifted + addend_shifted) + inject_carry_in;
	assign sum_carry = sum_pos[(3 * PRECISION_BITS) + 4];
	assign sum_neg = addend_after_shift - product_shifted;
	assign sum = (effective_subtraction && ~sum_carry ? sum_neg : sum_pos);
	assign final_sign = (effective_subtraction && (sum_carry == tentative_sign) ? 1'b1 : (effective_subtraction ? 1'b0 : tentative_sign));
	wire effective_subtraction_q;
	wire signed [EXP_WIDTH - 1:0] exponent_product_q;
	wire signed [EXP_WIDTH - 1:0] exponent_difference_q;
	wire signed [EXP_WIDTH - 1:0] tentative_exponent_q;
	wire [SHIFT_AMOUNT_WIDTH - 1:0] addend_shamt_q;
	wire sticky_before_add_q;
	wire [(3 * PRECISION_BITS) + 3:0] sum_q;
	wire final_sign_q;
	wire [2:0] rnd_mode_q;
	wire result_is_special_q;
	wire [((1 + EXP_BITS) + MAN_BITS) - 1:0] special_result_q;
	wire [4:0] special_status_q;
	reg [0:NUM_MID_REGS] mid_pipe_eff_sub_q;
	reg signed [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * EXP_WIDTH) + ((NUM_MID_REGS * EXP_WIDTH) - 1) : ((NUM_MID_REGS + 1) * EXP_WIDTH) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * EXP_WIDTH : 0)] mid_pipe_exp_prod_q;
	reg signed [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * EXP_WIDTH) + ((NUM_MID_REGS * EXP_WIDTH) - 1) : ((NUM_MID_REGS + 1) * EXP_WIDTH) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * EXP_WIDTH : 0)] mid_pipe_exp_diff_q;
	reg signed [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * EXP_WIDTH) + ((NUM_MID_REGS * EXP_WIDTH) - 1) : ((NUM_MID_REGS + 1) * EXP_WIDTH) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * EXP_WIDTH : 0)] mid_pipe_tent_exp_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * SHIFT_AMOUNT_WIDTH) + ((NUM_MID_REGS * SHIFT_AMOUNT_WIDTH) - 1) : ((NUM_MID_REGS + 1) * SHIFT_AMOUNT_WIDTH) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * SHIFT_AMOUNT_WIDTH : 0)] mid_pipe_add_shamt_q;
	reg [0:NUM_MID_REGS] mid_pipe_sticky_q;
	reg [(0 >= NUM_MID_REGS ? (((3 * PRECISION_BITS) + 3) >= 0 ? ((1 - NUM_MID_REGS) * ((3 * PRECISION_BITS) + 4)) + ((NUM_MID_REGS * ((3 * PRECISION_BITS) + 4)) - 1) : ((1 - NUM_MID_REGS) * (1 - ((3 * PRECISION_BITS) + 3))) + ((((3 * PRECISION_BITS) + 3) + (NUM_MID_REGS * (1 - ((3 * PRECISION_BITS) + 3)))) - 1)) : (((3 * PRECISION_BITS) + 3) >= 0 ? ((NUM_MID_REGS + 1) * ((3 * PRECISION_BITS) + 4)) - 1 : ((NUM_MID_REGS + 1) * (1 - ((3 * PRECISION_BITS) + 3))) + ((3 * PRECISION_BITS) + 2))):(0 >= NUM_MID_REGS ? (((3 * PRECISION_BITS) + 3) >= 0 ? NUM_MID_REGS * ((3 * PRECISION_BITS) + 4) : ((3 * PRECISION_BITS) + 3) + (NUM_MID_REGS * (1 - ((3 * PRECISION_BITS) + 3)))) : (((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3))] mid_pipe_sum_q;
	reg [0:NUM_MID_REGS] mid_pipe_final_sign_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * 3) + ((NUM_MID_REGS * 3) - 1) : ((NUM_MID_REGS + 1) * 3) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * 3 : 0)] mid_pipe_rnd_mode_q;
	reg [0:NUM_MID_REGS] mid_pipe_res_is_spec_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * ((1 + EXP_BITS) + MAN_BITS)) + ((NUM_MID_REGS * ((1 + EXP_BITS) + MAN_BITS)) - 1) : ((NUM_MID_REGS + 1) * ((1 + EXP_BITS) + MAN_BITS)) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * ((1 + EXP_BITS) + MAN_BITS) : 0)] mid_pipe_spec_res_q;
	reg [(0 >= NUM_MID_REGS ? ((1 - NUM_MID_REGS) * 5) + ((NUM_MID_REGS * 5) - 1) : ((NUM_MID_REGS + 1) * 5) - 1):(0 >= NUM_MID_REGS ? NUM_MID_REGS * 5 : 0)] mid_pipe_spec_stat_q;
	reg [0:NUM_MID_REGS] mid_pipe_tag_q;
	reg [0:NUM_MID_REGS] mid_pipe_mask_q;
	reg [0:NUM_MID_REGS] mid_pipe_aux_q;
	reg [0:NUM_MID_REGS] mid_pipe_valid_q;
	wire [0:NUM_MID_REGS] mid_pipe_ready;
	wire [1:1] sv2v_tmp_301F1;
	assign sv2v_tmp_301F1 = effective_subtraction;
	always @(*) mid_pipe_eff_sub_q[0] = sv2v_tmp_301F1;
	wire [EXP_WIDTH * 1:1] sv2v_tmp_27C8D;
	assign sv2v_tmp_27C8D = exponent_product;
	always @(*) mid_pipe_exp_prod_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * EXP_WIDTH+:EXP_WIDTH] = sv2v_tmp_27C8D;
	wire [EXP_WIDTH * 1:1] sv2v_tmp_DEAE0;
	assign sv2v_tmp_DEAE0 = exponent_difference;
	always @(*) mid_pipe_exp_diff_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * EXP_WIDTH+:EXP_WIDTH] = sv2v_tmp_DEAE0;
	wire [EXP_WIDTH * 1:1] sv2v_tmp_530A2;
	assign sv2v_tmp_530A2 = tentative_exponent;
	always @(*) mid_pipe_tent_exp_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * EXP_WIDTH+:EXP_WIDTH] = sv2v_tmp_530A2;
	wire [SHIFT_AMOUNT_WIDTH * 1:1] sv2v_tmp_12F7F;
	assign sv2v_tmp_12F7F = addend_shamt;
	always @(*) mid_pipe_add_shamt_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * SHIFT_AMOUNT_WIDTH+:SHIFT_AMOUNT_WIDTH] = sv2v_tmp_12F7F;
	wire [1:1] sv2v_tmp_6A24C;
	assign sv2v_tmp_6A24C = sticky_before_add;
	always @(*) mid_pipe_sticky_q[0] = sv2v_tmp_6A24C;
	wire [(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)) * 1:1] sv2v_tmp_A48E2;
	assign sv2v_tmp_A48E2 = sum;
	always @(*) mid_pipe_sum_q[(((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3) + ((0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * (((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)))+:(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3))] = sv2v_tmp_A48E2;
	wire [1:1] sv2v_tmp_9C379;
	assign sv2v_tmp_9C379 = final_sign;
	always @(*) mid_pipe_final_sign_q[0] = sv2v_tmp_9C379;
	wire [3:1] sv2v_tmp_C990F;
	assign sv2v_tmp_C990F = inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3];
	always @(*) mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * 3+:3] = sv2v_tmp_C990F;
	wire [1:1] sv2v_tmp_08378;
	assign sv2v_tmp_08378 = result_is_special;
	always @(*) mid_pipe_res_is_spec_q[0] = sv2v_tmp_08378;
	wire [((1 + EXP_BITS) + MAN_BITS) * 1:1] sv2v_tmp_8913F;
	assign sv2v_tmp_8913F = special_result;
	always @(*) mid_pipe_spec_res_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS] = sv2v_tmp_8913F;
	wire [5:1] sv2v_tmp_9D338;
	assign sv2v_tmp_9D338 = special_status;
	always @(*) mid_pipe_spec_stat_q[(0 >= NUM_MID_REGS ? 0 : NUM_MID_REGS) * 5+:5] = sv2v_tmp_9D338;
	wire [1:1] sv2v_tmp_7259D;
	assign sv2v_tmp_7259D = inp_pipe_tag_q[NUM_INP_REGS];
	always @(*) mid_pipe_tag_q[0] = sv2v_tmp_7259D;
	wire [1:1] sv2v_tmp_FAFEF;
	assign sv2v_tmp_FAFEF = inp_pipe_mask_q[NUM_INP_REGS];
	always @(*) mid_pipe_mask_q[0] = sv2v_tmp_FAFEF;
	wire [1:1] sv2v_tmp_8CE3D;
	assign sv2v_tmp_8CE3D = inp_pipe_aux_q[NUM_INP_REGS];
	always @(*) mid_pipe_aux_q[0] = sv2v_tmp_8CE3D;
	wire [1:1] sv2v_tmp_C7159;
	assign sv2v_tmp_C7159 = inp_pipe_valid_q[NUM_INP_REGS];
	always @(*) mid_pipe_valid_q[0] = sv2v_tmp_C7159;
	assign inp_pipe_ready[NUM_INP_REGS] = mid_pipe_ready[0];
	genvar _gv_i_14;
	generate
		for (_gv_i_14 = 0; _gv_i_14 < NUM_MID_REGS; _gv_i_14 = _gv_i_14 + 1) begin : gen_inside_pipeline
			localparam i = _gv_i_14;
			wire reg_ena;
			assign mid_pipe_ready[i] = mid_pipe_ready[i + 1] | ~mid_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_valid_q[i + 1] <= 1'b0;
				else
					mid_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (mid_pipe_ready[i] ? mid_pipe_valid_q[i] : mid_pipe_valid_q[i + 1]));
			assign reg_ena = (mid_pipe_ready[i] & mid_pipe_valid_q[i]) | reg_ena_i[NUM_INP_REGS + i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_eff_sub_q[i + 1] <= 1'sb0;
				else
					mid_pipe_eff_sub_q[i + 1] <= (reg_ena ? mid_pipe_eff_sub_q[i] : mid_pipe_eff_sub_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_exp_prod_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH] <= 1'sb0;
				else
					mid_pipe_exp_prod_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH] <= (reg_ena ? mid_pipe_exp_prod_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * EXP_WIDTH+:EXP_WIDTH] : mid_pipe_exp_prod_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_exp_diff_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH] <= 1'sb0;
				else
					mid_pipe_exp_diff_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH] <= (reg_ena ? mid_pipe_exp_diff_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * EXP_WIDTH+:EXP_WIDTH] : mid_pipe_exp_diff_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_tent_exp_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH] <= 1'sb0;
				else
					mid_pipe_tent_exp_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH] <= (reg_ena ? mid_pipe_tent_exp_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * EXP_WIDTH+:EXP_WIDTH] : mid_pipe_tent_exp_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * EXP_WIDTH+:EXP_WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_add_shamt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * SHIFT_AMOUNT_WIDTH+:SHIFT_AMOUNT_WIDTH] <= 1'sb0;
				else
					mid_pipe_add_shamt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * SHIFT_AMOUNT_WIDTH+:SHIFT_AMOUNT_WIDTH] <= (reg_ena ? mid_pipe_add_shamt_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * SHIFT_AMOUNT_WIDTH+:SHIFT_AMOUNT_WIDTH] : mid_pipe_add_shamt_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * SHIFT_AMOUNT_WIDTH+:SHIFT_AMOUNT_WIDTH]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_sticky_q[i + 1] <= 1'sb0;
				else
					mid_pipe_sticky_q[i + 1] <= (reg_ena ? mid_pipe_sticky_q[i] : mid_pipe_sticky_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_sum_q[(((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3) + ((0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * (((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)))+:(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3))] <= 1'sb0;
				else
					mid_pipe_sum_q[(((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3) + ((0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * (((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)))+:(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3))] <= (reg_ena ? mid_pipe_sum_q[(((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3) + ((0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * (((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)))+:(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3))] : mid_pipe_sum_q[(((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3) + ((0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * (((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)))+:(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3))]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_final_sign_q[i + 1] <= 1'sb0;
				else
					mid_pipe_final_sign_q[i + 1] <= (reg_ena ? mid_pipe_final_sign_q[i] : mid_pipe_final_sign_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 3+:3] <= 3'b000;
				else
					mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 3+:3] <= (reg_ena ? mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * 3+:3] : mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 3+:3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_res_is_spec_q[i + 1] <= 1'sb0;
				else
					mid_pipe_res_is_spec_q[i + 1] <= (reg_ena ? mid_pipe_res_is_spec_q[i] : mid_pipe_res_is_spec_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_spec_res_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS] <= 1'sb0;
				else
					mid_pipe_spec_res_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS] <= (reg_ena ? mid_pipe_spec_res_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS] : mid_pipe_spec_res_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_spec_stat_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 5+:5] <= 1'sb0;
				else
					mid_pipe_spec_stat_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 5+:5] <= (reg_ena ? mid_pipe_spec_stat_q[(0 >= NUM_MID_REGS ? i : NUM_MID_REGS - i) * 5+:5] : mid_pipe_spec_stat_q[(0 >= NUM_MID_REGS ? i + 1 : NUM_MID_REGS - (i + 1)) * 5+:5]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_tag_q[i + 1] <= 1'b0;
				else
					mid_pipe_tag_q[i + 1] <= (reg_ena ? mid_pipe_tag_q[i] : mid_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_mask_q[i + 1] <= 1'sb0;
				else
					mid_pipe_mask_q[i + 1] <= (reg_ena ? mid_pipe_mask_q[i] : mid_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					mid_pipe_aux_q[i + 1] <= 1'b0;
				else
					mid_pipe_aux_q[i + 1] <= (reg_ena ? mid_pipe_aux_q[i] : mid_pipe_aux_q[i + 1]);
		end
	endgenerate
	assign effective_subtraction_q = mid_pipe_eff_sub_q[NUM_MID_REGS];
	assign exponent_product_q = mid_pipe_exp_prod_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * EXP_WIDTH+:EXP_WIDTH];
	assign exponent_difference_q = mid_pipe_exp_diff_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * EXP_WIDTH+:EXP_WIDTH];
	assign tentative_exponent_q = mid_pipe_tent_exp_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * EXP_WIDTH+:EXP_WIDTH];
	assign addend_shamt_q = mid_pipe_add_shamt_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * SHIFT_AMOUNT_WIDTH+:SHIFT_AMOUNT_WIDTH];
	assign sticky_before_add_q = mid_pipe_sticky_q[NUM_MID_REGS];
	assign sum_q = mid_pipe_sum_q[(((3 * PRECISION_BITS) + 3) >= 0 ? 0 : (3 * PRECISION_BITS) + 3) + ((0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * (((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3)))+:(((3 * PRECISION_BITS) + 3) >= 0 ? (3 * PRECISION_BITS) + 4 : 1 - ((3 * PRECISION_BITS) + 3))];
	assign final_sign_q = mid_pipe_final_sign_q[NUM_MID_REGS];
	assign rnd_mode_q = mid_pipe_rnd_mode_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * 3+:3];
	assign result_is_special_q = mid_pipe_res_is_spec_q[NUM_MID_REGS];
	assign special_result_q = mid_pipe_spec_res_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS];
	assign special_status_q = mid_pipe_spec_stat_q[(0 >= NUM_MID_REGS ? NUM_MID_REGS : NUM_MID_REGS - NUM_MID_REGS) * 5+:5];
	wire [LOWER_SUM_WIDTH - 1:0] sum_lower;
	wire [LZC_RESULT_WIDTH - 1:0] leading_zero_count;
	wire signed [LZC_RESULT_WIDTH:0] leading_zero_count_sgn;
	wire lzc_zeroes;
	reg [SHIFT_AMOUNT_WIDTH - 1:0] norm_shamt;
	reg signed [EXP_WIDTH - 1:0] normalized_exponent;
	wire [(3 * PRECISION_BITS) + 4:0] sum_shifted;
	reg [PRECISION_BITS:0] final_mantissa;
	reg [(2 * PRECISION_BITS) + 2:0] sum_sticky_bits;
	wire sticky_after_norm;
	reg signed [EXP_WIDTH - 1:0] final_exponent;
	assign sum_lower = sum_q[LOWER_SUM_WIDTH - 1:0];
	lzc #(
		.WIDTH(LOWER_SUM_WIDTH),
		.MODE(1)
	) i_lzc(
		.in_i(sum_lower),
		.cnt_o(leading_zero_count),
		.empty_o(lzc_zeroes)
	);
	assign leading_zero_count_sgn = $signed({1'b0, leading_zero_count});
	always @(*) begin : norm_shift_amount
		if (_sv2v_0)
			;
		if ((exponent_difference_q <= 0) || (effective_subtraction_q && (exponent_difference_q <= 2))) begin
			if ((((exponent_product_q - leading_zero_count_sgn) + 1) >= 0) && !lzc_zeroes) begin
				norm_shamt = (PRECISION_BITS + 2) + leading_zero_count;
				normalized_exponent = (exponent_product_q - leading_zero_count_sgn) + 1;
			end
			else begin
				norm_shamt = $unsigned(($signed(PRECISION_BITS) + 2) + exponent_product_q);
				normalized_exponent = 0;
			end
		end
		else begin
			norm_shamt = addend_shamt_q;
			normalized_exponent = tentative_exponent_q;
		end
	end
	assign sum_shifted = sum_q << norm_shamt;
	always @(*) begin : small_norm
		if (_sv2v_0)
			;
		{final_mantissa, sum_sticky_bits} = sum_shifted;
		final_exponent = normalized_exponent;
		if (sum_shifted[(3 * PRECISION_BITS) + 4]) begin
			{final_mantissa, sum_sticky_bits} = sum_shifted >> 1;
			final_exponent = normalized_exponent + 1;
		end
		else if (sum_shifted[(3 * PRECISION_BITS) + 3])
			;
		else if (normalized_exponent > 1) begin
			{final_mantissa, sum_sticky_bits} = sum_shifted << 1;
			final_exponent = normalized_exponent - 1;
		end
		else
			final_exponent = 1'sb0;
	end
	assign sticky_after_norm = |{sum_sticky_bits} | sticky_before_add_q;
	wire pre_round_sign;
	wire [EXP_BITS - 1:0] pre_round_exponent;
	wire [MAN_BITS - 1:0] pre_round_mantissa;
	wire [(EXP_BITS + MAN_BITS) - 1:0] pre_round_abs;
	wire [1:0] round_sticky_bits;
	wire of_before_round;
	wire of_after_round;
	wire uf_before_round;
	wire uf_after_round;
	wire result_zero;
	wire rounded_sign;
	wire [(EXP_BITS + MAN_BITS) - 1:0] rounded_abs;
	assign of_before_round = final_exponent >= ((2 ** EXP_BITS) - 1);
	assign uf_before_round = final_exponent == 0;
	assign pre_round_sign = final_sign_q;
	assign pre_round_exponent = (of_before_round ? (2 ** EXP_BITS) - 2 : $unsigned(final_exponent[EXP_BITS - 1:0]));
	assign pre_round_mantissa = (of_before_round ? {MAN_BITS {1'sb1}} : final_mantissa[MAN_BITS:1]);
	assign pre_round_abs = {pre_round_exponent, pre_round_mantissa};
	assign round_sticky_bits = (of_before_round ? 2'b11 : {final_mantissa[0], sticky_after_norm});
	fpnew_rounding #(.AbsWidth(EXP_BITS + MAN_BITS)) i_fpnew_rounding(
		.abs_value_i(pre_round_abs),
		.sign_i(pre_round_sign),
		.round_sticky_bits_i(round_sticky_bits),
		.rnd_mode_i(rnd_mode_q),
		.effective_subtraction_i(effective_subtraction_q),
		.abs_rounded_o(rounded_abs),
		.sign_o(rounded_sign),
		.exact_zero_o(result_zero)
	);
	assign uf_after_round = (rounded_abs[(EXP_BITS + MAN_BITS) - 1:MAN_BITS] == {(((EXP_BITS + MAN_BITS) - 1) >= MAN_BITS ? (((EXP_BITS + MAN_BITS) - 1) - MAN_BITS) + 1 : (MAN_BITS - ((EXP_BITS + MAN_BITS) - 1)) + 1) * 1 {1'sb0}}) || (((pre_round_abs[(EXP_BITS + MAN_BITS) - 1:MAN_BITS] == {(((EXP_BITS + MAN_BITS) - 1) >= MAN_BITS ? (((EXP_BITS + MAN_BITS) - 1) - MAN_BITS) + 1 : (MAN_BITS - ((EXP_BITS + MAN_BITS) - 1)) + 1) * 1 {1'sb0}}) && (rounded_abs[(EXP_BITS + MAN_BITS) - 1:MAN_BITS] == 1)) && ((round_sticky_bits != 2'b11) || (!sum_sticky_bits[(MAN_BITS * 2) + 4] && ((rnd_mode_q == 3'b000) || (rnd_mode_q == 3'b100)))));
	assign of_after_round = rounded_abs[(EXP_BITS + MAN_BITS) - 1:MAN_BITS] == {(((EXP_BITS + MAN_BITS) - 1) >= MAN_BITS ? (((EXP_BITS + MAN_BITS) - 1) - MAN_BITS) + 1 : (MAN_BITS - ((EXP_BITS + MAN_BITS) - 1)) + 1) * 1 {1'sb1}};
	wire [WIDTH - 1:0] regular_result;
	wire [4:0] regular_status;
	assign regular_result = {rounded_sign, rounded_abs};
	assign regular_status[4] = 1'b0;
	assign regular_status[3] = 1'b0;
	assign regular_status[2] = of_before_round | of_after_round;
	assign regular_status[1] = uf_after_round & regular_status[0];
	assign regular_status[0] = (|round_sticky_bits | of_before_round) | of_after_round;
	wire [((1 + EXP_BITS) + MAN_BITS) - 1:0] result_d;
	wire [4:0] status_d;
	assign result_d = (result_is_special_q ? special_result_q : regular_result);
	assign status_d = (result_is_special_q ? special_status_q : regular_status);
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * ((1 + EXP_BITS) + MAN_BITS)) + ((NUM_OUT_REGS * ((1 + EXP_BITS) + MAN_BITS)) - 1) : ((NUM_OUT_REGS + 1) * ((1 + EXP_BITS) + MAN_BITS)) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * ((1 + EXP_BITS) + MAN_BITS) : 0)] out_pipe_result_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * 5) + ((NUM_OUT_REGS * 5) - 1) : ((NUM_OUT_REGS + 1) * 5) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * 5 : 0)] out_pipe_status_q;
	reg [0:NUM_OUT_REGS] out_pipe_tag_q;
	reg [0:NUM_OUT_REGS] out_pipe_mask_q;
	reg [0:NUM_OUT_REGS] out_pipe_aux_q;
	reg [0:NUM_OUT_REGS] out_pipe_valid_q;
	wire [0:NUM_OUT_REGS] out_pipe_ready;
	wire [((1 + EXP_BITS) + MAN_BITS) * 1:1] sv2v_tmp_4232B;
	assign sv2v_tmp_4232B = result_d;
	always @(*) out_pipe_result_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS] = sv2v_tmp_4232B;
	wire [5:1] sv2v_tmp_07934;
	assign sv2v_tmp_07934 = status_d;
	always @(*) out_pipe_status_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * 5+:5] = sv2v_tmp_07934;
	wire [1:1] sv2v_tmp_1CCC3;
	assign sv2v_tmp_1CCC3 = mid_pipe_tag_q[NUM_MID_REGS];
	always @(*) out_pipe_tag_q[0] = sv2v_tmp_1CCC3;
	wire [1:1] sv2v_tmp_D6E81;
	assign sv2v_tmp_D6E81 = mid_pipe_mask_q[NUM_MID_REGS];
	always @(*) out_pipe_mask_q[0] = sv2v_tmp_D6E81;
	wire [1:1] sv2v_tmp_F4A83;
	assign sv2v_tmp_F4A83 = mid_pipe_aux_q[NUM_MID_REGS];
	always @(*) out_pipe_aux_q[0] = sv2v_tmp_F4A83;
	wire [1:1] sv2v_tmp_E45E7;
	assign sv2v_tmp_E45E7 = mid_pipe_valid_q[NUM_MID_REGS];
	always @(*) out_pipe_valid_q[0] = sv2v_tmp_E45E7;
	assign mid_pipe_ready[NUM_MID_REGS] = out_pipe_ready[0];
	genvar _gv_i_15;
	generate
		for (_gv_i_15 = 0; _gv_i_15 < NUM_OUT_REGS; _gv_i_15 = _gv_i_15 + 1) begin : gen_output_pipeline
			localparam i = _gv_i_15;
			wire reg_ena;
			assign out_pipe_ready[i] = out_pipe_ready[i + 1] | ~out_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_valid_q[i + 1] <= 1'b0;
				else
					out_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (out_pipe_ready[i] ? out_pipe_valid_q[i] : out_pipe_valid_q[i + 1]));
			assign reg_ena = (out_pipe_ready[i] & out_pipe_valid_q[i]) | reg_ena_i[(NUM_INP_REGS + NUM_MID_REGS) + i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS] <= 1'sb0;
				else
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS] <= (reg_ena ? out_pipe_result_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS] : out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= 1'sb0;
				else
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= (reg_ena ? out_pipe_status_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * 5+:5] : out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_tag_q[i + 1] <= 1'b0;
				else
					out_pipe_tag_q[i + 1] <= (reg_ena ? out_pipe_tag_q[i] : out_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_mask_q[i + 1] <= 1'sb0;
				else
					out_pipe_mask_q[i + 1] <= (reg_ena ? out_pipe_mask_q[i] : out_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_aux_q[i + 1] <= 1'b0;
				else
					out_pipe_aux_q[i + 1] <= (reg_ena ? out_pipe_aux_q[i] : out_pipe_aux_q[i + 1]);
		end
	endgenerate
	assign out_pipe_ready[NUM_OUT_REGS] = out_ready_i;
	assign result_o = out_pipe_result_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS];
	assign status_o = out_pipe_status_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * 5+:5];
	assign extension_bit_o = 1'b1;
	assign tag_o = out_pipe_tag_q[NUM_OUT_REGS];
	assign mask_o = out_pipe_mask_q[NUM_OUT_REGS];
	assign aux_o = out_pipe_aux_q[NUM_OUT_REGS];
	assign out_valid_o = out_pipe_valid_q[NUM_OUT_REGS];
	assign busy_o = |{inp_pipe_valid_q, mid_pipe_valid_q, out_pipe_valid_q};
	generate
		if (NUM_OUT_REGS > 0) begin : genblk4
			assign early_out_valid_o = |{out_pipe_valid_q[NUM_OUT_REGS] & ~out_pipe_ready[NUM_OUT_REGS], out_pipe_valid_q[NUM_OUT_REGS - 1]};
		end
		else if (NUM_MID_REGS > 0) begin : genblk4
			assign early_out_valid_o = |{mid_pipe_valid_q[NUM_MID_REGS] & ~mid_pipe_ready[NUM_OUT_REGS], mid_pipe_valid_q[NUM_MID_REGS - 1]};
		end
		else if (NUM_INP_REGS > 0) begin : genblk4
			assign early_out_valid_o = |{inp_pipe_valid_q[NUM_INP_REGS] & ~inp_pipe_ready[NUM_INP_REGS], inp_pipe_valid_q[NUM_INP_REGS - 1]};
		end
		else begin : genblk4
			assign early_out_valid_o = 1'b0;
		end
	endgenerate
	initial _sv2v_0 = 0;
endmodule
module fpnew_noncomp_DE16F (
	clk_i,
	rst_ni,
	operands_i,
	is_boxed_i,
	rnd_mode_i,
	op_i,
	op_mod_i,
	tag_i,
	mask_i,
	aux_i,
	in_valid_i,
	in_ready_o,
	flush_i,
	result_o,
	status_o,
	extension_bit_o,
	class_mask_o,
	is_class_o,
	tag_o,
	mask_o,
	aux_o,
	out_valid_o,
	out_ready_i,
	busy_o,
	reg_ena_i,
	early_out_valid_o
);
	reg _sv2v_0;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	localparam [31:0] fpnew_pkg_FP_FORMAT_BITS = 3;
	function automatic [2:0] sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_cast_5D882 = inp;
	endfunction
	parameter [2:0] FpFormat = sv2v_cast_5D882(0);
	parameter [31:0] NumPipeRegs = 0;
	parameter [1:0] PipeConfig = 2'd0;
	localparam [319:0] fpnew_pkg_FP_ENCODINGS = 320'h8000000170000000b00000034000000050000000a00000005000000020000000800000007;
	function automatic [31:0] fpnew_pkg_fp_width;
		input reg [2:0] fmt;
		fpnew_pkg_fp_width = (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] + fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32]) + 1;
	endfunction
	localparam [31:0] WIDTH = fpnew_pkg_fp_width(FpFormat);
	localparam [31:0] ExtRegEnaWidth = (NumPipeRegs == 0 ? 1 : NumPipeRegs);
	input wire clk_i;
	input wire rst_ni;
	input wire [(2 * WIDTH) - 1:0] operands_i;
	input wire [1:0] is_boxed_i;
	input wire [2:0] rnd_mode_i;
	localparam [31:0] fpnew_pkg_OP_BITS = 4;
	input wire [3:0] op_i;
	input wire op_mod_i;
	input wire tag_i;
	input wire mask_i;
	input wire aux_i;
	input wire in_valid_i;
	output wire in_ready_o;
	input wire flush_i;
	output wire [WIDTH - 1:0] result_o;
	output wire [4:0] status_o;
	output wire extension_bit_o;
	output wire [9:0] class_mask_o;
	output wire is_class_o;
	output wire tag_o;
	output wire mask_o;
	output wire aux_o;
	output wire out_valid_o;
	input wire out_ready_i;
	output wire busy_o;
	input wire [ExtRegEnaWidth - 1:0] reg_ena_i;
	output wire early_out_valid_o;
	function automatic [31:0] fpnew_pkg_exp_bits;
		input reg [2:0] fmt;
		fpnew_pkg_exp_bits = fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32];
	endfunction
	localparam [31:0] EXP_BITS = fpnew_pkg_exp_bits(FpFormat);
	function automatic [31:0] fpnew_pkg_man_bits;
		input reg [2:0] fmt;
		fpnew_pkg_man_bits = fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32];
	endfunction
	localparam [31:0] MAN_BITS = fpnew_pkg_man_bits(FpFormat);
	localparam NUM_INP_REGS = ((PipeConfig == 2'd0) || (PipeConfig == 2'd2) ? NumPipeRegs : (PipeConfig == 2'd3 ? (NumPipeRegs + 1) / 2 : 0));
	localparam NUM_OUT_REGS = (PipeConfig == 2'd1 ? NumPipeRegs : (PipeConfig == 2'd3 ? NumPipeRegs / 2 : 0));
	reg [((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) - (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0)) + 1) * WIDTH) + (((0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) * WIDTH) - 1) : ((((0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)) + 1) * WIDTH) + (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) * WIDTH) - 1)):((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) * WIDTH : (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) * WIDTH)] inp_pipe_operands_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0)] inp_pipe_is_boxed_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 3) + ((NUM_INP_REGS * 3) - 1) : ((NUM_INP_REGS + 1) * 3) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * 3 : 0)] inp_pipe_rnd_mode_q;
	reg [(0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * fpnew_pkg_OP_BITS) + ((NUM_INP_REGS * fpnew_pkg_OP_BITS) - 1) : ((NUM_INP_REGS + 1) * fpnew_pkg_OP_BITS) - 1):(0 >= NUM_INP_REGS ? NUM_INP_REGS * fpnew_pkg_OP_BITS : 0)] inp_pipe_op_q;
	reg [0:NUM_INP_REGS] inp_pipe_op_mod_q;
	reg [0:NUM_INP_REGS] inp_pipe_tag_q;
	reg [0:NUM_INP_REGS] inp_pipe_mask_q;
	reg [0:NUM_INP_REGS] inp_pipe_aux_q;
	reg [0:NUM_INP_REGS] inp_pipe_valid_q;
	wire [0:NUM_INP_REGS] inp_pipe_ready;
	wire [2 * WIDTH:1] sv2v_tmp_E768C;
	assign sv2v_tmp_E768C = operands_i;
	always @(*) inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2] = sv2v_tmp_E768C;
	wire [2:1] sv2v_tmp_9866C;
	assign sv2v_tmp_9866C = is_boxed_i;
	always @(*) inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 2+:2] = sv2v_tmp_9866C;
	wire [3:1] sv2v_tmp_B26FC;
	assign sv2v_tmp_B26FC = rnd_mode_i;
	always @(*) inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * 3+:3] = sv2v_tmp_B26FC;
	wire [4:1] sv2v_tmp_6E66E;
	assign sv2v_tmp_6E66E = op_i;
	always @(*) inp_pipe_op_q[(0 >= NUM_INP_REGS ? 0 : NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] = sv2v_tmp_6E66E;
	wire [1:1] sv2v_tmp_72E02;
	assign sv2v_tmp_72E02 = op_mod_i;
	always @(*) inp_pipe_op_mod_q[0] = sv2v_tmp_72E02;
	wire [1:1] sv2v_tmp_DE624;
	assign sv2v_tmp_DE624 = tag_i;
	always @(*) inp_pipe_tag_q[0] = sv2v_tmp_DE624;
	wire [1:1] sv2v_tmp_AE6A6;
	assign sv2v_tmp_AE6A6 = mask_i;
	always @(*) inp_pipe_mask_q[0] = sv2v_tmp_AE6A6;
	wire [1:1] sv2v_tmp_683C4;
	assign sv2v_tmp_683C4 = aux_i;
	always @(*) inp_pipe_aux_q[0] = sv2v_tmp_683C4;
	wire [1:1] sv2v_tmp_CFC25;
	assign sv2v_tmp_CFC25 = in_valid_i;
	always @(*) inp_pipe_valid_q[0] = sv2v_tmp_CFC25;
	assign in_ready_o = inp_pipe_ready[0];
	genvar _gv_i_16;
	function automatic [3:0] sv2v_cast_4CD2E;
		input reg [3:0] inp;
		sv2v_cast_4CD2E = inp;
	endfunction
	generate
		for (_gv_i_16 = 0; _gv_i_16 < NUM_INP_REGS; _gv_i_16 = _gv_i_16 + 1) begin : gen_input_pipeline
			localparam i = _gv_i_16;
			wire reg_ena;
			assign inp_pipe_ready[i] = inp_pipe_ready[i + 1] | ~inp_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_valid_q[i + 1] <= 1'b0;
				else
					inp_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (inp_pipe_ready[i] ? inp_pipe_valid_q[i] : inp_pipe_valid_q[i + 1]));
			assign reg_ena = (inp_pipe_ready[i] & inp_pipe_valid_q[i]) | reg_ena_i[i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2] <= 1'sb0;
				else
					inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2] <= (reg_ena ? inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2 : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2 : ((0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2] : inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2 : ((0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2+:2] <= 1'sb0;
				else
					inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2+:2] <= (reg_ena ? inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 2+:2] : inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 2+:2]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= 3'b000;
				else
					inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3] <= (reg_ena ? inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * 3+:3] : inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * 3+:3]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= sv2v_cast_4CD2E(0);
				else
					inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] <= (reg_ena ? inp_pipe_op_q[(0 >= NUM_INP_REGS ? i : NUM_INP_REGS - i) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] : inp_pipe_op_q[(0 >= NUM_INP_REGS ? i + 1 : NUM_INP_REGS - (i + 1)) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_op_mod_q[i + 1] <= 1'sb0;
				else
					inp_pipe_op_mod_q[i + 1] <= (reg_ena ? inp_pipe_op_mod_q[i] : inp_pipe_op_mod_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_tag_q[i + 1] <= 1'b0;
				else
					inp_pipe_tag_q[i + 1] <= (reg_ena ? inp_pipe_tag_q[i] : inp_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_mask_q[i + 1] <= 1'sb0;
				else
					inp_pipe_mask_q[i + 1] <= (reg_ena ? inp_pipe_mask_q[i] : inp_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					inp_pipe_aux_q[i + 1] <= 1'b0;
				else
					inp_pipe_aux_q[i + 1] <= (reg_ena ? inp_pipe_aux_q[i] : inp_pipe_aux_q[i + 1]);
		end
	endgenerate
	wire [15:0] info_q;
	fpnew_classifier #(
		.FpFormat(FpFormat),
		.NumOperands(2)
	) i_class_a(
		.operands_i(inp_pipe_operands_q[WIDTH * ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2) + 1) : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2 : ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1)))+:WIDTH * 2]),
		.is_boxed_i(inp_pipe_is_boxed_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2+:2]),
		.info_o(info_q)
	);
	wire [((1 + EXP_BITS) + MAN_BITS) - 1:0] operand_a;
	wire [((1 + EXP_BITS) + MAN_BITS) - 1:0] operand_b;
	wire [7:0] info_a;
	wire [7:0] info_b;
	assign operand_a = inp_pipe_operands_q[((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? (0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2 : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - (((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1))) * WIDTH+:WIDTH];
	assign operand_b = inp_pipe_operands_q[((0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1) >= (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) ? ((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2) + 1 : (0 >= NUM_INP_REGS ? NUM_INP_REGS * 2 : 0) - ((((0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 2) + 1) - (0 >= NUM_INP_REGS ? ((1 - NUM_INP_REGS) * 2) + ((NUM_INP_REGS * 2) - 1) : ((NUM_INP_REGS + 1) * 2) - 1))) * WIDTH+:WIDTH];
	assign info_a = info_q[0+:8];
	assign info_b = info_q[8+:8];
	wire any_operand_inf;
	wire any_operand_nan;
	wire signalling_nan;
	assign any_operand_inf = |{info_a[4], info_b[4]};
	assign any_operand_nan = |{info_a[3], info_b[3]};
	assign signalling_nan = |{info_a[2], info_b[2]};
	wire operands_equal;
	wire operand_a_smaller;
	assign operands_equal = (operand_a == operand_b) || (info_a[5] && info_b[5]);
	assign operand_a_smaller = (operand_a < operand_b) ^ (operand_a[1 + (EXP_BITS + (MAN_BITS - 1))] || operand_b[1 + (EXP_BITS + (MAN_BITS - 1))]);
	reg [((1 + EXP_BITS) + MAN_BITS) - 1:0] sgnj_result;
	wire [4:0] sgnj_status;
	wire sgnj_extension_bit;
	localparam [0:0] fpnew_pkg_DONT_CARE = 1'b1;
	function automatic [EXP_BITS - 1:0] sv2v_cast_8D8F7;
		input reg [EXP_BITS - 1:0] inp;
		sv2v_cast_8D8F7 = inp;
	endfunction
	function automatic [MAN_BITS - 1:0] sv2v_cast_D5F4C;
		input reg [MAN_BITS - 1:0] inp;
		sv2v_cast_D5F4C = inp;
	endfunction
	function automatic [EXP_BITS - 1:0] sv2v_cast_51E93;
		input reg [EXP_BITS - 1:0] inp;
		sv2v_cast_51E93 = inp;
	endfunction
	always @(*) begin : sign_injections
		reg sign_a;
		reg sign_b;
		if (_sv2v_0)
			;
		sgnj_result = operand_a;
		if (!info_a[0])
			sgnj_result = {1'b0, sv2v_cast_8D8F7(1'sb1), sv2v_cast_D5F4C(2 ** (MAN_BITS - 1))};
		sign_a = operand_a[1 + (EXP_BITS + (MAN_BITS - 1))] & info_a[0];
		sign_b = operand_b[1 + (EXP_BITS + (MAN_BITS - 1))] & info_b[0];
		(* full_case, parallel_case *)
		case (inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3])
			3'b000: sgnj_result[1 + (EXP_BITS + (MAN_BITS - 1))] = sign_b;
			3'b001: sgnj_result[1 + (EXP_BITS + (MAN_BITS - 1))] = ~sign_b;
			3'b010: sgnj_result[1 + (EXP_BITS + (MAN_BITS - 1))] = sign_a ^ sign_b;
			3'b011: sgnj_result = operand_a;
			default: sgnj_result = {fpnew_pkg_DONT_CARE, sv2v_cast_51E93(fpnew_pkg_DONT_CARE), sv2v_cast_D5F4C(fpnew_pkg_DONT_CARE)};
		endcase
	end
	assign sgnj_status = 1'sb0;
	assign sgnj_extension_bit = (inp_pipe_op_mod_q[NUM_INP_REGS] ? sgnj_result[1 + (EXP_BITS + (MAN_BITS - 1))] : 1'b1);
	reg [((1 + EXP_BITS) + MAN_BITS) - 1:0] minmax_result;
	reg [4:0] minmax_status;
	wire minmax_extension_bit;
	always @(*) begin : min_max
		if (_sv2v_0)
			;
		minmax_status = 1'sb0;
		minmax_status[4] = signalling_nan;
		if (info_a[3] && info_b[3])
			minmax_result = {1'b0, sv2v_cast_8D8F7(1'sb1), sv2v_cast_D5F4C(2 ** (MAN_BITS - 1))};
		else if (info_a[3])
			minmax_result = operand_b;
		else if (info_b[3])
			minmax_result = operand_a;
		else
			(* full_case, parallel_case *)
			case (inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3])
				3'b000: minmax_result = (operand_a_smaller ? operand_a : operand_b);
				3'b001: minmax_result = (operand_a_smaller ? operand_b : operand_a);
				default: minmax_result = {fpnew_pkg_DONT_CARE, sv2v_cast_51E93(fpnew_pkg_DONT_CARE), sv2v_cast_D5F4C(fpnew_pkg_DONT_CARE)};
			endcase
	end
	assign minmax_extension_bit = 1'b1;
	reg [((1 + EXP_BITS) + MAN_BITS) - 1:0] cmp_result;
	reg [4:0] cmp_status;
	wire cmp_extension_bit;
	always @(*) begin : comparisons
		if (_sv2v_0)
			;
		cmp_result = 1'sb0;
		cmp_status = 1'sb0;
		if (signalling_nan) begin
			cmp_status[4] = 1'b1;
			cmp_result = (inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3] == 3'b010) && inp_pipe_op_mod_q[NUM_INP_REGS];
		end
		else
			(* full_case, parallel_case *)
			case (inp_pipe_rnd_mode_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * 3+:3])
				3'b000:
					if (any_operand_nan)
						cmp_status[4] = 1'b1;
					else
						cmp_result = (operand_a_smaller | operands_equal) ^ inp_pipe_op_mod_q[NUM_INP_REGS];
				3'b001:
					if (any_operand_nan)
						cmp_status[4] = 1'b1;
					else
						cmp_result = (operand_a_smaller & ~operands_equal) ^ inp_pipe_op_mod_q[NUM_INP_REGS];
				3'b010:
					if (any_operand_nan)
						cmp_result = inp_pipe_op_mod_q[NUM_INP_REGS];
					else
						cmp_result = operands_equal ^ inp_pipe_op_mod_q[NUM_INP_REGS];
				default: cmp_result = {fpnew_pkg_DONT_CARE, sv2v_cast_51E93(fpnew_pkg_DONT_CARE), sv2v_cast_D5F4C(fpnew_pkg_DONT_CARE)};
			endcase
	end
	assign cmp_extension_bit = 1'b0;
	wire [4:0] class_status;
	wire class_extension_bit;
	reg [9:0] class_mask_d;
	always @(*) begin : classify
		if (_sv2v_0)
			;
		if (info_a[7])
			class_mask_d = (operand_a[1 + (EXP_BITS + (MAN_BITS - 1))] ? 10'b0000000010 : 10'b0001000000);
		else if (info_a[6])
			class_mask_d = (operand_a[1 + (EXP_BITS + (MAN_BITS - 1))] ? 10'b0000000100 : 10'b0000100000);
		else if (info_a[5])
			class_mask_d = (operand_a[1 + (EXP_BITS + (MAN_BITS - 1))] ? 10'b0000001000 : 10'b0000010000);
		else if (info_a[4])
			class_mask_d = (operand_a[1 + (EXP_BITS + (MAN_BITS - 1))] ? 10'b0000000001 : 10'b0010000000);
		else if (info_a[3])
			class_mask_d = (info_a[2] ? 10'b0100000000 : 10'b1000000000);
		else
			class_mask_d = 10'b1000000000;
	end
	assign class_status = 1'sb0;
	assign class_extension_bit = 1'b0;
	reg [((1 + EXP_BITS) + MAN_BITS) - 1:0] result_d;
	reg [4:0] status_d;
	reg extension_bit_d;
	wire is_class_d;
	always @(*) begin : select_result
		if (_sv2v_0)
			;
		(* full_case, parallel_case *)
		case (inp_pipe_op_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS])
			sv2v_cast_4CD2E(6): begin
				result_d = sgnj_result;
				status_d = sgnj_status;
				extension_bit_d = sgnj_extension_bit;
			end
			sv2v_cast_4CD2E(7): begin
				result_d = minmax_result;
				status_d = minmax_status;
				extension_bit_d = minmax_extension_bit;
			end
			sv2v_cast_4CD2E(8): begin
				result_d = cmp_result;
				status_d = cmp_status;
				extension_bit_d = cmp_extension_bit;
			end
			sv2v_cast_4CD2E(9): begin
				result_d = {fpnew_pkg_DONT_CARE, sv2v_cast_51E93(fpnew_pkg_DONT_CARE), sv2v_cast_D5F4C(fpnew_pkg_DONT_CARE)};
				status_d = class_status;
				extension_bit_d = class_extension_bit;
			end
			default: begin
				result_d = {fpnew_pkg_DONT_CARE, sv2v_cast_51E93(fpnew_pkg_DONT_CARE), sv2v_cast_D5F4C(fpnew_pkg_DONT_CARE)};
				status_d = {fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE};
				extension_bit_d = fpnew_pkg_DONT_CARE;
			end
		endcase
	end
	assign is_class_d = inp_pipe_op_q[(0 >= NUM_INP_REGS ? NUM_INP_REGS : NUM_INP_REGS - NUM_INP_REGS) * fpnew_pkg_OP_BITS+:fpnew_pkg_OP_BITS] == sv2v_cast_4CD2E(9);
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * ((1 + EXP_BITS) + MAN_BITS)) + ((NUM_OUT_REGS * ((1 + EXP_BITS) + MAN_BITS)) - 1) : ((NUM_OUT_REGS + 1) * ((1 + EXP_BITS) + MAN_BITS)) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * ((1 + EXP_BITS) + MAN_BITS) : 0)] out_pipe_result_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * 5) + ((NUM_OUT_REGS * 5) - 1) : ((NUM_OUT_REGS + 1) * 5) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * 5 : 0)] out_pipe_status_q;
	reg [0:NUM_OUT_REGS] out_pipe_extension_bit_q;
	reg [(0 >= NUM_OUT_REGS ? ((1 - NUM_OUT_REGS) * 10) + ((NUM_OUT_REGS * 10) - 1) : ((NUM_OUT_REGS + 1) * 10) - 1):(0 >= NUM_OUT_REGS ? NUM_OUT_REGS * 10 : 0)] out_pipe_class_mask_q;
	reg [0:NUM_OUT_REGS] out_pipe_is_class_q;
	reg [0:NUM_OUT_REGS] out_pipe_tag_q;
	reg [0:NUM_OUT_REGS] out_pipe_mask_q;
	reg [0:NUM_OUT_REGS] out_pipe_aux_q;
	reg [0:NUM_OUT_REGS] out_pipe_valid_q;
	wire [0:NUM_OUT_REGS] out_pipe_ready;
	wire [((1 + EXP_BITS) + MAN_BITS) * 1:1] sv2v_tmp_35063;
	assign sv2v_tmp_35063 = result_d;
	always @(*) out_pipe_result_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS] = sv2v_tmp_35063;
	wire [5:1] sv2v_tmp_036FC;
	assign sv2v_tmp_036FC = status_d;
	always @(*) out_pipe_status_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * 5+:5] = sv2v_tmp_036FC;
	wire [1:1] sv2v_tmp_C9204;
	assign sv2v_tmp_C9204 = extension_bit_d;
	always @(*) out_pipe_extension_bit_q[0] = sv2v_tmp_C9204;
	wire [10:1] sv2v_tmp_0A406;
	assign sv2v_tmp_0A406 = class_mask_d;
	always @(*) out_pipe_class_mask_q[(0 >= NUM_OUT_REGS ? 0 : NUM_OUT_REGS) * 10+:10] = sv2v_tmp_0A406;
	wire [1:1] sv2v_tmp_C899A;
	assign sv2v_tmp_C899A = is_class_d;
	always @(*) out_pipe_is_class_q[0] = sv2v_tmp_C899A;
	wire [1:1] sv2v_tmp_13053;
	assign sv2v_tmp_13053 = inp_pipe_tag_q[NUM_INP_REGS];
	always @(*) out_pipe_tag_q[0] = sv2v_tmp_13053;
	wire [1:1] sv2v_tmp_CF9A1;
	assign sv2v_tmp_CF9A1 = inp_pipe_mask_q[NUM_INP_REGS];
	always @(*) out_pipe_mask_q[0] = sv2v_tmp_CF9A1;
	wire [1:1] sv2v_tmp_571F3;
	assign sv2v_tmp_571F3 = inp_pipe_aux_q[NUM_INP_REGS];
	always @(*) out_pipe_aux_q[0] = sv2v_tmp_571F3;
	wire [1:1] sv2v_tmp_B2A17;
	assign sv2v_tmp_B2A17 = inp_pipe_valid_q[NUM_INP_REGS];
	always @(*) out_pipe_valid_q[0] = sv2v_tmp_B2A17;
	assign inp_pipe_ready[NUM_INP_REGS] = out_pipe_ready[0];
	genvar _gv_i_17;
	generate
		for (_gv_i_17 = 0; _gv_i_17 < NUM_OUT_REGS; _gv_i_17 = _gv_i_17 + 1) begin : gen_output_pipeline
			localparam i = _gv_i_17;
			wire reg_ena;
			assign out_pipe_ready[i] = out_pipe_ready[i + 1] | ~out_pipe_valid_q[i + 1];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_valid_q[i + 1] <= 1'b0;
				else
					out_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (out_pipe_ready[i] ? out_pipe_valid_q[i] : out_pipe_valid_q[i + 1]));
			assign reg_ena = (out_pipe_ready[i] & out_pipe_valid_q[i]) | reg_ena_i[NUM_INP_REGS + i];
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS] <= 1'sb0;
				else
					out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS] <= (reg_ena ? out_pipe_result_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS] : out_pipe_result_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= 1'sb0;
				else
					out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5] <= (reg_ena ? out_pipe_status_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * 5+:5] : out_pipe_status_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 5+:5]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_extension_bit_q[i + 1] <= 1'sb0;
				else
					out_pipe_extension_bit_q[i + 1] <= (reg_ena ? out_pipe_extension_bit_q[i] : out_pipe_extension_bit_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_class_mask_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 10+:10] <= 10'b1000000000;
				else
					out_pipe_class_mask_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 10+:10] <= (reg_ena ? out_pipe_class_mask_q[(0 >= NUM_OUT_REGS ? i : NUM_OUT_REGS - i) * 10+:10] : out_pipe_class_mask_q[(0 >= NUM_OUT_REGS ? i + 1 : NUM_OUT_REGS - (i + 1)) * 10+:10]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_is_class_q[i + 1] <= 1'sb0;
				else
					out_pipe_is_class_q[i + 1] <= (reg_ena ? out_pipe_is_class_q[i] : out_pipe_is_class_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_tag_q[i + 1] <= 1'b0;
				else
					out_pipe_tag_q[i + 1] <= (reg_ena ? out_pipe_tag_q[i] : out_pipe_tag_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_mask_q[i + 1] <= 1'sb0;
				else
					out_pipe_mask_q[i + 1] <= (reg_ena ? out_pipe_mask_q[i] : out_pipe_mask_q[i + 1]);
			always @(posedge clk_i or negedge rst_ni)
				if (!rst_ni)
					out_pipe_aux_q[i + 1] <= 1'b0;
				else
					out_pipe_aux_q[i + 1] <= (reg_ena ? out_pipe_aux_q[i] : out_pipe_aux_q[i + 1]);
		end
	endgenerate
	assign out_pipe_ready[NUM_OUT_REGS] = out_ready_i;
	assign result_o = out_pipe_result_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * ((1 + EXP_BITS) + MAN_BITS)+:(1 + EXP_BITS) + MAN_BITS];
	assign status_o = out_pipe_status_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * 5+:5];
	assign extension_bit_o = out_pipe_extension_bit_q[NUM_OUT_REGS];
	assign class_mask_o = out_pipe_class_mask_q[(0 >= NUM_OUT_REGS ? NUM_OUT_REGS : NUM_OUT_REGS - NUM_OUT_REGS) * 10+:10];
	assign is_class_o = out_pipe_is_class_q[NUM_OUT_REGS];
	assign tag_o = out_pipe_tag_q[NUM_OUT_REGS];
	assign mask_o = out_pipe_mask_q[NUM_OUT_REGS];
	assign aux_o = out_pipe_aux_q[NUM_OUT_REGS];
	assign out_valid_o = out_pipe_valid_q[NUM_OUT_REGS];
	assign busy_o = |{inp_pipe_valid_q, out_pipe_valid_q};
	generate
		if (NUM_OUT_REGS > 0) begin : genblk3
			assign early_out_valid_o = |{out_pipe_valid_q[NUM_OUT_REGS] & ~out_pipe_ready[NUM_OUT_REGS], out_pipe_valid_q[NUM_OUT_REGS - 1]};
		end
		else if (NUM_INP_REGS > 0) begin : genblk3
			assign early_out_valid_o = |{inp_pipe_valid_q[NUM_INP_REGS] & ~inp_pipe_ready[NUM_INP_REGS], inp_pipe_valid_q[NUM_INP_REGS - 1]};
		end
		else begin : genblk3
			assign early_out_valid_o = 1'b0;
		end
	endgenerate
	initial _sv2v_0 = 0;
endmodule
module fpnew_opgroup_block_37AAD (
	clk_i,
	rst_ni,
	operands_i,
	is_boxed_i,
	rnd_mode_i,
	op_i,
	op_mod_i,
	src_fmt_i,
	dst_fmt_i,
	int_fmt_i,
	vectorial_op_i,
	tag_i,
	simd_mask_i,
	in_valid_i,
	in_ready_o,
	flush_i,
	result_o,
	status_o,
	extension_bit_o,
	tag_o,
	out_valid_o,
	out_ready_i,
	busy_o,
	early_valid_o
);
	reg _sv2v_0;
	parameter [1:0] OpGroup = 2'd0;
	parameter [31:0] Width = 32;
	parameter [0:0] EnableVectors = 1'b1;
	parameter [1:0] DivSqrtSel = 2'd2;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	parameter [0:4] FpFmtMask = 1'sb1;
	localparam [31:0] fpnew_pkg_NUM_INT_FORMATS = 4;
	parameter [0:3] IntFmtMask = 1'sb1;
	parameter [159:0] FmtPipeRegs = {fpnew_pkg_NUM_FP_FORMATS {32'd0}};
	parameter [9:0] FmtUnitTypes = {fpnew_pkg_NUM_FP_FORMATS {2'd1}};
	parameter [1:0] PipeConfig = 2'd0;
	parameter [31:0] TrueSIMDClass = 0;
	localparam [31:0] NUM_FORMATS = fpnew_pkg_NUM_FP_FORMATS;
	function automatic [31:0] fpnew_pkg_num_operands;
		input reg [1:0] grp;
		(* full_case, parallel_case *)
		case (grp)
			2'd0: fpnew_pkg_num_operands = 3;
			2'd1: fpnew_pkg_num_operands = 2;
			2'd2: fpnew_pkg_num_operands = 2;
			2'd3: fpnew_pkg_num_operands = 3;
			default: fpnew_pkg_num_operands = 0;
		endcase
	endfunction
	localparam [31:0] NUM_OPERANDS = fpnew_pkg_num_operands(OpGroup);
	localparam [31:0] fpnew_pkg_FP_FORMAT_BITS = 3;
	localparam [319:0] fpnew_pkg_FP_ENCODINGS = 320'h8000000170000000b00000034000000050000000a00000005000000020000000800000007;
	function automatic [31:0] fpnew_pkg_fp_width;
		input reg [2:0] fmt;
		fpnew_pkg_fp_width = (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] + fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32]) + 1;
	endfunction
	function automatic signed [31:0] fpnew_pkg_maximum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		fpnew_pkg_maximum = (a > b ? a : b);
	endfunction
	function automatic [2:0] sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_cast_5D882 = inp;
	endfunction
	function automatic [31:0] fpnew_pkg_max_fp_width;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = 0;
			begin : sv2v_autoblock_1
				reg [31:0] i;
				for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i])
						res = $unsigned(fpnew_pkg_maximum(res, fpnew_pkg_fp_width(sv2v_cast_5D882(i))));
			end
			fpnew_pkg_max_fp_width = res;
		end
	endfunction
	function automatic signed [31:0] fpnew_pkg_minimum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		fpnew_pkg_minimum = (a < b ? a : b);
	endfunction
	function automatic [31:0] fpnew_pkg_min_fp_width;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = fpnew_pkg_max_fp_width(cfg);
			begin : sv2v_autoblock_2
				reg [31:0] i;
				for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i])
						res = $unsigned(fpnew_pkg_minimum(res, fpnew_pkg_fp_width(sv2v_cast_5D882(i))));
			end
			fpnew_pkg_min_fp_width = res;
		end
	endfunction
	function automatic [31:0] fpnew_pkg_max_num_lanes;
		input reg [31:0] width;
		input reg [0:4] cfg;
		input reg vec;
		fpnew_pkg_max_num_lanes = (vec ? width / fpnew_pkg_min_fp_width(cfg) : 1);
	endfunction
	localparam [31:0] NUM_LANES = fpnew_pkg_max_num_lanes(Width, FpFmtMask, EnableVectors);
	input wire clk_i;
	input wire rst_ni;
	input wire [(NUM_OPERANDS * Width) - 1:0] operands_i;
	input wire [(NUM_FORMATS * NUM_OPERANDS) - 1:0] is_boxed_i;
	input wire [2:0] rnd_mode_i;
	localparam [31:0] fpnew_pkg_OP_BITS = 4;
	input wire [3:0] op_i;
	input wire op_mod_i;
	input wire [2:0] src_fmt_i;
	input wire [2:0] dst_fmt_i;
	localparam [31:0] fpnew_pkg_INT_FORMAT_BITS = 2;
	input wire [1:0] int_fmt_i;
	input wire vectorial_op_i;
	input wire tag_i;
	input wire [NUM_LANES - 1:0] simd_mask_i;
	input wire in_valid_i;
	output wire in_ready_o;
	input wire flush_i;
	output wire [Width - 1:0] result_o;
	output wire [4:0] status_o;
	output wire extension_bit_o;
	output wire tag_o;
	output wire out_valid_o;
	input wire out_ready_i;
	output wire busy_o;
	output wire early_valid_o;
	wire [4:0] fmt_in_ready;
	wire [4:0] fmt_out_valid;
	wire [4:0] fmt_out_ready;
	wire [4:0] fmt_busy;
	wire [4:0] early_valid;
	wire [((Width + 6) >= 0 ? (5 * (Width + 7)) - 1 : (5 * (1 - (Width + 6))) + (Width + 5)):((Width + 6) >= 0 ? 0 : Width + 6)] fmt_outputs;
	assign in_ready_o = in_valid_i & fmt_in_ready[dst_fmt_i];
	genvar _gv_fmt_9;
	localparam [0:0] fpnew_pkg_DONT_CARE = 1'b1;
	function automatic fpnew_pkg_any_enabled_multi;
		input reg [9:0] types;
		input reg [0:4] cfg;
		reg [0:1] _sv2v_jump;
		begin
			_sv2v_jump = 2'b00;
			begin : sv2v_autoblock_3
				reg [31:0] i;
				begin : sv2v_autoblock_4
					reg [31:0] _sv2v_value_on_break;
					for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
						if (_sv2v_jump < 2'b10) begin
							_sv2v_jump = 2'b00;
							if (cfg[i] && (types[(4 - i) * 2+:2] == 2'd2)) begin
								fpnew_pkg_any_enabled_multi = 1'b1;
								_sv2v_jump = 2'b11;
							end
							_sv2v_value_on_break = i;
						end
					if (!(_sv2v_jump < 2'b10))
						i = _sv2v_value_on_break;
					if (_sv2v_jump != 2'b11)
						_sv2v_jump = 2'b00;
				end
			end
			if (_sv2v_jump == 2'b00) begin
				fpnew_pkg_any_enabled_multi = 1'b0;
				_sv2v_jump = 2'b11;
			end
		end
	endfunction
	function automatic [2:0] fpnew_pkg_get_first_enabled_multi;
		input reg [9:0] types;
		input reg [0:4] cfg;
		reg [0:1] _sv2v_jump;
		begin
			_sv2v_jump = 2'b00;
			begin : sv2v_autoblock_5
				reg [31:0] i;
				begin : sv2v_autoblock_6
					reg [31:0] _sv2v_value_on_break;
					for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
						if (_sv2v_jump < 2'b10) begin
							_sv2v_jump = 2'b00;
							if (cfg[i] && (types[(4 - i) * 2+:2] == 2'd2)) begin
								fpnew_pkg_get_first_enabled_multi = sv2v_cast_5D882(i);
								_sv2v_jump = 2'b11;
							end
							_sv2v_value_on_break = i;
						end
					if (!(_sv2v_jump < 2'b10))
						i = _sv2v_value_on_break;
					if (_sv2v_jump != 2'b11)
						_sv2v_jump = 2'b00;
				end
			end
			if (_sv2v_jump == 2'b00) begin
				fpnew_pkg_get_first_enabled_multi = sv2v_cast_5D882(0);
				_sv2v_jump = 2'b11;
			end
		end
	endfunction
	function automatic fpnew_pkg_is_first_enabled_multi;
		input reg [2:0] fmt;
		input reg [9:0] types;
		input reg [0:4] cfg;
		reg [0:1] _sv2v_jump;
		begin
			_sv2v_jump = 2'b00;
			begin : sv2v_autoblock_7
				reg [31:0] i;
				begin : sv2v_autoblock_8
					reg [31:0] _sv2v_value_on_break;
					for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
						if (_sv2v_jump < 2'b10) begin
							_sv2v_jump = 2'b00;
							if (cfg[i] && (types[(4 - i) * 2+:2] == 2'd2)) begin
								fpnew_pkg_is_first_enabled_multi = sv2v_cast_5D882(i) == fmt;
								_sv2v_jump = 2'b11;
							end
							_sv2v_value_on_break = i;
						end
					if (!(_sv2v_jump < 2'b10))
						i = _sv2v_value_on_break;
					if (_sv2v_jump != 2'b11)
						_sv2v_jump = 2'b00;
				end
			end
			if (_sv2v_jump == 2'b00) begin
				fpnew_pkg_is_first_enabled_multi = 1'b0;
				_sv2v_jump = 2'b11;
			end
		end
	endfunction
	function automatic [31:0] fpnew_pkg_num_lanes;
		input reg [31:0] width;
		input reg [2:0] fmt;
		input reg vec;
		fpnew_pkg_num_lanes = (vec ? width / fpnew_pkg_fp_width(fmt) : 1);
	endfunction
	function automatic signed [31:0] sv2v_cast_32_signed;
		input reg signed [31:0] inp;
		sv2v_cast_32_signed = inp;
	endfunction
	function automatic [31:0] sv2v_cast_32;
		input reg [31:0] inp;
		sv2v_cast_32 = inp;
	endfunction
	generate
		for (_gv_fmt_9 = 0; _gv_fmt_9 < sv2v_cast_32_signed(NUM_FORMATS); _gv_fmt_9 = _gv_fmt_9 + 1) begin : gen_parallel_slices
			localparam fmt = _gv_fmt_9;
			localparam [0:0] ANY_MERGED = fpnew_pkg_any_enabled_multi(FmtUnitTypes, FpFmtMask);
			localparam [0:0] IS_FIRST_MERGED = fpnew_pkg_is_first_enabled_multi(sv2v_cast_5D882(fmt), FmtUnitTypes, FpFmtMask);
			if (FpFmtMask[fmt] && (FmtUnitTypes[(4 - fmt) * 2+:2] == 2'd1)) begin : active_format
				localparam [2:0] FpFormat = sv2v_cast_5D882(fmt);
				wire in_valid;
				assign in_valid = in_valid_i & (dst_fmt_i == fmt);
				localparam [31:0] INTERNAL_LANES = fpnew_pkg_num_lanes(Width, sv2v_cast_5D882(fmt), EnableVectors);
				reg [INTERNAL_LANES - 1:0] mask_slice;
				always @(*) begin : sv2v_autoblock_9
					reg signed [31:0] b;
					if (_sv2v_0)
						;
					for (b = 0; b < INTERNAL_LANES; b = b + 1)
						mask_slice[b] = simd_mask_i[(NUM_LANES / INTERNAL_LANES) * b];
				end
				localparam [31:0] sv2v_uu_i_fmt_slice_NumPipeRegs = FmtPipeRegs[(4 - fmt) * 32+:32];
				localparam [31:0] sv2v_uu_i_fmt_slice_ExtRegEnaWidth = (sv2v_uu_i_fmt_slice_NumPipeRegs == 0 ? 1 : sv2v_uu_i_fmt_slice_NumPipeRegs);
				localparam [sv2v_cast_32((sv2v_cast_32(FmtPipeRegs[(4 - _gv_fmt_9) * 32+:32]) == 0 ? 1 : sv2v_cast_32(FmtPipeRegs[(4 - _gv_fmt_9) * 32+:32]))) - 1:0] sv2v_uu_i_fmt_slice_ext_reg_ena_i_0 = 1'sb0;
				fpnew_opgroup_fmt_slice_07650 #(
					.OpGroup(OpGroup),
					.FpFormat(FpFormat),
					.Width(Width),
					.EnableVectors(EnableVectors),
					.NumPipeRegs(FmtPipeRegs[(4 - fmt) * 32+:32]),
					.PipeConfig(PipeConfig),
					.TrueSIMDClass(TrueSIMDClass)
				) i_fmt_slice(
					.clk_i(clk_i),
					.rst_ni(rst_ni),
					.operands_i(operands_i),
					.is_boxed_i(is_boxed_i[fmt * NUM_OPERANDS+:NUM_OPERANDS]),
					.rnd_mode_i(rnd_mode_i),
					.op_i(op_i),
					.op_mod_i(op_mod_i),
					.vectorial_op_i(vectorial_op_i),
					.tag_i(tag_i),
					.simd_mask_i(mask_slice),
					.in_valid_i(in_valid),
					.in_ready_o(fmt_in_ready[fmt]),
					.flush_i(flush_i),
					.result_o(fmt_outputs[((Width + 6) >= 0 ? (fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? Width + 6 : (Width + 6) - (Width + 6)) : (((fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? Width + 6 : (Width + 6) - (Width + 6))) + ((Width + 6) >= 7 ? Width + 0 : 8 - (Width + 6))) - 1)-:((Width + 6) >= 7 ? Width + 0 : 8 - (Width + 6))]),
					.status_o(fmt_outputs[((Width + 6) >= 0 ? (fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 6 : Width + 0) : ((fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 6 : Width + 0)) + 4)-:5]),
					.extension_bit_o(fmt_outputs[(fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 1 : Width + 5)]),
					.tag_o(fmt_outputs[(fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 0 : Width + 6)]),
					.out_valid_o(fmt_out_valid[fmt]),
					.out_ready_i(fmt_out_ready[fmt]),
					.busy_o(fmt_busy[fmt]),
					.reg_ena_i(sv2v_uu_i_fmt_slice_ext_reg_ena_i_0),
					.early_out_valid_o(early_valid[fmt])
				);
			end
			else if ((FpFmtMask[fmt] && ANY_MERGED) && !IS_FIRST_MERGED) begin : merged_unused
				localparam FMT = fpnew_pkg_get_first_enabled_multi(FmtUnitTypes, FpFmtMask);
				assign fmt_in_ready[fmt] = fmt_in_ready[sv2v_cast_32_signed(FMT)];
				assign fmt_out_valid[fmt] = 1'b0;
				assign fmt_busy[fmt] = 1'b0;
				assign fmt_outputs[((Width + 6) >= 0 ? (fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? Width + 6 : (Width + 6) - (Width + 6)) : (((fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? Width + 6 : (Width + 6) - (Width + 6))) + ((Width + 6) >= 7 ? Width + 0 : 8 - (Width + 6))) - 1)-:((Width + 6) >= 7 ? Width + 0 : 8 - (Width + 6))] = {Width {fpnew_pkg_DONT_CARE}};
				assign fmt_outputs[((Width + 6) >= 0 ? (fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 6 : Width + 0) : ((fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 6 : Width + 0)) + 4)-:5] = {fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE};
				assign fmt_outputs[(fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 1 : Width + 5)] = fpnew_pkg_DONT_CARE;
				assign fmt_outputs[(fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 0 : Width + 6)] = fpnew_pkg_DONT_CARE;
				assign early_valid[fmt] = 1'b0;
			end
			else if (!FpFmtMask[fmt] || (FmtUnitTypes[(4 - fmt) * 2+:2] == 2'd0)) begin : disable_fmt
				assign fmt_in_ready[fmt] = 1'b0;
				assign fmt_out_valid[fmt] = 1'b0;
				assign fmt_busy[fmt] = 1'b0;
				assign fmt_outputs[((Width + 6) >= 0 ? (fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? Width + 6 : (Width + 6) - (Width + 6)) : (((fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? Width + 6 : (Width + 6) - (Width + 6))) + ((Width + 6) >= 7 ? Width + 0 : 8 - (Width + 6))) - 1)-:((Width + 6) >= 7 ? Width + 0 : 8 - (Width + 6))] = {Width {fpnew_pkg_DONT_CARE}};
				assign fmt_outputs[((Width + 6) >= 0 ? (fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 6 : Width + 0) : ((fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 6 : Width + 0)) + 4)-:5] = {fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE, fpnew_pkg_DONT_CARE};
				assign fmt_outputs[(fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 1 : Width + 5)] = fpnew_pkg_DONT_CARE;
				assign fmt_outputs[(fmt * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 0 : Width + 6)] = fpnew_pkg_DONT_CARE;
				assign early_valid[fmt] = 1'b0;
			end
		end
	endgenerate
	function automatic [31:0] fpnew_pkg_get_num_regs_multi;
		input reg [159:0] regs;
		input reg [9:0] types;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = 0;
			begin : sv2v_autoblock_10
				reg [31:0] i;
				for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i] && (types[(4 - i) * 2+:2] == 2'd2))
						res = fpnew_pkg_maximum(res, regs[(4 - i) * 32+:32]);
			end
			fpnew_pkg_get_num_regs_multi = res;
		end
	endfunction
	generate
		if (fpnew_pkg_any_enabled_multi(FmtUnitTypes, FpFmtMask)) begin : gen_merged_slice
			localparam FMT = fpnew_pkg_get_first_enabled_multi(FmtUnitTypes, FpFmtMask);
			localparam REG = fpnew_pkg_get_num_regs_multi(FmtPipeRegs, FmtUnitTypes, FpFmtMask);
			wire in_valid;
			assign in_valid = in_valid_i & (FmtUnitTypes[(4 - dst_fmt_i) * 2+:2] == 2'd2);
			localparam [31:0] sv2v_uu_i_multifmt_slice_NumPipeRegs = REG;
			localparam [31:0] sv2v_uu_i_multifmt_slice_ExtRegEnaWidth = (sv2v_uu_i_multifmt_slice_NumPipeRegs == 0 ? 1 : sv2v_uu_i_multifmt_slice_NumPipeRegs);
			localparam [sv2v_uu_i_multifmt_slice_ExtRegEnaWidth - 1:0] sv2v_uu_i_multifmt_slice_ext_reg_ena_i_0 = 1'sb0;
			fpnew_opgroup_multifmt_slice_23084 #(
				.OpGroup(OpGroup),
				.Width(Width),
				.FpFmtConfig(FpFmtMask),
				.IntFmtConfig(IntFmtMask),
				.EnableVectors(EnableVectors),
				.DivSqrtSel(DivSqrtSel),
				.NumPipeRegs(REG),
				.PipeConfig(PipeConfig)
			) i_multifmt_slice(
				.clk_i(clk_i),
				.rst_ni(rst_ni),
				.operands_i(operands_i),
				.is_boxed_i(is_boxed_i),
				.rnd_mode_i(rnd_mode_i),
				.op_i(op_i),
				.op_mod_i(op_mod_i),
				.src_fmt_i(src_fmt_i),
				.dst_fmt_i(dst_fmt_i),
				.int_fmt_i(int_fmt_i),
				.vectorial_op_i(vectorial_op_i),
				.tag_i(tag_i),
				.simd_mask_i(simd_mask_i),
				.in_valid_i(in_valid),
				.in_ready_o(fmt_in_ready[FMT]),
				.flush_i(flush_i),
				.result_o(fmt_outputs[((Width + 6) >= 0 ? (FMT * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? Width + 6 : (Width + 6) - (Width + 6)) : (((FMT * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? Width + 6 : (Width + 6) - (Width + 6))) + ((Width + 6) >= 7 ? Width + 0 : 8 - (Width + 6))) - 1)-:((Width + 6) >= 7 ? Width + 0 : 8 - (Width + 6))]),
				.status_o(fmt_outputs[((Width + 6) >= 0 ? (FMT * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 6 : Width + 0) : ((FMT * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 6 : Width + 0)) + 4)-:5]),
				.extension_bit_o(fmt_outputs[(FMT * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 1 : Width + 5)]),
				.tag_o(fmt_outputs[(FMT * ((Width + 6) >= 0 ? Width + 7 : 1 - (Width + 6))) + ((Width + 6) >= 0 ? 0 : Width + 6)]),
				.out_valid_o(fmt_out_valid[FMT]),
				.out_ready_i(fmt_out_ready[FMT]),
				.busy_o(fmt_busy[FMT]),
				.reg_ena_i(sv2v_uu_i_multifmt_slice_ext_reg_ena_i_0),
				.early_out_valid_o(early_valid[FMT])
			);
		end
	endgenerate
	wire [Width + 6:0] arbiter_output;
	localparam [31:0] sv2v_uu_i_arbiter_NumIn = NUM_FORMATS;
	localparam [31:0] sv2v_uu_i_arbiter_IdxWidth = $unsigned(3);
	localparam [sv2v_uu_i_arbiter_IdxWidth - 1:0] sv2v_uu_i_arbiter_ext_rr_i_0 = 1'sb0;
	rr_arb_tree_3ECCC_C4496 #(
		.DataType_Width(Width),
		.NumIn(NUM_FORMATS),
		.AxiVldRdy(1'b1)
	) i_arbiter(
		.clk_i(clk_i),
		.rst_ni(rst_ni),
		.flush_i(flush_i),
		.rr_i(sv2v_uu_i_arbiter_ext_rr_i_0),
		.req_i(fmt_out_valid),
		.gnt_o(fmt_out_ready),
		.data_i(fmt_outputs),
		.gnt_i(out_ready_i),
		.req_o(out_valid_o),
		.data_o(arbiter_output),
		.idx_o()
	);
	assign result_o = arbiter_output[Width + 6-:((Width + 6) >= 7 ? Width + 0 : 8 - (Width + 6))];
	assign status_o = arbiter_output[6-:5];
	assign extension_bit_o = arbiter_output[1];
	assign tag_o = arbiter_output[0];
	assign early_valid_o = |early_valid;
	assign busy_o = |fmt_busy;
	initial _sv2v_0 = 0;
endmodule
module fpnew_opgroup_fmt_slice_07650 (
	clk_i,
	rst_ni,
	operands_i,
	is_boxed_i,
	rnd_mode_i,
	op_i,
	op_mod_i,
	vectorial_op_i,
	tag_i,
	simd_mask_i,
	in_valid_i,
	in_ready_o,
	flush_i,
	result_o,
	status_o,
	extension_bit_o,
	tag_o,
	out_valid_o,
	out_ready_i,
	busy_o,
	reg_ena_i,
	early_out_valid_o
);
	reg _sv2v_0;
	parameter [1:0] OpGroup = 2'd0;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	localparam [31:0] fpnew_pkg_FP_FORMAT_BITS = 3;
	function automatic [2:0] sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_cast_5D882 = inp;
	endfunction
	parameter [2:0] FpFormat = sv2v_cast_5D882(0);
	parameter [31:0] Width = 32;
	parameter [0:0] EnableVectors = 1'b1;
	parameter [31:0] NumPipeRegs = 0;
	parameter [1:0] PipeConfig = 2'd0;
	parameter [0:0] ExtRegEna = 1'b0;
	parameter [31:0] TrueSIMDClass = 0;
	function automatic [31:0] fpnew_pkg_num_operands;
		input reg [1:0] grp;
		(* full_case, parallel_case *)
		case (grp)
			2'd0: fpnew_pkg_num_operands = 3;
			2'd1: fpnew_pkg_num_operands = 2;
			2'd2: fpnew_pkg_num_operands = 2;
			2'd3: fpnew_pkg_num_operands = 3;
			default: fpnew_pkg_num_operands = 0;
		endcase
	endfunction
	localparam [31:0] NUM_OPERANDS = fpnew_pkg_num_operands(OpGroup);
	localparam [319:0] fpnew_pkg_FP_ENCODINGS = 320'h8000000170000000b00000034000000050000000a00000005000000020000000800000007;
	function automatic [31:0] fpnew_pkg_fp_width;
		input reg [2:0] fmt;
		fpnew_pkg_fp_width = (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] + fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32]) + 1;
	endfunction
	function automatic [31:0] fpnew_pkg_num_lanes;
		input reg [31:0] width;
		input reg [2:0] fmt;
		input reg vec;
		fpnew_pkg_num_lanes = (vec ? width / fpnew_pkg_fp_width(fmt) : 1);
	endfunction
	localparam [31:0] NUM_LANES = fpnew_pkg_num_lanes(Width, FpFormat, EnableVectors);
	localparam [31:0] ExtRegEnaWidth = (NumPipeRegs == 0 ? 1 : NumPipeRegs);
	input wire clk_i;
	input wire rst_ni;
	input wire [(NUM_OPERANDS * Width) - 1:0] operands_i;
	input wire [NUM_OPERANDS - 1:0] is_boxed_i;
	input wire [2:0] rnd_mode_i;
	localparam [31:0] fpnew_pkg_OP_BITS = 4;
	input wire [3:0] op_i;
	input wire op_mod_i;
	input wire vectorial_op_i;
	input wire tag_i;
	input wire [NUM_LANES - 1:0] simd_mask_i;
	input wire in_valid_i;
	output wire in_ready_o;
	input wire flush_i;
	output wire [Width - 1:0] result_o;
	output reg [4:0] status_o;
	output wire extension_bit_o;
	output wire tag_o;
	output wire out_valid_o;
	input wire out_ready_i;
	output wire busy_o;
	input wire [ExtRegEnaWidth - 1:0] reg_ena_i;
	output wire early_out_valid_o;
	localparam [31:0] FP_WIDTH = fpnew_pkg_fp_width(FpFormat);
	localparam [31:0] SIMD_WIDTH = $unsigned(Width / NUM_LANES);
	wire [NUM_LANES - 1:0] lane_in_ready;
	wire [NUM_LANES - 1:0] lane_out_valid;
	wire vectorial_op;
	wire [(NUM_LANES * FP_WIDTH) - 1:0] slice_result;
	wire [Width - 1:0] slice_regular_result;
	wire [Width - 1:0] slice_class_result;
	wire [Width - 1:0] slice_vec_class_result;
	wire [(NUM_LANES * 5) - 1:0] lane_status;
	wire [NUM_LANES - 1:0] lane_ext_bit;
	wire [(NUM_LANES * 10) - 1:0] lane_class_mask;
	wire [NUM_LANES - 1:0] lane_tags;
	wire [NUM_LANES - 1:0] lane_masks;
	wire [NUM_LANES - 1:0] lane_vectorial;
	wire [NUM_LANES - 1:0] lane_busy;
	wire [NUM_LANES - 1:0] lane_is_class;
	wire [NUM_LANES - 1:0] lane_early_out_valid;
	wire result_is_vector;
	wire result_is_class;
	assign in_ready_o = lane_in_ready[0];
	assign vectorial_op = vectorial_op_i & EnableVectors;
	genvar _gv_lane_1;
	function automatic signed [31:0] sv2v_cast_32_signed;
		input reg signed [31:0] inp;
		sv2v_cast_32_signed = inp;
	endfunction
	generate
		for (_gv_lane_1 = 0; _gv_lane_1 < sv2v_cast_32_signed(NUM_LANES); _gv_lane_1 = _gv_lane_1 + 1) begin : gen_num_lanes
			localparam lane = _gv_lane_1;
			wire [FP_WIDTH - 1:0] local_result;
			wire local_sign;
			if ((lane == 0) || EnableVectors) begin : active_lane
				wire in_valid;
				wire out_valid;
				wire out_ready;
				reg [(NUM_OPERANDS * FP_WIDTH) - 1:0] local_operands;
				wire [FP_WIDTH - 1:0] op_result;
				wire [4:0] op_status;
				assign in_valid = in_valid_i & ((lane == 0) | vectorial_op);
				always @(*) begin : prepare_input
					if (_sv2v_0)
						;
					begin : sv2v_autoblock_1
						reg signed [31:0] i;
						for (i = 0; i < sv2v_cast_32_signed(NUM_OPERANDS); i = i + 1)
							local_operands[i * FP_WIDTH+:FP_WIDTH] = operands_i[(i * Width) + (((($unsigned(lane) + 1) * FP_WIDTH) - 1) >= ($unsigned(lane) * FP_WIDTH) ? (($unsigned(lane) + 1) * FP_WIDTH) - 1 : (((($unsigned(lane) + 1) * FP_WIDTH) - 1) + (((($unsigned(lane) + 1) * FP_WIDTH) - 1) >= ($unsigned(lane) * FP_WIDTH) ? (((($unsigned(lane) + 1) * FP_WIDTH) - 1) - ($unsigned(lane) * FP_WIDTH)) + 1 : (($unsigned(lane) * FP_WIDTH) - ((($unsigned(lane) + 1) * FP_WIDTH) - 1)) + 1)) - 1)-:(((($unsigned(lane) + 1) * FP_WIDTH) - 1) >= ($unsigned(lane) * FP_WIDTH) ? (((($unsigned(lane) + 1) * FP_WIDTH) - 1) - ($unsigned(lane) * FP_WIDTH)) + 1 : (($unsigned(lane) * FP_WIDTH) - ((($unsigned(lane) + 1) * FP_WIDTH) - 1)) + 1)];
					end
				end
				if (OpGroup == 2'd0) begin : lane_instance
					fpnew_fma_EA93F #(
						.FpFormat(FpFormat),
						.NumPipeRegs(NumPipeRegs),
						.PipeConfig(PipeConfig)
					) i_fma(
						.clk_i(clk_i),
						.rst_ni(rst_ni),
						.operands_i(local_operands),
						.is_boxed_i(is_boxed_i[NUM_OPERANDS - 1:0]),
						.rnd_mode_i(rnd_mode_i),
						.op_i(op_i),
						.op_mod_i(op_mod_i),
						.tag_i(tag_i),
						.mask_i(simd_mask_i[lane]),
						.aux_i(vectorial_op),
						.in_valid_i(in_valid),
						.in_ready_o(lane_in_ready[lane]),
						.flush_i(flush_i),
						.result_o(op_result),
						.status_o(op_status),
						.extension_bit_o(lane_ext_bit[lane]),
						.tag_o(lane_tags[lane]),
						.mask_o(lane_masks[lane]),
						.aux_o(lane_vectorial[lane]),
						.out_valid_o(out_valid),
						.out_ready_i(out_ready),
						.busy_o(lane_busy[lane]),
						.reg_ena_i(reg_ena_i),
						.early_out_valid_o(lane_early_out_valid[lane])
					);
					assign lane_is_class[lane] = 1'b0;
					assign lane_class_mask[lane * 10+:10] = 10'b0000000001;
				end
				else if (OpGroup == 2'd1) begin
					;
				end
				else if (OpGroup == 2'd2) begin : lane_instance
					fpnew_noncomp_DE16F #(
						.FpFormat(FpFormat),
						.NumPipeRegs(NumPipeRegs),
						.PipeConfig(PipeConfig)
					) i_noncomp(
						.clk_i(clk_i),
						.rst_ni(rst_ni),
						.operands_i(local_operands),
						.is_boxed_i(is_boxed_i[NUM_OPERANDS - 1:0]),
						.rnd_mode_i(rnd_mode_i),
						.op_i(op_i),
						.op_mod_i(op_mod_i),
						.tag_i(tag_i),
						.mask_i(simd_mask_i[lane]),
						.aux_i(vectorial_op),
						.in_valid_i(in_valid),
						.in_ready_o(lane_in_ready[lane]),
						.flush_i(flush_i),
						.result_o(op_result),
						.status_o(op_status),
						.extension_bit_o(lane_ext_bit[lane]),
						.class_mask_o(lane_class_mask[lane * 10+:10]),
						.is_class_o(lane_is_class[lane]),
						.tag_o(lane_tags[lane]),
						.mask_o(lane_masks[lane]),
						.aux_o(lane_vectorial[lane]),
						.out_valid_o(out_valid),
						.out_ready_i(out_ready),
						.busy_o(lane_busy[lane]),
						.reg_ena_i(reg_ena_i),
						.early_out_valid_o(lane_early_out_valid[lane])
					);
				end
				assign out_ready = out_ready_i & ((lane == 0) | result_is_vector);
				assign lane_out_valid[lane] = out_valid & ((lane == 0) | result_is_vector);
				assign local_result = (lane_out_valid[lane] | ExtRegEna ? op_result : {FP_WIDTH {lane_ext_bit[0]}});
				assign lane_status[lane * 5+:5] = (lane_out_valid[lane] | ExtRegEna ? op_status : {5 {1'sb0}});
			end
			else begin : genblk1
				assign lane_out_valid[lane] = 1'b0;
				assign lane_in_ready[lane] = 1'b0;
				assign local_result = {FP_WIDTH {lane_ext_bit[0]}};
				assign lane_status[lane * 5+:5] = 1'sb0;
				assign lane_busy[lane] = 1'b0;
				assign lane_is_class[lane] = 1'b0;
			end
			assign slice_result[(($unsigned(lane) + 1) * FP_WIDTH) - 1:$unsigned(lane) * FP_WIDTH] = local_result;
			if (TrueSIMDClass && (SIMD_WIDTH >= 10)) begin : vectorial_true_class
				assign slice_vec_class_result[lane * SIMD_WIDTH+:10] = lane_class_mask[lane * 10+:10];
				assign slice_vec_class_result[((lane + 1) * SIMD_WIDTH) - 1-:SIMD_WIDTH - 10] = 1'sb0;
			end
			else if (((lane + 1) * 8) <= Width) begin : vectorial_class
				assign local_sign = (((lane_class_mask[lane * 10+:10] == 10'b0000000001) || (lane_class_mask[lane * 10+:10] == 10'b0000000010)) || (lane_class_mask[lane * 10+:10] == 10'b0000000100)) || (lane_class_mask[lane * 10+:10] == 10'b0000001000);
				assign slice_vec_class_result[((lane + 1) * 8) - 1:lane * 8] = {local_sign, ~local_sign, lane_class_mask[lane * 10+:10] == 10'b1000000000, lane_class_mask[lane * 10+:10] == 10'b0100000000, (lane_class_mask[lane * 10+:10] == 10'b0000010000) || (lane_class_mask[lane * 10+:10] == 10'b0000001000), (lane_class_mask[lane * 10+:10] == 10'b0000100000) || (lane_class_mask[lane * 10+:10] == 10'b0000000100), (lane_class_mask[lane * 10+:10] == 10'b0001000000) || (lane_class_mask[lane * 10+:10] == 10'b0000000010), (lane_class_mask[lane * 10+:10] == 10'b0010000000) || (lane_class_mask[lane * 10+:10] == 10'b0000000001)};
			end
		end
	endgenerate
	assign result_is_vector = lane_vectorial[0];
	assign result_is_class = lane_is_class[0];
	assign slice_regular_result = $signed({extension_bit_o, slice_result});
	localparam [31:0] CLASS_VEC_BITS = ((NUM_LANES * 8) > Width ? 8 * (Width / 8) : NUM_LANES * 8);
	generate
		if (!(TrueSIMDClass && (SIMD_WIDTH >= 10))) begin : genblk2
			if (CLASS_VEC_BITS < Width) begin : pad_vectorial_class
				assign slice_vec_class_result[Width - 1:CLASS_VEC_BITS] = 1'sb0;
			end
		end
	endgenerate
	assign slice_class_result = (result_is_vector ? slice_vec_class_result : lane_class_mask[0+:10]);
	assign result_o = (result_is_class ? slice_class_result : slice_regular_result);
	assign extension_bit_o = lane_ext_bit[0];
	assign tag_o = lane_tags[0];
	assign busy_o = |lane_busy;
	assign out_valid_o = lane_out_valid[0];
	assign early_out_valid_o = |lane_early_out_valid;
	always @(*) begin : output_processing
		reg [4:0] temp_status;
		if (_sv2v_0)
			;
		temp_status = 1'sb0;
		begin : sv2v_autoblock_2
			reg signed [31:0] i;
			for (i = 0; i < sv2v_cast_32_signed(NUM_LANES); i = i + 1)
				temp_status = temp_status | (lane_status[i * 5+:5] & {5 {lane_masks[i]}});
		end
		status_o = temp_status;
	end
	initial _sv2v_0 = 0;
endmodule
module fpnew_opgroup_multifmt_slice_23084 (
	clk_i,
	rst_ni,
	operands_i,
	is_boxed_i,
	rnd_mode_i,
	op_i,
	op_mod_i,
	src_fmt_i,
	dst_fmt_i,
	int_fmt_i,
	vectorial_op_i,
	tag_i,
	simd_mask_i,
	in_valid_i,
	in_ready_o,
	flush_i,
	result_o,
	status_o,
	extension_bit_o,
	tag_o,
	out_valid_o,
	out_ready_i,
	busy_o,
	reg_ena_i,
	early_out_valid_o
);
	reg _sv2v_0;
	parameter [1:0] OpGroup = 2'd3;
	parameter [31:0] Width = 64;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	parameter [0:4] FpFmtConfig = 1'sb1;
	localparam [31:0] fpnew_pkg_NUM_INT_FORMATS = 4;
	parameter [0:3] IntFmtConfig = 1'sb1;
	parameter [0:0] EnableVectors = 1'b1;
	parameter [1:0] DivSqrtSel = 2'd2;
	parameter [31:0] NumPipeRegs = 0;
	parameter [1:0] PipeConfig = 2'd0;
	parameter [0:0] ExtRegEna = 1'b0;
	function automatic [31:0] fpnew_pkg_num_operands;
		input reg [1:0] grp;
		(* full_case, parallel_case *)
		case (grp)
			2'd0: fpnew_pkg_num_operands = 3;
			2'd1: fpnew_pkg_num_operands = 2;
			2'd2: fpnew_pkg_num_operands = 2;
			2'd3: fpnew_pkg_num_operands = 3;
			default: fpnew_pkg_num_operands = 0;
		endcase
	endfunction
	localparam [31:0] NUM_OPERANDS = fpnew_pkg_num_operands(OpGroup);
	localparam [31:0] NUM_FORMATS = fpnew_pkg_NUM_FP_FORMATS;
	localparam [31:0] fpnew_pkg_FP_FORMAT_BITS = 3;
	localparam [319:0] fpnew_pkg_FP_ENCODINGS = 320'h8000000170000000b00000034000000050000000a00000005000000020000000800000007;
	function automatic [31:0] fpnew_pkg_fp_width;
		input reg [2:0] fmt;
		fpnew_pkg_fp_width = (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] + fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32]) + 1;
	endfunction
	function automatic signed [31:0] fpnew_pkg_maximum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		fpnew_pkg_maximum = (a > b ? a : b);
	endfunction
	function automatic [2:0] sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_cast_5D882 = inp;
	endfunction
	function automatic [31:0] fpnew_pkg_max_fp_width;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = 0;
			begin : sv2v_autoblock_1
				reg [31:0] i;
				for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i])
						res = $unsigned(fpnew_pkg_maximum(res, fpnew_pkg_fp_width(sv2v_cast_5D882(i))));
			end
			fpnew_pkg_max_fp_width = res;
		end
	endfunction
	function automatic signed [31:0] fpnew_pkg_minimum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		fpnew_pkg_minimum = (a < b ? a : b);
	endfunction
	function automatic [31:0] fpnew_pkg_min_fp_width;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = fpnew_pkg_max_fp_width(cfg);
			begin : sv2v_autoblock_2
				reg [31:0] i;
				for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i])
						res = $unsigned(fpnew_pkg_minimum(res, fpnew_pkg_fp_width(sv2v_cast_5D882(i))));
			end
			fpnew_pkg_min_fp_width = res;
		end
	endfunction
	function automatic [31:0] fpnew_pkg_max_num_lanes;
		input reg [31:0] width;
		input reg [0:4] cfg;
		input reg vec;
		fpnew_pkg_max_num_lanes = (vec ? width / fpnew_pkg_min_fp_width(cfg) : 1);
	endfunction
	localparam [31:0] NUM_SIMD_LANES = fpnew_pkg_max_num_lanes(Width, FpFmtConfig, EnableVectors);
	localparam [31:0] ExtRegEnaWidth = (NumPipeRegs == 0 ? 1 : NumPipeRegs);
	input wire clk_i;
	input wire rst_ni;
	input wire [(NUM_OPERANDS * Width) - 1:0] operands_i;
	input wire [(NUM_FORMATS * NUM_OPERANDS) - 1:0] is_boxed_i;
	input wire [2:0] rnd_mode_i;
	localparam [31:0] fpnew_pkg_OP_BITS = 4;
	input wire [3:0] op_i;
	input wire op_mod_i;
	input wire [2:0] src_fmt_i;
	input wire [2:0] dst_fmt_i;
	localparam [31:0] fpnew_pkg_INT_FORMAT_BITS = 2;
	input wire [1:0] int_fmt_i;
	input wire vectorial_op_i;
	input wire tag_i;
	input wire [NUM_SIMD_LANES - 1:0] simd_mask_i;
	input wire in_valid_i;
	output wire in_ready_o;
	input wire flush_i;
	output wire [Width - 1:0] result_o;
	output reg [4:0] status_o;
	output wire extension_bit_o;
	output wire tag_o;
	output wire out_valid_o;
	input wire out_ready_i;
	output wire busy_o;
	input wire [ExtRegEnaWidth - 1:0] reg_ena_i;
	output wire early_out_valid_o;
	generate
		if (OpGroup == 2'd1) begin : genblk1
			if ((DivSqrtSel == 2'd1) && !((FpFmtConfig[0] == 1) && (FpFmtConfig[1:4] == {4 {1'sb0}}))) begin : genblk1
				initial begin
					$display("Fatal [elaboration] merged.sv:14219:7 - fpnew_opgroup_multifmt_slice.genblk1.genblk1\n msg: ", "T-Head-based DivSqrt unit supported only in FP32-only configurations. Set DivSqrtSel = THMULTI or DivSqrtSel = PULP to use a multi-format divider");
					$finish(1);
				end
			end
			else if ((DivSqrtSel == 2'd2) && (FpFmtConfig[3] == 1'b1)) begin : genblk1
				initial $display("Warning [elaboration] merged.sv:14222:7 - fpnew_opgroup_multifmt_slice.genblk1.genblk1\n msg: ", "The DivSqrt unit of C910 (instantiated by DivSqrtSel = THMULTI) does not support FP8. Please use the PULP DivSqrt unit when in need of div/sqrt operations on FP8.");
			end
		end
	endgenerate
	localparam [31:0] MAX_FP_WIDTH = fpnew_pkg_max_fp_width(FpFmtConfig);
	function automatic [1:0] sv2v_cast_CDB06;
		input reg [1:0] inp;
		sv2v_cast_CDB06 = inp;
	endfunction
	function automatic [31:0] fpnew_pkg_int_width;
		input reg [1:0] ifmt;
		(* full_case, parallel_case *)
		case (ifmt)
			sv2v_cast_CDB06(0): fpnew_pkg_int_width = 8;
			sv2v_cast_CDB06(1): fpnew_pkg_int_width = 16;
			sv2v_cast_CDB06(2): fpnew_pkg_int_width = 32;
			sv2v_cast_CDB06(3): fpnew_pkg_int_width = 64;
			default: begin
				$display("Fatal [%0t] merged.sv:14841:9 - fpnew_opgroup_multifmt_slice.fpnew_pkg_int_width.<unnamed_block>\n msg: ", $time, "Invalid INT format supplied");
				//$finish(1);
				fpnew_pkg_int_width = sv2v_cast_CDB06(0);
			end
		endcase
	endfunction
	function automatic [31:0] fpnew_pkg_max_int_width;
		input reg [0:3] cfg;
		reg [31:0] res;
		begin
			res = 0;
			begin : sv2v_autoblock_3
				reg signed [31:0] ifmt;
				for (ifmt = 0; ifmt < fpnew_pkg_NUM_INT_FORMATS; ifmt = ifmt + 1)
					if (cfg[ifmt])
						res = fpnew_pkg_maximum(res, fpnew_pkg_int_width(sv2v_cast_CDB06(ifmt)));
			end
			fpnew_pkg_max_int_width = res;
		end
	endfunction
	localparam [31:0] MAX_INT_WIDTH = fpnew_pkg_max_int_width(IntFmtConfig);
	localparam [31:0] NUM_LANES = fpnew_pkg_max_num_lanes(Width, FpFmtConfig, 1'b1);
	function automatic [31:0] fpnew_pkg_num_divsqrt_lanes;
		input reg [31:0] width;
		input reg [0:4] cfg;
		input reg vec;
		input reg [1:0] DivSqrtSel;
		reg [0:4] cfg_tmp;
		begin
			cfg_tmp = (DivSqrtSel == 2'd2 ? cfg & 5'b11101 : cfg);
			fpnew_pkg_num_divsqrt_lanes = (vec ? width / fpnew_pkg_min_fp_width(cfg_tmp) : 1);
		end
	endfunction
	localparam [31:0] NUM_DIVSQRT_LANES = fpnew_pkg_num_divsqrt_lanes(Width, FpFmtConfig, 1'b1, DivSqrtSel);
	localparam [31:0] NUM_INT_FORMATS = fpnew_pkg_NUM_INT_FORMATS;
	localparam [31:0] FMT_BITS = fpnew_pkg_maximum(3, 2);
	localparam [31:0] AUX_BITS = FMT_BITS + 2;
	wire [NUM_LANES - 1:0] lane_in_ready;
	wire [NUM_LANES - 1:0] lane_out_valid;
	wire [NUM_LANES - 1:0] divsqrt_done;
	wire [NUM_LANES - 1:0] divsqrt_ready;
	wire vectorial_op;
	wire [FMT_BITS - 1:0] dst_fmt;
	wire [AUX_BITS - 1:0] aux_data;
	wire dst_fmt_is_int;
	wire dst_is_cpk;
	wire [1:0] dst_vec_op;
	wire [2:0] target_aux_d;
	wire is_up_cast;
	wire is_down_cast;
	wire [(NUM_FORMATS * Width) - 1:0] fmt_slice_result;
	wire [(NUM_INT_FORMATS * Width) - 1:0] ifmt_slice_result;
	wire [Width - 1:0] conv_target_d;
	wire [Width - 1:0] conv_target_q;
	wire [(NUM_LANES * 5) - 1:0] lane_status;
	wire [NUM_LANES - 1:0] lane_ext_bit;
	wire [NUM_LANES - 1:0] lane_tags;
	wire [NUM_LANES - 1:0] lane_masks;
	wire [(NUM_LANES * AUX_BITS) - 1:0] lane_aux;
	wire [NUM_LANES - 1:0] lane_busy;
	wire [NUM_LANES - 1:0] lane_early_out_valid;
	wire result_is_vector;
	wire [FMT_BITS - 1:0] result_fmt;
	wire result_fmt_is_int;
	wire result_is_cpk;
	wire [1:0] result_vec_op;
	wire simd_synch_rdy;
	wire simd_synch_done;
	assign in_ready_o = lane_in_ready[0];
	assign vectorial_op = vectorial_op_i & EnableVectors;
	function automatic [3:0] sv2v_cast_4CD2E;
		input reg [3:0] inp;
		sv2v_cast_4CD2E = inp;
	endfunction
	assign dst_fmt_is_int = (OpGroup == 2'd3) & (op_i == sv2v_cast_4CD2E(11));
	assign dst_is_cpk = (OpGroup == 2'd3) & ((op_i == sv2v_cast_4CD2E(13)) || (op_i == sv2v_cast_4CD2E(14)));
	assign dst_vec_op = (OpGroup == 2'd3) & {op_i == sv2v_cast_4CD2E(14), op_mod_i};
	assign is_up_cast = fpnew_pkg_fp_width(dst_fmt_i) > fpnew_pkg_fp_width(src_fmt_i);
	assign is_down_cast = fpnew_pkg_fp_width(dst_fmt_i) < fpnew_pkg_fp_width(src_fmt_i);
	assign dst_fmt = (dst_fmt_is_int ? int_fmt_i : dst_fmt_i);
	assign aux_data = {dst_fmt_is_int, vectorial_op, dst_fmt};
	assign target_aux_d = {dst_vec_op, dst_is_cpk};
	generate
		if (OpGroup == 2'd3) begin : conv_target
			assign conv_target_d = (dst_is_cpk ? operands_i[2 * Width+:Width] : operands_i[Width+:Width]);
		end
		else begin : not_conv_target
			assign conv_target_d = 1'sb0;
		end
	endgenerate
	reg [4:0] is_boxed_1op;
	reg [9:0] is_boxed_2op;
	always @(*) begin : boxed_2op
		if (_sv2v_0)
			;
		begin : sv2v_autoblock_4
			reg signed [31:0] fmt;
			for (fmt = 0; fmt < NUM_FORMATS; fmt = fmt + 1)
				begin
					is_boxed_1op[fmt] = is_boxed_i[fmt * NUM_OPERANDS];
					is_boxed_2op[fmt * 2+:2] = is_boxed_i[(fmt * NUM_OPERANDS) + 1-:2];
				end
		end
	end
	genvar _gv_lane_2;
	localparam [0:4] fpnew_pkg_CPK_FORMATS = 5'b11000;
	function automatic [0:4] fpnew_pkg_get_conv_lane_formats;
		input reg [31:0] width;
		input reg [0:4] cfg;
		input reg [31:0] lane_no;
		reg [0:4] res;
		begin
			begin : sv2v_autoblock_5
				reg [31:0] fmt;
				for (fmt = 0; fmt < fpnew_pkg_NUM_FP_FORMATS; fmt = fmt + 1)
					res[fmt] = cfg[fmt] && (((width / fpnew_pkg_fp_width(sv2v_cast_5D882(fmt))) > lane_no) || (fpnew_pkg_CPK_FORMATS[fmt] && (lane_no < 2)));
			end
			fpnew_pkg_get_conv_lane_formats = res;
		end
	endfunction
	function automatic [0:3] fpnew_pkg_get_conv_lane_int_formats;
		input reg [31:0] width;
		input reg [0:4] cfg;
		input reg [0:3] icfg;
		input reg [31:0] lane_no;
		reg [0:3] res;
		reg [0:4] lanefmts;
		begin
			res = 1'sb0;
			lanefmts = fpnew_pkg_get_conv_lane_formats(width, cfg, lane_no);
			begin : sv2v_autoblock_6
				reg [31:0] ifmt;
				for (ifmt = 0; ifmt < fpnew_pkg_NUM_INT_FORMATS; ifmt = ifmt + 1)
					begin : sv2v_autoblock_7
						reg [31:0] fmt;
						for (fmt = 0; fmt < fpnew_pkg_NUM_FP_FORMATS; fmt = fmt + 1)
							res[ifmt] = res[ifmt] | ((icfg[ifmt] && lanefmts[fmt]) && (fpnew_pkg_fp_width(sv2v_cast_5D882(fmt)) == fpnew_pkg_int_width(sv2v_cast_CDB06(ifmt))));
					end
			end
			fpnew_pkg_get_conv_lane_int_formats = res;
		end
	endfunction
	function automatic [0:4] fpnew_pkg_get_lane_formats;
		input reg [31:0] width;
		input reg [0:4] cfg;
		input reg [31:0] lane_no;
		reg [0:4] res;
		begin
			begin : sv2v_autoblock_8
				reg [31:0] fmt;
				for (fmt = 0; fmt < fpnew_pkg_NUM_FP_FORMATS; fmt = fmt + 1)
					res[fmt] = cfg[fmt] & ((width / fpnew_pkg_fp_width(sv2v_cast_5D882(fmt))) > lane_no);
			end
			fpnew_pkg_get_lane_formats = res;
		end
	endfunction
	function automatic [0:3] fpnew_pkg_get_lane_int_formats;
		input reg [31:0] width;
		input reg [0:4] cfg;
		input reg [0:3] icfg;
		input reg [31:0] lane_no;
		reg [0:3] res;
		reg [0:4] lanefmts;
		begin
			res = 1'sb0;
			lanefmts = fpnew_pkg_get_lane_formats(width, cfg, lane_no);
			begin : sv2v_autoblock_9
				reg [31:0] ifmt;
				for (ifmt = 0; ifmt < fpnew_pkg_NUM_INT_FORMATS; ifmt = ifmt + 1)
					begin : sv2v_autoblock_10
						reg [31:0] fmt;
						for (fmt = 0; fmt < fpnew_pkg_NUM_FP_FORMATS; fmt = fmt + 1)
							if (fpnew_pkg_fp_width(sv2v_cast_5D882(fmt)) == fpnew_pkg_int_width(sv2v_cast_CDB06(ifmt)))
								res[ifmt] = res[ifmt] | (icfg[ifmt] && lanefmts[fmt]);
					end
			end
			fpnew_pkg_get_lane_int_formats = res;
		end
	endfunction
	function automatic [31:0] sv2v_cast_32;
		input reg [31:0] inp;
		sv2v_cast_32 = inp;
	endfunction
	function automatic [4:0] sv2v_cast_F930B;
		input reg [4:0] inp;
		sv2v_cast_F930B = inp;
	endfunction
	function automatic signed [31:0] sv2v_cast_32_signed;
		input reg signed [31:0] inp;
		sv2v_cast_32_signed = inp;
	endfunction
	generate
		for (_gv_lane_2 = 0; _gv_lane_2 < sv2v_cast_32_signed(NUM_LANES); _gv_lane_2 = _gv_lane_2 + 1) begin : gen_num_lanes
			localparam lane = _gv_lane_2;
			localparam [31:0] LANE = $unsigned(lane);
			localparam [0:4] ACTIVE_FORMATS = fpnew_pkg_get_lane_formats(Width, FpFmtConfig, LANE);
			localparam [0:3] ACTIVE_INT_FORMATS = fpnew_pkg_get_lane_int_formats(Width, FpFmtConfig, IntFmtConfig, LANE);
			localparam [31:0] MAX_WIDTH = fpnew_pkg_max_fp_width(ACTIVE_FORMATS);
			localparam [0:4] CONV_FORMATS = fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, LANE);
			localparam [0:3] CONV_INT_FORMATS = fpnew_pkg_get_conv_lane_int_formats(Width, FpFmtConfig, IntFmtConfig, LANE);
			localparam [31:0] CONV_WIDTH = fpnew_pkg_max_fp_width(CONV_FORMATS);
			localparam [0:4] LANE_FORMATS = (OpGroup == 2'd3 ? CONV_FORMATS : ACTIVE_FORMATS);
			localparam [31:0] LANE_WIDTH = (OpGroup == 2'd3 ? CONV_WIDTH : MAX_WIDTH);
			wire [LANE_WIDTH - 1:0] local_result;
			if ((lane == 0) || (EnableVectors & !((OpGroup == 2'd1) && (lane >= NUM_DIVSQRT_LANES)))) begin : active_lane
				wire in_valid;
				wire out_valid;
				wire out_ready;
				reg [(NUM_OPERANDS * LANE_WIDTH) - 1:0] local_operands;
				wire [LANE_WIDTH - 1:0] op_result;
				wire [4:0] op_status;
				assign in_valid = in_valid_i & ((lane == 0) | vectorial_op);
				always @(*) begin : prepare_input
					if (_sv2v_0)
						;
					begin : sv2v_autoblock_11
						reg [31:0] i;
						for (i = 0; i < NUM_OPERANDS; i = i + 1)
							if (i == 2)
								local_operands[i * (OpGroup == 2'd3 ? fpnew_pkg_max_fp_width(fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))) : fpnew_pkg_max_fp_width(fpnew_pkg_get_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))))+:(OpGroup == 2'd3 ? fpnew_pkg_max_fp_width(fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))) : fpnew_pkg_max_fp_width(fpnew_pkg_get_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))))] = operands_i[i * Width+:Width] >> (LANE * fpnew_pkg_fp_width((op_i == sv2v_cast_4CD2E(15) ? src_fmt_i : dst_fmt_i)));
							else
								local_operands[i * (OpGroup == 2'd3 ? fpnew_pkg_max_fp_width(fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))) : fpnew_pkg_max_fp_width(fpnew_pkg_get_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))))+:(OpGroup == 2'd3 ? fpnew_pkg_max_fp_width(fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))) : fpnew_pkg_max_fp_width(fpnew_pkg_get_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))))] = operands_i[i * Width+:Width] >> (LANE * fpnew_pkg_fp_width(src_fmt_i));
					end
					if (OpGroup == 2'd3) begin
						if (op_i == sv2v_cast_4CD2E(12))
							local_operands[0+:(OpGroup == 2'd3 ? fpnew_pkg_max_fp_width(fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))) : fpnew_pkg_max_fp_width(fpnew_pkg_get_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))))] = operands_i[0+:Width] >> (LANE * fpnew_pkg_int_width(int_fmt_i));
						else if (op_i == sv2v_cast_4CD2E(10)) begin
							if ((vectorial_op && op_mod_i) && is_up_cast)
								local_operands[0+:(OpGroup == 2'd3 ? fpnew_pkg_max_fp_width(fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))) : fpnew_pkg_max_fp_width(fpnew_pkg_get_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))))] = operands_i[0+:Width] >> ((LANE * fpnew_pkg_fp_width(src_fmt_i)) + (MAX_FP_WIDTH / 2));
						end
						else if (dst_is_cpk) begin
							if (lane == 1)
								local_operands[0+:(OpGroup == 2'd3 ? fpnew_pkg_max_fp_width(fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))) : fpnew_pkg_max_fp_width(fpnew_pkg_get_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))))] = operands_i[Width + (LANE_WIDTH - 1)-:LANE_WIDTH];
						end
					end
				end
				if (OpGroup == 2'd0) begin : lane_instance
					fpnew_fma_multi_B5D6B_2D261 #(
						.AuxType_AUX_BITS(AUX_BITS),
						.FpFmtConfig(LANE_FORMATS),
						.NumPipeRegs(NumPipeRegs),
						.PipeConfig(PipeConfig)
					) i_fpnew_fma_multi(
						.clk_i(clk_i),
						.rst_ni(rst_ni),
						.operands_i(local_operands),
						.is_boxed_i(is_boxed_i),
						.rnd_mode_i(rnd_mode_i),
						.op_i(op_i),
						.op_mod_i(op_mod_i),
						.src_fmt_i(src_fmt_i),
						.src2_fmt_i((op_i == sv2v_cast_4CD2E(15) ? src_fmt_i : dst_fmt_i)),
						.dst_fmt_i(dst_fmt_i),
						.tag_i(tag_i),
						.mask_i(simd_mask_i[lane]),
						.aux_i(aux_data),
						.in_valid_i(in_valid),
						.in_ready_o(lane_in_ready[lane]),
						.flush_i(flush_i),
						.result_o(op_result),
						.status_o(op_status),
						.extension_bit_o(lane_ext_bit[lane]),
						.tag_o(lane_tags[lane]),
						.mask_o(lane_masks[lane]),
						.aux_o(lane_aux[lane * AUX_BITS+:AUX_BITS]),
						.out_valid_o(out_valid),
						.out_ready_i(out_ready),
						.busy_o(lane_busy[lane]),
						.reg_ena_i(reg_ena_i),
						.early_out_valid_o(lane_early_out_valid[lane])
					);
				end
				else if (OpGroup == 2'd1) begin : lane_instance
					if (((DivSqrtSel == 2'd1) && LANE_FORMATS[0]) && (LANE_FORMATS[1:4] == {4 {1'sb0}})) begin : gen_th32_e906_divsqrt
						fpnew_divsqrt_th_32_3DF01_FC8AC #(
							.AuxType_AUX_BITS(AUX_BITS),
							.NumPipeRegs(NumPipeRegs),
							.PipeConfig(PipeConfig)
						) i_fpnew_divsqrt_multi_th(
							.clk_i(clk_i),
							.rst_ni(rst_ni),
							.operands_i(local_operands[0+:(OpGroup == 2'd3 ? fpnew_pkg_max_fp_width(fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))) : fpnew_pkg_max_fp_width(fpnew_pkg_get_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2))))) * 2]),
							.is_boxed_i(is_boxed_2op),
							.rnd_mode_i(rnd_mode_i),
							.op_i(op_i),
							.tag_i(tag_i),
							.mask_i(simd_mask_i[lane]),
							.aux_i(aux_data),
							.in_valid_i(in_valid),
							.in_ready_o(lane_in_ready[lane]),
							.flush_i(flush_i),
							.result_o(op_result),
							.status_o(op_status),
							.extension_bit_o(lane_ext_bit[lane]),
							.tag_o(lane_tags[lane]),
							.mask_o(lane_masks[lane]),
							.aux_o(lane_aux[lane * AUX_BITS+:AUX_BITS]),
							.out_valid_o(out_valid),
							.out_ready_i(out_ready),
							.busy_o(lane_busy[lane]),
							.reg_ena_i(reg_ena_i),
							.early_out_valid_o(lane_early_out_valid[lane])
						);
					end
					else if (DivSqrtSel == 2'd2) begin : gen_thmulti_c910_divsqrt
						fpnew_divsqrt_th_64_multi_6575A_19233 #(
							.AuxType_AUX_BITS(AUX_BITS),
							.FpFmtConfig(LANE_FORMATS),
							.NumPipeRegs(NumPipeRegs),
							.PipeConfig(PipeConfig)
						) i_fpnew_divsqrt_th_64_c910(
							.clk_i(clk_i),
							.rst_ni(rst_ni),
							.operands_i(local_operands[0+:(OpGroup == 2'd3 ? fpnew_pkg_max_fp_width(fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))) : fpnew_pkg_max_fp_width(fpnew_pkg_get_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2))))) * 2]),
							.is_boxed_i(is_boxed_2op),
							.rnd_mode_i(rnd_mode_i),
							.op_i(op_i),
							.dst_fmt_i(dst_fmt_i),
							.tag_i(tag_i),
							.mask_i(simd_mask_i[lane]),
							.aux_i(aux_data),
							.vectorial_op_i(vectorial_op),
							.in_valid_i(in_valid),
							.in_ready_o(lane_in_ready[lane]),
							.divsqrt_done_o(divsqrt_done[lane]),
							.simd_synch_done_i(simd_synch_done),
							.divsqrt_ready_o(divsqrt_ready[lane]),
							.simd_synch_rdy_i(simd_synch_rdy),
							.flush_i(flush_i),
							.result_o(op_result),
							.status_o(op_status),
							.extension_bit_o(lane_ext_bit[lane]),
							.tag_o(lane_tags[lane]),
							.mask_o(lane_masks[lane]),
							.aux_o(lane_aux[lane * AUX_BITS+:AUX_BITS]),
							.out_valid_o(out_valid),
							.out_ready_i(out_ready),
							.busy_o(lane_busy[lane]),
							.reg_ena_i(reg_ena_i),
							.early_out_valid_o(lane_early_out_valid[lane])
						);
					end
					else begin : gen_pulp_divsqrt
						fpnew_divsqrt_multi_E225A_B8CF6 #(
							.AuxType_AUX_BITS(AUX_BITS),
							.FpFmtConfig(LANE_FORMATS),
							.NumPipeRegs(NumPipeRegs),
							.PipeConfig(PipeConfig)
						) i_fpnew_divsqrt_multi(
							.clk_i(clk_i),
							.rst_ni(rst_ni),
							.operands_i(local_operands[0+:(OpGroup == 2'd3 ? fpnew_pkg_max_fp_width(fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))) : fpnew_pkg_max_fp_width(fpnew_pkg_get_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2))))) * 2]),
							.is_boxed_i(is_boxed_2op),
							.rnd_mode_i(rnd_mode_i),
							.op_i(op_i),
							.dst_fmt_i(dst_fmt_i),
							.tag_i(tag_i),
							.mask_i(simd_mask_i[lane]),
							.aux_i(aux_data),
							.vectorial_op_i(vectorial_op),
							.in_valid_i(in_valid),
							.in_ready_o(lane_in_ready[lane]),
							.divsqrt_done_o(divsqrt_done[lane]),
							.simd_synch_done_i(simd_synch_done),
							.divsqrt_ready_o(divsqrt_ready[lane]),
							.simd_synch_rdy_i(simd_synch_rdy),
							.flush_i(flush_i),
							.result_o(op_result),
							.status_o(op_status),
							.extension_bit_o(lane_ext_bit[lane]),
							.tag_o(lane_tags[lane]),
							.mask_o(lane_masks[lane]),
							.aux_o(lane_aux[lane * AUX_BITS+:AUX_BITS]),
							.out_valid_o(out_valid),
							.out_ready_i(out_ready),
							.busy_o(lane_busy[lane]),
							.reg_ena_i(reg_ena_i),
							.early_out_valid_o(lane_early_out_valid[lane])
						);
					end
				end
				else if (OpGroup == 2'd2) begin
					;
				end
				else if (OpGroup == 2'd3) begin : lane_instance
					fpnew_cast_multi_2E827_67072 #(
						.AuxType_AUX_BITS(AUX_BITS),
						.FpFmtConfig(LANE_FORMATS),
						.IntFmtConfig(CONV_INT_FORMATS),
						.NumPipeRegs(NumPipeRegs),
						.PipeConfig(PipeConfig)
					) i_fpnew_cast_multi(
						.clk_i(clk_i),
						.rst_ni(rst_ni),
						.operands_i(local_operands[0+:(OpGroup == 2'd3 ? fpnew_pkg_max_fp_width(fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))) : fpnew_pkg_max_fp_width(fpnew_pkg_get_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))))]),
						.is_boxed_i(is_boxed_1op),
						.rnd_mode_i(rnd_mode_i),
						.op_i(op_i),
						.op_mod_i(op_mod_i),
						.src_fmt_i(src_fmt_i),
						.dst_fmt_i(dst_fmt_i),
						.int_fmt_i(int_fmt_i),
						.tag_i(tag_i),
						.mask_i(simd_mask_i[lane]),
						.aux_i(aux_data),
						.in_valid_i(in_valid),
						.in_ready_o(lane_in_ready[lane]),
						.flush_i(flush_i),
						.result_o(op_result),
						.status_o(op_status),
						.extension_bit_o(lane_ext_bit[lane]),
						.tag_o(lane_tags[lane]),
						.mask_o(lane_masks[lane]),
						.aux_o(lane_aux[lane * AUX_BITS+:AUX_BITS]),
						.out_valid_o(out_valid),
						.out_ready_i(out_ready),
						.busy_o(lane_busy[lane]),
						.reg_ena_i(reg_ena_i),
						.early_out_valid_o(lane_early_out_valid[lane])
					);
				end
				assign out_ready = out_ready_i & ((lane == 0) | result_is_vector);
				assign lane_out_valid[lane] = out_valid & ((lane == 0) | result_is_vector);
				assign local_result = (lane_out_valid[lane] | ExtRegEna ? op_result : {(OpGroup == 2'd3 ? fpnew_pkg_max_fp_width(sv2v_cast_F930B(fpnew_pkg_get_conv_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2))))) : fpnew_pkg_max_fp_width(sv2v_cast_F930B(fpnew_pkg_get_lane_formats(Width, FpFmtConfig, sv2v_cast_32($unsigned(_gv_lane_2)))))) {lane_ext_bit[0]}});
				assign lane_status[lane * 5+:5] = (lane_out_valid[lane] | ExtRegEna ? op_status : {5 {1'sb0}});
			end
			else begin : inactive_lane
				assign lane_out_valid[lane] = 1'b0;
				assign lane_in_ready[lane] = 1'b0;
				assign lane_aux[lane * AUX_BITS+:AUX_BITS] = 1'b0;
				assign lane_masks[lane] = 1'b1;
				assign lane_tags[lane] = 1'b0;
				assign divsqrt_done[lane] = 1'b0;
				assign divsqrt_ready[lane] = 1'b0;
				assign lane_ext_bit[lane] = 1'b1;
				assign local_result = {LANE_WIDTH {lane_ext_bit[0]}};
				assign lane_status[lane * 5+:5] = 1'sb0;
				assign lane_busy[lane] = 1'b0;
			end
			genvar _gv_fmt_10;
			for (_gv_fmt_10 = 0; _gv_fmt_10 < NUM_FORMATS; _gv_fmt_10 = _gv_fmt_10 + 1) begin : pack_fp_result
				localparam fmt = _gv_fmt_10;
				localparam [31:0] FP_WIDTH = fpnew_pkg_fp_width(sv2v_cast_5D882(fmt));
				if (ACTIVE_FORMATS[fmt]) begin : genblk1
					assign fmt_slice_result[(fmt * Width) + ((((LANE + 1) * FP_WIDTH) - 1) >= (LANE * FP_WIDTH) ? ((LANE + 1) * FP_WIDTH) - 1 : ((((LANE + 1) * FP_WIDTH) - 1) + ((((LANE + 1) * FP_WIDTH) - 1) >= (LANE * FP_WIDTH) ? ((((LANE + 1) * FP_WIDTH) - 1) - (LANE * FP_WIDTH)) + 1 : ((LANE * FP_WIDTH) - (((LANE + 1) * FP_WIDTH) - 1)) + 1)) - 1)-:((((LANE + 1) * FP_WIDTH) - 1) >= (LANE * FP_WIDTH) ? ((((LANE + 1) * FP_WIDTH) - 1) - (LANE * FP_WIDTH)) + 1 : ((LANE * FP_WIDTH) - (((LANE + 1) * FP_WIDTH) - 1)) + 1)] = local_result[FP_WIDTH - 1:0];
				end
				else if (((LANE + 1) * FP_WIDTH) <= Width) begin : genblk1
					assign fmt_slice_result[(fmt * Width) + ((((LANE + 1) * FP_WIDTH) - 1) >= (LANE * FP_WIDTH) ? ((LANE + 1) * FP_WIDTH) - 1 : ((((LANE + 1) * FP_WIDTH) - 1) + ((((LANE + 1) * FP_WIDTH) - 1) >= (LANE * FP_WIDTH) ? ((((LANE + 1) * FP_WIDTH) - 1) - (LANE * FP_WIDTH)) + 1 : ((LANE * FP_WIDTH) - (((LANE + 1) * FP_WIDTH) - 1)) + 1)) - 1)-:((((LANE + 1) * FP_WIDTH) - 1) >= (LANE * FP_WIDTH) ? ((((LANE + 1) * FP_WIDTH) - 1) - (LANE * FP_WIDTH)) + 1 : ((LANE * FP_WIDTH) - (((LANE + 1) * FP_WIDTH) - 1)) + 1)] = {((((LANE + 1) * FP_WIDTH) - 1) >= (LANE * FP_WIDTH) ? ((((LANE + 1) * FP_WIDTH) - 1) - (LANE * FP_WIDTH)) + 1 : ((LANE * FP_WIDTH) - (((LANE + 1) * FP_WIDTH) - 1)) + 1) {lane_ext_bit[LANE]}};
				end
				else if ((LANE * FP_WIDTH) < Width) begin : genblk1
					assign fmt_slice_result[(fmt * Width) + ((Width - 1) >= (LANE * FP_WIDTH) ? Width - 1 : ((Width - 1) + ((Width - 1) >= (LANE * FP_WIDTH) ? ((Width - 1) - (LANE * FP_WIDTH)) + 1 : ((LANE * FP_WIDTH) - (Width - 1)) + 1)) - 1)-:((Width - 1) >= (LANE * FP_WIDTH) ? ((Width - 1) - (LANE * FP_WIDTH)) + 1 : ((LANE * FP_WIDTH) - (Width - 1)) + 1)] = {((Width - 1) >= (LANE * FP_WIDTH) ? ((Width - 1) - (LANE * FP_WIDTH)) + 1 : ((LANE * FP_WIDTH) - (Width - 1)) + 1) {lane_ext_bit[LANE]}};
				end
			end
			if (OpGroup == 2'd3) begin : int_results_enabled
				genvar _gv_ifmt_6;
				for (_gv_ifmt_6 = 0; _gv_ifmt_6 < NUM_INT_FORMATS; _gv_ifmt_6 = _gv_ifmt_6 + 1) begin : pack_int_result
					localparam ifmt = _gv_ifmt_6;
					localparam [31:0] INT_WIDTH = fpnew_pkg_int_width(sv2v_cast_CDB06(ifmt));
					if (ACTIVE_INT_FORMATS[ifmt]) begin : genblk1
						assign ifmt_slice_result[(ifmt * Width) + ((((LANE + 1) * INT_WIDTH) - 1) >= (LANE * INT_WIDTH) ? ((LANE + 1) * INT_WIDTH) - 1 : ((((LANE + 1) * INT_WIDTH) - 1) + ((((LANE + 1) * INT_WIDTH) - 1) >= (LANE * INT_WIDTH) ? ((((LANE + 1) * INT_WIDTH) - 1) - (LANE * INT_WIDTH)) + 1 : ((LANE * INT_WIDTH) - (((LANE + 1) * INT_WIDTH) - 1)) + 1)) - 1)-:((((LANE + 1) * INT_WIDTH) - 1) >= (LANE * INT_WIDTH) ? ((((LANE + 1) * INT_WIDTH) - 1) - (LANE * INT_WIDTH)) + 1 : ((LANE * INT_WIDTH) - (((LANE + 1) * INT_WIDTH) - 1)) + 1)] = local_result[INT_WIDTH - 1:0];
					end
					else if (((LANE + 1) * INT_WIDTH) <= Width) begin : genblk1
						assign ifmt_slice_result[(ifmt * Width) + ((((LANE + 1) * INT_WIDTH) - 1) >= (LANE * INT_WIDTH) ? ((LANE + 1) * INT_WIDTH) - 1 : ((((LANE + 1) * INT_WIDTH) - 1) + ((((LANE + 1) * INT_WIDTH) - 1) >= (LANE * INT_WIDTH) ? ((((LANE + 1) * INT_WIDTH) - 1) - (LANE * INT_WIDTH)) + 1 : ((LANE * INT_WIDTH) - (((LANE + 1) * INT_WIDTH) - 1)) + 1)) - 1)-:((((LANE + 1) * INT_WIDTH) - 1) >= (LANE * INT_WIDTH) ? ((((LANE + 1) * INT_WIDTH) - 1) - (LANE * INT_WIDTH)) + 1 : ((LANE * INT_WIDTH) - (((LANE + 1) * INT_WIDTH) - 1)) + 1)] = 1'sb0;
					end
					else if ((LANE * INT_WIDTH) < Width) begin : genblk1
						assign ifmt_slice_result[(ifmt * Width) + ((Width - 1) >= (LANE * INT_WIDTH) ? Width - 1 : ((Width - 1) + ((Width - 1) >= (LANE * INT_WIDTH) ? ((Width - 1) - (LANE * INT_WIDTH)) + 1 : ((LANE * INT_WIDTH) - (Width - 1)) + 1)) - 1)-:((Width - 1) >= (LANE * INT_WIDTH) ? ((Width - 1) - (LANE * INT_WIDTH)) + 1 : ((LANE * INT_WIDTH) - (Width - 1)) + 1)] = 1'sb0;
					end
				end
			end
		end
	endgenerate
	genvar _gv_fmt_11;
	generate
		for (_gv_fmt_11 = 0; _gv_fmt_11 < NUM_FORMATS; _gv_fmt_11 = _gv_fmt_11 + 1) begin : extend_fp_result
			localparam fmt = _gv_fmt_11;
			localparam [31:0] FP_WIDTH = fpnew_pkg_fp_width(sv2v_cast_5D882(fmt));
			if ((NUM_LANES * FP_WIDTH) < Width) begin : genblk1
				assign fmt_slice_result[(fmt * Width) + ((Width - 1) >= (NUM_LANES * FP_WIDTH) ? Width - 1 : ((Width - 1) + ((Width - 1) >= (NUM_LANES * FP_WIDTH) ? ((Width - 1) - (NUM_LANES * FP_WIDTH)) + 1 : ((NUM_LANES * FP_WIDTH) - (Width - 1)) + 1)) - 1)-:((Width - 1) >= (NUM_LANES * FP_WIDTH) ? ((Width - 1) - (NUM_LANES * FP_WIDTH)) + 1 : ((NUM_LANES * FP_WIDTH) - (Width - 1)) + 1)] = {((Width - 1) >= (NUM_LANES * FP_WIDTH) ? ((Width - 1) - (NUM_LANES * FP_WIDTH)) + 1 : ((NUM_LANES * FP_WIDTH) - (Width - 1)) + 1) {lane_ext_bit[0]}};
			end
		end
	endgenerate
	genvar _gv_ifmt_7;
	generate
		for (_gv_ifmt_7 = 0; _gv_ifmt_7 < NUM_INT_FORMATS; _gv_ifmt_7 = _gv_ifmt_7 + 1) begin : extend_or_mute_int_result
			localparam ifmt = _gv_ifmt_7;
			if (OpGroup != 2'd3) begin : mute_int_result
				assign ifmt_slice_result[ifmt * Width+:Width] = 1'sb0;
			end
			else begin : extend_int_result
				localparam [31:0] INT_WIDTH = fpnew_pkg_int_width(sv2v_cast_CDB06(ifmt));
				if ((NUM_LANES * INT_WIDTH) < Width) begin : genblk1
					assign ifmt_slice_result[(ifmt * Width) + ((Width - 1) >= (NUM_LANES * INT_WIDTH) ? Width - 1 : ((Width - 1) + ((Width - 1) >= (NUM_LANES * INT_WIDTH) ? ((Width - 1) - (NUM_LANES * INT_WIDTH)) + 1 : ((NUM_LANES * INT_WIDTH) - (Width - 1)) + 1)) - 1)-:((Width - 1) >= (NUM_LANES * INT_WIDTH) ? ((Width - 1) - (NUM_LANES * INT_WIDTH)) + 1 : ((NUM_LANES * INT_WIDTH) - (Width - 1)) + 1)] = 1'sb0;
				end
			end
		end
		if (OpGroup == 2'd3) begin : target_regs
			reg [(0 >= NumPipeRegs ? ((1 - NumPipeRegs) * Width) + ((NumPipeRegs * Width) - 1) : ((NumPipeRegs + 1) * Width) - 1):(0 >= NumPipeRegs ? NumPipeRegs * Width : 0)] byp_pipe_target_q;
			reg [(0 >= NumPipeRegs ? ((1 - NumPipeRegs) * 3) + ((NumPipeRegs * 3) - 1) : ((NumPipeRegs + 1) * 3) - 1):(0 >= NumPipeRegs ? NumPipeRegs * 3 : 0)] byp_pipe_aux_q;
			reg [0:NumPipeRegs] byp_pipe_valid_q;
			wire [0:NumPipeRegs] byp_pipe_ready;
			wire [Width * 1:1] sv2v_tmp_341F5;
			assign sv2v_tmp_341F5 = conv_target_d;
			always @(*) byp_pipe_target_q[(0 >= NumPipeRegs ? 0 : NumPipeRegs) * Width+:Width] = sv2v_tmp_341F5;
			wire [3:1] sv2v_tmp_5E9D8;
			assign sv2v_tmp_5E9D8 = target_aux_d;
			always @(*) byp_pipe_aux_q[(0 >= NumPipeRegs ? 0 : NumPipeRegs) * 3+:3] = sv2v_tmp_5E9D8;
			wire [1:1] sv2v_tmp_967FD;
			assign sv2v_tmp_967FD = in_valid_i & vectorial_op;
			always @(*) byp_pipe_valid_q[0] = sv2v_tmp_967FD;
			genvar _gv_i_18;
			for (_gv_i_18 = 0; _gv_i_18 < NumPipeRegs; _gv_i_18 = _gv_i_18 + 1) begin : gen_bypass_pipeline
				localparam i = _gv_i_18;
				wire reg_ena;
				assign byp_pipe_ready[i] = byp_pipe_ready[i + 1] | ~byp_pipe_valid_q[i + 1];
				always @(posedge clk_i or negedge rst_ni)
					if (!rst_ni)
						byp_pipe_valid_q[i + 1] <= 1'b0;
					else
						byp_pipe_valid_q[i + 1] <= (flush_i ? 1'b0 : (byp_pipe_ready[i] ? byp_pipe_valid_q[i] : byp_pipe_valid_q[i + 1]));
				assign reg_ena = (byp_pipe_ready[i] & byp_pipe_valid_q[i]) | reg_ena_i[i];
				always @(posedge clk_i or negedge rst_ni)
					if (!rst_ni)
						byp_pipe_target_q[(0 >= NumPipeRegs ? i + 1 : NumPipeRegs - (i + 1)) * Width+:Width] <= 1'sb0;
					else
						byp_pipe_target_q[(0 >= NumPipeRegs ? i + 1 : NumPipeRegs - (i + 1)) * Width+:Width] <= (reg_ena ? byp_pipe_target_q[(0 >= NumPipeRegs ? i : NumPipeRegs - i) * Width+:Width] : byp_pipe_target_q[(0 >= NumPipeRegs ? i + 1 : NumPipeRegs - (i + 1)) * Width+:Width]);
				always @(posedge clk_i or negedge rst_ni)
					if (!rst_ni)
						byp_pipe_aux_q[(0 >= NumPipeRegs ? i + 1 : NumPipeRegs - (i + 1)) * 3+:3] <= 1'sb0;
					else
						byp_pipe_aux_q[(0 >= NumPipeRegs ? i + 1 : NumPipeRegs - (i + 1)) * 3+:3] <= (reg_ena ? byp_pipe_aux_q[(0 >= NumPipeRegs ? i : NumPipeRegs - i) * 3+:3] : byp_pipe_aux_q[(0 >= NumPipeRegs ? i + 1 : NumPipeRegs - (i + 1)) * 3+:3]);
			end
			assign byp_pipe_ready[NumPipeRegs] = out_ready_i & result_is_vector;
			assign conv_target_q = byp_pipe_target_q[(0 >= NumPipeRegs ? NumPipeRegs : NumPipeRegs - NumPipeRegs) * Width+:Width];
			assign {result_vec_op, result_is_cpk} = byp_pipe_aux_q[(0 >= NumPipeRegs ? NumPipeRegs : NumPipeRegs - NumPipeRegs) * 3+:3];
		end
		else begin : no_conv
			assign {result_vec_op, result_is_cpk} = 1'sb0;
			assign conv_target_q = 1'sb0;
		end
		if ((DivSqrtSel != 2'd1) && !ExtRegEna) begin : genblk7
			assign simd_synch_rdy = (EnableVectors ? &divsqrt_ready[NUM_DIVSQRT_LANES - 1:0] : divsqrt_ready[0]);
			assign simd_synch_done = (EnableVectors ? &divsqrt_done[NUM_DIVSQRT_LANES - 1:0] : divsqrt_done[0]);
		end
		else begin : genblk7
			assign simd_synch_rdy = 1'sb0;
			assign simd_synch_done = 1'sb0;
		end
	endgenerate
	assign {result_fmt_is_int, result_is_vector, result_fmt} = lane_aux[0+:AUX_BITS];
	assign result_o = (result_fmt_is_int ? ifmt_slice_result[result_fmt * Width+:Width] : fmt_slice_result[result_fmt * Width+:Width]);
	assign extension_bit_o = lane_ext_bit[0];
	assign tag_o = lane_tags[0];
	assign busy_o = |lane_busy;
	assign early_out_valid_o = |lane_early_out_valid;
	assign out_valid_o = lane_out_valid[0];
	always @(*) begin : output_processing
		reg [4:0] temp_status;
		if (_sv2v_0)
			;
		temp_status = 1'sb0;
		begin : sv2v_autoblock_12
			reg signed [31:0] i;
			for (i = 0; i < sv2v_cast_32_signed(NUM_LANES); i = i + 1)
				temp_status = temp_status | (lane_status[i * 5+:5] & {5 {lane_masks[i]}});
		end
		status_o = temp_status;
	end
	initial _sv2v_0 = 0;
endmodule
module fpnew_rounding (
	abs_value_i,
	sign_i,
	round_sticky_bits_i,
	rnd_mode_i,
	effective_subtraction_i,
	abs_rounded_o,
	sign_o,
	exact_zero_o
);
	reg _sv2v_0;
	parameter [31:0] AbsWidth = 2;
	input wire [AbsWidth - 1:0] abs_value_i;
	input wire sign_i;
	input wire [1:0] round_sticky_bits_i;
	input wire [2:0] rnd_mode_i;
	input wire effective_subtraction_i;
	output wire [AbsWidth - 1:0] abs_rounded_o;
	output wire sign_o;
	output wire exact_zero_o;
	reg round_up;
	localparam [0:0] fpnew_pkg_DONT_CARE = 1'b1;
	always @(*) begin : rounding_decision
		if (_sv2v_0)
			;
		(* full_case, parallel_case *)
		case (rnd_mode_i)
			3'b000:
				(* full_case, parallel_case *)
				case (round_sticky_bits_i)
					2'b00, 2'b01: round_up = 1'b0;
					2'b10: round_up = abs_value_i[0];
					2'b11: round_up = 1'b1;
					default: round_up = fpnew_pkg_DONT_CARE;
				endcase
			3'b001: round_up = 1'b0;
			3'b010: round_up = (|round_sticky_bits_i ? sign_i : 1'b0);
			3'b011: round_up = (|round_sticky_bits_i ? ~sign_i : 1'b0);
			3'b100: round_up = round_sticky_bits_i[1];
			3'b101: round_up = ~abs_value_i[0] & |round_sticky_bits_i;
			default: round_up = fpnew_pkg_DONT_CARE;
		endcase
	end
	assign abs_rounded_o = abs_value_i + round_up;
	assign exact_zero_o = (abs_value_i == {AbsWidth {1'sb0}}) && (round_sticky_bits_i == {2 {1'sb0}});
	assign sign_o = (exact_zero_o && effective_subtraction_i ? rnd_mode_i == 3'b010 : sign_i);
	initial _sv2v_0 = 0;
endmodule
module fpnew_top_8A78A (
	clk_i,
	rst_ni,
	operands_i,
	rnd_mode_i,
	op_i,
	op_mod_i,
	src_fmt_i,
	dst_fmt_i,
	int_fmt_i,
	vectorial_op_i,
	tag_i,
	simd_mask_i,
	in_valid_i,
	in_ready_o,
	flush_i,
	result_o,
	status_o,
	tag_o,
	out_valid_o,
	out_ready_i,
	busy_o,
	early_valid_o
);
	reg _sv2v_0;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	localparam [31:0] fpnew_pkg_NUM_INT_FORMATS = 4;
	localparam [42:0] fpnew_pkg_RV64D_Xsflt = 43'h000000207ff;
	parameter [42:0] Features = fpnew_pkg_RV64D_Xsflt;
	localparam [31:0] fpnew_pkg_NUM_OPGROUPS = 4;
	function automatic [159:0] sv2v_cast_C3475;
		input reg [159:0] inp;
		sv2v_cast_C3475 = inp;
	endfunction
	function automatic [((32'd4 * 32'd5) * 32) - 1:0] sv2v_cast_52F10;
		input reg [((32'd4 * 32'd5) * 32) - 1:0] inp;
		sv2v_cast_52F10 = inp;
	endfunction
	function automatic [((32'd4 * 32'd5) * 2) - 1:0] sv2v_cast_18D94;
		input reg [((32'd4 * 32'd5) * 2) - 1:0] inp;
		sv2v_cast_18D94 = inp;
	endfunction
	localparam [(((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 32) + ((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 2)) + 1:0] fpnew_pkg_DEFAULT_NOREGS = {sv2v_cast_52F10({fpnew_pkg_NUM_OPGROUPS {sv2v_cast_C3475(0)}}), sv2v_cast_18D94({{fpnew_pkg_NUM_FP_FORMATS {2'd1}}, {fpnew_pkg_NUM_FP_FORMATS {2'd2}}, {fpnew_pkg_NUM_FP_FORMATS {2'd1}}, {fpnew_pkg_NUM_FP_FORMATS {2'd2}}}), 2'd0};
	parameter [(((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 32) + ((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 2)) + 1:0] Implementation = fpnew_pkg_DEFAULT_NOREGS;
	parameter [1:0] DivSqrtSel = 2'd2;
	parameter [31:0] TrueSIMDClass = 0;
	parameter [31:0] EnableSIMDMask = 0;
	localparam [31:0] fpnew_pkg_FP_FORMAT_BITS = 3;
	localparam [319:0] fpnew_pkg_FP_ENCODINGS = 320'h8000000170000000b00000034000000050000000a00000005000000020000000800000007;
	function automatic [31:0] fpnew_pkg_fp_width;
		input reg [2:0] fmt;
		fpnew_pkg_fp_width = (fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] + fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32]) + 1;
	endfunction
	function automatic signed [31:0] fpnew_pkg_maximum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		fpnew_pkg_maximum = (a > b ? a : b);
	endfunction
	function automatic [2:0] sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_cast_5D882 = inp;
	endfunction
	function automatic [31:0] fpnew_pkg_max_fp_width;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = 0;
			begin : sv2v_autoblock_1
				reg [31:0] i;
				for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i])
						res = $unsigned(fpnew_pkg_maximum(res, fpnew_pkg_fp_width(sv2v_cast_5D882(i))));
			end
			fpnew_pkg_max_fp_width = res;
		end
	endfunction
	function automatic signed [31:0] fpnew_pkg_minimum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		fpnew_pkg_minimum = (a < b ? a : b);
	endfunction
	function automatic [31:0] fpnew_pkg_min_fp_width;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = fpnew_pkg_max_fp_width(cfg);
			begin : sv2v_autoblock_2
				reg [31:0] i;
				for (i = 0; i < fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i])
						res = $unsigned(fpnew_pkg_minimum(res, fpnew_pkg_fp_width(sv2v_cast_5D882(i))));
			end
			fpnew_pkg_min_fp_width = res;
		end
	endfunction
	function automatic [31:0] fpnew_pkg_max_num_lanes;
		input reg [31:0] width;
		input reg [0:4] cfg;
		input reg vec;
		fpnew_pkg_max_num_lanes = (vec ? width / fpnew_pkg_min_fp_width(cfg) : 1);
	endfunction
	localparam [31:0] NumLanes = fpnew_pkg_max_num_lanes(Features[42-:32], Features[8-:5], Features[10]);
	localparam [31:0] WIDTH = Features[42-:32];
	localparam [31:0] NUM_OPERANDS = 3;
	input wire clk_i;
	input wire rst_ni;
	input wire [(NUM_OPERANDS * WIDTH) - 1:0] operands_i;
	input wire [2:0] rnd_mode_i;
	localparam [31:0] fpnew_pkg_OP_BITS = 4;
	input wire [3:0] op_i;
	input wire op_mod_i;
	input wire [2:0] src_fmt_i;
	input wire [2:0] dst_fmt_i;
	localparam [31:0] fpnew_pkg_INT_FORMAT_BITS = 2;
	input wire [1:0] int_fmt_i;
	input wire vectorial_op_i;
	input wire tag_i;
	input wire [NumLanes - 1:0] simd_mask_i;
	input wire in_valid_i;
	output wire in_ready_o;
	input wire flush_i;
	output wire [WIDTH - 1:0] result_o;
	output wire [4:0] status_o;
	output wire tag_o;
	output wire out_valid_o;
	input wire out_ready_i;
	output wire busy_o;
	output wire early_valid_o;
	localparam [31:0] NUM_OPGROUPS = fpnew_pkg_NUM_OPGROUPS;
	localparam [31:0] NUM_FORMATS = fpnew_pkg_NUM_FP_FORMATS;
	wire [3:0] opgrp_in_ready;
	wire [3:0] opgrp_out_valid;
	wire [3:0] opgrp_out_ready;
	wire [3:0] opgrp_ext;
	wire [3:0] opgrp_busy;
	wire [3:0] opgrp_early_valid;
	wire [((WIDTH + 5) >= 0 ? (4 * (WIDTH + 6)) - 1 : (4 * (1 - (WIDTH + 5))) + (WIDTH + 4)):((WIDTH + 5) >= 0 ? 0 : WIDTH + 5)] opgrp_outputs;
	wire [(NUM_FORMATS * NUM_OPERANDS) - 1:0] is_boxed;
	function automatic [3:0] sv2v_cast_4CD2E;
		input reg [3:0] inp;
		sv2v_cast_4CD2E = inp;
	endfunction
	function automatic [1:0] fpnew_pkg_get_opgroup;
		input reg [3:0] op;
		(* full_case, parallel_case *)
		case (op)
			sv2v_cast_4CD2E(0), sv2v_cast_4CD2E(1), sv2v_cast_4CD2E(2), sv2v_cast_4CD2E(15), sv2v_cast_4CD2E(3): fpnew_pkg_get_opgroup = 2'd0;
			sv2v_cast_4CD2E(4), sv2v_cast_4CD2E(5): fpnew_pkg_get_opgroup = 2'd1;
			sv2v_cast_4CD2E(6), sv2v_cast_4CD2E(7), sv2v_cast_4CD2E(8), sv2v_cast_4CD2E(9): fpnew_pkg_get_opgroup = 2'd2;
			sv2v_cast_4CD2E(10), sv2v_cast_4CD2E(11), sv2v_cast_4CD2E(12), sv2v_cast_4CD2E(13), sv2v_cast_4CD2E(14): fpnew_pkg_get_opgroup = 2'd3;
			default: fpnew_pkg_get_opgroup = 2'd2;
		endcase
	endfunction
	assign in_ready_o = in_valid_i & opgrp_in_ready[fpnew_pkg_get_opgroup(op_i)];
	genvar _gv_fmt_12;
	function automatic signed [31:0] sv2v_cast_32_signed;
		input reg signed [31:0] inp;
		sv2v_cast_32_signed = inp;
	endfunction
	generate
		for (_gv_fmt_12 = 0; _gv_fmt_12 < sv2v_cast_32_signed(NUM_FORMATS); _gv_fmt_12 = _gv_fmt_12 + 1) begin : gen_nanbox_check
			localparam fmt = _gv_fmt_12;
			localparam [31:0] FP_WIDTH = fpnew_pkg_fp_width(sv2v_cast_5D882(fmt));
			if (Features[9] && (FP_WIDTH < WIDTH)) begin : check
				genvar _gv_op_3;
				for (_gv_op_3 = 0; _gv_op_3 < sv2v_cast_32_signed(NUM_OPERANDS); _gv_op_3 = _gv_op_3 + 1) begin : operands
					localparam op = _gv_op_3;
					assign is_boxed[(fmt * NUM_OPERANDS) + op] = (!vectorial_op_i ? operands_i[(op * WIDTH) + ((WIDTH - 1) >= FP_WIDTH ? WIDTH - 1 : ((WIDTH - 1) + ((WIDTH - 1) >= FP_WIDTH ? ((WIDTH - 1) - FP_WIDTH) + 1 : (FP_WIDTH - (WIDTH - 1)) + 1)) - 1)-:((WIDTH - 1) >= FP_WIDTH ? ((WIDTH - 1) - FP_WIDTH) + 1 : (FP_WIDTH - (WIDTH - 1)) + 1)] == {((WIDTH - 1) >= FP_WIDTH ? ((WIDTH - 1) - FP_WIDTH) + 1 : (FP_WIDTH - (WIDTH - 1)) + 1) * 1 {1'sb1}} : 1'b1);
				end
			end
			else begin : no_check
				assign is_boxed[fmt * NUM_OPERANDS+:NUM_OPERANDS] = 1'sb1;
			end
		end
	endgenerate
	wire [NumLanes - 1:0] simd_mask;
	function automatic [0:0] sv2v_cast_1;
		input reg [0:0] inp;
		sv2v_cast_1 = inp;
	endfunction
	assign simd_mask = simd_mask_i | ~{NumLanes {sv2v_cast_1(EnableSIMDMask)}};
	genvar _gv_opgrp_1;
	function automatic [31:0] fpnew_pkg_num_operands;
		input reg [1:0] grp;
		(* full_case, parallel_case *)
		case (grp)
			2'd0: fpnew_pkg_num_operands = 3;
			2'd1: fpnew_pkg_num_operands = 2;
			2'd2: fpnew_pkg_num_operands = 2;
			2'd3: fpnew_pkg_num_operands = 3;
			default: fpnew_pkg_num_operands = 0;
		endcase
	endfunction
	function automatic [1:0] sv2v_cast_2;
		input reg [1:0] inp;
		sv2v_cast_2 = inp;
	endfunction
	generate
		for (_gv_opgrp_1 = 0; _gv_opgrp_1 < sv2v_cast_32_signed(NUM_OPGROUPS); _gv_opgrp_1 = _gv_opgrp_1 + 1) begin : gen_operation_groups
			localparam opgrp = _gv_opgrp_1;
			localparam [31:0] NUM_OPS = fpnew_pkg_num_operands(sv2v_cast_2(opgrp));
			localparam [1:0] OpGroup = sv2v_cast_2(opgrp);
			localparam [0:0] EnableVectors = Features[10];
			localparam [0:4] FpFmtMask = Features[8-:5];
			localparam [0:3] IntFmtMask = Features[3-:fpnew_pkg_NUM_INT_FORMATS];
			localparam [159:0] FmtPipeRegs = Implementation[(((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 32) + (((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 2) + 1)) - ((((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 32) - 1) - (32 * ((3 - opgrp) * fpnew_pkg_NUM_FP_FORMATS)))+:160];
			localparam [9:0] FmtUnitTypes = Implementation[(((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 2) + 1) - ((((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 2) - 1) - (2 * ((3 - opgrp) * fpnew_pkg_NUM_FP_FORMATS)))+:10];
			localparam [1:0] PipeConfig = Implementation[1-:2];
			wire in_valid;
			reg [(NUM_FORMATS * NUM_OPS) - 1:0] input_boxed;
			assign in_valid = in_valid_i & (fpnew_pkg_get_opgroup(op_i) == sv2v_cast_2(opgrp));
			always @(*) begin : slice_inputs
				if (_sv2v_0)
					;
				begin : sv2v_autoblock_3
					reg [31:0] fmt;
					for (fmt = 0; fmt < NUM_FORMATS; fmt = fmt + 1)
						input_boxed[fmt * fpnew_pkg_num_operands(sv2v_cast_2(_gv_opgrp_1))+:fpnew_pkg_num_operands(sv2v_cast_2(_gv_opgrp_1))] = is_boxed[(fmt * NUM_OPERANDS) + (NUM_OPS - 1)-:NUM_OPS];
				end
			end
			fpnew_opgroup_block_37AAD #(
				.OpGroup(OpGroup),
				.Width(WIDTH),
				.EnableVectors(EnableVectors),
				.DivSqrtSel(DivSqrtSel),
				.FpFmtMask(FpFmtMask),
				.IntFmtMask(IntFmtMask),
				.FmtPipeRegs(FmtPipeRegs),
				.FmtUnitTypes(FmtUnitTypes),
				.PipeConfig(PipeConfig),
				.TrueSIMDClass(TrueSIMDClass)
			) i_opgroup_block(
				.clk_i(clk_i),
				.rst_ni(rst_ni),
				.operands_i(operands_i[WIDTH * ((NUM_OPS - 1) - (NUM_OPS - 1))+:WIDTH * NUM_OPS]),
				.is_boxed_i(input_boxed),
				.rnd_mode_i(rnd_mode_i),
				.op_i(op_i),
				.op_mod_i(op_mod_i),
				.src_fmt_i(src_fmt_i),
				.dst_fmt_i(dst_fmt_i),
				.int_fmt_i(int_fmt_i),
				.vectorial_op_i(vectorial_op_i),
				.tag_i(tag_i),
				.simd_mask_i(simd_mask),
				.in_valid_i(in_valid),
				.in_ready_o(opgrp_in_ready[opgrp]),
				.flush_i(flush_i),
				.result_o(opgrp_outputs[((WIDTH + 5) >= 0 ? (opgrp * ((WIDTH + 5) >= 0 ? WIDTH + 6 : 1 - (WIDTH + 5))) + ((WIDTH + 5) >= 0 ? WIDTH + 5 : (WIDTH + 5) - (WIDTH + 5)) : (((opgrp * ((WIDTH + 5) >= 0 ? WIDTH + 6 : 1 - (WIDTH + 5))) + ((WIDTH + 5) >= 0 ? WIDTH + 5 : (WIDTH + 5) - (WIDTH + 5))) + ((WIDTH + 5) >= 6 ? WIDTH + 0 : 7 - (WIDTH + 5))) - 1)-:((WIDTH + 5) >= 6 ? WIDTH + 0 : 7 - (WIDTH + 5))]),
				.status_o(opgrp_outputs[((WIDTH + 5) >= 0 ? (opgrp * ((WIDTH + 5) >= 0 ? WIDTH + 6 : 1 - (WIDTH + 5))) + ((WIDTH + 5) >= 0 ? 5 : WIDTH + 0) : ((opgrp * ((WIDTH + 5) >= 0 ? WIDTH + 6 : 1 - (WIDTH + 5))) + ((WIDTH + 5) >= 0 ? 5 : WIDTH + 0)) + 4)-:5]),
				.extension_bit_o(opgrp_ext[opgrp]),
				.tag_o(opgrp_outputs[(opgrp * ((WIDTH + 5) >= 0 ? WIDTH + 6 : 1 - (WIDTH + 5))) + ((WIDTH + 5) >= 0 ? 0 : WIDTH + 5)]),
				.out_valid_o(opgrp_out_valid[opgrp]),
				.out_ready_i(opgrp_out_ready[opgrp]),
				.busy_o(opgrp_busy[opgrp]),
				.early_valid_o(opgrp_early_valid[opgrp])
			);
		end
	endgenerate
	wire [WIDTH + 5:0] arbiter_output;
	localparam [31:0] sv2v_uu_i_arbiter_NumIn = NUM_OPGROUPS;
	localparam [31:0] sv2v_uu_i_arbiter_IdxWidth = $unsigned(2);
	localparam [sv2v_uu_i_arbiter_IdxWidth - 1:0] sv2v_uu_i_arbiter_ext_rr_i_0 = 1'sb0;
	rr_arb_tree_A5EF3_ED1F7 #(
		.DataType_WIDTH(WIDTH),
		.NumIn(NUM_OPGROUPS),
		.AxiVldRdy(1'b1)
	) i_arbiter(
		.clk_i(clk_i),
		.rst_ni(rst_ni),
		.flush_i(flush_i),
		.rr_i(sv2v_uu_i_arbiter_ext_rr_i_0),
		.req_i(opgrp_out_valid),
		.gnt_o(opgrp_out_ready),
		.data_i(opgrp_outputs),
		.gnt_i(out_ready_i),
		.req_o(out_valid_o),
		.data_o(arbiter_output),
		.idx_o()
	);
	assign result_o = arbiter_output[WIDTH + 5-:((WIDTH + 5) >= 6 ? WIDTH + 0 : 7 - (WIDTH + 5))];
	assign status_o = arbiter_output[5-:5];
	assign tag_o = arbiter_output[0];
	assign early_valid_o = |opgrp_early_valid;
	assign busy_o = |opgrp_busy;
	initial _sv2v_0 = 0;
endmodule
module fpu (
	clk,
	rst,
	start_i,
	flush_i,
	op1_i,
	op2_i,
	op3_i,
	op_code_i,
	rnd_mode_i,
	busy_o,
	result_ready_o,
	result_o,
	exc_nv_o,
	exc_dz_o,
	exc_of_o,
	exc_uf_o,
	exc_nx_o
);
	reg _sv2v_0;
	input wire clk;
	input wire rst;
	input wire start_i;
	input wire flush_i;
	input wire [31:0] op1_i;
	input wire [31:0] op2_i;
	input wire [31:0] op3_i;
	input wire [5:0] op_code_i;
	input wire [2:0] rnd_mode_i;
	output wire busy_o;
	output wire result_ready_o;
	output wire [31:0] result_o;
	output wire exc_nv_o;
	output wire exc_dz_o;
	output wire exc_of_o;
	output wire exc_uf_o;
	output wire exc_nx_o;
	localparam [31:0] W = 32;
	localparam [31:0] fpnew_pkg_NUM_OPGROUPS = 4;
	localparam [31:0] fpnew_pkg_NUM_FP_FORMATS = 5;
	function automatic [159:0] sv2v_cast_C3475;
		input reg [159:0] inp;
		sv2v_cast_C3475 = inp;
	endfunction
	function automatic [((32'd4 * 32'd5) * 32) - 1:0] sv2v_cast_52F10;
		input reg [((32'd4 * 32'd5) * 32) - 1:0] inp;
		sv2v_cast_52F10 = inp;
	endfunction
	function automatic [((32'd4 * 32'd5) * 2) - 1:0] sv2v_cast_18D94;
		input reg [((32'd4 * 32'd5) * 2) - 1:0] inp;
		sv2v_cast_18D94 = inp;
	endfunction
	localparam [(((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 32) + ((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 2)) + 1:0] fpnew_pkg_DEFAULT_NOREGS = {sv2v_cast_52F10({fpnew_pkg_NUM_OPGROUPS {sv2v_cast_C3475(0)}}), sv2v_cast_18D94({{fpnew_pkg_NUM_FP_FORMATS {2'd1}}, {fpnew_pkg_NUM_FP_FORMATS {2'd2}}, {fpnew_pkg_NUM_FP_FORMATS {2'd1}}, {fpnew_pkg_NUM_FP_FORMATS {2'd2}}}), 2'd0};
	localparam [(((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 32) + ((fpnew_pkg_NUM_OPGROUPS * fpnew_pkg_NUM_FP_FORMATS) * 2)) + 1:0] Implementation = fpnew_pkg_DEFAULT_NOREGS;
	localparam [1:0] DivSqrtSel = 2'd2;
	reg pending_r;
	reg inflight_r;
	reg [31:0] op1_r;
	reg [31:0] op2_r;
	reg [31:0] op3_r;
	reg [5:0] opcode_r;
	reg [2:0] rnd_mode_r;
	wire in_ready;
	wire fpu_busy;
	wire fpu_result_valid;
	wire [31:0] fpu_result;
	wire req_valid;
	wire issue_fire;
	wire use_pending;
	wire [31:0] op1_sel;
	wire [31:0] op2_sel;
	wire [31:0] op3_sel;
	wire [5:0] opcode_sel;
	wire [2:0] rnd_mode_sel;
	assign req_valid = pending_r || (start_i && !inflight_r);
	assign issue_fire = req_valid && in_ready;
	assign use_pending = pending_r;
	assign op1_sel = (use_pending ? op1_r : op1_i);
	assign op2_sel = (use_pending ? op2_r : op2_i);
	assign op3_sel = (use_pending ? op3_r : op3_i);
	assign opcode_sel = (use_pending ? opcode_r : op_code_i);
	assign rnd_mode_sel = (use_pending ? rnd_mode_r : rnd_mode_i);
	always @(posedge clk)
		if (rst || flush_i) begin
			pending_r <= 1'b0;
			inflight_r <= 1'b0;
			op1_r <= 1'sb0;
			op2_r <= 1'sb0;
			op3_r <= 1'sb0;
			opcode_r <= 1'sb0;
			rnd_mode_r <= 1'sb0;
		end
		else begin
			if (issue_fire) begin
				if (pending_r) begin
					if (start_i) begin
						pending_r <= 1'b1;
						op1_r <= op1_i;
						op2_r <= op2_i;
						op3_r <= op3_i;
						opcode_r <= op_code_i;
						rnd_mode_r <= rnd_mode_i;
					end
					else
						pending_r <= 1'b0;
				end
				else
					pending_r <= 1'b0;
			end
			else if ((start_i && !pending_r) && !inflight_r) begin
				pending_r <= 1'b1;
				op1_r <= op1_i;
				op2_r <= op2_i;
				op3_r <= op3_i;
				opcode_r <= op_code_i;
				rnd_mode_r <= rnd_mode_i;
			end
			if (issue_fire && fpu_result_valid)
				inflight_r <= inflight_r;
			else if (issue_fire)
				inflight_r <= 1'b1;
			else if (inflight_r && fpu_result_valid)
				inflight_r <= 1'b0;
		end
	localparam [31:0] fpnew_pkg_NUM_INT_FORMATS = 4;
	localparam [42:0] fpnew_pkg_RV32F = 43'h00000010302;
	localparam [42:0] fpnew_pkg_RV64D = 43'h00000020383;
	localparam [42:0] FeaturesCfg = fpnew_pkg_RV32F;
	localparam [4:0] OP_ADD = 5'd0;
	localparam [4:0] OP_SUB = 5'd1;
	localparam [4:0] OP_MUL = 5'd2;
	localparam [4:0] OP_DIV = 5'd3;
	localparam [4:0] OP_SQRT = 5'd4;
	localparam [4:0] OP_MIN = 5'd5;
	localparam [4:0] OP_MAX = 5'd6;
	localparam [4:0] OP_CMP_LE = 5'd7;
	localparam [4:0] OP_CMP_LT = 5'd8;
	localparam [4:0] OP_CMP_EQ = 5'd9;
	localparam [4:0] OP_F2I = 5'd10;
	localparam [4:0] OP_F2IU = 5'd11;
	localparam [4:0] OP_I2F = 5'd12;
	localparam [4:0] OP_I2FU = 5'd13;
	localparam [4:0] OP_FMADD = 5'd14;
	localparam [4:0] OP_FMSUB = 5'd15;
	localparam [4:0] OP_FNMADD = 5'd16;
	localparam [4:0] OP_FNMSUB = 5'd17;
	localparam [4:0] OP_SGNJ = 5'd18;
	localparam [4:0] OP_SGNJN = 5'd19;
	localparam [4:0] OP_SGNJX = 5'd20;
	localparam [4:0] OP_CLASSIFY = 5'd21;
	reg [95:0] operands;
	localparam [31:0] fpnew_pkg_OP_BITS = 4;
	reg [3:0] fp_op;
	reg fp_op_mod;
	localparam [31:0] fpnew_pkg_FP_FORMAT_BITS = 3;
	reg [2:0] fp_src_fmt;
	reg [2:0] fp_dst_fmt;
	wire [4:0] fp_status;
	wire fp_early_valid;
	reg [2:0] fp_rnd_mode;
	localparam [31:0] fpnew_pkg_INT_FORMAT_BITS = 2;
	reg [1:0] fp_int_fmt;
	wire req_fire;
	wire op3_required;
	assign op3_required = (((opcode_sel[4:0] == OP_FMADD) || (opcode_sel[4:0] == OP_FMSUB)) || (opcode_sel[4:0] == OP_FNMADD)) || (opcode_sel[4:0] == OP_FNMSUB);
	assign req_fire = req_valid;
	function automatic [3:0] sv2v_cast_4CD2E;
		input reg [3:0] inp;
		sv2v_cast_4CD2E = inp;
	endfunction
	always @(*) begin
		if (_sv2v_0)
			;
		fp_op = sv2v_cast_4CD2E(2);
		fp_op_mod = 1'b0;
		(* full_case, parallel_case *)
		case (opcode_sel[4:0])
			OP_ADD: begin
				fp_op = sv2v_cast_4CD2E(2);
				fp_op_mod = 1'b0;
			end
			OP_SUB: begin
				fp_op = sv2v_cast_4CD2E(2);
				fp_op_mod = 1'b1;
			end
			OP_MUL: begin
				fp_op = sv2v_cast_4CD2E(3);
				fp_op_mod = 1'b0;
			end
			OP_DIV: begin
				fp_op = sv2v_cast_4CD2E(4);
				fp_op_mod = 1'b0;
			end
			OP_SQRT: begin
				fp_op = sv2v_cast_4CD2E(5);
				fp_op_mod = 1'b0;
			end
			OP_MIN: begin
				fp_op = sv2v_cast_4CD2E(7);
				fp_op_mod = 1'b0;
			end
			OP_MAX: begin
				fp_op = sv2v_cast_4CD2E(7);
				fp_op_mod = 1'b0;
			end
			OP_CMP_LE: begin
				fp_op = sv2v_cast_4CD2E(8);
				fp_op_mod = 1'b0;
			end
			OP_CMP_LT: begin
				fp_op = sv2v_cast_4CD2E(8);
				fp_op_mod = 1'b0;
			end
			OP_CMP_EQ: begin
				fp_op = sv2v_cast_4CD2E(8);
				fp_op_mod = 1'b0;
			end
			OP_F2I: begin
				fp_op = sv2v_cast_4CD2E(11);
				fp_op_mod = 1'b0;
			end
			OP_F2IU: begin
				fp_op = sv2v_cast_4CD2E(11);
				fp_op_mod = 1'b1;
			end
			OP_I2F: begin
				fp_op = sv2v_cast_4CD2E(12);
				fp_op_mod = 1'b0;
			end
			OP_I2FU: begin
				fp_op = sv2v_cast_4CD2E(12);
				fp_op_mod = 1'b1;
			end
			OP_FMADD: begin
				fp_op = sv2v_cast_4CD2E(0);
				fp_op_mod = 1'b0;
			end
			OP_FMSUB: begin
				fp_op = sv2v_cast_4CD2E(0);
				fp_op_mod = 1'b1;
			end
			OP_FNMADD: begin
				fp_op = sv2v_cast_4CD2E(1);
				fp_op_mod = 1'b1;
			end
			OP_FNMSUB: begin
				fp_op = sv2v_cast_4CD2E(1);
				fp_op_mod = 1'b0;
			end
			OP_SGNJ: begin
				fp_op = sv2v_cast_4CD2E(6);
				fp_op_mod = 1'b0;
			end
			OP_SGNJN: begin
				fp_op = sv2v_cast_4CD2E(6);
				fp_op_mod = 1'b0;
			end
			OP_SGNJX: begin
				fp_op = sv2v_cast_4CD2E(6);
				fp_op_mod = 1'b0;
			end
			OP_CLASSIFY: begin
				fp_op = sv2v_cast_4CD2E(9);
				fp_op_mod = 1'b0;
			end
			default: begin
				fp_op = sv2v_cast_4CD2E(2);
				fp_op_mod = 1'b0;
			end
		endcase
	end
	function automatic [2:0] sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_cast_5D882 = inp;
	endfunction
	function automatic [1:0] sv2v_cast_CDB06;
		input reg [1:0] inp;
		sv2v_cast_CDB06 = inp;
	endfunction
	always @(*) begin
		if (_sv2v_0)
			;
		operands[0+:W] = op1_sel;
		operands[W+:W] = op2_sel;
		operands[64+:W] = op3_sel;
		if ((opcode_sel[4:0] == OP_ADD) || (opcode_sel[4:0] == OP_SUB)) begin
			operands[W+:W] = op1_sel;
			operands[64+:W] = op2_sel;
		end
		else if (((((opcode_sel[4:0] == OP_MIN) || (opcode_sel[4:0] == OP_MAX)) || (opcode_sel[4:0] == OP_CMP_LE)) || (opcode_sel[4:0] == OP_CMP_LT)) || (opcode_sel[4:0] == OP_CMP_EQ)) begin
			operands[0+:W] = op1_sel;
			operands[W+:W] = op2_sel;
		end
		else if ((((((opcode_sel[4:0] == OP_SQRT) || (opcode_sel[4:0] == OP_F2I)) || (opcode_sel[4:0] == OP_F2IU)) || (opcode_sel[4:0] == OP_I2F)) || (opcode_sel[4:0] == OP_I2FU)) || (opcode_sel[4:0] == OP_CLASSIFY)) begin
			operands[0+:W] = op1_sel;
			operands[W+:W] = 1'sb0;
			operands[64+:W] = 1'sb0;
		end
		fp_src_fmt = sv2v_cast_5D882('d0);
		fp_dst_fmt = sv2v_cast_5D882('d0);
		fp_int_fmt = sv2v_cast_CDB06(2);
		fp_rnd_mode = rnd_mode_sel;
		if (opcode_sel[4:0] == OP_MIN)
			fp_rnd_mode = 3'b000;
		else if (opcode_sel[4:0] == OP_MAX)
			fp_rnd_mode = 3'b001;
		else if (opcode_sel[4:0] == OP_CMP_LE)
			fp_rnd_mode = 3'b000;
		else if (opcode_sel[4:0] == OP_CMP_LT)
			fp_rnd_mode = 3'b001;
		else if (opcode_sel[4:0] == OP_CMP_EQ)
			fp_rnd_mode = 3'b010;
		else if (opcode_sel[4:0] == OP_SGNJ)
			fp_rnd_mode = 3'b000;
		else if (opcode_sel[4:0] == OP_SGNJN)
			fp_rnd_mode = 3'b001;
		else if (opcode_sel[4:0] == OP_SGNJX)
			fp_rnd_mode = 3'b010;
	end
	localparam [0:0] sv2v_uu_u_fpnew_top_ext_tag_i_0 = 1'sb0;
	localparam [42:0] sv2v_uu_u_fpnew_top_fpnew_pkg_RV64D_Xsflt = 43'h000000207ff;
	localparam [42:0] sv2v_uu_u_fpnew_top_Features = FeaturesCfg;
	localparam [31:0] sv2v_uu_u_fpnew_top_fpnew_pkg_NUM_FP_FORMATS = 5;
	localparam [31:0] sv2v_uu_u_fpnew_top_fpnew_pkg_NUM_INT_FORMATS = 4;
	localparam [319:0] sv2v_uu_u_fpnew_top_fpnew_pkg_FP_ENCODINGS = 320'h8000000170000000b00000034000000050000000a00000005000000020000000800000007;
	localparam [31:0] sv2v_uu_u_fpnew_top_fpnew_pkg_FP_FORMAT_BITS = 3;
	function automatic [31:0] sv2v_uu_u_fpnew_top_fpnew_pkg_fp_width;
		input reg [2:0] fmt;
		sv2v_uu_u_fpnew_top_fpnew_pkg_fp_width = (sv2v_uu_u_fpnew_top_fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 63-:32] + sv2v_uu_u_fpnew_top_fpnew_pkg_FP_ENCODINGS[((4 - fmt) * 64) + 31-:32]) + 1;
	endfunction
	function automatic signed [31:0] sv2v_uu_u_fpnew_top_fpnew_pkg_maximum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		sv2v_uu_u_fpnew_top_fpnew_pkg_maximum = (a > b ? a : b);
	endfunction
	function automatic [2:0] sv2v_uu_u_fpnew_top_sv2v_cast_5D882;
		input reg [2:0] inp;
		sv2v_uu_u_fpnew_top_sv2v_cast_5D882 = inp;
	endfunction
	function automatic [31:0] sv2v_uu_u_fpnew_top_fpnew_pkg_max_fp_width;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = 0;
			begin : sv2v_autoblock_1
				reg [31:0] i;
				for (i = 0; i < sv2v_uu_u_fpnew_top_fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i])
						res = $unsigned(sv2v_uu_u_fpnew_top_fpnew_pkg_maximum(res, sv2v_uu_u_fpnew_top_fpnew_pkg_fp_width(sv2v_uu_u_fpnew_top_sv2v_cast_5D882(i))));
			end
			sv2v_uu_u_fpnew_top_fpnew_pkg_max_fp_width = res;
		end
	endfunction
	function automatic signed [31:0] sv2v_uu_u_fpnew_top_fpnew_pkg_minimum;
		input reg signed [31:0] a;
		input reg signed [31:0] b;
		sv2v_uu_u_fpnew_top_fpnew_pkg_minimum = (a < b ? a : b);
	endfunction
	function automatic [31:0] sv2v_uu_u_fpnew_top_fpnew_pkg_min_fp_width;
		input reg [0:4] cfg;
		reg [31:0] res;
		begin
			res = sv2v_uu_u_fpnew_top_fpnew_pkg_max_fp_width(cfg);
			begin : sv2v_autoblock_2
				reg [31:0] i;
				for (i = 0; i < sv2v_uu_u_fpnew_top_fpnew_pkg_NUM_FP_FORMATS; i = i + 1)
					if (cfg[i])
						res = $unsigned(sv2v_uu_u_fpnew_top_fpnew_pkg_minimum(res, sv2v_uu_u_fpnew_top_fpnew_pkg_fp_width(sv2v_uu_u_fpnew_top_sv2v_cast_5D882(i))));
			end
			sv2v_uu_u_fpnew_top_fpnew_pkg_min_fp_width = res;
		end
	endfunction
	function automatic [31:0] sv2v_uu_u_fpnew_top_fpnew_pkg_max_num_lanes;
		input reg [31:0] width;
		input reg [0:4] cfg;
		input reg vec;
		sv2v_uu_u_fpnew_top_fpnew_pkg_max_num_lanes = (vec ? width / sv2v_uu_u_fpnew_top_fpnew_pkg_min_fp_width(cfg) : 1);
	endfunction
	localparam [31:0] sv2v_uu_u_fpnew_top_NumLanes = sv2v_uu_u_fpnew_top_fpnew_pkg_max_num_lanes(sv2v_uu_u_fpnew_top_Features[42-:32], sv2v_uu_u_fpnew_top_Features[8-:5], sv2v_uu_u_fpnew_top_Features[10]);
	localparam [sv2v_uu_u_fpnew_top_NumLanes - 1:0] sv2v_uu_u_fpnew_top_ext_simd_mask_i_1 = 1'sb1;
	fpnew_top_8A78A #(
		.Features(FeaturesCfg),
		.Implementation(Implementation),
		.DivSqrtSel(DivSqrtSel),
		.TrueSIMDClass(0),
		.EnableSIMDMask(0)
	) u_fpnew_top(
		.clk_i(clk),
		.rst_ni(~rst),
		.operands_i(operands),
		.rnd_mode_i(fp_rnd_mode),
		.op_i(fp_op),
		.op_mod_i(fp_op_mod),
		.src_fmt_i(fp_src_fmt),
		.dst_fmt_i(fp_dst_fmt),
		.int_fmt_i(fp_int_fmt),
		.vectorial_op_i(1'b0),
		.tag_i(sv2v_uu_u_fpnew_top_ext_tag_i_0),
		.simd_mask_i(sv2v_uu_u_fpnew_top_ext_simd_mask_i_1),
		.in_valid_i(req_fire),
		.in_ready_o(in_ready),
		.flush_i(flush_i),
		.result_o(fpu_result),
		.status_o(fp_status),
		.tag_o(),
		.out_valid_o(fpu_result_valid),
		.out_ready_i(1'b1),
		.busy_o(fpu_busy),
		.early_valid_o(fp_early_valid)
	);
	assign busy_o = (pending_r || inflight_r) || fpu_busy;
	assign result_ready_o = fpu_result_valid;
	assign result_o = fpu_result;
	assign exc_nv_o = fp_status[4];
	assign exc_dz_o = fp_status[3];
	assign exc_of_o = fp_status[2];
	assign exc_uf_o = fp_status[1];
	assign exc_nx_o = fp_status[0];
	initial _sv2v_0 = 0;
endmodule
module lzc (
	in_i,
	cnt_o,
	empty_o
);
	reg _sv2v_0;
	parameter [31:0] WIDTH = 2;
	parameter [0:0] MODE = 1'b0;
	function automatic [31:0] cf_math_pkg_idx_width;
		input reg [31:0] num_idx;
		cf_math_pkg_idx_width = (num_idx > 32'd1 ? $unsigned($clog2(num_idx)) : 32'd1);
	endfunction
	parameter [31:0] CNT_WIDTH = cf_math_pkg_idx_width(WIDTH);
	input wire [WIDTH - 1:0] in_i;
	output wire [CNT_WIDTH - 1:0] cnt_o;
	output wire empty_o;
	generate
		if (WIDTH == 1) begin : gen_degenerate_lzc
			assign cnt_o[0] = !in_i[0];
			assign empty_o = !in_i[0];
		end
		else begin : gen_lzc
			localparam [31:0] NumLevels = $clog2(WIDTH);
			wire [(WIDTH * NumLevels) - 1:0] index_lut;
			wire [(2 ** NumLevels) - 1:0] sel_nodes;
			wire [((2 ** NumLevels) * NumLevels) - 1:0] index_nodes;
			reg [WIDTH - 1:0] in_tmp;
			always @(*) begin : flip_vector
				if (_sv2v_0)
					;
				begin : sv2v_autoblock_1
					reg [31:0] i;
					for (i = 0; i < WIDTH; i = i + 1)
						in_tmp[i] = (MODE ? in_i[(WIDTH - 1) - i] : in_i[i]);
				end
			end
			genvar _gv_j_1;
			for (_gv_j_1 = 0; $unsigned(_gv_j_1) < WIDTH; _gv_j_1 = _gv_j_1 + 1) begin : g_index_lut
				localparam j = _gv_j_1;
				function automatic [NumLevels - 1:0] sv2v_cast_677FF;
					input reg [NumLevels - 1:0] inp;
					sv2v_cast_677FF = inp;
				endfunction
				assign index_lut[j * NumLevels+:NumLevels] = sv2v_cast_677FF($unsigned(j));
			end
			genvar _gv_level_1;
			for (_gv_level_1 = 0; $unsigned(_gv_level_1) < NumLevels; _gv_level_1 = _gv_level_1 + 1) begin : g_levels
				localparam level = _gv_level_1;
				if ($unsigned(level) == (NumLevels - 1)) begin : g_last_level
					genvar _gv_k_1;
					for (_gv_k_1 = 0; _gv_k_1 < (2 ** level); _gv_k_1 = _gv_k_1 + 1) begin : g_level
						localparam k = _gv_k_1;
						if (($unsigned(k) * 2) < (WIDTH - 1)) begin : g_reduce
							assign sel_nodes[((2 ** level) - 1) + k] = in_tmp[k * 2] | in_tmp[(k * 2) + 1];
							assign index_nodes[(((2 ** level) - 1) + k) * NumLevels+:NumLevels] = (in_tmp[k * 2] == 1'b1 ? index_lut[(k * 2) * NumLevels+:NumLevels] : index_lut[((k * 2) + 1) * NumLevels+:NumLevels]);
						end
						if (($unsigned(k) * 2) == (WIDTH - 1)) begin : g_base
							assign sel_nodes[((2 ** level) - 1) + k] = in_tmp[k * 2];
							assign index_nodes[(((2 ** level) - 1) + k) * NumLevels+:NumLevels] = index_lut[(k * 2) * NumLevels+:NumLevels];
						end
						if (($unsigned(k) * 2) > (WIDTH - 1)) begin : g_out_of_range
							assign sel_nodes[((2 ** level) - 1) + k] = 1'b0;
							assign index_nodes[(((2 ** level) - 1) + k) * NumLevels+:NumLevels] = 1'sb0;
						end
					end
				end
				else begin : g_not_last_level
					genvar _gv_l_1;
					for (_gv_l_1 = 0; _gv_l_1 < (2 ** level); _gv_l_1 = _gv_l_1 + 1) begin : g_level
						localparam l = _gv_l_1;
						assign sel_nodes[((2 ** level) - 1) + l] = sel_nodes[((2 ** (level + 1)) - 1) + (l * 2)] | sel_nodes[(((2 ** (level + 1)) - 1) + (l * 2)) + 1];
						assign index_nodes[(((2 ** level) - 1) + l) * NumLevels+:NumLevels] = (sel_nodes[((2 ** (level + 1)) - 1) + (l * 2)] == 1'b1 ? index_nodes[(((2 ** (level + 1)) - 1) + (l * 2)) * NumLevels+:NumLevels] : index_nodes[((((2 ** (level + 1)) - 1) + (l * 2)) + 1) * NumLevels+:NumLevels]);
					end
				end
			end
			assign cnt_o = (NumLevels > $unsigned(0) ? index_nodes[0+:NumLevels] : {$clog2(WIDTH) {1'b0}});
			assign empty_o = (NumLevels > $unsigned(0) ? ~sel_nodes[0] : ~(|in_i));
		end
	endgenerate
	initial _sv2v_0 = 0;
endmodule
module rr_arb_tree_3ECCC_C4496 (
	clk_i,
	rst_ni,
	flush_i,
	rr_i,
	req_i,
	gnt_o,
	data_i,
	req_o,
	gnt_i,
	data_o,
	idx_o
);
	parameter [31:0] DataType_Width = 0;
	parameter [31:0] NumIn = 64;
	parameter [31:0] DataWidth = 32;
	parameter [0:0] ExtPrio = 1'b0;
	parameter [0:0] AxiVldRdy = 1'b0;
	parameter [0:0] LockIn = 1'b0;
	parameter [0:0] FairArb = 1'b1;
	parameter [31:0] IdxWidth = (NumIn > 32'd1 ? $unsigned($clog2(NumIn)) : 32'd1);
	input wire clk_i;
	input wire rst_ni;
	input wire flush_i;
	input wire [IdxWidth - 1:0] rr_i;
	input wire [NumIn - 1:0] req_i;
	output wire [NumIn - 1:0] gnt_o;
	input wire [((DataType_Width + 6) >= 0 ? (NumIn * (DataType_Width + 7)) - 1 : (NumIn * (1 - (DataType_Width + 6))) + (DataType_Width + 5)):((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6)] data_i;
	output wire req_o;
	input wire gnt_i;
	output wire [DataType_Width + 6:0] data_o;
	output wire [IdxWidth - 1:0] idx_o;
	function automatic [IdxWidth - 1:0] sv2v_cast_5FDFE;
		input reg [IdxWidth - 1:0] inp;
		sv2v_cast_5FDFE = inp;
	endfunction
	function automatic [((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6)) - 1:0] sv2v_cast_5FCB8;
		input reg [((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6)) - 1:0] inp;
		sv2v_cast_5FCB8 = inp;
	endfunction
	generate
		if (NumIn == $unsigned(1)) begin : gen_pass_through
			assign req_o = req_i[0];
			assign gnt_o[0] = gnt_i;
			assign data_o = data_i[((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6) + 0+:((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6))];
			assign idx_o = 1'sb0;
		end
		else begin : gen_arbiter
			localparam [31:0] NumLevels = $unsigned($clog2(NumIn));
			wire [(((2 ** NumLevels) - 2) >= 0 ? (((2 ** NumLevels) - 1) * IdxWidth) - 1 : ((3 - (2 ** NumLevels)) * IdxWidth) + ((((2 ** NumLevels) - 2) * IdxWidth) - 1)):(((2 ** NumLevels) - 2) >= 0 ? 0 : ((2 ** NumLevels) - 2) * IdxWidth)] index_nodes;
			wire [(((2 ** NumLevels) - 2) >= 0 ? ((DataType_Width + 6) >= 0 ? (((2 ** NumLevels) - 1) * (DataType_Width + 7)) - 1 : (((2 ** NumLevels) - 1) * (1 - (DataType_Width + 6))) + (DataType_Width + 5)) : ((DataType_Width + 6) >= 0 ? ((3 - (2 ** NumLevels)) * (DataType_Width + 7)) + ((((2 ** NumLevels) - 2) * (DataType_Width + 7)) - 1) : ((3 - (2 ** NumLevels)) * (1 - (DataType_Width + 6))) + (((DataType_Width + 6) + (((2 ** NumLevels) - 2) * (1 - (DataType_Width + 6)))) - 1))):(((2 ** NumLevels) - 2) >= 0 ? ((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6) : ((DataType_Width + 6) >= 0 ? ((2 ** NumLevels) - 2) * (DataType_Width + 7) : (DataType_Width + 6) + (((2 ** NumLevels) - 2) * (1 - (DataType_Width + 6)))))] data_nodes;
			wire [(2 ** NumLevels) - 2:0] gnt_nodes;
			wire [(2 ** NumLevels) - 2:0] req_nodes;
			reg [IdxWidth - 1:0] rr_q;
			wire [NumIn - 1:0] req_d;
			assign req_o = req_nodes[0];
			assign data_o = data_nodes[((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6) + ((((2 ** NumLevels) - 2) >= 0 ? 0 : (2 ** NumLevels) - 2) * ((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6)))+:((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6))];
			assign idx_o = index_nodes[(((2 ** NumLevels) - 2) >= 0 ? 0 : (2 ** NumLevels) - 2) * IdxWidth+:IdxWidth];
			if (ExtPrio) begin : gen_ext_rr
				wire [IdxWidth:1] sv2v_tmp_0900B;
				assign sv2v_tmp_0900B = rr_i;
				always @(*) rr_q = sv2v_tmp_0900B;
				assign req_d = req_i;
			end
			else begin : gen_int_rr
				wire [IdxWidth - 1:0] rr_d;
				if (LockIn) begin : gen_lock
					wire lock_d;
					reg lock_q;
					reg [NumIn - 1:0] req_q;
					assign lock_d = req_o & ~gnt_i;
					assign req_d = (lock_q ? req_q : req_i);
					always @(posedge clk_i or negedge rst_ni) begin : p_lock_reg
						if (!rst_ni)
							lock_q <= 1'sb0;
						else if (flush_i)
							lock_q <= 1'sb0;
						else
							lock_q <= lock_d;
					end
					always @(posedge clk_i or negedge rst_ni) begin : p_req_regs
						if (!rst_ni)
							req_q <= 1'sb0;
						else if (flush_i)
							req_q <= 1'sb0;
						else
							req_q <= req_d;
					end
				end
				else begin : gen_no_lock
					assign req_d = req_i;
				end
				if (FairArb) begin : gen_fair_arb
					wire [NumIn - 1:0] upper_mask;
					wire [NumIn - 1:0] lower_mask;
					wire [IdxWidth - 1:0] upper_idx;
					wire [IdxWidth - 1:0] lower_idx;
					wire [IdxWidth - 1:0] next_idx;
					wire upper_empty;
					wire lower_empty;
					genvar _gv_i_19;
					for (_gv_i_19 = 0; _gv_i_19 < NumIn; _gv_i_19 = _gv_i_19 + 1) begin : gen_mask
						localparam i = _gv_i_19;
						assign upper_mask[i] = (i > rr_q ? req_d[i] : 1'b0);
						assign lower_mask[i] = (i <= rr_q ? req_d[i] : 1'b0);
					end
					lzc #(
						.WIDTH(NumIn),
						.MODE(1'b0)
					) i_lzc_upper(
						.in_i(upper_mask),
						.cnt_o(upper_idx),
						.empty_o(upper_empty)
					);
					lzc #(
						.WIDTH(NumIn),
						.MODE(1'b0)
					) i_lzc_lower(
						.in_i(lower_mask),
						.cnt_o(lower_idx),
						.empty_o()
					);
					assign next_idx = (upper_empty ? lower_idx : upper_idx);
					assign rr_d = (gnt_i && req_o ? next_idx : rr_q);
				end
				else begin : gen_unfair_arb
					assign rr_d = (gnt_i && req_o ? (rr_q == sv2v_cast_5FDFE(NumIn - 1) ? {IdxWidth {1'sb0}} : rr_q + 1'b1) : rr_q);
				end
				always @(posedge clk_i or negedge rst_ni) begin : p_rr_regs
					if (!rst_ni)
						rr_q <= 1'sb0;
					else if (flush_i)
						rr_q <= 1'sb0;
					else
						rr_q <= rr_d;
				end
			end
			assign gnt_nodes[0] = gnt_i;
			genvar _gv_level_2;
			for (_gv_level_2 = 0; $unsigned(_gv_level_2) < NumLevels; _gv_level_2 = _gv_level_2 + 1) begin : gen_levels
				localparam level = _gv_level_2;
				genvar _gv_l_2;
				for (_gv_l_2 = 0; _gv_l_2 < (2 ** level); _gv_l_2 = _gv_l_2 + 1) begin : gen_level
					localparam l = _gv_l_2;
					wire sel;
					localparam [31:0] Idx0 = ((2 ** level) - 1) + l;
					localparam [31:0] Idx1 = ((2 ** (level + 1)) - 1) + (l * 2);
					if ($unsigned(level) == (NumLevels - 1)) begin : gen_first_level
						if (($unsigned(l) * 2) < (NumIn - 1)) begin : gen_reduce
							assign req_nodes[Idx0] = req_d[l * 2] | req_d[(l * 2) + 1];
							assign sel = ~req_d[l * 2] | (req_d[(l * 2) + 1] & rr_q[(NumLevels - 1) - level]);
							assign index_nodes[(((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * IdxWidth+:IdxWidth] = sv2v_cast_5FDFE(sel);
							assign data_nodes[((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6) + ((((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * ((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6)))+:((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6))] = (sel ? data_i[((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6) + (((l * 2) + 1) * ((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6)))+:((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6))] : data_i[((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6) + ((l * 2) * ((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6)))+:((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6))]);
							assign gnt_o[l * 2] = (gnt_nodes[Idx0] & (AxiVldRdy | req_d[l * 2])) & ~sel;
							assign gnt_o[(l * 2) + 1] = (gnt_nodes[Idx0] & (AxiVldRdy | req_d[(l * 2) + 1])) & sel;
						end
						if (($unsigned(l) * 2) == (NumIn - 1)) begin : gen_first
							assign req_nodes[Idx0] = req_d[l * 2];
							assign index_nodes[(((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * IdxWidth+:IdxWidth] = 1'sb0;
							assign data_nodes[((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6) + ((((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * ((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6)))+:((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6))] = data_i[((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6) + ((l * 2) * ((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6)))+:((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6))];
							assign gnt_o[l * 2] = gnt_nodes[Idx0] & (AxiVldRdy | req_d[l * 2]);
						end
						if (($unsigned(l) * 2) > (NumIn - 1)) begin : gen_out_of_range
							assign req_nodes[Idx0] = 1'b0;
							assign index_nodes[(((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * IdxWidth+:IdxWidth] = sv2v_cast_5FDFE(1'sb0);
							assign data_nodes[((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6) + ((((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * ((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6)))+:((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6))] = sv2v_cast_5FCB8(1'sb0);
						end
					end
					else begin : gen_other_levels
						assign req_nodes[Idx0] = req_nodes[Idx1] | req_nodes[Idx1 + 1];
						assign sel = ~req_nodes[Idx1] | (req_nodes[Idx1 + 1] & rr_q[(NumLevels - 1) - level]);
						assign index_nodes[(((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * IdxWidth+:IdxWidth] = (sel ? sv2v_cast_5FDFE({1'b1, index_nodes[((((2 ** NumLevels) - 2) >= 0 ? Idx1 + 1 : ((2 ** NumLevels) - 2) - (Idx1 + 1)) * IdxWidth) + (((NumLevels - $unsigned(level)) - 2) >= 0 ? (NumLevels - $unsigned(level)) - 2 : (((NumLevels - $unsigned(level)) - 2) + (((NumLevels - $unsigned(level)) - 2) >= 0 ? (NumLevels - $unsigned(level)) - 1 : 3 - (NumLevels - $unsigned(level)))) - 1)-:(((NumLevels - $unsigned(level)) - 2) >= 0 ? (NumLevels - $unsigned(level)) - 1 : 3 - (NumLevels - $unsigned(level)))]}) : sv2v_cast_5FDFE({1'b0, index_nodes[((((2 ** NumLevels) - 2) >= 0 ? Idx1 : ((2 ** NumLevels) - 2) - Idx1) * IdxWidth) + (((NumLevels - $unsigned(level)) - 2) >= 0 ? (NumLevels - $unsigned(level)) - 2 : (((NumLevels - $unsigned(level)) - 2) + (((NumLevels - $unsigned(level)) - 2) >= 0 ? (NumLevels - $unsigned(level)) - 1 : 3 - (NumLevels - $unsigned(level)))) - 1)-:(((NumLevels - $unsigned(level)) - 2) >= 0 ? (NumLevels - $unsigned(level)) - 1 : 3 - (NumLevels - $unsigned(level)))]}));
						assign data_nodes[((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6) + ((((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * ((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6)))+:((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6))] = (sel ? data_nodes[((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6) + ((((2 ** NumLevels) - 2) >= 0 ? Idx1 + 1 : ((2 ** NumLevels) - 2) - (Idx1 + 1)) * ((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6)))+:((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6))] : data_nodes[((DataType_Width + 6) >= 0 ? 0 : DataType_Width + 6) + ((((2 ** NumLevels) - 2) >= 0 ? Idx1 : ((2 ** NumLevels) - 2) - Idx1) * ((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6)))+:((DataType_Width + 6) >= 0 ? DataType_Width + 7 : 1 - (DataType_Width + 6))]);
						assign gnt_nodes[Idx1] = gnt_nodes[Idx0] & ~sel;
						assign gnt_nodes[Idx1 + 1] = gnt_nodes[Idx0] & sel;
					end
				end
			end
		end
	endgenerate
endmodule
module rr_arb_tree_A5EF3_ED1F7 (
	clk_i,
	rst_ni,
	flush_i,
	rr_i,
	req_i,
	gnt_o,
	data_i,
	req_o,
	gnt_i,
	data_o,
	idx_o
);
	parameter [31:0] DataType_WIDTH = 0;
	parameter [31:0] NumIn = 64;
	parameter [31:0] DataWidth = 32;
	parameter [0:0] ExtPrio = 1'b0;
	parameter [0:0] AxiVldRdy = 1'b0;
	parameter [0:0] LockIn = 1'b0;
	parameter [0:0] FairArb = 1'b1;
	parameter [31:0] IdxWidth = (NumIn > 32'd1 ? $unsigned($clog2(NumIn)) : 32'd1);
	input wire clk_i;
	input wire rst_ni;
	input wire flush_i;
	input wire [IdxWidth - 1:0] rr_i;
	input wire [NumIn - 1:0] req_i;
	output wire [NumIn - 1:0] gnt_o;
	input wire [((DataType_WIDTH + 5) >= 0 ? (NumIn * (DataType_WIDTH + 6)) - 1 : (NumIn * (1 - (DataType_WIDTH + 5))) + (DataType_WIDTH + 4)):((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5)] data_i;
	output wire req_o;
	input wire gnt_i;
	output wire [DataType_WIDTH + 5:0] data_o;
	output wire [IdxWidth - 1:0] idx_o;
	function automatic [IdxWidth - 1:0] sv2v_cast_5FDFE;
		input reg [IdxWidth - 1:0] inp;
		sv2v_cast_5FDFE = inp;
	endfunction
	function automatic [((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5)) - 1:0] sv2v_cast_7B119;
		input reg [((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5)) - 1:0] inp;
		sv2v_cast_7B119 = inp;
	endfunction
	generate
		if (NumIn == $unsigned(1)) begin : gen_pass_through
			assign req_o = req_i[0];
			assign gnt_o[0] = gnt_i;
			assign data_o = data_i[((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5) + 0+:((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5))];
			assign idx_o = 1'sb0;
		end
		else begin : gen_arbiter
			localparam [31:0] NumLevels = $unsigned($clog2(NumIn));
			wire [(((2 ** NumLevels) - 2) >= 0 ? (((2 ** NumLevels) - 1) * IdxWidth) - 1 : ((3 - (2 ** NumLevels)) * IdxWidth) + ((((2 ** NumLevels) - 2) * IdxWidth) - 1)):(((2 ** NumLevels) - 2) >= 0 ? 0 : ((2 ** NumLevels) - 2) * IdxWidth)] index_nodes;
			wire [(((2 ** NumLevels) - 2) >= 0 ? ((DataType_WIDTH + 5) >= 0 ? (((2 ** NumLevels) - 1) * (DataType_WIDTH + 6)) - 1 : (((2 ** NumLevels) - 1) * (1 - (DataType_WIDTH + 5))) + (DataType_WIDTH + 4)) : ((DataType_WIDTH + 5) >= 0 ? ((3 - (2 ** NumLevels)) * (DataType_WIDTH + 6)) + ((((2 ** NumLevels) - 2) * (DataType_WIDTH + 6)) - 1) : ((3 - (2 ** NumLevels)) * (1 - (DataType_WIDTH + 5))) + (((DataType_WIDTH + 5) + (((2 ** NumLevels) - 2) * (1 - (DataType_WIDTH + 5)))) - 1))):(((2 ** NumLevels) - 2) >= 0 ? ((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5) : ((DataType_WIDTH + 5) >= 0 ? ((2 ** NumLevels) - 2) * (DataType_WIDTH + 6) : (DataType_WIDTH + 5) + (((2 ** NumLevels) - 2) * (1 - (DataType_WIDTH + 5)))))] data_nodes;
			wire [(2 ** NumLevels) - 2:0] gnt_nodes;
			wire [(2 ** NumLevels) - 2:0] req_nodes;
			reg [IdxWidth - 1:0] rr_q;
			wire [NumIn - 1:0] req_d;
			assign req_o = req_nodes[0];
			assign data_o = data_nodes[((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5) + ((((2 ** NumLevels) - 2) >= 0 ? 0 : (2 ** NumLevels) - 2) * ((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5)))+:((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5))];
			assign idx_o = index_nodes[(((2 ** NumLevels) - 2) >= 0 ? 0 : (2 ** NumLevels) - 2) * IdxWidth+:IdxWidth];
			if (ExtPrio) begin : gen_ext_rr
				wire [IdxWidth:1] sv2v_tmp_0900B;
				assign sv2v_tmp_0900B = rr_i;
				always @(*) rr_q = sv2v_tmp_0900B;
				assign req_d = req_i;
			end
			else begin : gen_int_rr
				wire [IdxWidth - 1:0] rr_d;
				if (LockIn) begin : gen_lock
					wire lock_d;
					reg lock_q;
					reg [NumIn - 1:0] req_q;
					assign lock_d = req_o & ~gnt_i;
					assign req_d = (lock_q ? req_q : req_i);
					always @(posedge clk_i or negedge rst_ni) begin : p_lock_reg
						if (!rst_ni)
							lock_q <= 1'sb0;
						else if (flush_i)
							lock_q <= 1'sb0;
						else
							lock_q <= lock_d;
					end
					always @(posedge clk_i or negedge rst_ni) begin : p_req_regs
						if (!rst_ni)
							req_q <= 1'sb0;
						else if (flush_i)
							req_q <= 1'sb0;
						else
							req_q <= req_d;
					end
				end
				else begin : gen_no_lock
					assign req_d = req_i;
				end
				if (FairArb) begin : gen_fair_arb
					wire [NumIn - 1:0] upper_mask;
					wire [NumIn - 1:0] lower_mask;
					wire [IdxWidth - 1:0] upper_idx;
					wire [IdxWidth - 1:0] lower_idx;
					wire [IdxWidth - 1:0] next_idx;
					wire upper_empty;
					wire lower_empty;
					genvar _gv_i_19;
					for (_gv_i_19 = 0; _gv_i_19 < NumIn; _gv_i_19 = _gv_i_19 + 1) begin : gen_mask
						localparam i = _gv_i_19;
						assign upper_mask[i] = (i > rr_q ? req_d[i] : 1'b0);
						assign lower_mask[i] = (i <= rr_q ? req_d[i] : 1'b0);
					end
					lzc #(
						.WIDTH(NumIn),
						.MODE(1'b0)
					) i_lzc_upper(
						.in_i(upper_mask),
						.cnt_o(upper_idx),
						.empty_o(upper_empty)
					);
					lzc #(
						.WIDTH(NumIn),
						.MODE(1'b0)
					) i_lzc_lower(
						.in_i(lower_mask),
						.cnt_o(lower_idx),
						.empty_o()
					);
					assign next_idx = (upper_empty ? lower_idx : upper_idx);
					assign rr_d = (gnt_i && req_o ? next_idx : rr_q);
				end
				else begin : gen_unfair_arb
					assign rr_d = (gnt_i && req_o ? (rr_q == sv2v_cast_5FDFE(NumIn - 1) ? {IdxWidth {1'sb0}} : rr_q + 1'b1) : rr_q);
				end
				always @(posedge clk_i or negedge rst_ni) begin : p_rr_regs
					if (!rst_ni)
						rr_q <= 1'sb0;
					else if (flush_i)
						rr_q <= 1'sb0;
					else
						rr_q <= rr_d;
				end
			end
			assign gnt_nodes[0] = gnt_i;
			genvar _gv_level_2;
			for (_gv_level_2 = 0; $unsigned(_gv_level_2) < NumLevels; _gv_level_2 = _gv_level_2 + 1) begin : gen_levels
				localparam level = _gv_level_2;
				genvar _gv_l_2;
				for (_gv_l_2 = 0; _gv_l_2 < (2 ** level); _gv_l_2 = _gv_l_2 + 1) begin : gen_level
					localparam l = _gv_l_2;
					wire sel;
					localparam [31:0] Idx0 = ((2 ** level) - 1) + l;
					localparam [31:0] Idx1 = ((2 ** (level + 1)) - 1) + (l * 2);
					if ($unsigned(level) == (NumLevels - 1)) begin : gen_first_level
						if (($unsigned(l) * 2) < (NumIn - 1)) begin : gen_reduce
							assign req_nodes[Idx0] = req_d[l * 2] | req_d[(l * 2) + 1];
							assign sel = ~req_d[l * 2] | (req_d[(l * 2) + 1] & rr_q[(NumLevels - 1) - level]);
							assign index_nodes[(((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * IdxWidth+:IdxWidth] = sv2v_cast_5FDFE(sel);
							assign data_nodes[((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5) + ((((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * ((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5)))+:((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5))] = (sel ? data_i[((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5) + (((l * 2) + 1) * ((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5)))+:((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5))] : data_i[((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5) + ((l * 2) * ((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5)))+:((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5))]);
							assign gnt_o[l * 2] = (gnt_nodes[Idx0] & (AxiVldRdy | req_d[l * 2])) & ~sel;
							assign gnt_o[(l * 2) + 1] = (gnt_nodes[Idx0] & (AxiVldRdy | req_d[(l * 2) + 1])) & sel;
						end
						if (($unsigned(l) * 2) == (NumIn - 1)) begin : gen_first
							assign req_nodes[Idx0] = req_d[l * 2];
							assign index_nodes[(((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * IdxWidth+:IdxWidth] = 1'sb0;
							assign data_nodes[((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5) + ((((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * ((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5)))+:((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5))] = data_i[((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5) + ((l * 2) * ((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5)))+:((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5))];
							assign gnt_o[l * 2] = gnt_nodes[Idx0] & (AxiVldRdy | req_d[l * 2]);
						end
						if (($unsigned(l) * 2) > (NumIn - 1)) begin : gen_out_of_range
							assign req_nodes[Idx0] = 1'b0;
							assign index_nodes[(((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * IdxWidth+:IdxWidth] = sv2v_cast_5FDFE(1'sb0);
							assign data_nodes[((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5) + ((((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * ((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5)))+:((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5))] = sv2v_cast_7B119(1'sb0);
						end
					end
					else begin : gen_other_levels
						assign req_nodes[Idx0] = req_nodes[Idx1] | req_nodes[Idx1 + 1];
						assign sel = ~req_nodes[Idx1] | (req_nodes[Idx1 + 1] & rr_q[(NumLevels - 1) - level]);
						assign index_nodes[(((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * IdxWidth+:IdxWidth] = (sel ? sv2v_cast_5FDFE({1'b1, index_nodes[((((2 ** NumLevels) - 2) >= 0 ? Idx1 + 1 : ((2 ** NumLevels) - 2) - (Idx1 + 1)) * IdxWidth) + (((NumLevels - $unsigned(level)) - 2) >= 0 ? (NumLevels - $unsigned(level)) - 2 : (((NumLevels - $unsigned(level)) - 2) + (((NumLevels - $unsigned(level)) - 2) >= 0 ? (NumLevels - $unsigned(level)) - 1 : 3 - (NumLevels - $unsigned(level)))) - 1)-:(((NumLevels - $unsigned(level)) - 2) >= 0 ? (NumLevels - $unsigned(level)) - 1 : 3 - (NumLevels - $unsigned(level)))]}) : sv2v_cast_5FDFE({1'b0, index_nodes[((((2 ** NumLevels) - 2) >= 0 ? Idx1 : ((2 ** NumLevels) - 2) - Idx1) * IdxWidth) + (((NumLevels - $unsigned(level)) - 2) >= 0 ? (NumLevels - $unsigned(level)) - 2 : (((NumLevels - $unsigned(level)) - 2) + (((NumLevels - $unsigned(level)) - 2) >= 0 ? (NumLevels - $unsigned(level)) - 1 : 3 - (NumLevels - $unsigned(level)))) - 1)-:(((NumLevels - $unsigned(level)) - 2) >= 0 ? (NumLevels - $unsigned(level)) - 1 : 3 - (NumLevels - $unsigned(level)))]}));
						assign data_nodes[((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5) + ((((2 ** NumLevels) - 2) >= 0 ? Idx0 : ((2 ** NumLevels) - 2) - Idx0) * ((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5)))+:((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5))] = (sel ? data_nodes[((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5) + ((((2 ** NumLevels) - 2) >= 0 ? Idx1 + 1 : ((2 ** NumLevels) - 2) - (Idx1 + 1)) * ((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5)))+:((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5))] : data_nodes[((DataType_WIDTH + 5) >= 0 ? 0 : DataType_WIDTH + 5) + ((((2 ** NumLevels) - 2) >= 0 ? Idx1 : ((2 ** NumLevels) - 2) - Idx1) * ((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5)))+:((DataType_WIDTH + 5) >= 0 ? DataType_WIDTH + 6 : 1 - (DataType_WIDTH + 5))]);
						assign gnt_nodes[Idx1] = gnt_nodes[Idx0] & ~sel;
						assign gnt_nodes[Idx1 + 1] = gnt_nodes[Idx0] & sel;
					end
				end
			end
		end
	endgenerate
endmodule
