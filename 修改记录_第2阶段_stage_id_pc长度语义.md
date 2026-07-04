# 第2阶段修改记录：stage_id pc 长度语义

## 1. 修改目标

本阶段目标是让 `stage_id` 支持 compressed instruction 的 `pc+2/pc+4` instruction length 语义，并接入 `illegal_c_i` 的 illegal instruction 异常处理。

## 2. 修改文件列表

- `stage_id.v`

本阶段未修改 `riscv_cpu.v`。第 1 阶段已经完成 `raw_inst_i/id_is_compressed_i/illegal_c_i` 的顶层连接，本阶段无需调整顶层。

## 3. stage_id.v 具体修改内容

1. 新增 `pc_plus_inst_len`：
   - `pc_plus_inst_len = pc + (id_is_compressed_i ? 32'd2 : 32'd4)`
   - `id_is_compressed_i=0` 时等价于原 `pc+4`
   - `id_is_compressed_i=1` 时使用 `pc+2`
2. 替换的顺序 PC 语义：
   - 默认 `next_pc_o`
   - JAL/JALR target misalign fallback `next_pc_o`
   - branch target misalign fallback `next_pc_o`
   - ID stall / 未 fire 时的顺序 `next_pc_o`
   - branch predictor 的 fall-through next PC
3. `link_addr`：
   - JAL 和 JALR 的 `link_addr` 从固定 `pc+4` 改为 `pc_plus_inst_len`
4. branch predictor fall-through：
   - `bp_actual_next_pc` 的 not-taken fall-through 改为 `pc_plus_inst_len`
   - `bp_predicted_next_pc` 的 not-predicted-taken fall-through 改为 `pc_plus_inst_len`
5. target misalign：
   - JAL target misalign 从检查 `[1:0]` 改为只检查 bit0
   - JALR target misalign 从检查 `[1:0]` 改为只检查 bit0
   - branch target misalign 从检查 `[1:0]` 改为只检查 bit0
6. JALR target：
   - 原代码已经按 ISA 规则使用 `(opv1 + imm) & 32'hffff_fffe` 清 bit0
   - 本阶段保留该语义，只把注释更新为 IALIGN=16
7. `illegal_c_i`：
   - 在主 decode 前优先判断
   - `illegal_c_i=1` 时产生 `EXC_ILLEGAL_INST`
   - `exc_tval_o` 使用 `raw_inst_i`
   - 由于输出默认值为无副作用状态，该路径不会产生 GPR/CSR/FP/branch/memory 正常副作用
8. 普通 illegal instruction：
   - 普通 `!inst_valid` 的 `exc_tval_o` 从解码后的 `inst` 改为 `raw_inst_i`

本阶段已删除不再使用的 `pc_plus_4` wire，因此没有保留未替换的 `pc_plus_4` 用法。

## 4. 保持不变的内容

- `stage_if` 未修改
- `fetch_queue` 未修改
- `reg_if_id` 未修改
- `reg_pc` 未修改
- `btb` 未修改
- `csr_file` 未修改
- `rvc_decompress` 未实现
- EX/MEM/WB 未修改
- `raw_inst/is_compressed` 未传入后端

## 5. 自检清单

- [ ] 工程可编译：未执行，本环境未安装 `iverilog`、`verilator` 或 `yosys`
- [x] `id_is_compressed_i=0` 时原 RV32IMF 行为保持不变
- [x] `id_is_compressed_i=1` 时 `pc_plus_inst_len=pc+2`
- [x] JAL/JALR `link_addr` 使用 `pc_plus_inst_len`
- [x] branch not-taken fall-through 使用 `pc_plus_inst_len`
- [x] predictor fall-through 使用 `pc_plus_inst_len`
- [x] target misalign 只检查 bit0
- [x] JALR target 已清 bit0
- [x] `illegal_c_i` 优先于普通 `!inst_valid`
- [x] illegal instruction `mtval` 使用 `raw_inst_i`
- [x] 没有修改 `stage_if`
- [x] 没有修改 `csr_file`
- [x] 没有修改 `btb`
- [x] 没有把 `raw_inst/is_compressed` 传到后端

## 6. 后续阶段注意点

- `csr_file` `mepc` 保留 bit1
- `btb` halfword 粒度修改
- `rvc_decompress` 完整实现
- `stage_if` halfword aligner
- `riscv_cpu` interrupt/trap/empty-backend PC 语义联调
