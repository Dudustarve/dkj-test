#define INPUT_LEN  16
#define TAPS       4
#define OUTPUT_LEN (INPUT_LEN - TAPS + 1)

#define DEBUG_STUB_ADDR 0xFFFFFFF8
#define DEBUG_PUTC_ADDR 0xFFFFFFFC

#define STUB_START 0x11111111
#define STUB_PASS  0x22222222
#define STUB_FAIL  0x33333333

#ifdef STUBBING
#define _STUB(x) (*((volatile int *)DEBUG_STUB_ADDR) = ((int)(x)))
#else
#define _STUB(x)
#endif

static int input[INPUT_LEN] = {
    10, 12, 15, 20,
    18, 16, 14, 13,
    30, 32, 31, 29,
    20, 18, 17, 16
};

static int coeff[TAPS] = {
    1, 2, 2, 1
};

static int output[OUTPUT_LEN];

static int golden[OUTPUT_LEN] = {
    84, 100, 107, 102, 91, 100, 132,
    168, 185, 172, 147, 122, 106
};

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
    *((volatile int *)DEBUG_PUTC_ADDR) = (int)c;
}
#endif

static void put_str(const char *str)
{
    while (*str) {
        put_char(*str);
        str++;
    }
}

static int put_int(int value)
{
    char buf[10];
    unsigned int n;
    int i = 0;
    int count = 0;

    if (value < 0) {
        put_char('-');
        count++;
        n = (unsigned int)(-(value + 1)) + 1U;
    } else {
        n = (unsigned int)value;
    }

    if (n == 0U) {
        put_char('0');
        return count + 1;
    }

    while (n > 0U) {
        buf[i] = (char)('0' + (n % 10U));
        n /= 10U;
        i++;
    }

    count += i;
    while (i > 0) {
        i--;
        put_char(buf[i]);
    }

    return count;
}

static void print_array(const char *name, const int *arr, int len)
{
    int i;

    put_str(name);
    put_str(": [");
    for (i = 0; i < len; i++) {
        put_int(arr[i]);
        if (i != (len - 1)) {
            put_str(", ");
        }
    }
    put_str("]\n");
}

static void fir_filter(const int *x, const int *h, int *y)
{
    int n;

    for (n = 0; n < OUTPUT_LEN; n++) {
        int k;
        int acc = 0;

        for (k = 0; k < TAPS; k++) {
            acc += x[n + k] * h[k];
        }

        y[n] = acc;
    }
}

static int check_output(void)
{
    int i;

    for (i = 0; i < OUTPUT_LEN; i++) {
        if (output[i] != golden[i]) {
            return i;
        }
    }

    return -1;
}

int main(void)
{
    int error_index;

    #ifdef UART_PRINT
    uart_init();
    #endif
    
    _STUB(STUB_START);
    put_str("FIR Filter Test Start\n");

    print_array("Input", input, INPUT_LEN);
    print_array("Coeff", coeff, TAPS);

    fir_filter(input, coeff, output);
    print_array("Output", output, OUTPUT_LEN);

    error_index = check_output();
    if (error_index < 0) {
        put_str("FIR Filter Test PASS\n");
        _STUB(STUB_PASS);
        return 0;
    }

    put_str("FIR Filter Test FAIL\n");
    put_str("Mismatch index: ");
    put_int(error_index);
    put_char('\n');
    put_str("Expected: ");
    put_int(golden[error_index]);
    put_char('\n');
    put_str("Actual: ");
    put_int(output[error_index]);
    put_char('\n');

    _STUB(STUB_FAIL);
    while (1) {
    }
}

