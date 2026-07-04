
CASE = ../cases
FUNC = func_test
BUG_TEST = bug_test
M_TEST = M_test
FULL_TRAP_TEST = full_trap_test
FP = fp_test
BTB = bp_test

TRAP_FUN_TEST = trap_fun_test
TRAP_BUG_TEST = trap_bug_test


REGRESS_INTROM = regress -m 
REGRESS_SLV = regress -s 


#-------------------------------------------------------------------------------------------------------
# CASES
all : rv fun bug_test full_trap trap_fun trap_bug m_test fp_test bp


rv : \
	J_test\
	JR_test\
	Beq_test\
	Bne_test\
	Blt_test\
	Bltu_test\
	S_test\
	U_test\
	Load_test\
	R_test\
	And_test\
	Auipc_test\
	Bge_test\
	Bgeu_test\
	Itype_test\

fun : \
	Branch_bwd_test\
	Fwd_alu_test\
	Fwd_load_test\
	Imm_sign_test\
	Jalr_detail_test\
	X0_test\


bug_test : \
	Auipc_combo_test\
	Branch_fwd_src_test\
	Byte_interleave_test\
	Func_call_test\
	Fwd_priority_test\
	Imm_boundary_test\
	Link_consume_test\
	Load_branch_test\
	Load_jalr_test\
	Loop_dep_chain_test\
	Stall_flush_coexist_test\
	Store_load_hazard_test\
	Wrong_path_store_test\
	X0_deep_test\
	dcache_wb_system_test\

trap_fun : \
	illegal_basic_test\
	ecall_basic_test\
	ebreak_basic_test\
	mret_basic_test\
	csr_basic_rw_test\
	csr_read_only_variant_test\
	illegal_csr_addr_test\
	jal_misaligned_test\
	jalr_misaligned_test\
	beq_taken_misaligned_test\
	beq_not_taken_no_trap_test\
	load_lh_misaligned_test\
	load_lw_misaligned_test\
	store_sh_misaligned_test\
	store_sw_misaligned_test\
	timer_interrupt_basic_test\
	timer_interrupt_mepc_nextpc_test\
	interrupt_masked_mie_test\
	mstatus_mpie_zero_mret_test\
	consecutive_exception_test\
	store_misaligned_no_write_test\

trap_bug : \
	precise_illegal_after_add_test\
	precise_store_before_interrupt_test\
	precise_store_before_exception_test\
	branch_misaligned_no_redirect_test\
	misaligned_load_no_mem_req_test\
	misaligned_store_no_mem_req_test\
	trap_flush_inflight_fetch_test\
	trap_priority_over_branch_test\
	mret_retire_only_test\
	csr_old_value_reg_form_test\
	csr_wb_update_only_test\
	csr_serializing_frontend_block_test\
	interrupt_post_enable_mie_test\
	mret_pending_interrupt_retrap_test\
	interrupt_not_lose_current_retire_test\
	trap_handler_skip_faulting_inst_test\

m_test : \
	M_basic_mul\
	M_basic_mulh\
	M_basic_mulhsu\
	M_basic_mulhu\
	M_basic_div\
	M_basic_divu\
	M_basic_rem\
	M_basic_remu\
	M_div_zero\
	M_div_overflow\
	M_mul_sign_corner\
	M_raw_mul_dep\
	M_raw_div_dep\
	M_back_to_back_mul\
	M_back_to_back_div\
	M_mix_mul_div\
	M_write_x0\
	M_branch_flush_poison\
	M_jump_flush_poison\
	M_div_under_branch_pressure\
	M_load_to_mul\
	M_mul_to_store\
	M_mem_mix\

full_trap : \
	software_interrupt_basic_test\
	software_interrupt_msie_mask_then_enable_test\
	software_interrupt_clear_before_take_test\
	clint_mtimecmp_rv32_safe_update_test\
	nested_interrupt_test\
	external_interrupt_basic_claim_complete_test\
	external_interrupt_meie_mask_then_enable_test\
	external_interrupt_threshold_mask_test\
	external_interrupt_priority_select_test\
	external_interrupt_no_complete_no_reentry_test\
	external_interrupt_complete_rearm_test\
	simultaneous_mei_msi_mti_priority_test\
	plic_prio_zero_no_notify_test\
	plic_claim_zero_when_none_test\
	plic_same_prio_tie_break_test\

fp_test:\
	float_test\
	FPU_basic_test\
	fp_arith_dep_test\
	fp_flw_load_use_hazard_test\
	fp_waw_latency_mix_test\
	fp_fir_moving_avg_test\
	fp_matmul_4x4_test\
	fp_newton_sqrt_batch_test\

