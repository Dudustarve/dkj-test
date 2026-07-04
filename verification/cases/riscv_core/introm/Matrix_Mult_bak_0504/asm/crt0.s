.global _start
.section .text

.org 0x00
# 默认的复位处理函数
reset_handler:
	j _start

_start:
	# zero-initialize register file
	li x1, 0
	la x2, _stack_top  # 加载栈顶标号到SP(x2)
	li x3, 0
	# 以下寄存器初始化代码不变...
	li x4, 0
	li x5, 0
	li x6, 0
	li x7, 0
	li x8, 0
	li x9, 0
	li x10, 0
	li x11, 0
	li x12, 0
	li x13, 0
	li x14, 0
	li x15, 0
	li x16, 0
	li x17, 0
	li x18, 0
	li x19, 0
	li x20, 0
	li x21, 0
	li x22, 0
	li x23, 0
	li x24, 0
	li x25, 0
	li x26, 0
	li x27, 0
	li x28, 0
	li x29, 0
	li x30, 0
	li x31, 0

	# zero-init bss section
	la a0, _sbss
	la a1, _ebss
	bge a0, a1, end_init_bss
loop_init_bss:
	sw zero, 0(a0)
	addi a0, a0, 4
	blt a0, a1, loop_init_bss
end_init_bss:

/*
	# zero initialize entire heap and stack
	la a0, _heap_start
setmemloop:
	sw zero, 0(a0)
	addi a0, a0, 4
	blt a0, sp, setmemloop
*/
	/* jump to main C code */
	jal ra, main

	j . # end of program

	/* trap */
	ebreak