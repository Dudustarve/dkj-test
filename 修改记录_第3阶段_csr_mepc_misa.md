# 第3阶段修改记录：CSR mepc/misa 适配 C 扩展

## 1. 修改目标

本阶段目标是适配 C 扩展后的 IALIGN=16，使 `mepc` 保留 bit1、只强制清零 bit0，并让 `misa` 声明 CPU 支持 C 扩展。

## 2. 修改文件列表

- `csr_file.v`

本阶段未修改其他 RTL 文件。

## 3. csr_file.v 具体修改内容

1. `mepc_o`：
   - 从 `{mepc_r[31:2], 2'b00}` 改为 `{mepc_r[31:1], 1'b0}`
   - bit0 固定为 0，bit1 保留
2. CSR read `mepc`：
   - `12'h341` 从 `{mepc_r[31:2], 2'b00}` 改为 `{mepc_r[31:1], 1'b0}`
   - CSR 读回 `mepc` 时只清 bit0
3. CSR write `mepc`：
   - `12'h341` 写入从 `{wb_csr_wdata_i[31:2], 2'b00}` 改为 `{wb_csr_wdata_i[31:1], 1'b0}`
   - 软件写 `mepc` 时保留 bit1，只清 bit0
4. trap entry 写 `mepc`：
   - 从 `{trap_mepc_i[31:2], 2'b00}` 改为 `{trap_mepc_i[31:1], 1'b0}`
   - trap 进入时可以保存 halfword-aligned instruction PC
5. `misa`：
   - `12'h301` 从 `32'h4000_1120` 改为 `32'h4000_1124`
   - 在 RV32IMF 的基础上增加 C 扩展 bit2
6. `mtvec`：
   - `mtvec_o`、CSR read `mtvec`、CSR write `mtvec` 的 low2 处理保持 `{[31:2], 2'b00}` 不变
   - 本阶段只修改 instruction PC 的 `mepc` 对齐语义，不引入 mtvec vectored mode 或 low2 行为变化

## 4. 保持不变的内容

- `stage_if` 未修改
- `fetch_queue` 未修改
- `reg_if_id` 未修改
- `reg_pc` 未修改
- `btb` 未修改
- `riscv_cpu` 未修改
- `stage_id` 未修改
- `rvc_decompress` 未实现
- EX/MEM/WB 未修改
- `cache/bridge/SRAM` 未修改
- CLINT/PLIC/FPU 未修改
- `mtvec` low2 处理保持不变

## 5. 自检清单

- [ ] 工程可编译：未执行，本环境未安装 Verilog 编译工具
- [x] `mepc_o` 只清 bit0
- [x] CSR read `mepc` 只清 bit0
- [x] CSR write `mepc` 只清 bit0
- [x] trap entry 写 `mepc` 只清 bit0
- [x] `misa` 增加 C bit
- [x] `mtvec` 保持不变
- [x] 没有修改 `stage_if`
- [x] 没有修改 `btb`
- [x] 没有修改 `riscv_cpu`
- [x] 没有修改 `stage_id`
- [x] 没有修改后端 EX/MEM/WB

## 6. 后续阶段注意点

- `btb` halfword 粒度修改
- `rvc_decompress` 完整实现
- `stage_if` halfword aligner
- `riscv_cpu` interrupt/trap/empty-backend PC 语义联调
- `reg_pc` fetch_word_pc 语义调整
