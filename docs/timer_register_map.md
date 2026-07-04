# AXI Lite Timer 寄存器说明

## 1. 模块信息
- 模块名: axi_lite_timer
- 总线: AXI4-Lite
- 地址宽度参数: C_S_AXI_ADDR_WIDTH (默认 8)
- 数据宽度参数: C_S_AXI_DATA_WIDTH (默认 32)
- 中断输出: irq (电平信号)

说明:
- 所有寄存器按字节编址，表中偏移量为字节偏移。
- 未定义地址读返回 0 (RAZ, Read-As-Zero)。
- 未定义地址写无效 (WI, Write-Ignored)。
- AXI 响应固定为 OKAY。

## 2. 寄存器总览

| 偏移 | 名称 | 访问属性 | 复位值 | 说明 |
|---|---|---|---|---|
| 0x00 | ID | RO | 0x5449_4D52 | 模块标识，ASCII 为 TIMR |
| 0x04 | VERSION | RO | 0x0001_0000 | 版本号，当前为 v1.0.0 |
| 0x08 | CTRL | RW + W1P | 0x0000_0000 | 控制寄存器 |
| 0x0C | STATUS | RO + RW1C | 0x0000_0000 | 状态寄存器 |
| 0x10 | LOAD | RW | 0x0000_0000 | 重装载初值 |
| 0x14 | COMPARE | RW | 0x0000_0064 | 比较阈值 |
| 0x18 | COUNTER | RW | 0x0000_0000 | 计数器当前值 |
| 0x1C | PRESCALER | RW | 0x0000_0000 | 预分频阈值 |
| 0x20 | IRQ_EN | RW | 0x0000_0000 | 中断使能 |
| 0x24 | IRQ_STAT | RW1C | 0x0000_0000 | 中断/事件状态镜像 |

访问属性说明:
- RO: 只读
- RW: 可读可写
- W1P: 写 1 产生脉冲，位本身不保持
- RW1C: 写 1 清除对应状态位

## 3. 各寄存器位定义

## 3.1 ID (0x00, RO)

| 位段 | 名称 | 说明 |
|---|---|---|
| [31:0] | ID | 固定为 0x5449_4D52 |

## 3.2 VERSION (0x04, RO)

| 位段 | 名称 | 说明 |
|---|---|---|
| [31:0] | VERSION | 固定为 0x0001_0000 |

## 3.3 CTRL (0x08, RW + W1P)

| 位 | 名称 | 属性 | 说明 |
|---|---|---|---|
| [0] | EN | RW | 1: 使能计数器运行；0: 停止 |
| [1] | AUTO_RELOAD | RW | 命中 COMPARE 后自动把 COUNTER 置为 LOAD |
| [2] | ONE_SHOT | RW | 命中 COMPARE 后自动清 EN 停止 |
| [3] | PRESCALE_EN | RW | 1: 启用预分频；0: 每拍计数 |
| [4] | LOAD_NOW | W1P | 写 1 触发 COUNTER <- LOAD，并清 prescale 计数 |
| [5] | CLEAR_IRQ | W1P | 写 1 清 irq_pending |
| [31:6] | Reserved | - | 保留，读为 0，写忽略 |

行为优先级说明:
- LOAD_NOW 和 CLEAR_IRQ 为软件命令脉冲，在写入周期生效。
- LOAD_NOW/CLEAR_IRQ 位不会保持为 1。

## 3.4 STATUS (0x0C, RO + RW1C)

读出格式:
- bit0 = running (等价于 CTRL.EN)
- bit1 = irq_pending
- bit2 = match_event

| 位 | 名称 | 属性 | 说明 |
|---|---|---|---|
| [0] | RUNNING | RO | 1: 当前计数逻辑使能 |
| [1] | IRQ_PEND | RW1C | 中断挂起标志，写 1 清除 |
| [2] | MATCH_EVT | RW1C | 比较命中事件标志，写 1 清除 |
| [31:3] | Reserved | - | 保留，读为 0，写忽略 |

## 3.5 LOAD (0x10, RW)

| 位段 | 名称 | 说明 |
|---|---|---|
| [31:0] | LOAD | 自动重装载值和软件装载值 |

## 3.6 COMPARE (0x14, RW)

| 位段 | 名称 | 说明 |
|---|---|---|
| [31:0] | COMPARE | COUNTER 与其相等时触发 match_event/irq_pending |

## 3.7 COUNTER (0x18, RW)

| 位段 | 名称 | 说明 |
|---|---|---|
| [31:0] | COUNTER | 当前计数值，可由软件直接写入 |

## 3.8 PRESCALER (0x1C, RW)

| 位段 | 名称 | 说明 |
|---|---|---|
| [31:0] | PRESCALER | 预分频阈值，当 prescale_count >= PRESCALER 时计数器加 1 |

补充:
- 当 PRESCALE_EN=0 时，忽略该寄存器，COUNTER 每拍计数。

## 3.9 IRQ_EN (0x20, RW)

| 位 | 名称 | 说明 |
|---|---|---|
| [0] | IRQ_EN0 | 1: 允许 irq 输出；0: 屏蔽 irq 输出 |
| [31:1] | Reserved | 保留 |

irq 输出关系:
- irq = irq_pending AND IRQ_EN[0]

## 3.10 IRQ_STAT (0x24, RW1C)

| 位 | 名称 | 属性 | 说明 |
|---|---|---|---|
| [0] | IRQ_PEND | RW1C | 与 STATUS.IRQ_PEND 镜像，写 1 清除 |
| [1] | MATCH_EVT | RW1C | 与 STATUS.MATCH_EVT 镜像，写 1 清除 |
| [31:2] | Reserved | - | 保留 |

## 4. 计数与中断行为说明

1. 计数触发
- EN=1 时计数逻辑运行。
- PRESCALE_EN=0: COUNTER 每个时钟加 1。
- PRESCALE_EN=1: 先走预分频计数，达到阈值再让 COUNTER 加 1。

2. 命中比较值
- 当 COUNTER == COMPARE 时:
  - match_event 置 1
  - irq_pending 置 1
  - 若 AUTO_RELOAD=1: COUNTER <- LOAD
  - 否则若 ONE_SHOT=1: EN 自动清 0
  - 否则: COUNTER 继续递增

3. 清中断方式
- 写 CTRL.CLEAR_IRQ = 1
- 或写 STATUS.IRQ_PEND = 1
- 或写 IRQ_STAT.IRQ_PEND = 1

4. 清事件方式
- 写 STATUS.MATCH_EVT = 1
- 或写 IRQ_STAT.MATCH_EVT = 1

## 5. 软件访问建议

- 初始化建议顺序:
  1) 配置 LOAD/COMPARE/PRESCALER
  2) 配置 IRQ_EN
  3) 配置 CTRL (EN/AUTO_RELOAD/ONE_SHOT/PRESCALE_EN)
- 对 W1P 和 RW1C 位，建议使用按位写，避免误操作其他控制位。
- 若需要立即从 LOAD 重启计数，可写 CTRL.LOAD_NOW=1。
