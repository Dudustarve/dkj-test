# CK RISC-V 全量 Trap/Interrupt 设计文档（full_trap_design）

## 1. 文档范围与版本说明

本文档描述当前 rtl_v01 版本中断/异常子系统的完整实现，覆盖以下模块：

- `module/riscv_core/rtl_v01/riscv_cpu.v`
- `module/riscv_core/rtl_v01/csr_file.v`
- `module/riscv_core/rtl_v01/stage_id.v`
- `module/riscv_core/rtl_v01/stage_mem.v`
- `module/riscv_core/rtl_v01/riscv_core.v`
- `module/riscv_core/rtl_v01/clint_local.v`
- `module/riscv_core/rtl_v01/plic_local.v`
- `module/riscv_core/rtl_v01/defines.v`

本文档目标是说明：

1. 当前版本到底支持了哪些 trap/interrupt 特性。
2. CSR 的实现边界与状态转移规则。
3. 异常与中断在五级流水中的提交语义。
4. CLINT/PLIC 与本地 MMIO 通道如何集成与握手。
5. 为什么采用当前机制（设计动机与工程取舍）。

---

## 2. 设计目标与总体原则

本 CPU 是五级顺序流水（IF/ID/EX/MEM/WB），trap 设计遵循以下核心原则：

1. **WB 单点架构提交（architectural commit）**
   - 所有架构可见副作用（GPR、CSR、trap 入口）在 WB 统一生效。
   - 异常/MRET/中断都在 WB 边界仲裁，保证精确语义。

2. **Store 采用 Plan A（MEM 直发）并保持精确性**
   - Store 在 MEM 阶段发请求，不延迟到 WB。
   - 通过 `kill_i`（older redirect 同拍抑制 younger store）和 `interrupt_block`（禁止中断越过在途访存）维持精确边界。

3. **中断只在两类时机采样**
   - 正常 WB 退休边界。
   - 流水线全空且无更老访存阻塞。

4. **本地中断设备走 uncached 路径，绕过 dcache**
   - 数据访问在 `riscv_cpu.v` 内先做地址判定。
   - 命中 CLINT/PLIC 走 local 通道；否则走 dcache。

5. **最小 M-mode 实现**
   - 不引入 S/U 模式，不实现 delegation，不实现 `mtvec` vectored mode。

---

## 3. 能力总览（当前版本）

### 3.1 特权与 CSR 范围

- 仅支持 M-mode。
- `mstatus` 仅实现 `MIE`、`MPIE`、`MPP`（`MPP` 固定 WARL 为 `2'b11`）。
- `mtvec` 仅支持 direct mode（低 2 位强制 0）。

### 3.2 中断范围

支持 machine interrupt 三件套：

- MSI: `msip_i` / `MSIE` / `mcause=0x80000003`
- MTI: `mtip_i` / `MTIE` / `mcause=0x80000007`
- MEI: `meip_i` / `MEIE` / `mcause=0x8000000B`

优先级固定：

- `MEI > MSI > MTI`

### 3.3 异常范围

已支持同步异常：

- instruction address misaligned
- illegal instruction
- breakpoint
- load address misaligned
- store address misaligned
- ecall from M-mode
- load access fault
- store access fault

说明：

- 当前未新增 instruction access fault 的 IF 通路实现。
- local MMIO 未命中或设备非法访问可通过 MEM/WB 形成 load/store access fault。

---

## 4. 宏定义与地址映射（defines.v）

### 4.1 异常/中断编码

- `EXC_INST_ADDR_MISALIGNED = 0`
- `EXC_INST_ACCESS_FAULT = 1`
- `EXC_ILLEGAL_INST = 2`
- `EXC_BREAKPOINT = 3`
- `EXC_LOAD_ADDR_MISALIGNED = 4`
- `EXC_LOAD_ACCESS_FAULT = 5`
- `EXC_STORE_ADDR_MISALIGNED = 6`
- `EXC_STORE_ACCESS_FAULT = 7`
- `EXC_ECALL_MMODE = 11`

- `INT_MSIP_MCAUSE = 0x8000_0003`
- `INT_MTIP_MCAUSE = 0x8000_0007`
- `INT_MEIP_MCAUSE = 0x8000_000B`

### 4.2 MIP/MIE bit 位置

- `MIP_MSIP_BIT = 3`
- `MIP_MTIP_BIT = 7`
- `MIP_MEIP_BIT = 11`

