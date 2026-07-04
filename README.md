# PROJECT INTRO

RV5100_HP 是一款基于 RISC-V 架构的高性能五级流水线处理器核。其中 “RV” 代表 RISC-V 开放指令集，“5” 标识经典五级流水线架构，“100” 为基础高性能型号序列，“HP” 即 High-Performance，主打低延迟、高主频与高效算力输出，专为嵌入式实时计算、边缘控制及数字 IC 科研场景设计，是 5 级流水线 RISC-V 处理器子系列的核心高性能型号。

# RV5100_HP BASE VERSION FEATURE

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



# 2026.03.29

添加了前端完全弹性的握手，以及后端保守的握手

* pc-id-if之间是完全弹性握手
* 后端由于ID阶段检测load to use，mem的cache miss会导致ex和id的stall，所以还是要有stall存在
  * 后续可能的优化机制，在ex-mem之间添加1-entry的skid buffer
  * 添加一个fpu result 的hold reg，由于ex-fpu到mem阶段，fpu的输出result-valid无法一直拉高，此时必须添加1个hold reg以防止mem stall时候该数据冲刷掉

添加了2-entry的fetch queue

* 在if-id之间添加了2-entry的fetch queue，解耦前后端；重叠前后端的延时
* 该fetch queue为空时，if支持bypass直接到id阶段

添加了PMU模块

* 只用于debug，不用于物理读写
* 和主要的设计文件解耦，设计文件内部使用ifdef配置；使PMU的逻辑和主rtl逻辑分开
* id的stall机制原因：各种load to use，如普通，fpu，csr，fence指令导致
* ex的stall原因：由DIV/FPU的运算导致
* mem的stall原因：由访存延时导致

当前10次coremark的PMU结果显示

* bp不是主要stall原因
* id和mem的stall占多数，其中mem占了总stall数的约1/4，id约1/8

后续优化方向：

* 添加store buffer减少mem对流水线的阻塞
* 将cache改为写回策略，减少mem write miss的延时
* 添加1-entry的ex skid buffer
* 可能可以添加一个简单的scoreboard提高并行性



# 2026.03.30

添加了可配置深度的store buffer

* 支持load to store的forwarding操作
* 在mem阶段会将store 操作以及相关类型元数据 push 进store buffer；commit阶段会将该store entry标识已经commited，此时store buffer就会在header处真正发出dcache的store 操作。当操作完毕后才会将其弹出
* csr，mmio等地址不会通过store buffer；而是直接访存

创建了专门的dcache，支持写回以及写分配

添加了访存方面具体的PMU统计

* **添加了数据访存详细的统计信息**：
  * 包括stage_mem发出的信息，store buffer处理层接受的信息，以及store buffer内部的情况
  * dcache信息，以及lower mem
* 由于添加了dcache，写回的语义导致之前的test case无法跑，必须**在riscv_cpu中将dcache改为原先的设计的cache例化才可以跑之前的test case。**

test case部分修改

* **添加了dcache本身的test case**，用于测试dcache的写回，refill，miss等等操作；位于bug_test下dcache*文件夹内
* storebuffer会被fence指令限制，过去test case中store指令可能没有处理完就到DRAM_Check的时间。**将之前的case中无法跑通的case中的sw/sh/sb指令后添加fence指令即可跑通了。**
* 由于dcache语义改动，同样修改了Martex_multi以及Coremark Test case(原因是内部put_char失效)；保留了旧的为***_old

# 2026.04.12

AXI总线的改善

* 修改了CPU用于访存的AXI master以及片上SRAM的AXI Slave，单次访存减少了2cycle的延时

改善了Icache和stage_if模块

* 在stage_if上添加了发出和接受的fifo；每个fifo均2个entry，用于配合Icache的2-stage流水线访存模式
* 改善了icache，使得其支持2-stage的流水线访存。支持关键字优先和提前开始

# 2026.05.04

最终版本。CPU添加了专门的外设接口，添加了排序算法和一维卷积滤波testcase。

注：如果要运行先前的testcase，需要把`riscv_core.v`中476行附近    //.mem_addr       ( {16'b0, 1'b1, dmem_addr[14:0]}         ),的注释删去，同时把`riscv_cpu.v`229行附近dcache模块改成tcache，改为写穿的cache版本。
