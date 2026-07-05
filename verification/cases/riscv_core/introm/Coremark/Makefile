ITERATIONS := 1
CLK_FREQ := 25000000

# 设置工具链路径
TOOLCHAIN_PATH := ~/riscv-none-elf-gcc/bin/riscv-none-embed-
CC      := ${TOOLCHAIN_PATH}gcc 
LD      := ${TOOLCHAIN_PATH}ld
OBJCOPY := ${TOOLCHAIN_PATH}objcopy
OBJDUMP := ${TOOLCHAIN_PATH}objdump
READELF := ${TOOLCHAIN_PATH}readelf

ARCH     := rv32imc
MABI     := ilp32
OPTIMIZE := -O3
CFLAGS   = -fmerge-constants -march=$(ARCH) -mabi=$(MABI) $(OPTIMIZE) \
            -nostdlib -mcmodel=medlow -ffunction-sections -ffreestanding \
            -mstrict-align -nostartfiles -static \
			-DITERATIONS=${ITERATIONS} -DCLOCKS_PER_SEC=${CLK_FREQ} -DSTUBBING
LDFLAGS  = -T $(LINK_SCRIPT) -static --gc-sections \
            --print-gc-sections -m elf32lriscv
			

# filelist
START_FILE   := ./asm/crt0.s
LINK_SCRIPT  := ./sections.lds
C_SRCS_DIR   := ./src
# 递归查找所有C源文件
C_SOURCES := $(shell find $(C_SRCS_DIR) -name "*.c")
# 推导对应的目标文件（保持目录结构）
C_OBJS    := $(patsubst $(C_SRCS_DIR)/%.c, $(C_SRCS_DIR)/%.o, $(C_SOURCES))
START_OBJ := crt0.o
ALL_OBJS  := $(START_OBJ) $(C_OBJS)

$(START_OBJ): $(START_FILE)
	@echo "[编译] 启动文件: $< -> $@"
	$(CC) $(CFLAGS) -c $< -o $@

# 2. C文件编译: 每个.o依赖对应的.c文件（通用规则）
$(C_SRCS_DIR)/%.o: $(C_SRCS_DIR)/%.c
	@echo "[编译] C文件: $< -> $@"
	$(CC) $(CFLAGS) -c $< -o $@

# 3. 链接生成ELF: output.elf 依赖所有.o文件 + 链接脚本
main.elf: $(ALL_OBJS)
	@echo "[链接] 生成ELF文件: $@"
	$(LD) $(LDFLAGS) $(ALL_OBJS) \
	-o $@

#	~/riscv-none-elf-gcc/lib/gcc/riscv-none-embed/8.2.0/rv32i/ilp32/libgcc.a

# 4. 输出程序ROM
main_i.verilog: main.elf
	@echo "[转换] 生成指令段HEX文件: $@"
	$(OBJCOPY) -O verilog -j .text $< $@

# 5. 输出数据ROM
main_d.verilog: main.elf
	@echo "[转换] 生成数据段HEX文件: $@"
	$(OBJCOPY) -O verilog -j .rodata -j .data -j .bss --change-addresses -0x8000 $< $@
#

# 6. ELF反汇编: output.dis 依赖 output.elf
main.dis: main.elf
	@echo "[反汇编] 生成反汇编文件: $@"
	$(OBJDUMP) -D -t -M no-aliases $< > $@

all: main_i.verilog main_d.verilog main.dis

clean:
	@echo "清理中间目标文件..."
	@rm -f crt0.o $(C_OBJS)
	@rm -f main.elf main.hex main.dis main_i.verilog main_d.verilog

.PHONY: all clean

