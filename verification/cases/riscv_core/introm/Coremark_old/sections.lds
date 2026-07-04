ENTRY( _start )

MEMORY
{
    ROM (rx)      : ORIGIN = 0x00000000, LENGTH = 0x008000 /* 指令ROM,  32KB*/
    RAM (xrw)      : ORIGIN = 0x00008000, LENGTH = 0x008000 /* 数据RAM，32KB → 结束地址0x10000（64KB） */
}

OUTPUT_ARCH( "riscv" )

SECTIONS {
    /* The program code and other data goes into ROM */
	. = 0x0;
    .text :
    {
        . = ALIGN(4);
        KEEP(*(.text))     /* .text sections (code) */
        *(.text*)          /* .text* sections (code) */
        . = ALIGN(4);
        _etext = .;        /* define a global symbol at end of code */
    } >ROM
	
	.rodata :{
		_srodata = .;
		. = ALIGN(4);
		*(.rodata)         /* .rodata sections (constants, strings, etc.) */
        *(.rodata*)        /* .rodata* sections (constants, strings, etc.) */
        *(.srodata)        /* .rodata sections (constants, strings, etc.) */
        *(.srodata*)       /* .rodata* sections (constants, strings, etc.) */
		
		. = ALIGN(4);
		_erodata = .;
	} >RAM

    .data :
    {
        . = ALIGN(4);
        _sdata = .;        /* create a global symbol at data start */
        _ram_start = .;    /* create a global symbol at ram start for garbage collector */
        *(.data)           /* .data sections */
        *(.data*)          /* .data* sections */
        *(.sdata)          /* .sdata sections */
        *(.sdata*)         /* .sdata* sections */
        . = ALIGN(4);
        _edata = .;        /* define a global symbol at data end */
    } >RAM

    /* zero initialized data section */
    .bss :
    {
        . = ALIGN(4);
        _sbss = .;         /* define a global symbol at bss start; used by startup code */
        *(.bss)
        *(.bss*)
        *(.sbss)
        *(.sbss*)
        *(COMMON)

        . = ALIGN(4);
        _ebss = .;         /* define a global symbol at bss end; used by startup code */
    } >RAM
	
    /* this is to define the start of the heap, and make sure we have a minimum size */
    .heap :
    {
        . = ALIGN(4);
        _heap_start = .;    /* define a global symbol at heap start */
    } >RAM

    /* Stack section: 栈顶指向RAM结束地址（16KB），向下生长 */
    .stack (NOLOAD) :  /* NOLOAD：栈区无需加载初始化数据，仅占地址 */
    {
        . = ALIGN(4);
        _stack_top = ORIGIN(RAM) + LENGTH(RAM);
    } >RAM
}