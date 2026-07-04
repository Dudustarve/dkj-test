# trap_bug_test - 中断/异常边界 Bug 测试

本目录包含针对 RISC-V 最小中断/异常处理系统的深度边界测试用例，专注于发现时序、精确异常和退休边界相关的 bug。

## 测试用例列表

### 精确异常测试

| 测试用例 | 测试目的 | Bug 目标 |
|---------|---------|---------|
| `precise_illegal_after_add_test` | older ADD 必须在 illegal trap 前退休 | ADD 未退休就被 trap 吞掉 |
| `precise_store_before_interrupt_test` | store 必须在 interrupt 前完成 | interrupt 抢先导致 store 丢失 |
| `precise_store_before_exception_test` | store 必须在同步异常前完成 | 年轻异常导致 store 丢失 |

### 错误路径测试

| 测试用例 | 测试目的 | Bug 目标 |
|---------|---------|---------|
| `branch_misaligned_no_redirect_test` |  misaligned branch 必须 trap 而非跳转 | 错误跳转到 misaligned 目标 |
| `misaligned_load_no_mem_req_test` | misaligned load 不能发出内存请求 | trap 前错误访问内存 |
| `misaligned_store_no_mem_req_test` | misaligned store 不能发出内存请求 | trap 前错误访问内存 |

### 流水线冲刷测试

| 测试用例 | 测试目的 | Bug 目标 |
|---------|---------|---------|
| `trap_flush_inflight_fetch_test` | trap 必须冲刷 IF 级在途取指 | 错误路径指令进入流水线 |
| `trap_priority_over_branch_test` | trap 重定向优先于 branch 重定向 | branch 优先导致错误执行 |

### MRET 测试

| 测试用例 | 测试目的 | Bug 目标 |
|---------|---------|---------|
| `mret_retire_only_test` | MRET 必须在 WB 退休，不能提前 | MRET 在 ID/EX 提前重定向 |

### CSR 测试

| 测试用例 | 测试目的 | Bug 目标 |
|---------|---------|---------|
| `csr_old_value_reg_form_test` | CSR rd 必须读旧值 | rd 读到新值 |
| `csr_wb_update_only_test` | CSR 必须在 WB 更新 | CSR 在 ID/EX 提前更新 |
| `csr_serializing_frontend_block_test` | CSR 必须阻塞 IF（串行化） | IF 继续发射年轻指令 |

### Interrupt 时序测试

| 测试用例 | 测试目的 | Bug 目标 |
|---------|---------|---------|
| `interrupt_post_enable_mie_test` | MIE 使能后立即响应 interrupt | 使用旧 CSR 状态不响应 |
| `mret_pending_interrupt_retrap_test` | MRET 后 pending interrupt 必须重 trap | interrupt 丢失 |
| `interrupt_not_lose_current_retire_test` | interrupt 不能导致当前退休指令丢失 | 退休被 interrupt 打断 |

### Trap Handler 测试

| 测试用例 | 测试目的 | Bug 目标 |
|---------|---------|---------|
| `trap_handler_skip_faulting_inst_test` | trap handler 必须跳过 faulting instruction | mret 返回 faulting instruction 导致死循环 |

## 验证要点

### 精确异常语义
- 所有 older 指令必须在 trap 前完成退休
- trap 不能吞掉已退休指令的副作用
- Store 等 side-effect 必须在 trap 前可见

### 错误路径处理
- Misaligned 访问不能发出内存请求
- Trap 必须冲刷错误路径指令
- Trap 重定向优先于 branch 重定向

### CSR 时序
- CSR 读旧值，写新值
- CSR 在 WB 更新，不能提前
- CSR 串行化阻塞 IF

### Interrupt 边界
- Interrupt 在退休点采样
- MRET 后 pending interrupt 必须重 trap
- Interrupt 不能打断当前退休

## 运行测试

```bash
# 运行单个测试
cd verification/regress_fun
make VCS_introm_riscv_core_<test_name>

# 运行所有 trap_bug_test
make trap_bug_all
```

## 通过标准

所有测试用例必须：
1. 最终 `x20 = 0x5A5`（PASS）
2. 不触发 timeout（1000us）
3. 所有 REG_CHECK 验证通过
4. 无断言失败
