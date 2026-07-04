# RISC-V CPU 中断/异常处理系统设计文档

> 适用模块：`module/riscv_core/rtl_v01/`  
> 核心文件：`riscv_cpu.v`、`csr_file.v`、`stage_id.v`、`stage_mem.v`、`defines.v`

---

## 1. 概述与设计目标

本 CPU 是一个五级顺序流水线（IF → ID → EX → MEM → WB），实现 RISC-V RV32I + Zicsr 指令集，仅支持 M 模式（Machine Mode）。其中断/异常处理系统以"最小但正确"为设计原则，在资源开销最低的前提下满足 RISC-V 特权规范对 M 模式陷阱处理的基本要求。

### 设计原则

1. **精确异常（Precise Exception）**：每条异常指令在 WB 阶段才正式提交 trap 状态，确保异常前的所有指令已退休，异常指令之后的指令均被取消，符合 RISC-V 规范对精确异常的要求。
2. **单一提交点**：所有架构状态（GPR、CSR）的更新集中在 WB 阶段，流水线中间各阶段只读不写，消除了中间阶段写 CSR 引入的不确定性。
3. **中断即插即用（Post-retire 模型）**：在 WB 点利用"退休后 CSR 虚拟状态"对中断进行采样，允许 MRET 恢复使能位的同一拍立即响应等待中的外部中断，无需额外流水级延迟。
4. **序列化保守策略**：带副作用的指令（CSR 读写、MRET、异常指令）进入流水线即被标记为序列化，前端停发直到该指令提交，避免了 CSR 旁通的实现复杂度。
5. **Direct 模式 mtvec**：仅支持直接寻址（MODE=0），所有异常/中断均跳转到同一入口 `mtvec[31:2]_00`。

---

## 2. 设计特性总览

| 特性 | 支持情况 | 说明 |
|------|----------|------|
| M 模式同步异常 | ✅ | 6 种异常，见第 4 节 |
| 机器定时器中断（MTIP） | ✅ | 唯一支持的中断源 |
| 软件中断 / 外部中断 | ❌ | 当前不支持 |
| S 模式 / U 模式 | ❌ | M 模式单权限设计 |
| 向量模式 mtvec | ❌ | 仅 Direct 模式（MODE=0） |
| 精确异常 | ✅ | WB 单点提交，严格顺序 |
| Post-retire 中断采样 | ✅ | WB 虚拟CSR状态，支持 MRET 后立即中断 |
| 空流水线中断 | ✅ | 流水线空时仍可响应 MTIP |
| 异步 mtip_i 元稳定性防护 | ✅ | 2 级 FF 同步器 |
| CSR 数据旁通 | ❌ | 序列化代替旁通，避免复杂度 |
| FENCE.I / FENCE | ✅（序列化） | 通过序列化指令处理 |
| 精确存储（Store 不提前）| ✅ | MEM 完成后才退休，WB 不再重发存储 |

---

## 3. 支持的 CSR 寄存器

本设计仅实现 M 模式最小 CSR 集，共 13 个地址有效入口，未实现地址访问时 `raddr_legal_o=0`，由 ID 阶段转化为非法指令异常（mcause=2）。

### 3.1 CSR 地址映射与实现细节

#### mstatus — 0x300（读写）

```
Bit 31:13  固定 0（未实现字段）
Bit 12:11  MPP   — WARL，仅合法值 2'b11（M 模式），硬连接写入 2'b11
Bit 7       MPIE  — trap 入口时保存 MIE，MRET 时恢复后置1
Bit 3       MIE   — 全局中断使能；reset 值 0，即复位后中断全局屏蔽
其余位     固定 0（SPP/SIE/UIE 等 S/U 功能位）
```

**复位值**：`0x0000_1800`（仅 MPP=2'b11，MIE=0，MPIE=0）。

**设计原因**：MPP 硬写 M 模式（2'b11）是因为本设计只有 M 模式，写入其他值无意义，符合 WARL 语义。MIE 复位为 0 确保 reset 后 CPU 在完成初始化之前不会被外部中断打断。

#### misa — 0x301（只读）

固定返回 `0x4000_0100`，表示 32 位宽（bit31:30=01）+ I 扩展（bit8=1），软件不可修改。

#### mie — 0x304（读写）

