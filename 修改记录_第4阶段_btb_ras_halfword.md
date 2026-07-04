# 第4阶段修改记录：BTB/RAS halfword 粒度适配

## 1. 修改目标

本阶段目标是让 BTB/RAS 支持 C 扩展后的 halfword instruction PC 粒度，避免 `0x1000` 和 `0x1002` 这类地址在预测器中被当成同一个入口，并让 RAS 直接使用 stage_id 生成的 `link_addr`。

## 2. 修改文件列表

- `btb.v`
- `riscv_cpu.v`

本阶段未修改 `stage_id.v`。当前 stage_id 已经具备 direct JAL / JALR call 的 RAS push，以及 return 的 RAS pop 条件，因此无需再做功能改动。

## 3. btb.v 具体修改内容

1. 新增输入：
   - `operate_link_addr[31:0]`
2. BTB tag 粒度：
   - `btb_pc` 从保存 `[31:2]` 改为保存 `[31:1]`
   - 数组宽度从 30 bit 扩展到 31 bit
3. BTB target 粒度：
   - `btb_target` 从保存 `[31:2]` 改为保存 `[31:1]`
   - 返回时从 `{target_halfword, 2'b00}` 改为 `{target_halfword, 1'b0}`
4. BTB 匹配粒度：
   - `fetch_pc[31:2] == btb_pc[i]` 改为 `fetch_pc[31:1] == btb_pc[i]`
5. RAS 存储粒度：
   - `ras_pc` 和 `ras` 都从 30 bit 扩展为 31 bit，保存 `[31:1]`
6. RAS push：
   - 从固定的 `operate_pc+4` 推导改为直接使用 `operate_link_addr[31:1]`
   - 这样 compressed call 可以保存 `pc+2`
7. 返回 PC 拼接：
   - 从拼接 `2'b00` 改为拼接 `1'b0`
8. `ret_pc` 生成：
   - 从 bitwise OR 混合改为显式优先级
   - 本阶段采用 `RAS` 优先于 `BTB`
9. RAS/BTB 同时命中：
   - 采用 `RAS` 优先，避免按位 OR 组合出错误地址

## 4. riscv_cpu.v 具体修改内容

1. btb 例化新增连接：
   - `.operate_link_addr(id_link_addr)`
2. 连接信号：
   - 直接连接到 stage_id 已生成的 `id_link_addr`
3. 为什么可支持 compressed call：
   - 第 2 阶段已经把 stage_id 的 `link_addr` 改成 `pc_plus_inst_len`
   - 所以普通 call 是 `pc+4`，compressed call 是 `pc+2`
   - btb/RAS 现在直接消费这个结果，不再自己硬编码 `+4`

## 5. stage_id.v 检查结果

1. direct JAL call：
   - 会触发 `bp_push_ras`
2. JALR call：
   - 会触发 `bp_push_ras`
3. return：
   - 会触发 `bp_pop_ras`
4. 为什么本次没有修改 stage_id.v：
   - 当前 `stage_id` 已经通过 `is_jal`、`is_jalr_call` 和 `is_ret` 覆盖了返回地址栈的基本控制流分类
   - 本阶段只需要把 BTB/RAS 的地址粒度改成 halfword，并接入 `id_link_addr`
5. x1/ra 范围：
   - 第一版仍然只按 x1/ra 处理 link register
   - x5 alternate link register 可作为后续增强

## 6. 保持不变的内容

- `stage_if` 未修改
- `fetch_queue` 未修改
- `reg_if_id` 未修改
- `reg_pc` 未修改
- `csr_file` 未修改
- `rvc_decompress` 未实现
- EX/MEM/WB 未修改
- `cache/bridge/SRAM` 未修改
- CLINT/PLIC/FPU` 未修改
- `mepc/misa` 未修改
- `stage_if` 何时用 instruction PC 查询 BTB 留到后续阶段

## 7. 自检清单

- [ ] 工程可编译：未执行，本环境未安装 Verilog 编译工具
- [x] BTB tag 使用 `[31:1]`
- [x] BTB target 使用 `[31:1]`
- [x] BTB match 使用 `fetch_pc[31:1]`
- [x] RAS 存储 `[31:1]`
- [x] RAS push 使用 `operate_link_addr[31:1]`
- [x] 返回 PC 拼接 `1'b0`
- [x] `ret_pc` 使用显式优先级
- [x] `riscv_cpu` 已连接 `operate_link_addr`
- [x] 没有修改 `stage_if`
- [x] 没有修改 `csr_file`
- [x] 没有修改后端 EX/MEM/WB

## 8. 后续阶段注意点

- `rvc_decompress` 完整实现
- `stage_if` halfword aligner
- `stage_if` 使用 instruction PC 查询 BTB
- `reg_pc` fetch_word_pc 语义调整
- `riscv_cpu` interrupt/trap/empty-backend PC 语义联调