### 4.3 本地 MMIO 地址区间

- `CLINT_BASE = 0x0200_0000`
- `CLINT_SIZE = 0x0001_0000`
- `PLIC_BASE  = 0x0C00_0000`
- `PLIC_SIZE  = 0x0021_0000`

### 4.4 PLIC 参数

- `PLIC_NUM_SRC = 8`
- `PLIC_PRIO_WIDTH = 3`

---

## 5. CSR 设计细节（csr_file.v）

## 5.1 接口

输入：

- `msip_i`、`mtip_i`、`meip_i`
- WB CSR 写接口
- `trap_enter_i` 与 trap 元数据
- `mret_i`

输出：

- `mtvec_o`、`mepc_o`
- `mstatus_mie_o`、`mstatus_mpie_o`
- `mie_msie_o`、`mie_mtie_o`、`mie_meie_o`
- `mip_msip_o`、`mip_mtip_o`、`mip_meip_o`

### 5.2 CSR 可见语义

1. `mstatus(0x300)`
   - 仅 bit3 MIE、bit7 MPIE、bit12:11 MPP。
   - `MPP` 写入时硬置 `2'b11`（WARL 固定 M）。

2. `mie(0x304)`
   - 仅 bit3 MSIE、bit7 MTIE、bit11 MEIE 生效。
   - 其它位读 0、写忽略。

3. `mip(0x344)`
   - 只读反映 `msip_i/mtip_i/meip_i`。
   - 软件写 `mip` 在 decode 层被判 illegal（`stage_id.v` 保持该约束）。

4. `mtvec(0x305)`
   - low 2 bits 强制 0，direct-only。

5. `mepc(0x341)`
   - low 2 bits 强制 0。

6. 只读常量 CSR
   - `misa`、`mvendorid`、`marchid`、`mimpid`、`mhartid` 保持当前实现。

### 5.3 状态更新顺序（关键）

时序 always 块顺序为：

1. 先应用 WB 正常 CSR 写。
2. 再应用 MRET。
3. 最后应用 trap_enter。

这是为了确保同拍多事件时行为确定，且符合“trap 覆盖性最高”的设计预期。

---

## 6. 五级流水下的 Trap 提交机制（riscv_cpu.v）

## 6.1 WB 优先级树

WB 组合仲裁优先级：

1. `wb_exc_valid`（同步异常最高优先级）
2. `wb_is_mret`
3. 正常退休

在 2) 和 3) 中允许同拍“退休后立即中断重入”。

### 6.2 Post-retire 虚拟 CSR 视图

为保证“退休后状态”参与同拍中断判定，构建以下虚拟视图：

- `post_mie`
- `post_msie`
- `post_mtie`
- `post_meie`
- `post_mtvec`
- `post_retire_pc`

关键语义：

1. 若 WB 是 MRET：
   - `post_mie = csr_mstatus_mpie`
   - `post_retire_pc = csr_mepc`

2. 若 WB 是 CSR 写 `mstatus/mie/mtvec`：
   - `post_*` 反映写后值，而非旧 CSR 值。

### 6.3 中断统一优先级编码

定义：

- `pending_mei = post_mie & post_meie & meip_i`
- `pending_msi = post_mie & post_msie & msip_i`
- `pending_mti = post_mie & post_mtie & mtip_i`

cause 选择：

- `pending_mei` -> `INT_MEIP_MCAUSE`
- else if `pending_msi` -> `INT_MSIP_MCAUSE`
- else if `pending_mti` -> `INT_MTIP_MCAUSE`
- else no interrupt

### 6.4 中断采样窗口

两条路径：

1. `take_interrupt_after_retire_normal`
   - 需要 `wb_can_retire`。
2. `take_interrupt_empty`
   - 需要 `pipeline_empty`。

最终：

- `take_interrupt_after_retire = normal || empty`

这保证 reset/flush 后 pipeline 空窗也可响应 pending 中断。

### 6.5 中断阻塞（保证 store 精确边界）

- `interrupt_block = mem_interrupt_block || ex_is_store`

含义：

1. EX 即将进入 MEM 的 store 不允许被中断越过。
2. MEM 正在处理/等待完成的 load/store/local MMIO 也不允许被中断越过。

---

## 7. MEM 阶段异常与精确语义（stage_mem.v）

## 7.1 状态机模型

- `S_IDLE`：无在途数据事务。
- `S_WAIT`：请求已发出，等待 `mem_done`。