```
Bit 7   MTIE — 机器定时器中断使能；reset 值 0
其余位  固定 0（SSIE/MSIE/SEIE/MEIE 均不实现）
```

读回时只有 bit[7] 有效，软件写入其他位被忽略。

#### mtvec — 0x305（读写）

```
Bit 31:2   BASE — 陷阱入口地址，4 字节对齐
Bit 1:0    MODE — 硬连接 00（Direct），写入其他值被截断
```

写入时低 2 位强制清零（`{wdata[31:2], 2'b00}`），读出同样清零，软件无法设置 Vectored 模式。

#### mscratch — 0x340（读写，全 32 位）

scratch 寄存器，供 M 模式 trap handler 保存上下文使用，无特殊限制，全 32 位可读写。

#### mepc — 0x341（读写）

```
Bit 31:2   异常/中断返回地址；IALIGN=32，因此 bit1:0 强制清零
Bit 1:0    强制 0（当前实现不支持压缩指令 C 扩展）
```

写入时 `{wdata[31:2], 2'b00}`，读出同样清零。trap 入口时由硬件写入：同步异常写 `wb_pc`（出错指令地址），中断写 `post_retire_pc`（退休后下一条指令地址）。

#### mcause — 0x342（读写，全 32 位）

```
Bit 31      1 = 中断，0 = 同步异常
Bit 30:0    异常/中断号
```

全 32 位可读写；trap 入口时由硬件写入，可被软件覆盖（用于陷阱嵌套等场景）。

#### mtval — 0x343（读写，全 32 位）

```
同步异常时写入：
  illegal instruction  → 出错指令全 32 位编码
  misaligned load/store → 出错有效地址
  misaligned PC（JAL/JALR/Branch）→ 计算出的目标地址
  ECALL / EBREAK → 0
```

全 32 位可读写，trap 入口后软件可自由修改。

#### mip — 0x344（只读）

```
Bit 7   MTIP — 直接反映同步器输出 mtip_synced（外部 mtip_i 经2级FF）
其余位  固定 0
```

软件不可写（写操作被忽略）。MTIP 的清除必须通过内存映射的 `mtimecmp` 寄存器，由外部定时器逻辑拉低 `mtip_i`。

> **注意**：`csr_file.v` 内部 `mip_w` 使用的是原始 `mtip_i`，但中断采样路径（`interrupt_condition`）使用的是 `mtip_synced`（2 级同步器输出）。读 mip CSR 反映的是 `mtip_i` 原始值（非同步值），这是实现层面的简化，在软件通过轮询 mip 加以判断时不影响正确性。

#### 厂商/硬件标识寄存器（只读，全 0）

| 地址 | 名称 | 返回值 |
|------|------|--------|
| 0xF11 | mvendorid | 0 |
| 0xF12 | marchid | 0 |
| 0xF13 | mimpid | 0 |
| 0xF14 | mhartid | 0（单核，hartid 固定 0） |

---

## 4. 支持的异常与中断类型

### 4.1 同步异常（mcause bit31=0）

| mcause 值 | 异常名称 | 触发条件 | 检测阶段 | mtval 内容 |
|-----------|----------|----------|----------|-----------|
| 0 | Instruction Address Misaligned | JAL/JALR 目标或分支跳转目标未 4 字节对齐 | ID | 目标地址 |
| 2 | Illegal Instruction | 未知 opcode、未实现 CSR 地址 | ID | 指令编码 |
| 3 | Breakpoint | EBREAK 指令 | ID | 0 |
| 4 | Load Address Misaligned | LH/LHU 地址 bit[0]≠0，LW 地址 bit[1:0]≠00 | MEM | 有效地址 |
| 6 | Store/AMO Address Misaligned | SH 地址 bit[0]≠0，SW 地址 bit[1:0]≠00 | MEM | 有效地址 |
| 11 | Environment Call from M-mode | ECALL 指令 | ID | 0 |

> LB/LBU、SB 无对齐要求，不生成地址未对齐异常。

### 4.2 中断（mcause bit31=1）

| mcause 值 | 中断名称 | 触发信号 |
|-----------|----------|----------|
| 0x8000_0007 | Machine Timer Interrupt（MTIP） | `mtip_i`（外部输入，需经同步器） |

---

## 5. 异常检测流水线

