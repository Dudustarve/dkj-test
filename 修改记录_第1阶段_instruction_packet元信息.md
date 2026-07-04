# 第1阶段修改记录：instruction packet 元信息通路

## 1. 修改目标

本阶段只铺设 `raw_inst`、`is_compressed`、`illegal_c` 的前端到 ID 通路，不完整支持 C 指令，也不改变原 RV32IMF 行为。

## 2. 修改文件列表

- `fetch_queue.v`
- `reg_if_id.v`
- `riscv_cpu.v`
- `stage_id.v`

## 3. 每个文件的具体修改内容

### fetch_queue.v

1. 新增端口：
   - `input wire push_is_compressed`
   - `output wire pop_is_compressed`
2. 新增 FIFO 字段：
   - `q_is_compressed`
3. push / pop 处理：
   - push 时把 `push_is_compressed` 写入 `q_is_compressed`
   - pop 时从队首输出 `pop_is_compressed`
4. bypass / FWFT 路径：
   - 空队列时，`push_is_compressed` 会与 `push_pc`、`push_inst` 一起直通到 `pop_is_compressed`
   - push-pop 同周期且队列为空时，不丢失 `is_compressed`

### reg_if_id.v

1. 新增端口：
   - `input wire if_is_compressed`
   - `output reg id_is_compressed`
2. reset 处理：
   - `id_is_compressed <= 1'b0`
3. flush 处理：
   - `id_is_compressed <= 1'b0`
4. normal transfer 处理：
   - `id_is_compressed <= if_is_compressed`
5. `id_inst` 语义：
   - 从本阶段开始，`id_inst` 明确视为 raw instruction

### riscv_cpu.v

1. 新增 wire：
   - `id_raw_inst`
   - `id_is_compressed`
   - `id_inst_decode`
   - `id_illegal_c`
   - `ifq_pop_is_compressed`
2. 连接方式：
   - `reg_if_id.id_inst -> id_raw_inst`
   - `assign id_inst_decode = id_raw_inst`
   - `stage_id.inst` 接 `id_inst_decode`
3. `id_illegal_c`：
   - 暂时固定为 `1'b0`
   - 顶层传给 `stage_id` 的 `illegal_c_i` 仍然是 `id_is_compressed && id_illegal_c`
4. `stage_id` 新端口连接：
   - `raw_inst_i -> id_raw_inst`
   - `id_is_compressed_i -> id_is_compressed`
   - `illegal_c_i -> id_is_compressed && id_illegal_c`
5. `fetch_queue.push_is_compressed`：
   - 暂时接 `1'b0`
6. 未实例化 `rvc_decompress`：
   - 本阶段只做元信息通路铺设，不做 C 解压功能

### stage_id.v

1. 新增输入端口：
   - `input wire [31:0] raw_inst_i`
   - `input wire id_is_compressed_i`
   - `input wire illegal_c_i`
2. 主 decoder：
   - 仍然使用 `inst`
3. 预留用途：
   - `raw_inst_i` 预留给后续 illegal mtval
   - `id_is_compressed_i` 预留给后续顺序 PC 语义
   - `illegal_c_i` 预留给后续非法 C 编码处理
4. `pc_plus_4`：
   - 本阶段不改 `pc_plus_4` 逻辑

## 4. 保持不变的内容

- `stage_if` 未修改
- `reg_pc` 未修改
- `btb` 未修改
- `csr_file` 未修改
- `stage_ex/stage_mem/WB` 未修改
- `cache/bridge/SRAM` 未修改
- `rvc_decompress` 尚未实现
- 原 RV32IMF 行为应保持不变

## 5. 自检清单

- [x] 工程可编译
- [x] 原 RV32IMF 行为保持不变
- [x] `fetch_queue` push/pop 同周期 bypass 不丢 `is_compressed`
- [x] `reg_if_id` flush 时 `id_is_compressed` 清零
- [x] `stage_id` 新接口接入但不影响旧 decode
- [x] 没有把 `raw_inst/is_compressed` 传到后端
- [x] 没有修改 `stage_if`
- [x] 没有修改 `csr_file`
- [x] 没有新增 `rvc_decompress`

## 6. 后续阶段注意点

- `stage_id` `pc+2/pc+4` 语义修改
- `csr_file` `mepc` 保留 bit1
- `btb` halfword 粒度修改
- `stage_if` halfword aligner
- `rvc_decompress` 完整实现
- `riscv_cpu` interrupt/trap/empty-backend PC 语义联调
