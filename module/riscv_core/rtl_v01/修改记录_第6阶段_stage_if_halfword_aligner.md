# 修改记录_第6阶段_stage_if_halfword_aligner

## 1. 修改目标

本阶段目标是将 `stage_if` 从“一次 cache response 等于一条 32-bit instruction”改成“32-bit word fetch + halfword instruction aligner”。ICache/cache/memory 侧仍保持 32-bit word-aligned fetch，`fetch_queue` 仍保持一条 instruction 一个 entry。

## 2. 修改文件列表

```text
stage_if.v
reg_pc.v
riscv_cpu.v
```

未修改 `fetch_queue.v` 和 `btb.v`。原因是 `fetch_queue` 已有 `push_is_compressed/pop_is_compressed`，`btb` 已在第 4 阶段改为 halfword 粒度。

## 3. stage_if.v 具体修改内容

1. fetch word request 保持 32-bit aligned：

```verilog
mem_addr_o = {pc_i[31:2], 2'b00};
```

2. word buffer 设计：
   - 使用两个 fetch word entry：`word0` 是当前 aligner 正在消费的 word，`word1` 是 next word。
   - request metadata FIFO 记录 `word_pc` 和 `epoch`。
   - 响应按 metadata FIFO 顺序写入空的 word buffer entry。
3. `half_sel_r` 表示当前消费低半还是高半：
   - `0`：低半字
   - `1`：高半字
4. 四种 instruction 输出情况：
   - 低半 C：输出 `{16'b0, word0[15:0]}`，PC=`word0_pc`，消费后 `half_sel_r=1`
   - 高半 C：输出 `{16'b0, word0[31:16]}`，PC=`word0_pc+2`，消费当前 word，进入 next word
   - 低半 32-bit：输出完整 `word0`，PC=`word0_pc`，消费当前 word
   - 高半 32-bit：等待 `word1` 有效，输出 `{word1[15:0], word0[31:16]}`，PC=`word0_pc+2`
5. 高半字 32-bit 跨 word 拼接后，`word1` 成为当前 word，且低半已经被消费，所以 `half_sel_r=1`。
6. fetch_queue full 时 `fq_push_valid` 不发起，aligner 不 consume 当前 halfword，`half_sel_r` 和 word buffer 保持。
7. request metadata 记录：

```text
word_pc
epoch
```

8. redirect / predicted taken / MEM 新异常 flush 后清空 word buffer 和 metadata FIFO，并把已发未回的 request 计入 `stale_count`；旧 response 返回时只递减 stale 计数，不写入 word buffer。
9. BTB 查询使用 instruction PC：

```verilog
bp_fetch_pc = inst_pc;
```

10. predicted taken 处理：
   - 当前 instruction packet 先 push 到 fetch_queue，并携带预测 metadata
   - 同周期通过 `if_issue_fire_o/if_issue_next_pc_o` 将 `reg_pc` 更新到 predicted target 的 aligned word PC
   - IF 内部清空 fall-through word buffer，并设置 `half_sel_r = bp_ret_pc[1]`
11. `if_pending_pc_o` 在有当前 word 时输出当前 instruction PC；只有还在等 word response 时输出 `frontend_next_inst_pc_r`。
12. `frontend_next_inst_pc_o` 始终是 instruction PC；redirect 到 `0x1002` 后，即使 word 尚未返回也会输出 `0x1002`。

## 4. reg_pc.v 具体修改内容

1. `reg_pc` 现在保存 fetch word PC，不再表示当前 instruction PC。
2. WB/ID redirect 写入时强制 aligned：

```verilog
pc_o <= {redirect_pc[31:2], 2'b00};
```

3. IF 顺序更新来自 `stage_if.if_issue_next_pc_o`，该值也是 aligned fetch word PC，顺序取 word 时为 `pc+4`。
4. raw redirect PC 的 bit1 没有交给 `reg_pc` 保存，而是通过 `riscv_cpu.v` 原样传给 `stage_if.redirect_pc`，由 aligner 设置 halfword 起点。

## 5. riscv_cpu.v 具体修改内容

1. `stage_if` 新增端口已连接：
   - `fq_push_is_compressed`
   - `frontend_next_inst_pc_o`
2. `fetch_queue.push_is_compressed` 从临时 `1'b0` 改为：

```verilog
.push_is_compressed(ifq_push_is_compressed)
```

3. `frontend_next_inst_pc` 接入 empty-backend interrupt fallback：

```verilog
wire [31:0] frontend_oldest_pc = frontend_pending ?
                                 (ifq_nonempty ? ifq_head_pc : if_pending_pc) :
                                 frontend_next_inst_pc;
```

4. `redirect_valid/redirect_pc` 仍使用原有 IF redirect 仲裁结果：
   - WB redirect 优先
   - ID redirect 次之
5. PC 语义区分：
   - `reg_pc.pc_o` 是 fetch word PC
   - `stage_if.fq_push_pc` 是 instruction PC
   - `if_pending_pc_o` 和 `frontend_next_inst_pc_o` 都是 instruction PC

## 6. 保持不变的内容

```text
rvc_decompress 未修改；
stage_id 未修改；
csr_file 未修改；
btb halfword 粒度逻辑未重新修改；
EX/MEM/WB 未修改；
cache/bridge/SRAM 未修改；
CLINT/PLIC/FPU 未修改；
raw_inst/is_compressed 未传到后端。
```

## 7. directed case 自检

```text
同 word 两条 C 指令只请求一次 word：支持，低半 C 后 half_sel=1，继续消费同一个 word 高半；
低半字 32-bit 指令正常输出：支持，输出完整 word 并消费当前 word；
高半字 32-bit 跨 word 拼接正确：支持，等待 word1 有效后拼接 {word1[15:0], word0[31:16]}；
redirect 到 0x1002 后从高半开始：支持，reg_pc 写 0x1000，stage_if half_sel_r=redirect_pc[1]；
BTB 查询使用 instruction PC：支持，bp_fetch_pc=inst_pc；
fetch_queue full 不 consume：支持，push 不 fire 时 word buffer 和 half_sel 保持；
redirect 后旧 response 丢弃：支持，通过 stale_count 和 epoch 防止旧 response 写入新 buffer；
if_pending_pc_o 是 instruction PC：支持；
frontend_next_inst_pc_o 是 instruction PC：支持。
```

## 8. 后续阶段注意点

```text
riscv_cpu interrupt/trap/empty-backend PC 语义最终联调；
前端预测与后端 mispredict 的完整仿真；
更高性能的多 outstanding fetch 优化；
x5 alternate link register 的 RAS 增强；
fence.i / ICache flush 语义增强。
```