### 5.1 ID 阶段异常检测（`stage_id.v`）

ID 阶段解码时并行完成以下检测：

**非法指令（mcause=2）**  
具体触发来自两个路径：
- 指令编码无法识别（`inst_valid=0`），覆盖所有 undefined opcode。
- CSR 指令访问未实现地址：`csr_file.v` 组合读路径（`raddr_legal_o=0`）被 ID 检查，合并为非法指令。
- mtval 写入完整的 32 位指令编码，便于 handler 定位问题指令。

**ECALL（mcause=11）/ EBREAK（mcause=3）**  
检测 opcode=SYSTEM + funct12 直接判断，mtval 固定写 0。

**指令地址未对齐（mcause=0）**  
分三类目标地址计算路径：
- JAL：目标 = `pc + J_imm`，若 bit[1:0]≠00 则触发，同时复位 `br=0` 抑制 ID 重定向（让 WB 接管控制流）。
- JALR：目标 = `(rs1 + I_imm) & ~1`，若 bit[1:0]≠00 则触发；由于 JALR 需要 rs1 值，此处计算的是预期目标（旁通后转发的 rs1）。
- Branch taken：仅当分支条件成立（`br=1`）时检查目标 = `pc + B_imm`，避免 not-taken 分支的误触发。

所有 ID 阶段异常输出：`exc_valid_o`, `exc_cause_o`, `exc_tval_o`，通过流水级寄存器携带至 WB。

**关键设计细节**：ID 阶段确认异常后，同时设置 `serializing_o=1`，触发前端 `front_end_hold`，防止后续指令进入流水线并引入新的流水级寄存器更新干扰。

### 5.2 MEM 阶段异常检测（`stage_mem.v`）

MEM 阶段执行实际内存访问，同时原生检测访问地址对齐：

```
Load  misaligned (mcause=4):
  LH/LHU: mem_addr[0] != 0
  LW:     mem_addr[1:0] != 2'b00

Store misaligned (mcause=6):
  SH: mem_addr[0] != 0
  SW: mem_addr[1:0] != 2'b00
```

对齐检测为纯组合逻辑，在地址计算完成后立即得出结果。一旦检测到未对齐：
- 内存访问接口（`mem_re`/`mem_we`）立即置 0，不发出实际访问请求。
- `new_exc_flush_o` 置 1，通知流水线控制器刷新当前 MEM 之前的 IF/ID/EX/MEM 阶段，让该异常指令独自前进至 WB。
- `interrupt_block_o` 维持 0（未对齐异常不算"正在进行存储事务"）。

MEM 阶段同样通过状态机管理多周期访存（`S_IDLE`/`S_WAIT`；握手信号 `mem_busy`/`mem_done`）。当 MEM 处于 `S_WAIT` 状态（等待 dcache 就绪）时，`interrupt_block_o=1`，阻止中断打断进行中的存储事务。

### 5.3 异常信息的流水线传播

异常元数据（`exc_valid`, `exc_cause`, `exc_tval`）作为流水线寄存器字段随指令级联传播，不修改数据路径：

```
stage_id 生成
    → reg_id_ex（携带 exc_valid/cause/tval）
    → stage_ex（直通，EX 不新增异常）
    → reg_ex_mem（携带 exc_valid/cause/tval）
    → stage_mem（可能在此新增 MEM 异常，覆盖 exc_valid/cause/tval）
    → reg_mem_wb（携带最终 exc_valid/cause/tval）
    → WB 提交：exc_valid=1 时触发 trap 入口
```

每个流水级寄存器均有 `flush` 信号，当上游刷新时全部清零（包括 `exc_valid`），保证错误路径上的异常信息不会提交。

---

## 6. 中断处理机制

### 6.1 外部中断信号同步

`mtip_i` 是一个来自外部（SoC 级）的异步信号，直接采样存在亚稳态风险。本设计使用 **2 级 D 触发器同步器**（`riscv_cpu.v`）：

```verilog
reg [1:0] mtip_sync;
always @(posedge clk) begin
    mtip_sync <= {mtip_sync[0], mtip_i};
end
wire mtip_synced = mtip_sync[1];
```

同步器引入 2 拍延迟，换取了 `mtip_synced` 对时钟域的稳定可靠采样。

