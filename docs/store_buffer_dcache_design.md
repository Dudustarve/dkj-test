# RISC-V Core Store Buffer 与 DCache 设计说明

> 适用目录：`module/riscv_core/rtl_v01/`  
> 相关模块：`stage_mem.v`、`riscv_cpu.v`、`store_buffer_glue.v`、`store_buffer.v`、`dcache.v`

---

## 1. 文档目标与设计边界

本文档用于完整说明当前 RTL 中数据通路的写路径解耦方案：

1. Store 在 MEM 阶段只做分配（allocate），不直接写 dcache 阵列，也不直接下发到外部总线。
2. Store 的架构提交（architectural commit）统一绑定在 WB 退休边界。
3. 仅已退休 store 允许由后台 drain 写入 dcache。
4. dcache 保持“纯 cache core”职责，不承载 speculative store 生命周期管理。

### 1.1 设计目标

1. 保持精确异常与严格顺序提交语义。
2. 将“前台访存请求处理”与“后台已提交写回”解耦，提升可维护性。
3. 用明确的接口契约（REQ/WAIT pulse）约束 dcache 与下行 bridge 行为。
4. 让 PMU 统计具备分层可解释性（请求层、SB/glue 层、dcache core 层、下行流量层）。

### 1.2 非目标

1. 当前 dcache 不支持运行时 flush（`flush_flag` 被断言保护为不支持路径）。
2. 本文档不覆盖 ICache 实现细节。
3. 本文档不覆盖 AXI bridge 协议细节，只描述 dcache 对下行的握手契约。

---

## 2. 端到端链路总览

### 2.1 数据链路分层

```mermaid
flowchart LR
    A[MEM stage<br/>stage_mem] -->|mem_req_rwe/addr/data/sel| B[riscv_cpu 路由]
    B -->|dcache_rwe 非本地MMIO| C[store_buffer_glue]
    B -->|local_re/local_we 本地MMIO| M[CLINT/PLIC 本地端口]

    C -->|alloc/query/pop| D[store_buffer]
    E[WB retire boundary] -->|dc_commit_store| C
    F[redirect/new_exc/rst] -->|dc_flush_uncommitted| C

    C -->|dc_rw_flag/addr/data/mask| G[dcache core]
    G -->|mem_rw_flag/mem_addr/...| H[lower memory/bridge]

    D -->|head(committed)| C
    D -->|query youngest-byte-wins| C
```

### 2.2 关键控制信号来源

1. `mem_req_rwe`：由 `stage_mem` 发起的当前 MEM 请求类型（读/写）。
2. `dcache_rwe`：`riscv_cpu` 在“非本地 MMIO”条件下转发给 `store_buffer_glue` 的请求。
3. `dc_commit_store`：WB 退休边界产生，仅对“可退休、非异常、非 mret、且非本地 MMIO 的 store”有效。
4. `dc_flush_uncommitted`：`rst || wb_redirect_valid || mem_new_exc_flush`，用于清除未退休 store 与前台悬挂请求。
5. `storebuf_empty_i`：`store_buffer` 空状态反馈到 `stage_mem`，用于 FENCE 放行条件。

---

## 3. 模块职责切分

| 模块 | 核心职责 | 不做什么 |
|---|---|---|
| `stage_mem` | 访存对齐检查、load/store 请求发起、FENCE 等待条件、MEM 侧异常产生 | 不做 store 最终提交判定 |
| `riscv_cpu` | 本地 MMIO 分流、WB 退休边界生成 commit/flush 控制 | 不直接管理 SB 队列 |
| `store_buffer` | 维护 valid/committed 双窗口、支持 query/commit/flush/pop | 不直接访问 dcache 阵列 |
| `store_buffer_glue` | 前台请求调度、load merge、后台 drain 仲裁 | 不实现 cache miss/writeback/refill |
| `dcache` | cache 命中路径、替换、writeback、refill 状态机 | 不管理 speculative store 生命周期 |

---

## 4. Store 生命周期（从发起到可见）

### 4.1 阶段定义

1. **Allocate（MEM）**：`stage_mem` 对齐通过后发出 `mem_we`，语义是“向 SB 分配条目”。
2. **Commit（WB）**：指令在 WB 可退休时产生 `dc_commit_store`，将最老未提交条目标记为 committed。
3. **Drain（后台）**：`store_buffer_glue` 将 committed head 写入 dcache（`dc_rw_flag_o=2'b10`）。
4. **Pop（完成）**：dcache 写请求完成后，`store_buffer` 弹出该 committed head。

