# AXI Lite UART 寄存器说明

## 1. 模块信息
- 模块名: axi_lite_uart
- 总线: AXI4-Lite
- 地址宽度参数: C_S_AXI_ADDR_WIDTH (默认 12)
- 数据宽度参数: C_S_AXI_DATA_WIDTH (默认 32)
- 串口引脚: uart_rx / uart_tx
- 中断输出: irq (电平信号)

说明:
- 寄存器按字节编址，表中偏移为字节偏移。
- 未定义地址读返回 0 (RAZ, Read-As-Zero)。
- 未定义地址写忽略 (WI, Write-Ignored)。
- AXI 响应固定为 OKAY。

## 2. 波特率相关宏

默认宏定义:
- UART_CLK_FREQ_HZ = 25000000
- UART_BAUD_RATE = 115200

默认分频值:
- UART_BAUD_DIV_DEFAULT = (UART_CLK_FREQ_HZ + UART_BAUD_RATE/2) / UART_BAUD_RATE

备注:
- 运行时使用 baud_div_eff = (BAUDDIV == 0) ? 1 : BAUDDIV。
- BAUDDIV 写 0 不会导致除零，会按 1 处理。

## 3. 寄存器总览

| 偏移 | 名称 | 访问属性 | 复位值 | 说明 |
|---|---|---|---|---|
| 0x000 | TXDATA | RW | 0x0000_0000 | 发送数据寄存器 |
| 0x004 | RXDATA | RO / W1C(控制位) | 0x0000_0000 | 接收数据寄存器 |
| 0x008 | CTRL | RW | 0x0000_0000 | UART 控制寄存器 |
| 0x00C | STATUS | RO | 0x0000_0001 | UART 状态寄存器 |
| 0x010 | BAUDDIV | RW | UART_BAUD_DIV_DEFAULT | 波特率分频寄存器 |
| 0x014 | IRQ_EN | RW | 0x0000_0000 | 中断使能寄存器 |
| 0x018 | IRQ_STAT | RW1C | 0x0000_0000 | 中断挂起状态 |

访问属性说明:
- RO: 只读
- RW: 可读可写
- RW1C: 写 1 清除对应状态位

## 4. 各寄存器位定义

## 4.1 TXDATA (0x000, RW)

| 位段 | 名称 | 说明 |
|---|---|---|
| [7:0] | TX_BYTE | 待发送数据字节 |
| [31:8] | Reserved | 保留 |

行为说明:
- 当 TX 空闲、CTRL.TX_EN=1 且软件写 TXDATA 时，启动一次 1bit 起始 + 8bit 数据 + 1bit 停止发送。
- 发送完成后会置 irq_pending=1。

## 4.2 RXDATA (0x004)

读:

| 位段 | 名称 | 说明 |
|---|---|---|
| [7:0] | RX_BYTE | 最近一次接收的字节 |
| [31:8] | Reserved | 保留 |

写:

| 位 | 名称 | 属性 | 说明 |
|---|---|---|---|
| [0] | CLR_RX_FLAGS | W1C | 写 1 清 rx_valid 和 rx_overrun |

## 4.3 CTRL (0x008, RW)

| 位 | 名称 | 说明 |
|---|---|---|
| [0] | TX_EN | 1: 允许发送状态机响应 TXDATA 写入 |
| [1] | RX_EN | 1: 允许接收状态机检测起始位 |
| [2] | CLR_IRQ_LVL | 1: 持续清 irq_pending |
| [31:3] | Reserved | 保留 |

注意:
- CTRL[2] 当前实现是电平清除，不是脉冲清除。若置 1，将持续压低 irq_pending。
- 建议软件用法: 写 1 清除后，再写回 0，避免屏蔽后续中断。

## 4.4 STATUS (0x00C, RO)

读出格式:
- STATUS[0] = tx_ready (等于 ~tx_busy)
- STATUS[1] = rx_valid
- STATUS[2] = tx_busy
- STATUS[3] = rx_overrun

| 位 | 名称 | 说明 |
|---|---|---|
| [0] | TX_READY | 1: 可接受新发送请求 |
| [1] | RX_VALID | 1: RXDATA 有新数据未清除 |
| [2] | TX_BUSY | 1: 正在发送 |
| [3] | RX_OVERRUN | 1: 新字节到达时旧字节未读/未清标志 |
| [31:4] | Reserved | 保留 |

## 4.5 BAUDDIV (0x010, RW)

| 位段 | 名称 | 说明 |
|---|---|---|
| [31:0] | BAUD_DIV | 串口位周期分频值 |

说明:
- TX 每发送 1bit 使用 BAUDDIV 计数。
- RX 起始位确认使用 BAUDDIV/2，后续每 bit 使用 BAUDDIV 采样。

## 4.6 IRQ_EN (0x014, RW)

| 位 | 名称 | 说明 |
|---|---|---|
| [0] | IRQ_EN0 | 1: 允许 irq 输出；0: 屏蔽 irq 输出 |
| [31:1] | Reserved | 保留 |

irq 输出关系:
- irq = irq_pending AND IRQ_EN[0]

## 4.7 IRQ_STAT (0x018, RW1C)

| 位 | 名称 | 属性 | 说明 |
|---|---|---|---|
| [0] | IRQ_PEND | RW1C | 中断挂起标志，写 1 清除 |
| [31:1] | Reserved | - | 保留 |

触发来源:
- TX 完成一帧发送后置位 IRQ_PEND。
- RX 成功接收停止位后置位 IRQ_PEND。

## 5. 收发行为简述

1. 发送流程
- 软件写 TXDATA[7:0]。
- 满足 TX_EN=1 且 TX_IDLE 时，发送状态机开始工作。
- 完整帧发完后，TX_BUSY 清零并置 IRQ_PEND。

2. 接收流程
- RX_EN=1 时，检测 uart_rx 下降沿作为起始位。
- 半 bit 时间确认起始位有效后进入数据采样。
- 收满 8bit 并检测停止位后，写入 RXDATA[7:0]，置 RX_VALID 和 IRQ_PEND。
- 若上次数据仍未清除又到新数据，置 RX_OVERRUN。

## 6. 软件访问建议

建议初始化顺序:
1) 配置 BAUDDIV
2) 清 IRQ_STAT / RXDATA 标志
3) 配置 IRQ_EN
4) 配置 CTRL (TX_EN/RX_EN)

建议中断处理顺序:
1) 读取 STATUS 判断来源
2) 若有接收数据，读 RXDATA 并写 RXDATA[0]=1 清接收标志
3) 写 IRQ_STAT[0]=1 清中断挂起
4) 若使用 CTRL[2] 清中断，务必随后写回 0
