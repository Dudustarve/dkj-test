# Trap/Exception 基础功能测试用例指南

## 测试用例概述

本目录包含 RISC-V 异常/中断系统的基础功能测试用例，验证 trap 机制的正确性。

## 测试用例列表

### 同步异常测试

| 测试用例 | 异常类型 | mcause | 验证重点 |
|---------|---------|--------|---------|
| `illegal_basic_test` | 非法指令 | 2 | mepc/mtval 正确，精确异常，mstatus.MIE 清零 |
| `ecall_basic_test` | ECALL (M-mode) | 11 | mtval=0，精确异常，mepc 自检 |
| `ebreak_basic_test` | EBREAK (断点) | 3 | mtval=0，精确异常，mepc 自检 |
| `illegal_csr_addr_test` | 访问未实现 CSR | 2 | mtval=完整指令编码 |
| `jal_misaligned_test` | JAL 目标未对齐 | 0 | mtval=错误目标地址（使用 .word 原始编码） |
| `jalr_misaligned_test` | JALR 目标未对齐 | 0 | mtval=目标地址（bit[0] 已清除） |
| `beq_taken_misaligned_test` | BEQ taken 目标未对齐 | 0 | mtval=分支目标（使用 .word 原始编码） |
| `beq_not_taken_no_trap_test` | BEQ 未跳转 | - | 验证 not-taken 不 trap |
| `load_lw_misaligned_test` | LW 地址未对齐 | 4 | mtval=有效地址，不发内存请求 |
| `load_lh_misaligned_test` | LH 地址未对齐 | 4 | mtval=有效地址 |
| `store_sh_misaligned_test` | SH 地址未对齐 | 6 | mtval=有效地址 |
| `store_sw_misaligned_test` | SW 地址未对齐 | 6 | mtval=有效地址 |
| `store_misaligned_no_write_test` | SW 未对齐无副作用 | 6 | **新增**: 验证内存未被修改 |
| `consecutive_exception_test` | 连续 ECALL+EBREAK | 11,3 | **新增**: CSR 状态不残留 |

### CSR 指令测试

| 测试用例 | 验证重点 |
|---------|---------|
| `csr_basic_rw_test` | CSRRW/CSRRS/CSRRC + 立即数形式，rd 读旧值 |
| `csr_read_only_variant_test` | CSRRS/CSRRC rs1=x0 时只读不写 |

### MRET 测试

| 测试用例 | 验证重点 |
|---------|---------|
| `mret_basic_test` | mstatus MIE/MPIE 更新，返回 mepc |
| `mstatus_mpie_zero_mret_test` | **新增**: MPIE=0 时 MRET 后 MIE=0 |

### 定时器中断测试

| 测试用例 | 验证重点 |
|---------|---------|
| `timer_interrupt_basic_test` | 外部 mtip_i 触发中断，mcause=0x80000007 |
| `timer_interrupt_mepc_nextpc_test` | 中断 mepc = wb_next_pc |
| `interrupt_masked_mie_test` | **新增**: MIE=0 屏蔽中断验证 |

---

## 测试架构设计

### 核心模式

所有异常测试使用统一的健壮模式：

```assembly
    # 1. 预计算故障 PC（不依赖硬编码地址）
    auipc x15, 0
    addi x15, x15, 8

fault_trigger:
    <故障指令>              # trap → handler

    # 2. MRET 返回到此处（mepc = fault_trigger + 4）
    j resume

trap_handler:
    csrr x11, mepc
    bne x11, x15, fail     # 标签级 mepc 自检
    ...
    addi x8, x0, 1         # trap_fired 标志
    addi x11, x11, 4
    csrw mepc, x11
    mret

resume:
    bne x8, x14, fail      # 验证 trap 触发
```

### 关键设计原则

1. **无硬编码地址**: 使用 `auipc` 预计算 + 标签比较，避免依赖 `la` 宏展开方式
2. **正确的返回流**: MRET 跳转到 `fault_trigger + 4`（即 `j resume`），而非失败哨兵
3. **trap_fired 标志**: x8 寄存器区分"trap 触发后返回"和"trap 未触发直接执行"
4. **user.sv 中用 `x11 == x15 + 4`** 验证 mepc，无需硬编码绝对地址
5. **定时器中断通过 `force mtip_i`**: 而非不存在的 `mtimecmp` CSR

### 运行方法

```bash
# 运行所有 trap 功能测试
cd verification/regress_fun && make trap_fun

# 运行单个测试
cd verification/regress_fun && make illegal_basic_test
```