**设计权衡**：2 级同步器是亚稳态概率与延迟的经典折中。相较 1 级（仍有较高亚稳态概率）和 3 级（不必要的 3 拍延迟），2 级是标准工程实践。

### 6.2 中断使能条件

中断能够被响应，必须同时满足以下三个条件：

```
interrupt_condition = post_mie    // mstatus.MIE = 1（全局使能）
                   && post_mtie   // mie.MTIE = 1（定时器中断使能）
                   && mtip_synced // 同步后的外部定时器中断请求
```

使用 `post_mie` / `post_mtie` 而非直接读取 CSR 寄存器输出，是 **Post-retire 模型**的关键（见 6.4 节）。

### 6.3 中断阻塞条件

即使中断使能条件满足，以下两个条件会阻止当前周期响应中断：

**`mem_interrupt_block`（MEM 存储事务进行中）**  
当 `stage_mem.v` 状态机处于 `S_WAIT`（等待 AXI/总线应答）且 `kill_i=0` 时置 1。允许进行中的 Load/Store 先完成，避免存储数据部分写入后被中断打断，产生不确定存储副作用。

**`ex_is_store`（EX 阶段有待发出的存储指令）**  
当 EX 阶段持有有效的 SB/SH/SW 指令时：
```verilog
wire ex_is_store = ex_valid && !ex_exc_valid && !ex_is_mret &&
                   ((ex_aluop == EXE_SB_OP) || (ex_aluop == EXE_SH_OP) || (ex_aluop == EXE_SW_OP));
```
该存储指令下一拍将在 MEM 发出请求，若此时响应中断将冲刷 MEM 阶段，导致存储丢失。必须等到该存储进入 MEM 并被确认后再采样中断。

**综合效果**：中断响应总在"最近一条 Load/Store 已全部完成"之后，保证了中断边界处的存储原子性。

### 6.4 Post-retire 虚拟 CSR 状态（核心机制）

**问题背景**：若中断采样直接用已提交的 CSR 寄存器值，则 MRET 指令需要两步才能响应中断：
1. 第 1 拍：MRET 在 WB 提交，CSR 寄存器更新（MIE←MPIE=1）。
2. 第 2 拍：中断条件成立，下一拍才跳转。

第 2 拍中间有一个"MIE=1、前端未跳转"的窗口，理论上合法，但会白白浪费一个周期。

**解决方案**：在 WB 阶段计算"退休后 CSR 的虚拟值"（`post_*`），在同一周期同时评估中断条件：

```verilog
always @(*) begin
    post_mie    = csr_mstatus_mie;   // 默认：当前寄存器值
    post_mtie   = csr_mie_mtie;
    post_mtvec  = csr_mtvec;
    post_retire_pc = wb_next_pc;

    if (wb_can_retire) begin
        if (wb_is_mret) begin
            // MRET 退休后 MIE 将变为 MPIE 的当前值
            post_mie = csr_mstatus_mpie;
            // 中断 mepc = csr_mepc（MRET 的返回地址）
            post_retire_pc = csr_mepc;
        end
        if (wb_csr_en && wb_csr_we) begin
            // CSR 写指令退休后，相关位立即反映新值
            if (wb_csr_addr == 12'h300) post_mie  = wb_csr_wdata[3];
            if (wb_csr_addr == 12'h304) post_mtie = wb_csr_wdata[7];
            if (wb_csr_addr == 12'h305) post_mtvec = {wb_csr_wdata[31:2], 2'b00};
        end
    end
end
```

**效果**：
- `csrwi mstatus, MIE_BIT` 退休的同一拍，若 MTIP 已 pending，中断立刻触发。
- `mret` 退休后若 MPIE=1 且 MTIP pending，中断在 MRET 退休的同一拍触发，mepc 正确指向 `csr_mepc`（MRET 本应返回的地址）。

### 6.5 空流水线中断采样

**问题**：流水线刷新（trap 入口）后，如果 MTIP 仍然 pending，流水线从 mtvec 重新开始取指，在第一条指令到达 WB 之前（约 4 个时钟周期），`wb_valid=0`，`wb_can_retire=0`，中断条件 `take_interrupt_after_retire_normal=0`，中断无法被再次触发，造成延迟。

**解决方案**：增加 `take_interrupt_empty` 采样路径：

