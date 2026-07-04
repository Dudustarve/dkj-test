# Toolchain path
TOOLCHAIN_PATH := ~/riscv-none-elf-gcc/bin/riscv-none-embed-
CC      := ${TOOLCHAIN_PATH}gcc
OBJCOPY := ${TOOLCHAIN_PATH}objcopy
OBJDUMP := ${TOOLCHAIN_PATH}objdump

ARCH     := rv32i
MABI     := ilp32
OPTIMIZE := -Os
CFLAGS   = -c -static -Ttext 0x00000000 -march=$(ARCH) -mabi=$(MABI)

main_s.o: main.s
	$(CC) $(CFLAGS) $< -o $@

main.dis: main_s.o
	$(OBJDUMP) -S -l $< -M no-aliases,numeric >$@

main_i.verilog: main_s.o
	$(OBJCOPY) -O verilog $< $@

all: main_i.verilog main.dis

clean:
	@echo "cleaning generated files..."
	@rm -f main_s.o main_i.verilog main.dis

.PHONY: all clean