单 outstanding，适配本地 MMIO 与 dcache 的统一返回模型。

### 7.2 Misaligned 异常

在发请求前判定：

- load misalign -> `EXC_LOAD_ADDR_MISALIGNED`
- store misalign -> `EXC_STORE_ADDR_MISALIGNED`

misaligned 时不发 dcache/local 请求，并 `new_exc_flush_o=1` 立即冲刷 younger。

### 7.3 Access fault（新增）

在 `S_WAIT && mem_done` 时：

- load + `mem_error_i=1` -> `EXC_LOAD_ACCESS_FAULT`
- store + `mem_error_i=1` -> `EXC_STORE_ACCESS_FAULT`

并执行：

- `we_o=0`
- `exc_valid_o=1`
- `exc_tval_o=mem_addr_i`
- `new_exc_flush_o=1`

语义重点：

- faulting instruction 保留并继续到 WB 提交 trap。
- younger 指令被立即 flush。

### 7.4 Younger MEM 指令 kill 规则

- `kill_i`（来自 `wb_redirect_valid`）在 MEM 具有高优先级。
- older trap/mret/interrupt 同拍 redirect 时，可抑制 younger MEM store 副作用。

---

## 8. dcache 与本地 MMIO 路由机制（riscv_cpu.v）

## 8.1 路由判定点

在 stage_mem 输出请求后、进入 dcache 前判定：

- `is_local_clint`
- `is_local_plic`
- `is_local_mmio = is_local_clint || is_local_plic`

### 8.2 通道选择规则

1. 命中 local MMIO：
   - `stage_mem` 的 `data/busy/done/error` 取自 `local_*`。
   - dcache 请求被压制（`dcache_rwe=0`）。

2. 非 local MMIO：
   - 维持原 dcache 路径。
   - `local_re_o/local_we_o` 为 0。

3. 错误信号：
   - dcache 路径当前固定 `mem_rsp_error=0`。
   - local 路径使用 `local_error_i`。

---

## 9. 顶层本地设备集成（riscv_core.v）

## 9.1 集成关系

- `clint_local` 输出：`msip_o`、`mtip_o`
- `plic_local` 输出：`meip_o`
- `riscv_cpu` 输入：`msip_i/mtip_i/meip_i`

当前实现保留了一个兼容钩子：

- CPU 的 `mtip_i = clint_mtip | external mtip_i`

该钩子用于旧测试兼容；默认架构主路径仍以 CLINT 作为 MTIP 来源。

### 9.2 本地 MMIO 路由器

这是一个薄解码层（单 master，单 outstanding）：

1. 命中 CLINT 区间：请求转发到 CLINT。
2. 命中 PLIC 区间：请求转发到 PLIC。
3. 都不命中：返回 error。

miss 响应通过 `miss_pending_r` 形成 1-cycle busy/done/error，兼容 `stage_mem` 的 S_WAIT 握手。

---

## 10. CLINT 设计（clint_local.v）

## 10.1 定位

- 单 hart、本地、uncached。
- 同 `sys_clk` 域。
- 不实现多 hart 与复杂 CDC。

### 10.2 寄存器映射（hart0）

基址 `CLINT_BASE`：

- `+0x0000` : `msip0`（仅 bit0 有效）
- `+0x4000` : `mtimecmp0[31:0]`
- `+0x4004` : `mtimecmp0[63:32]`
- `+0xBFF8` : `mtime[31:0]`
- `+0xBFFC` : `mtime[63:32]`

### 10.3 行为

1. `msip_o = msip_r[0]`
2. `mtip_o = (mtime_r >= mtimecmp_r)`
3. `mtime_r` 默认每拍 +1
4. `mtimecmp_r` 复位初值全 1（避免上电即 MTIP）
5. 写 `msip` 仅更新 bit0
6. `mtime/mtimecmp` 支持 byte strobe 写
7. 非法 offset 返回 `rsp_error_o=1` 且无副作用

### 10.4 mtime 写冲突规则

当前实现保证“写 mtime low/high 同拍优先于自增”：

- 若本拍写 mtime low/high，不执行自动 +1。
- 否则执行常规 tick。

### 10.5 访问时序

固定 1-cycle response：

- 请求接受后下一拍 `done=1`
- `busy` 在 pending 周期为 1
- `error` 仅与该拍 `done` 对齐有效

---

## 11. PLIC 设计（plic_local.v）