```verilog
wire pipeline_empty = !wb_valid && !mem_valid && !ex_valid && !id_valid;
wire take_interrupt_empty = pipeline_empty && !interrupt_block && interrupt_condition;
```

当所有流水级均为空（bubble）且中断使能条件成立，即可立刻响应，`mepc` 写入当前 `pc`（当前 IF 正在取的 PC，即中断发生时应保存的返回地址）。

---

## 7. Trap 入口流程

### 7.1 WB 阶段提交优先级

所有架构状态变更（含 trap 入口）以下述优先级在 WB 阶段决定，高优先级可覆盖低优先级的重定向：

```
优先级 1（最高）：同步异常（wb_exc_valid=1）
  → mepc = wb_pc（出错指令自身地址）
  → mcause = wb_exc_cause
  → mtval = wb_exc_tval
  → 重定向到 csr_mtvec
  → 不执行正常退休副作用（GPR/CSR写回被跳过）

优先级 2：MRET + 中断同时触发
  → commit_mret=1（恢复 mstatus: MIE←MPIE, MPIE←1, MPP←11）
  → commit_trap_enter=1（新中断入口: mepc=post_retire_pc=csr_mepc）
  → 重定向到 post_mtvec（中断处理程序）

优先级 3：纯 MRET（无中断）
  → commit_mret=1
  → 重定向到 csr_mepc

优先级 4：正常退休 + 中断
  → CSR 写回（若有）
  → GPR 写回（若有）
  → commit_trap_enter=1
  → mepc = post_retire_pc（退休后下一条指令地址）
  → 重定向到 post_mtvec
  
优先级 5（最低）：正常退休（无中断）
  → CSR 写回（若有）
  → GPR 写回（若有）
  → 无重定向
```

> **说明**：存储指令（SB/SH/SW）在 MEM 阶段已完成硬件写操作，WB 阶段不再有专门的"存储提交"动作，此处 WB 提交仅涉及 GPR/CSR/trap 状态。

### 7.2 CSR 状态机三步顺序更新（`csr_file.v`）

在每个时钟上升沿，CSR 寄存器的 next 值按如下三步顺序叠加，后一步可覆盖前一步的结果：

```
初始：mstatus_n = mstatus_r（默认保持）

Step 1：WB CSR 写（wb_csr_we_i）
  对应 CSRRW / CSRRS / CSRRC 指令退休时的显式 CSR 写入。
  按寄存器地址分别更新受影响字段：
    mstatus[3]   (MIE)  ← wdata[3]
    mstatus[7]   (MPIE) ← wdata[7]
    mstatus[12:11](MPP) ← 2'b11（WARL 硬覆盖）
    mie[7]       (MTIE) ← wdata[7]
    mtvec[31:2]        ← wdata[31:2]，低2位清零
    mepc[31:2]         ← wdata[31:2]，低2位清零
    mcause, mtval, mscratch ← 全32位

Step 2：MRET 恢复（mret_i）
  从 mstatus_r（pre-update 值，即 Step 1 之前的寄存器值）读取 MPIE：
    MIE  ← mstatus_r[7]   （旧 MPIE）
    MPIE ← 1               （per spec，恢复为1）
    MPP  ← 2'b11           （WARL）
  注意：读 mstatus_r 而非 mstatus_n，确保 MRET 与同周期 CSR 写不相互干扰。

Step 3：Trap 入口（trap_enter_i，最高优先级，可覆盖前两步的 mstatus 更新）
  mepc   ← {trap_mepc_i[31:2], 2'b00}
  mcause ← trap_mcause_i
  mtval  ← trap_mtval_i
  MPIE   ← mstatus_n[3]  （保存当前 MIE，mstatus_n 是经过 Step 1/2 后的值）
  MIE    ← 0              （关中断）
  MPP    ← 2'b11          （WARL）
```

**设计意图**：Step 2 读 `mstatus_r` 而非 `mstatus_n` 是一个关键细节。当 WB 同时退休 MRET（wb_is_mret=1）且发生了 Post-retire 中断时，会产生 `mret_i=1` 且 `trap_enter_i=1` 同时成立的情况（优先级 2 路径）：
- Step 2 的 MRET 效果被 Step 3 的 trap 入口 **完全覆盖**（MIE、MPIE、MPP 均被 Step 3 重写）。
- Step 2 使用 `mstatus_r` 避免了 Step 1 是否修改 mstatus 对 MRET 恢复逻辑的影响，简化了状态更新的推理。

