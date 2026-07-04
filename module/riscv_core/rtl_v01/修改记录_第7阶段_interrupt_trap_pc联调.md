# 修改记录_第7阶段_interrupt_trap_pc联调

## 1. 修改目标

本阶段目标是联调 C 扩展下的 trap / mret / interrupt PC 语义，确保写入 `mepc` 的来源都是 instruction PC，并确保 redirect 到 halfword 地址时 `reg_pc` 取 aligned word、`stage_if` 保留 bit1 作为 halfword 起点。

## 2. 修改文件列表

```text
riscv_cpu.v
reg_pc.v
```

`reg_pc.v` 仅新增 `SIM` 保护的 word-aligned 仿真断言，没有修改功能逻辑。

检查但未修改：

```text
stage_if.v
csr_file.v
stage_id.v
```

## 3. riscv_cpu.v 具体检查/修改内容

1. `frontend_oldest_pc` 改为明确三选一，不再依赖 `frontend_pending` 选择：

```verilog
wire [31:0] frontend_oldest_pc =
    ifq_nonempty     ? ifq_head_pc :
    if_pending_valid ? if_pending_pc :
                       frontend_next_inst_pc;
```

2. empty-backend interrupt 使用 `frontend_oldest_pc`，因此 fallback 来源是 `frontend_next_inst_pc`，不再使用 `reg_pc.pc_o`。
3. post-retire interrupt 使用 `post_retire_pc`，检查结果：
   - 普通 retire：`post_retire_pc = wb_next_pc`
   - MRET retire：`post_retire_pc = csr_mepc`
4. commit synchronous exception 使用 `wb_pc`，没有改成 `wb_next_pc` 或 fetch word PC。
5. mret redirect 使用 `csr_mepc`，没有在 `riscv_cpu.v` 中清 bit1。
6. trap / interrupt redirect 到 `csr_mtvec` 保持原行为，`mtvec` low2 仍由 `csr_file` 清零。
7. redirect 优先级保持：

```verilog
assign if_redirect_valid = wb_redirect_valid ? 1'b1 : id_redirect_valid;
assign if_redirect_pc    = wb_redirect_valid ? wb_redirect_pc : id_redirect_pc;
```

8. `stage_if.redirect_pc` 接收的是 raw `if_redirect_pc`，与 `reg_pc` 看到的 redirect 来源一致，但 bit1 没有在顶层被清掉。
9. 检查后，`riscv_cpu.v` 不再把 `reg_pc.pc_o` 作为 empty-backend interrupt 的 instruction PC fallback。
10. 新增 `SIM` 仿真断言：
    - fetch_queue push PC 必须 halfword aligned
    - compressed raw instruction 高 16 位必须为 0
    - WB redirect 与 ID redirect 同周期时，IF redirect 选择必须是 WB redirect

## 4. stage_if/reg_pc 检查内容

1. `stage_if.redirect_pc[1]` 已用于设置 `half_sel_r`。
2. `frontend_next_inst_pc_o` 是 instruction PC；redirect 到 `0x1002` 时保持 `0x1002`。
3. `if_pending_pc_o` 是 instruction PC；高半跨 word 等待时输出该 32-bit instruction 起始 PC。
4. `reg_pc.pc_o` 保存 fetch word PC，redirect 和 IF update 都写入 aligned PC。
5. IF predicted taken 不会覆盖后端强制 redirect：`stage_if` 在 `redirect_valid` 为真时不会产生 predicted-taken redirect，顶层 WB/ID redirect 仍优先。
6. `reg_pc.v` 新增 `SIM` 断言，检查 `pc_o[1:0] == 2'b00`。

## 5. csr_file/stage_id 检查内容

1. `csr_file.mepc` 只清 bit0：
   - `mepc_o = {mepc_r[31:1], 1'b0}`
   - CSR read/write `mepc` 只清 bit0
   - trap entry 写 `mepc` 只清 bit0
2. `stage_id` 继续使用 `pc_plus_inst_len = pc + (id_is_compressed_i ? 32'd2 : 32'd4)`。
3. `wb_next_pc` 可以表达 compressed 指令的 `pc+2`。
4. illegal C exception 的 `mtval` 继续来自 `raw_inst_i`。

## 6. directed case 自检

```text
illegal C at 0x1002 -> mepc=0x1002：满足，异常 commit 使用 wb_pc，csr_file 只清 bit0；
mret 返回 0x1002 -> stage_if 从高半开始：满足，wb_redirect_pc=csr_mepc，reg_pc 对齐到 0x1000，stage_if 使用 raw redirect_pc[1]；
C 指令 retire 后 interrupt -> mepc=pc+2：满足，普通 retire interrupt 使用 wb_next_pc；
backend empty interrupt 使用 frontend_next_inst_pc：满足，frontend_oldest_pc 的 fallback 是 frontend_next_inst_pc；
fetch_queue 非空时优先使用 ifq_head_pc：满足；
stage_if pending 时使用 if_pending_pc：满足；
WB redirect 与 ID redirect 同周期时 WB 优先：满足，并新增 SIM 断言；
ID/WB redirect 与 IF predicted taken 同周期时后端强制 redirect 优先：满足，stage_if 在 redirect_valid 时不产生 IF prediction redirect。
```

## 7. 保持不变的内容

```text
rvc_decompress 未修改；
btb 未修改；
fetch_queue 未修改；
reg_if_id 未修改；
stage_if halfword aligner 主体未重写；
csr_file 未修改；
stage_id 未修改；
EX/MEM/WB 后端未修改；
cache/bridge/SRAM 未修改；
CLINT/PLIC/FPU 未修改；
raw_inst/is_compressed 未传到后端。
```

## 8. 后续阶段注意点

```text
非主路径模块检查和收尾；
debug/trace PC 语义检查；
pmu_debug 是否假设 pc+4；
tcache 是否假设一项一条 32-bit instruction；
完整 directed testbench 补充；
fence.i / ICache flush 语义增强。
```