## 11.1 定位

- 单 hart、单 M-context。
- 最小 PLIC 实现。
- 同步后参与仲裁。

### 11.2 外部中断输入同步

对 `ext_irq_i[NUM_SRC-1:0]` 做 2FF：

- `ext_irq_sync_ff1`
- `ext_irq_sync_ff2`

然后由同步后的电平参与 gateway/pending。

### 11.3 Source ID 规则

- source ID 0 保留为“无中断”。
- `ext_irq_i[k]` 对应 source ID `k+1`。

### 11.4 寄存器布局

基址 `PLIC_BASE`：

- `+0x000000 + 4*i` : `priority[i]`, i=1..NUM_SRC
- `+0x001000` : pending bits（只读）
- `+0x002000` : enable bits（hart0 M-context）
- `+0x200000` : threshold
- `+0x200004` : claim/complete

超出支持范围地址返回 `error=1`。

### 11.5 pending/gateway 机制

每个 source 维护：

- `ip[i]`：pending 位
- `busy[i]`：已被 claim 但未 complete

规则：

1. 若同步电平为 1，且 `ip=0` 且 `busy=0`，置 `ip=1`。
2. claim source i：`ip[i]=0`，`busy[i]=1`。
3. complete source i：`busy[i]=0`。
4. complete 后若外部电平仍高，可再次置 pending。

这保证了“complete 前不重复入队”，且兼容 level interrupt。

### 11.6 仲裁器

同时计算两个结果：

1. `best_notify_id`
   - 候选集合：`pending && enabled && (priority > threshold) && (priority != 0)`
   - 用于 `meip_o`

2. `best_claim_id`
   - 候选集合：`pending && enabled`
   - 用于 claim 返回

tie-break：

- 同优先级下 source ID 小者优先。

当无候选时：

- `best_notify_id = 0`
- `best_claim_id = 0`

### 11.7 claim/complete 语义

1. 读 claim 地址：
   - 返回 `best_claim_id`
   - 若返回非 0，同拍执行 claim side effect（清 ip、置 busy）

2. 写 complete 地址：
   - 写入 id
   - 若 id 合法（1..NUM_SRC），清 `busy[id]`
   - 非法 id 当前实现为忽略（不报错）

### 11.8 访问时序

固定 1-cycle response，含 claim 副作用。

---

## 12. 关键精确语义说明

### 12.1 同步异常优先于异步中断

WB 仲裁中 `wb_exc_valid` 最高优先级，确保 faulting instruction trap 不被同拍中断抢占。

### 12.2 MRET 边界语义

若 MRET 退休后中断条件成立：

- `commit_mret` 仍发生。
- redirect 走 `mtvec`（中断入口）。
- trap 的 `mepc` 写恢复后的 resume PC（`csr_mepc`）。

### 12.3 普通退休后的同拍中断

正常退休时：

1. GPR/CSR 写回先提交。
2. 再用 post-retire 虚拟 CSR 状态判定中断。
3. 若中断成立，同拍 trap_enter，`mepc=post_retire_pc`。

### 12.4 Store/MMIO store 不被 younger interrupt 越过

通过 `mem_interrupt_block || ex_is_store` 保证中断采样不会跨越：

- EX 即将入 MEM 的 store
- MEM 在途 load/store/local MMIO

### 12.5 local MMIO access fault 精确提交

local miss 或设备 error 经 `mem_error_i` 在 MEM/WB 形成 `load/store access fault`：

- younger 立即 flush
- faulting instruction 保留到 WB 提交 trap

---

## 13. 当前实现边界与已知取舍

1. 不支持 S/U 模式。
2. 不支持 delegation（`medeleg/mideleg`）。
3. 不支持 `mtvec` vectored mode。
4. IF 侧 instruction access fault 未打通。
5. `riscv_core` 中保留外部 `mtip_i` 兼容钩子（可后续按项目策略去掉）。

---

## 14. 结语

当前版本已经形成完整的 M-mode trap 子系统：

- WB 单点精确提交
- MEM 直发 store 的精确边界保障
- MSI/MTI/MEI 全链路
- CLINT/PLIC 本地 uncached 集成
- local MMIO access fault 精确化
- empty-pipeline interrupt 支持

该实现在保证语义正确性的同时，保持了数据通路改动最小化与模块职责清晰，适合作为后续扩展（例如完整 SoC 外设、更多 context、向量化 mtvec）的稳定基础。