### 7.3 mepc 选择规则

| 触发场景 | mepc 写入值 | 说明 |
|---------|------------|------|
| 同步异常 | `wb_pc` | 出错指令的 PC，MRET 后重试或跳过 |
| 正常退休后中断 | `post_retire_pc = wb_next_pc` | 中断点为退休指令的下一条 |
| MRET 后立即中断 | `post_retire_pc = csr_mepc` | MRET 本应返回的地址，确保中断返回后能继续执行 |
| 空流水线中断 | `pc`（当前 IF 取指 PC） | 流水线空时保存当前 PC 作为恢复点 |

---

## 8. MRET 返回流程

`mret`（Opcode=SYSTEM, funct12=0x302）在 ID 阶段被解码并设置 `is_mret_o=1`，同时 `serializing_o=1`，触发前端持有，让 MRET 独自流过流水线至 WB。

WB 阶段确认 `wb_is_mret=1` 且 `!wb_exc_valid`（未被更高优先级异常覆盖）后：

1. `commit_mret=1` 发送给 `csr_file.v`，触发 Step 2（MIE←MPIE, MPIE←1, MPP←11）。
2. `wb_redirect_valid_r=1`，`wb_redirect_pc_r = csr_mepc`（此时 `csr_mepc` 是 trap 入口时保存的值）。
3. 所有流水线阶段被 `wb_redirect` 冲刷。

**MRET 后中断同时触发的特殊处理**：  
若 `take_interrupt_after_retire=1`（中断条件成立），则 `commit_mret=1` 和 `commit_trap_enter=1` 同时被置位。从 CSR 状态机视角：
- Step 2（MRET）先恢复 MIE←old_MPIE
- Step 3（Trap）再次盖写：MIE←0，MPIE←Step2 结果（已恢复的 MIE），MPP←11。

最终效果等价于：先执行 MRET 恢复 MIE，再立刻进入中断处理，符合规范语义。

---

## 9. 流水线刷新机制

### 9.1 刷新信号表

| 信号 | 触发条件 | 刷新范围 | 设计意图 |
|------|----------|----------|----------|
| `flush_if_id` | `wb_redirect_valid` \|\| `id_redirect_valid` \|\| `mem_new_exc_flush` | IF/ID 寄存器 | WB重定向/分支跳转/MEM异常均需冲刷最早注入的错误指令 |
| `flush_id_ex` | `wb_redirect_valid` \|\| `mem_new_exc_flush` | ID/EX 寄存器 | 注意：纯 ID 分支不影响 EX 及之后（ID 分支只影响 IF 阶段的下一周期取指） |
| `flush_ex_mem` | `wb_redirect_valid` \|\| `mem_new_exc_flush` | EX/MEM 寄存器 | 同上 |
| `flush_mem_wb` | **仅** `wb_redirect_valid` | MEM/WB 寄存器 | 见下方详细说明 |
| `wb_kill_mem` | `wb_redirect_valid` | 抑制 MEM 阶段存储使能 | WB 产生重定向时，MEM 中更年轻的存储指令必须被取消 |

### 9.2 精确异常关键点：flush_mem_wb 不含 mem_new_exc_flush

这是本设计最重要的精确异常实现细节，理解错误会导致异常丢失。

**场景**：MEM 阶段检测到未对齐访问异常（`new_exc_flush_o=1`）。

**错误直觉**：既然异常已确定，可以立即冲刷 MEM→WB 寄存器，由某种侧通道通知 WB 发起 trap。

**正确做法**：MEM 阶段异常指令必须继续前进至 WB 才能提交 trap 状态。

```
assign flush_mem_wb = wb_redirect_valid;
// 注意：故意不加 mem_new_exc_flush
```