### 4.2 为什么要 MEM Allocate + WB Commit

1. MEM 阶段尽早接收 store，减少前台阻塞。
2. WB 边界统一决定架构可见性，保证与 trap/redirect 的精确语义一致。
3. flush 时可只丢弃未退休 tail，不破坏已退休 store 的最终落地。

### 4.3 本地 MMIO 的特殊路径

1. `is_local_mmio` 命中时，`mem_req_rwe` 不进入 dcache/SB，改走 `local_re_o/local_we_o`。
2. `dc_commit_store` 显式排除 `wb_is_local_mmio`，避免 MMIO store 误入 dcache 提交路径。

---

## 5. store_buffer 机制详解

### 5.1 核心状态：valid/committed 双窗口

1. `valid_count`：从 `head` 开始的总有效条目数（含未提交+已提交）。
2. `committed_count`：从 `head` 开始的已提交前缀长度。
3. 不变量：`0 <= committed_count <= valid_count <= SB_DEPTH`。

### 5.2 状态更新严格顺序

`store_buffer` 在组合更新中采用固定顺序：

1. `commit`（提交窗口前移）
2. `flush_uncommitted`（丢弃未提交 tail）
3. `alloc`（在 tail 追加新条目）
4. `pop_committed`（弹出已提交 head）

这个顺序保证同拍复杂事件可预测：

| 同拍事件 | 结果语义 |
|---|---|
| commit + flush | 刚退休的 store 保留在 committed 区，不会被 flush 丢掉 |
| flush + alloc_valid | alloc 被 `alloc_fire` 抑制，不会在 flush 拍注入新 speculative 条目 |
| flush + pop | 允许已在途 drain 完成并 pop，不破坏 committed 保序 |

### 5.3 Load 查询合并：youngest-byte-wins

1. query 以字地址匹配（`addr[31:2]`）。
2. 从“最新”到“最老”扫描有效条目。
3. 按字节 lane 决策，先命中者锁定该字节（byte-wise youngest wins）。

收益：支持部分写掩码覆盖，load 可以获得跨多个 store 的按字节合并结果。

---

## 6. store_buffer_glue 调度机制

### 6.1 前台请求模型

`store_buffer_glue` 接收上层 `rw_flag_`：

1. `rw_flag_[0]=1`：load 请求。
2. `rw_flag_[1]=1`：store allocate 请求。

并维护 pending shadow（`pending_*`）与 `busy`，用于跨拍完成请求。

### 6.2 Load 三种路径

1. **全前递（full forward）**：`sb_query_mask == 4'b1111`，直接返回 SB 合并字，不访问 dcache。
2. **部分前递（partial forward）**：有部分字节命中 SB，发起 dcache 读获得 base word，再 merge。
3. **无前递（no forward）**：SB 无命中字节，直接读 dcache。

合并函数：`merge_word(base, sb_data, sb_mask)`，以掩码覆盖对应字节。

### 6.3 Store 请求路径

1. 前台 store 不触发 dcache 写，只尝试 SB alloc。
2. 若 SB 满（`alloc_ready=0`），请求进入 pending 并维持 `busy`，直到后台 pop 释放空间。

### 6.4 后台 drain 策略

1. 仅在“本拍未启动前台 load 到 dcache”时允许后台 drain 使用 dcache 端口。
2. 条件满足：`sb_has_committed && !dc_busy_i && !drain_inflight_r`。
3. 启动后若同拍 `dc_done_i=1` 可直接 pop；否则置 `drain_inflight_r=1`，等待完成拍 pop。

### 6.5 Flush 语义（关键）

`kill_fg_req = flush_uncommitted_i`，只杀前台 speculative：

1. 清空前台 pending/busy/load-issued shadow。
2. 禁止 flush 拍产生前台 done、前台 alloc、前台 load launch。
3. 不主动清除 committed drain 在途事务；若在途 drain 恰好完成，允许完成并收尾。

该策略保证“已退休 store 最终可落地”，不会被误杀。

---

## 7. dcache 纯核机制

### 7.1 命中路径

1. **读命中**：直接返回命中字并 `done`。
2. **写命中**：按 `write_mask` 更新命中字，置 dirty，并 `done`。

### 7.2 缺失路径状态机

状态定义：

1. `STATE_IDLE`
2. `STATE_WB_REQ`
3. `STATE_WB_WAIT`
4. `STATE_REFILL_REQ`
5. `STATE_REFILL_WAIT`
6. `STATE_APPLY_WRITE`

行为要点：

