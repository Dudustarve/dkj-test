.option norvc

# ==============================================================================
# trap_priority_over_branch_test
#
# 【测试目标】
#   验证 WB 阶段的 trap redirect 优先于 ID 阶段的 branch redirect。
#   当两者同时存在时，必须以 WB trap 为准。
#
# 【Bug 场景】
#   如果 if_redirect 逻辑中 wb_redirect_valid 没有优先于 id_redirect_valid，
#   或者 flush_if_id 的优先级不对，branch 可能"赢"过 trap，
#   导致 PC 跳到 branch_target 而非 mtvec。
#
# 【原始 case 的问题】
#   原来 BEQ 在非法指令之前（program order 更老），taken BEQ 会重定向
#   PC 到 branch_target，非法指令根本不会被取指——测不到优先级冲突。
#
# 【正确测试方法】
#   需要一条 older 指令在 MEM/WB 产生 trap，同时 ID 阶段有一条
#   younger branch 正在计算 taken 重定向。
#   
#   具体构造：
#   1. sw x5, 1(x0) — misaligned store（MEM 检测异常）
#   2. store 不是序列化指令，后面的 BEQ 会进入 ID 并计算 branch taken
#   3. store 的异常到达 WB → wb_redirect_valid=1
#      同一拍 BEQ 在 ID → id_redirect_valid=1
#   4. wb_redirect 优先 → PC 跳到 mtvec（trap handler）
#      如果 branch 错误赢了 → PC 跳到 branch_target → fail
#
# 【设计依据】
#   trap_design.md §9.1:
#     if_redirect_valid = wb_redirect_valid ? 1 : id_redirect_valid
#     if_redirect_pc    = wb_redirect_valid ? wb_redirect_pc : id_redirect_pc
#   即 WB redirect 始终优先。
# ==============================================================================

.section .text
.global _start

_start:
    # ---- 初始化 ----
    la   x3, trap_handler
    csrw mtvec, x3

    addi x1, x0, 0x5A                # x1 = 0x5A（older 签名）
    addi x4, x0, 1                   # x4 = 1（branch 条件）
    addi x5, x0, 1                   # x5 = 1
    li   x7, 0xDEADBEEF              # x7 = store 数据

    # ---- 触发 MEM 异常 + younger branch ----
    # sw 到 misaligned 地址 → MEM 检测 store misaligned（mcause=6）
    # store 不序列化，后面的 beq 已经进入 ID
    sw   x7, 1(x0)                   # misaligned store → MEM 异常

    # 这条 BEQ 在 ID 阶段可能算出 taken（x4==x5=1）
    # 但 WB 的 trap redirect 应优先于此 branch redirect
    beq  x4, x5, branch_target       # younger branch（应被 flush）

    j    fail                         # 不应到达

branch_target:
    # 如果 branch 错误地赢了 trap，会到这里 → FAIL
    li   x20, 0xDEAD
    j    exit

# ==============================================================================
# Trap handler
# ==============================================================================
trap_handler:
    csrr x10, mcause                  # x10 = mcause，应为 6
    csrr x11, mepc                    # x11 = mepc

    # 验证 mcause == 6（Store Address Misaligned）
    li   x14, 6
    bne  x10, x14, fail

    # mret 到 resume
    la   x14, resume
    csrw mepc, x14
    mret

resume:
    addi x6, x0, 0xAA                # x6 = 0xAA，resume 签名
    li   x20, 0x5A5                   # PASS
    j    exit

fail:
    li   x20, 0xDEAD
    j    exit

exit:
    nop
    j    exit