**原因**：
1. 异常元数据（`exc_valid`, `exc_cause`, `exc_tval`）存储在 `reg_mem_wb` 流水线寄存器中。若 `flush_mem_wb=1`，这些字段被清零，WB 阶段将看不到异常，trap 无法提交。
2. 当 `mem_new_exc_flush=1` 时，`flush_if_id`/`flush_id_ex`/`flush_ex_mem` 均为 1，确保 MEM 之前的所有年轻指令被冲刷。MEM 内的异常指令独自进入 WB，此时发起 `wb_redirect_valid`，完成精确 trap。
3. 整个流程：MEM 检测异常 → 冲刷 IF/ID/EX → MEM 继续前进到 WB → WB 提交 trap → WB 产生 `wb_redirect_valid` → 最终冲刷 MEM→WB 寄存器（此时 WB 已完成 trap 提交）。

### 9.3 前端阻塞（front_end_hold）

`front_end_hold` 信号连接至 `stage_if.v` 的 `fetch_block` 端口，阻止 IF 向指令存储器发出新的取指请求。

```verilog
assign front_end_hold = (id_valid && (id_serializing || id_exc_valid || id_is_mret)) ||
                        older_serializing_active ||
                        mem_new_exc_pending;
```

其中：
- **`id_serializing`**：当前 ID 持有序列化指令（CSR 读写/MRET/FENCE/异常指令），阻止向前发射。
- **`older_serializing_active`**：EX/MEM/WB 任意阶段有序列化指令在途，ID 也需等待。
- **`mem_new_exc_pending`**：MEM 刚产生新异常但 WB 还未发出 redirect，有一个短暂的" redirect 空窗期"，此间必须阻止前端继续取指，否则 WB redirect 来临前会有若干错误指令流入后端。

**为何用序列化而非 CSR 旁通**：  
本设计刻意放弃了 CSR 数据旁通（bypass），转而使用序列化（排溢流水线后再取指）。这显著增加了 CSR 指令的 CPI，但在这种规模的教学/研究芯片中，CSR 操作本身就很少见，而旁通逻辑会增加大量 if/else 判断和多路选通，得不偿失。序列化策略让 CSR 行为无任何歧义。

---

## 10. 多重刷新的正确性

当 ID 阶段有一条异常指令且 MEM 阶段另一条老指令也出现异常时（例如：load 先进入 MEM 出对齐异常，而 EXC 指令在其后），流水线会发生多个 flush 信号共存的情况。

**处理规则**：WB 是唯一提交点，且 WB 每次只处理一条指令。  
- MEM 异常先于 ID 异常提交（因为流水线是顺序的，MEM 的指令更老）。
- MEM 的 `new_exc_flush` 会冲刷 ID（包括其中等待的 ID 异常指令），等于消除了 ID 异常。
- MEM 异常指令前进至 WB，提交 trap，`wb_redirect` 再次冲刷所有阶段。
- 从软件视角看：只跳转一次，mepc 指向 MEM 那条出错的 load 指令。这符合"最老的未提交异常优先"的精确异常语义。

---

## 11. 硬件存储与提交的一致性

本设计的存储（Store）指令有特殊的提交语义：

- `stage_mem.v`：SB/SH/SW 在 MEM 阶段通过 AXI-Lite 总线发出写请求（`mem_we_o=1`），请求发出即完成数据写入（不等 WB）。
- WB 阶段：存储指令不需要再次触发写使能，因为 MEM 已经完成了写。
- `wb_kill_mem`：若 WB 阶段正在处理一个优先级更高的 trap（`wb_redirect_valid=1`），`wb_kill_mem=1` 会被送到 `stage_mem.v` 的 `kill_i` 端口，强制将当前 MEM 存储的 `mem_we` 置 0，丢弃这笔"太年轻"的存储写入。

**精确性保证**：只有通过 `wb_can_retire`（WB 有效且无异常）的指令对应的 MEM 存储才不会被 kill。较早的异常会通过 `wb_redirect` 和 `wb_kill_mem` 阻止年轻的存储完成，确保精确存储边界。

---

## 12. 关键信号全览

### 12.1 CSR 文件接口（`csr_file.v`）

