# 修改记录_第5阶段_rvc_decompress接入

## 1. 修改目标

本阶段目标是新增 `rvc_decompress`，并接入 `riscv_cpu` 的 ID 前解压选择路径，但不修改 `stage_if`。

## 2. 修改文件列表

```text
rvc_decompress.v
riscv_cpu.v
file_list
```

## 3. rvc_decompress.v 具体内容

1. 模块接口：

```verilog
module rvc_decompress (
    input  wire [15:0] instr_c,
    output reg  [31:0] instr_32,
    output reg         illegal_c
);
```

2. 逻辑类型：纯组合逻辑，`always @(*)` 内对 `instr_32` 和 `illegal_c` 都有默认赋值。
3. 支持的 RV32C 指令：
   - `c.addi4spn`
   - `c.lw`
   - `c.sw`
   - `c.nop`
   - `c.addi`
   - `c.jal`
   - `c.li`
   - `c.addi16sp`
   - `c.lui`
   - `c.srli`
   - `c.srai`
   - `c.andi`
   - `c.sub`
   - `c.xor`
   - `c.or`
   - `c.and`
   - `c.j`
   - `c.beqz`
   - `c.bnez`
   - `c.slli`
   - `c.lwsp`
   - `c.jr`
   - `c.mv`
   - `c.ebreak`
   - `c.jalr`
   - `c.add`
   - `c.swsp`
4. 支持的 RV32FC 指令：
   - `c.flw`
   - `c.fsw`
   - `c.flwsp`
   - `c.fswsp`
5. 置 `illegal_c` 的编码：
   - RV64C / RV128C 专用压缩形式，如 `c.fldsp`、`c.fsdsp`、`c.lqsp`、`c.sqsp`
   - 本阶段未实现或保留编码
   - `c.addi4spn` 的 `nzuimm == 0`
   - `c.lui` / `c.addi16sp` 的 `nzimm == 0`
   - `c.lwsp` 的 `rd == x0`
   - 其他明显保留 / 非法压缩编码
6. HINT 类编码处理：
   - `c.nop` 解压为 `addi x0, x0, 0`
   - `c.addi` / `c.li` / `c.slli` 的 x0 目的寄存器场景保留为无副作用指令，不再一概报 illegal
   - `c.mv` / `c.add` 的 `rd = x0` 场景也保留为无副作用 `add x0, x0, rs2`
7. 没有实现的内容：
   - RV64C / RV128C 压缩指令族
   - D 扩展压缩访存形式

## 3.1 返工修正内容

1. 修复了 `rvc_rdp` 未定义导致的编译错误，新增：

```verilog
wire [4:0] rvc_rdp  = {2'b01, instr_c[4:2]};
```

2. 修正了 `c.addi4spn` 的 `enc_i` 参数顺序。当前解压为：

```text
addi rd', x2, nzuimm
```

3. 修正了 RV32FC 中 Quadrant 0 的 `c.flw/c.fsw` funct3 编码：
   - `funct3=001` 为 D 扩展 `c.fld`，在 RV32IMFC 中置 `illegal_c`
   - `funct3=011` 解压为 `c.flw`
   - `funct3=101` 为 D 扩展 `c.fsd`，在 RV32IMFC 中置 `illegal_c`
   - `funct3=111` 解压为 `c.fsw`
4. 修正了 `c.sw/c.fsw` 的 S-type 参数顺序。当前使用：

```text
enc_s(imm, rs2, rs1, funct3, opcode)
```

对应：

```text
c.sw  -> sw  rs2', offset(rs1')
c.fsw -> fsw frs2', offset(rs1')
```

5. 重新检查了 `c.lw/c.flw/c.lwsp/c.swsp/c.flwsp/c.fswsp`，未发现同类 `rd/rs1/rs2` 顺序问题。
6. 确认 `riscv_cpu.v` 和 `file_list` 无需功能变化。
7. 确认未修改 `stage_if`、CSR、BTB、EX/MEM/WB 后端。

## 4. riscv_cpu.v 修改内容

1. 新增了 `id_inst_decomp`。
2. 实例化了 `rvc_decompress`。
3. `id_inst_decode` 选择为：

```verilog
assign id_inst_decode =
    id_is_compressed ? id_inst_decomp : id_raw_inst;
```

4. `illegal_c_i` 只对 compressed 指令有效，接法为：

```verilog
.illegal_c_i(id_is_compressed && id_illegal_c)
```

5. `csr_read_addr` 改为：

```verilog
wire [11:0] csr_read_addr = id_inst_decode[31:20];
```

6. `stage_id` 连接保持使用 `id_inst_decode / raw_inst_i / id_is_compressed_i / illegal_c_i`，没有把 `raw_inst` 或 `is_compressed` 继续传到后端。

## 5. filelist 修改内容

新增：

```text
./rvc_decompress.v
```

位置放在 `./riscv_cpu.v` 之前，便于 ID 解压相关文件一起编译。

## 6. 保持不变的内容

```text
stage_if 未修改；
fetch_queue 未修改；
reg_if_id 未修改；
reg_pc 未修改；
btb 未修改；
csr_file 未修改；
stage_id 未修改；
EX/MEM/WB 未修改；
cache/bridge/SRAM 未修改；
CLINT/PLIC/FPU 未修改；
当前前端仍不会真正产生 C instruction packet。
```

## 7. 自检清单

```text
工程可编译；
rvc_decompress 是纯组合逻辑；
rvc_decompress 无 latch；
RV32C 基本整数压缩指令已覆盖；
RV32FC c.flw/c.fsw/c.flwsp/c.fswsp 已覆盖；
c.ebreak 解压为 32'h0010_0073；
非法 C 编码会置 illegal_c；
普通 32-bit 指令不受 illegal_c 影响；
id_inst_decode 使用 is_compressed 选择；
csr_read_addr 使用 id_inst_decode[31:20]；
filelist 已加入 rvc_decompress.v；
没有修改 stage_if；
没有修改后端。
```

## 8. 后续阶段注意点

```text
stage_if halfword aligner；
stage_if 使用 instruction PC 查询 BTB；
reg_pc fetch_word_pc 语义调整；
riscv_cpu interrupt/trap/empty-backend PC 语义联调；
前端 redirect/stale response 联调。
```