1. miss 时选 victim；若 victim 有效且 dirty，先走 writeback，再 refill。
2. refill 按字 beat 写入 cache line；最后一 beat 时写 tag/valid/dirty 与 recency。
3. 对写 miss，在 refill 完成后进入 `STATE_APPLY_WRITE` 应用原始写请求并置 dirty。

### 7.3 下行 REQ/WAIT pulse 契约

1. 在 `*_REQ` 状态且 `!mem_busy` 时，输出单拍 `mem_rw_flag` 请求并转 `*_WAIT`。
2. 在 `*_WAIT` 状态，`mem_rw_flag` 必须保持 0，等待 `mem_done`。
3. `mem_done` 只能出现在 WAIT 状态；否则触发仿真断言。

这个契约避免“电平型重复发请求”导致的重复事务。

### 7.4 busy/done 对上层语义

1. `done` 是完成脉冲（组合 `req_done_now`）。
2. 如果 live 请求本拍未完成，dcache 捕获到 pending 并拉高 `busy`。
3. 请求在后续状态机完成时给出 `done`，并释放 `busy`。

### 7.5 flush 限制

当前实现为 write-back dcache，运行时 `flush_flag` 路径未实现，命中该输入会触发 ASSERT。

---

## 8. 精确异常、Flush 与 FENCE 交互

### 8.1 Flush 来源与作用范围

`dc_flush_uncommitted = rst || wb_redirect_valid || mem_new_exc_flush`

1. `store_buffer`：仅丢弃未提交 tail，保留 committed 前缀。
2. `store_buffer_glue`：清理前台 speculative pending，不杀后台 committed drain。

### 8.2 FENCE 语义

`stage_mem` 中 `FENCE` 指令在 `storebuf_empty_i=1` 前持续 `stallreq=1`，确保此前所有 store 已完成 drain/清空。

### 8.3 Kill 与 younger side effects

`stage_mem` 的 `kill_i`（来自更老指令产生的 WB redirect）优先级高，保证更年轻 MEM 指令不产生可见副作用。

---

## 9. 时序示例

### 9.1 正常 store 提交链路

1. 周期 T0：MEM 发起 store allocate，SB 接收成功（done=1）。
2. 周期 T1：该 store 到达 WB 并退休，`dc_commit_store=1`。
3. 周期 T2+：glue 观察到 `has_committed`，启动后台 drain 到 dcache。
4. 完成拍：dcache done，SB pop head。

### 9.2 store 后出现 redirect/异常 flush

1. 若 store 尚未退休：flush 会把它作为 uncommitted tail 丢弃。
2. 若 store 已退休：只要进入 committed 前缀，flush 不会删除它；后台 drain 继续完成。

### 9.3 load 与同地址未落地 store

1. load 查询 SB。
2. 全字命中则直接返回；部分命中则 dcache 读 base + SB 掩码合并。
3. 保证 load 看到程序序中最近一次 store 覆盖后的字节值（按字节 lane 合并）。

---

## 10. PMU 分层口径（实现对应）

为避免“统计混层”，当前设计将事件拆分为四层：

1. **MEM 请求层**：`mem_req_rwe` 上升沿采样（CPU 请求意图）。
2. **SB/glue 行为层**：alloc/commit/flush_drop、load forward 类型、drain launch/done。
3. **dcache core 层**：read/write hit/miss、refill_start、writeback_start。
4. **下行流量层**：dcache 对 lower memory 的 read/write REQ 脉冲。

建议在性能分析时按层解释，不跨层直接做“命中率/流量”推导。

---

## 11. 维护与验证建议

### 11.1 修改约束

1. 不要把 `dc_commit_store` 前移到 MEM，避免破坏精确异常边界。
2. 不要在 flush 中清除 committed drain 在途状态，避免丢失已退休 store。
3. 不要把 dcache 下行 REQ 改成电平保持，需继续保持 pulse 契约。

### 11.2 重点断言（已有）

1. `store_buffer`：`committed_count <= valid_count`、flush 后窗口关系正确。
2. `store_buffer_glue`：flush 拍不允许前台 done/alloc/load launch，且不能错误清空在途 drain。
3. `dcache`：WAIT 状态期间不得重复发请求，`mem_done` 不得越界出现。
4. `stage_mem`：FENCE 不得在 store buffer 非空时离开 MEM。

---

## 12. 一句话总结

当前实现本质是“**MEM 接入、WB 定义提交、SB 保序缓存、glue 调度合并、dcache 专注 miss engine**”的分层架构。该分层将正确性边界（precise/flush/fence）与性能边界（forward/drain/miss）清晰拆开，便于后续功能扩展与性能调优。