bp :\
	bp_beq_train\
	bp_jal_basic\
	bp_ret_nested\
	bp_ret_single\
	bp_jal_x0_basic\
	bp_ret_multi_callsite\
	bp_bne_train\
	bp_beq_never_taken
#--------------------------ISA TEST CASE

J_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/J_test
JR_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/JR_test
Beq_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/Beq_test
Bne_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/Bne_test
Blt_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/Blt_test
Bltu_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/Bltu_test
S_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/S_test
Load_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/Load_test
U_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/U_test
R_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/R_test
And_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/And_test
Auipc_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/Auipc_test
Bge_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/Bge_test
Bgeu_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/Bgeu_test
Itype_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/Itype_test


#---------------------------------------BUG TEST CASE
Branch_bwd_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FUNC}/Branch_bwd_test
Fwd_alu_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FUNC}/Fwd_alu_test
Fwd_load_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FUNC}/Fwd_load_test
Imm_sign_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FUNC}/Imm_sign_test
Jalr_detail_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FUNC}/Jalr_detail_test
X0_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FUNC}/X0_test


Auipc_combo_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Auipc_combo_test
Branch_fwd_src_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Branch_fwd_src_test
Byte_interleave_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Byte_interleave_test
Func_call_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Func_call_test
Fwd_priority_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Fwd_priority_test
Imm_boundary_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Imm_boundary_test
Link_consume_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Link_consume_test
Load_branch_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Load_branch_test
Load_jalr_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Load_jalr_test
Loop_dep_chain_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Loop_dep_chain_test
Stall_flush_coexist_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Stall_flush_coexist_test
Store_load_hazard_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Store_load_hazard_test
Wrong_path_store_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/Wrong_path_store_test
X0_deep_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/X0_deep_test
dcache_wb_system_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${BUG_TEST}/dcache_wb_system_test

#---------------------------------TRAP FUNC TEST CASE
illegal_basic_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/illegal_basic_test
ecall_basic_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/ecall_basic_test
ebreak_basic_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/ebreak_basic_test
mret_basic_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/mret_basic_test
csr_basic_rw_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/csr_basic_rw_test
csr_read_only_variant_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/csr_read_only_variant_test
illegal_csr_addr_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/illegal_csr_addr_test
jal_misaligned_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/jal_misaligned_test
jalr_misaligned_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/jalr_misaligned_test
beq_taken_misaligned_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/beq_taken_misaligned_test
beq_not_taken_no_trap_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/beq_not_taken_no_trap_test
load_lh_misaligned_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/load_lh_misaligned_test
load_lw_misaligned_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/load_lw_misaligned_test
store_sh_misaligned_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/store_sh_misaligned_test
store_sw_misaligned_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/store_sw_misaligned_test
timer_interrupt_basic_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/timer_interrupt_basic_test
timer_interrupt_mepc_nextpc_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/timer_interrupt_mepc_nextpc_test
interrupt_masked_mie_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/interrupt_masked_mie_test
mstatus_mpie_zero_mret_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/mstatus_mpie_zero_mret_test
consecutive_exception_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/consecutive_exception_test
store_misaligned_no_write_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_FUN_TEST}/store_misaligned_no_write_test



#------------------------------------------------TRAP BUG TEST



csr_old_value_reg_form_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/csr_old_value_reg_form_test
precise_illegal_after_add_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/precise_illegal_after_add_test
precise_store_before_exception_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/precise_store_before_exception_test
branch_misaligned_no_redirect_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/branch_misaligned_no_redirect_test
misaligned_load_no_mem_req_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/misaligned_load_no_mem_req_test
trap_flush_inflight_fetch_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/trap_flush_inflight_fetch_test
trap_priority_over_branch_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/trap_priority_over_branch_test
mret_retire_only_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/mret_retire_only_test
csr_wb_update_only_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/csr_wb_update_only_test
csr_serializing_frontend_block_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/csr_serializing_frontend_block_test
interrupt_post_enable_mie_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/interrupt_post_enable_mie_test
mret_pending_interrupt_retrap_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/mret_pending_interrupt_retrap_test
precise_store_before_interrupt_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/precise_store_before_interrupt_test
misaligned_store_no_mem_req_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/misaligned_store_no_mem_req_test
interrupt_not_lose_current_retire_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/interrupt_not_lose_current_retire_test
trap_handler_skip_faulting_inst_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${TRAP_BUG_TEST}/trap_handler_skip_faulting_inst_test


#------------------------------------------------M TEST



