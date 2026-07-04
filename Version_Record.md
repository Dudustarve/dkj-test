# RV5100_HP BASE VERSION INTRO
* 5-stage pipeline，支持RV32I，除了ECALL、EBREAK、FENCE
* branch统一在ID阶段完成方向和地址的解析，得到结果
* 无分支预测器，ID解码出branch后重定向PC，并kill掉in-fight的IF操作
* 实现了EXE和MEM到ID的forwarding
* stall机制使用后级stall引发点阻塞前面所有级的简易设计，支持优先级stall
* 数据冒险在ID阶段，检测load to use
* MEM阶段访存，支持LS的全字、半字、字节访存操作


# 2026.03.12

添加了更细的test case
* 为CPU实现了ECALL，EBREAK，FENCE指令；但不包括FENCE.I；FENCE指令使用最简语义完成，是合法NOP。FENCE.I作为异常指令引发trap
* 包含RV32I指令的通过测试，除了Ecall、Ebreak、fence指令
* 添加了更深层次的CPU 结构性bug测试，在./verification/cases/fun_test、和./verification/cases/fun_test/bug_test中

# 2026.03.13

总线和存储的添加
* 为icache和dcache的访存接口，添加了AXI-lite master interface
* 添加了AXI-lite slave interface的 sim_sram作为系统的ROM和RAM

# 2026.03.15

 添加了最简中断/异常处理系统
* 添加了M mode下所需的CSR寄存器。只支持M mode的机器定时器中断，且无定时器，无PLIC和CLINT。
* 支持流水线内异常的检测和传递，等到WB阶段统一处理，冲刷流水线并kill掉in-fight的Dcache操作，以实现精确异常。
* 同时为该系统的trap机制添加了全面的test case。位于./verification/cases/trap_fun_test和./verification/cases/trap_bug_test

# 2026.03.20

为CPU添加了M拓展
* 主要的改动在ID，EX阶段，支持异常kill除法器内部的in-fight运算
* 为M拓展添加了全面的test case，包括功能性质和深度bug的测试case，位于./verification/cases/M_test

# 2026.03.21

完整的trap处理机制
* 为CPU添加了M mode的软件中断、定时器中断、外部中断的全部支持。包括PLIC，CLINT的组件设计，以及CSR寄存器对相关功能的支持。
* 为该系统设计了一组完善的test case，确保无bug。位于full_trap_test中

# 2026.03.27

添加了FPU使得CPU支持F拓展；前端添加了分支预测组件使支持分支预测

* 为CPU添加了F拓展，添加了FPU的reg，支持F拓展所需要的异常检测，使用独立文件编写了fcsr寄存器的相关读写等处理
* 为CPU添加了简易的BPU，BTB，RAS；ID阶段解析branch
  * 支持解析错误的冲刷
  * 采用使用真实的Branch解析结果进行BPU，BTB等训练的方式；不用分支预测模块被预测结果训练。此时也不需要保存和恢复分支预测组件本身的状态。原因是分支预测到branch解析之间只差一个cycle，至多一个branch指令，不用过于激进的方式训练分支预测组件。
  * 添加了几个用于分支预测的testcase
