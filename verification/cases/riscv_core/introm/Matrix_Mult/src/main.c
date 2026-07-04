// 宏定义矩阵尺寸（按需修改）
#define ROWS   3
#define COMMON 3
#define COLS   3

typedef float DTYPE; // 定义数据类型为单精度浮点数

// Debug IO addresses for TB instrumentation.
// Must stay below 0x0001_0000 so dcache lower-memory path is reachable.
#define DEBUG_STUB_ADDR 0xFFFFFFF8
#define DEBUG_PUTC_ADDR 0xFFFFFFFC

// 插桩调试用
#ifdef STUBBING
#define _STUB(x)        *((volatile int*)DEBUG_STUB_ADDR) = ((int)x)
#else
#define _STUB(x)
#endif

// 输出数据
#ifdef UART_PRINT
#include "SOC.h"
static inline void uart_init(){
    // 初始化UART
    UART->CTRL = 0;        // 先关闭UART
    UART->BAUDDIV = (u32)(50e6 / 115200);    // 波特率计数器
    UART->CTRL = BIT0;     // 使能UART
}

static inline void put_char(char c)
{
    while (UART->STATUS & BIT0); // Wait until TX is not done
    UART->TXDATA = c;
}

#else
static inline void put_char(char c)
{
    // TB watches stores to DEBUG_PUTC_ADDR and prints as characters.
    *((volatile int*)DEBUG_PUTC_ADDR) = (int)c;
}
#endif

void put_str(const char* str) {
    while (*str) {
        put_char(*str++);
    }
}

int put_int(int num) {
    if (num == 0) {
        put_char('0');
        return 1;
    }
    char buf[12]; // 足够存储32位整数
    int i = 0;
    while (num > 0) {
        buf[i++] = '0' + (num % 10);
        num /= 10;
    }
    int len = i;
    // 反转输出
    while (i-- > 0) {
        put_char(buf[i]);
    }
    return len;
}

int put_float(float f, int width) {
    // 打印浮点数，传入小数位数限制，返回实际打印的字符数
    int int_part = (int)f;
    int len = put_int(int_part);
    if (width <= 0) return len; // 没有足够空间打印小数部分
    put_char('.');
    ++len;

    int ten_power = 1;
    for (int i = 0; i < width; ++i) {
        ten_power *= 10;
    }
    int frac_part = (int)((f - int_part) * (float)ten_power);
    put_int(frac_part);
    len += width;
    return len;
}

// 打印矩阵信息
void print_matrix(const DTYPE* m, int r, int c) {
#if DTYPE == float
    for (int i = 0; i < r; ++i) {
        for (int j = 0; j < c; ++j) {
            int max_len = 8; // 假设每个元素最多8个字符（简化输出）
            max_len -= put_float(m[i * c + j], 2);
            // 输出空格对齐
            if (max_len > 0) {
                for (int k = 0; k < max_len; ++k) {
                    put_char(' ');
                }
            }
        }
        put_char('\n');
    }
#elif DTYPE == int
    for (int i = 0; i < r; ++i) {
        for (int j = 0; j < c; ++j) {
            int max_len = 6; // 假设每个元素最多6位数字（简化输出）
            max_len -= put_int((int)m[i * c + j]);
            // 输出空格对齐
            if (max_len > 0) {
                for (int k = 0; k < max_len; ++k) {
                    put_char(' ');
                }
            }
        }
        put_char('\n');
    }
#endif
}

// 静态分配矩阵
static DTYPE A[ROWS][COMMON];
static DTYPE B[COMMON][COLS];
static DTYPE C[ROWS][COLS];

void fill_matrix_seq(DTYPE* m, int r, int c) {
	for (int i = 0; i < r * c; ++i) m[i] = (DTYPE)(i + 1)/10.0f;
}

static void matmul(const DTYPE* A_, const DTYPE* B_, DTYPE* C_, int rA, int common, int cB) {
	for (int i = 0; i < rA; ++i) {
		for (int j = 0; j < cB; ++j) {
			DTYPE sum = 0;
			for (int k = 0; k < common; ++k) {
				sum += (DTYPE)A_[i * common + k] * B_[k * cB + j];
			}
			C_[i * cB + j] = (DTYPE)sum;
		}
	}
}

int main(int argc, char** argv) {
	// 使用静态尺寸 ROWS, COMMON, COLS，不依赖命令行参数或动态分配
    _STUB(0xDEADBEEF);

    #ifdef UART_PRINT
    uart_init();
    #endif

	// 填充 A 和 B（按行主序）
	fill_matrix_seq(&A[0][0], ROWS, COMMON);
	fill_matrix_seq(&B[0][0], COMMON, COLS);

	// 初始化 C 为零
	for (int i = 0; i < ROWS; ++i)
		for (int j = 0; j < COLS; ++j)
			C[i][j] = 0;

	// 执行矩阵乘法（传入扁平指针与维度）
	matmul(&A[0][0], &B[0][0], &C[0][0], ROWS, COMMON, COLS);

    put_str("Matrix A:\n");
    print_matrix(&A[0][0], ROWS, COMMON);
    put_str("Matrix B:\n");
    print_matrix(&B[0][0], COMMON, COLS);
    put_str("Result C = A * B:\n");
    print_matrix(&C[0][0], ROWS, COLS);

	// 程序结束
    _STUB(0xDEADBEEF);
	return 0;
}