M_basic_mul :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_basic_mul
M_basic_mulh :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_basic_mulh
M_basic_mulhsu :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_basic_mulhsu
M_basic_mulhu :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_basic_mulhu
M_basic_div :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_basic_div
M_basic_divu :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_basic_divu
M_basic_rem :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_basic_rem
M_basic_remu :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_basic_remu
M_div_zero :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_div_zero
M_div_overflow :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_div_overflow
M_mul_sign_corner :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_mul_sign_corner
M_raw_mul_dep :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_raw_mul_dep
M_raw_div_dep :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_raw_div_dep
M_back_to_back_mul :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_back_to_back_mul
M_back_to_back_div :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_back_to_back_div
M_mix_mul_div :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_mix_mul_div
M_write_x0 :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_write_x0
M_branch_flush_poison :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_branch_flush_poison
M_jump_flush_poison :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_jump_flush_poison
M_div_under_branch_pressure :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_div_under_branch_pressure
M_load_to_mul :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_load_to_mul
M_mul_to_store :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_mul_to_store
M_mem_mix :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${M_TEST}/M_mem_mix



#----------------------FULL TRAP TESTS----------------------------------

software_interrupt_basic_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/software_interrupt_basic_test
software_interrupt_msie_mask_then_enable_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/software_interrupt_msie_mask_then_enable_test
software_interrupt_clear_before_take_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/software_interrupt_clear_before_take_test
clint_mtimecmp_rv32_safe_update_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/clint_mtimecmp_rv32_safe_update_test
#local_mmio_access_fault_test :
#		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/local_mmio_access_fault_test
nested_interrupt_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/nested_interrupt_test
external_interrupt_basic_claim_complete_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/external_interrupt_basic_claim_complete_test
external_interrupt_meie_mask_then_enable_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/external_interrupt_meie_mask_then_enable_test
external_interrupt_threshold_mask_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/external_interrupt_threshold_mask_test
external_interrupt_priority_select_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/external_interrupt_priority_select_test
external_interrupt_no_complete_no_reentry_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/external_interrupt_no_complete_no_reentry_test
external_interrupt_complete_rearm_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/external_interrupt_complete_rearm_test
simultaneous_mei_msi_mti_priority_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/simultaneous_mei_msi_mti_priority_test
plic_prio_zero_no_notify_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/plic_prio_zero_no_notify_test
plic_claim_zero_when_none_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/plic_claim_zero_when_none_test
plic_same_prio_tie_break_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FULL_TRAP_TEST}/plic_same_prio_tie_break_test


#----------------------FLOATING POINT TESTS----------------------------------

FPU_basic_test :
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FP}/FPU_basic_test
float_test:
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FP}/float_test
fp_arith_dep_test:
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FP}/fp_arith_dep_test
fp_flw_load_use_hazard_test:
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FP}/fp_flw_load_use_hazard_test
fp_waw_latency_mix_test:
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FP}/fp_waw_latency_mix_test
fp_fir_moving_avg_test:
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FP}/fp_fir_moving_avg_test
fp_matmul_4x4_test:
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FP}/fp_matmul_4x4_test
fp_newton_sqrt_batch_test:
		${REGRESS_INTROM} -v ${CASE}/riscv_core/${FP}/fp_newton_sqrt_batch_test

#----------------------BTB test---------------------------------------------
bp_beq_train :
	${REGRESS_INTROM} -v ${CASE}/riscv_core/${BTB}/bp_beq_train

bp_jal_basic :
	${REGRESS_INTROM} -v ${CASE}/riscv_core/${BTB}/bp_jal_basic

bp_ret_nested :
	${REGRESS_INTROM} -v ${CASE}/riscv_core/${BTB}/bp_ret_nested

bp_ret_single :
	${REGRESS_INTROM} -v ${CASE}/riscv_core/${BTB}/bp_ret_single

bp_beq_never_taken :
	${REGRESS_INTROM} -v ${CASE}/riscv_core/${BTB}/bp_beq_never_taken

bp_bne_train :
	${REGRESS_INTROM} -v ${CASE}/riscv_core/${BTB}/bp_bne_train

bp_jal_x0_basic :
	${REGRESS_INTROM} -v ${CASE}/riscv_core/${BTB}/bp_jal_x0_basic

bp_ret_multi_callsite :
	${REGRESS_INTROM} -v ${CASE}/riscv_core/${BTB}/bp_ret_multi_callsite


# 添加Coremark测试
Coremark :
	${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/Coremark

# 添加矩阵相乘测试
Matrix_Mult :
	${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/Matrix_Mult

Sort_Test:
	${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/Sort_Test

FIR_Filter_Test:
	${REGRESS_INTROM} -v ${CASE}/riscv_core/introm/FIR_Filter_Test

#-------------------------------------------------------------------------------------------------------
clean  :
	 rm -rf VCS* *.vdb Cov_file