| 信号 | 方向 | 说明 |
|------|------|------|
| `mtip_i` | in | 外部机器定时器中断（异步，需外部同步器） |
| `raddr_i[11:0]` | in | ID 阶段 CSR 读地址（inst[31:20]） |
| `rdata_o[31:0]` | out | 组合读数据（拍内透明） |
| `raddr_legal_o` | out | 0=地址非法，ID 将其转化为 illegal inst |
| `wb_csr_we_i` | in | WB 阶段 CSR 写使能 |
| `wb_csr_addr_i[11:0]` | in | WB 阶段 CSR 写地址 |
| `wb_csr_wdata_i[31:0]` | in | WB 阶段 CSR 写数据（已根据 RW/RS/RC 计算） |
| `trap_enter_i` | in | Step 3；trap 入口使能 |
| `trap_mepc/mcause/mtval_i` | in | trap 入口参数 |
| `mret_i` | in | Step 2；MRET 恢复使能 |
| `mtvec_o/mepc_o` | out | 当前 mtvec/mepc（读出时低2位清零） |
| `mstatus_mie_o/mpie_o` | out | MIE/MPIE 直接输出给 post-retire 逻辑 |
| `mie_mtie_o` | out | MTIE 位 |
| `mip_mtip_o` | out | 直接反映 mtip_i（非同步值，仅用于 CSR 读） |

### 12.2 WB 阶段提交信号（`riscv_cpu.v`）

| 信号 | 说明 |
|------|------|
| `commit_we / commit_waddr / commit_wdata` | GPR 写回 |
| `commit_csr_we / commit_csr_addr / commit_csr_wdata` | CSR 显式写（Step 1） |
| `commit_trap_enter / commit_trap_mepc/mcause/mtval` | Trap 入口（Step 3） |
| `commit_mret` | MRET 恢复（Step 2） |
| `wb_redirect_valid_r / wb_redirect_pc_r` | WB 重定向有效标志及目标 PC |

### 12.3 流水线控制信号

| 信号 | 说明 |
|------|------|
| `front_end_hold` | 阻止 IF 发出新取指请求 |
| `id_serializing_drain_stall` | 阻止 ID 发射指令（等待老指令排空） |
| `mem_new_exc_flush` | MEM 新增异常，刷新 IF/ID/EX/MEM stage 寄存器（但不刷 MEM/WB） |
| `wb_redirect_valid` | WB trap/MRET 重定向使能，刷新全流水线 |
| `wb_kill_mem` | 取消 MEM 中年轻存储的写使能 |
| `take_interrupt_after_retire` | 中断采样触发：正常退休路径或空流水线路径 |

---

## 13. 软件接口约定

1. **mtvec 设置**：写入 4 字节对齐地址（低 2 位写 0，硬件会强制清零，但建议软件主动对齐）。
2. **中断使能序列**：先设置 `mie.MTIE`，再设置 `mstatus.MIE`（经典两步使能，避免在 mtvec 未准备好时响应中断）。
3. **MRET 前的 mepc 修改**：若 handler 需要跳过出错指令，在执行 MRET 之前 `csrw mepc, new_pc`；硬件写入时低 2 位会被清零，因此 `new_pc` 必须是 4 字节对齐地址。
4. **stacking（嵌套异常）**：本设计不支持自动 stacking，handler 如果需要支持嵌套中断，必须手动用 `mscratch` 或栈保存/恢复 `mepc`/`mstatus`，并在嵌套期间再次显式置位 `mstatus.MIE`。
5. **mtimecmp**：本 CPU 无内置定时器，`mtimecmp` 必须通过内存映射寄存器（SoC 级外设）操作，不是 CSR 指令可访问的地址。

---

## 14. 已知约束与设计局限

| 项目 | 说明 |
|------|------|
| 仅 Machine Mode | 无 Supervisor/User 模式隔离 |
| 仅 Direct mtvec | 不支持向量化中断入口（Vectored 模式） |
| 单中断源 | 只有 MTIP，无 MSIP（软件中断）和 MEIP（外部中断） |
| 无 C 扩展 | IALIGN=32，mepc/mtvec 低2位永远为0 |
| CSR 无旁通 | CSR 指令需序列化，CPI 较高（对于频繁 CSR 操作场景） |
| mip 读值 vs 采样不一致 | 读 mip 返回原始 mtip_i，采样用 mtip_synced，相差 2 拍 |
| 无物理内存保护（PMP） | 无 PMP 寄存器，任意 M 模式地址均可访问 |
| 计数器（mcycle/minstret） | 未实现，读取返回非法地址异常 |
| 嵌套中断 | 硬件不支持，需软件手动管理 mstatus 嵌套保存恢复 |
