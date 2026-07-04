#ifndef __SOC_H__
#define __SOC_H__

typedef signed char s8;
typedef unsigned char u8;
typedef signed short s16;
typedef unsigned short u16;
typedef signed int s32;
typedef unsigned int u32;

#define BIT0 (1 << 0)
#define BIT1 (1 << 1)
#define BIT2 (1 << 2)
#define BIT3 (1 << 3)
#define BIT4 (1 << 4)
#define BIT5 (1 << 5)
#define BIT6 (1 << 6)
#define BIT7 (1 << 7)
#define BIT8 (1 << 8)
#define BIT9 (1 << 9)
#define BIT10 (1 << 10)
#define BIT11 (1 << 11)
#define BIT12 (1 << 12)
#define BIT13 (1 << 13)
#define BIT14 (1 << 14)
#define BIT15 (1 << 15)
#define BIT16 (1 << 16)
#define BIT17 (1 << 17)
#define BIT18 (1 << 18)
#define BIT19 (1 << 19)
#define BIT20 (1 << 20)
#define BIT21 (1 << 21)
#define BIT22 (1 << 22)
#define BIT23 (1 << 23)
#define BIT24 (1 << 24)
#define BIT25 (1 << 25)
#define BIT26 (1 << 26)
#define BIT27 (1 << 27)
#define BIT28 (1 << 28)
#define BIT29 (1 << 29)
#define BIT30 (1 << 30)
#define BIT31 (1 << 31)

typedef struct {
    u32 ID;         // 0x0
    u32 VERSION;    // 0x4
    u32 CTRL;       // 0x8
    u32 STATUS;     // 0xC
    u32 LOAD;       // 0x10
    u32 COMPARE;    // 0x14
    u32 COUNTER;    // 0x18
    u32 PRESCALER;  // 0x1C
    u32 IRQ_EN;     // 0x20
    u32 IRQ_STAT;   // 0x24
} TIMER_t;

#define TIMER ((volatile TIMER_t *)0x00010000)

typedef struct {
    u32 TXDATA;   // 0x0 
    u32 RXDATA;   // 0x4
    u32 CTRL;     // 0x8
    u32 STATUS;   // 0xC
    u32 BAUDDIV;  // 0x10
    u32 IRQ_EN;   // 0x14
    u32 IRQ_STAT; // 0x18
} UART_t;

#define UART ((volatile UART_t *)0x00011000)


#endif /* __SOC_H__ */