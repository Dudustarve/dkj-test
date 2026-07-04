#define SORT_LEN 16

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

static int input_arr[SORT_LEN] = {
    37, -5, 12, 0, 99, -21, 8, 8,
    45, 3, -1, 76, 14, -30, 2, 60
};

static int golden_arr[SORT_LEN] = {
    -30, -21, -5, -1, 0, 2, 3, 8,
    8, 12, 14, 37, 45, 60, 76, 99
};

static int work_arr[SORT_LEN];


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

static void copy_input(void)
{
    int i;

    for (i = 0; i < SORT_LEN; i++) {
        work_arr[i] = input_arr[i];
    }
}

static void insertion_sort(int *arr, int n)
{
    int i;

    for (i = 1; i < n; i++) {
        int key = arr[i];
        int j = i - 1;

        while ((j >= 0) && (arr[j] > key)) {
            arr[j + 1] = arr[j];
            j--;
        }
        arr[j + 1] = key;
    }
}

static int check_sorted(void)
{
    int i;

    for (i = 0; i < SORT_LEN; i++) {
        if (work_arr[i] != golden_arr[i]) {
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
    put_str("Sort Test Start\n");

    copy_input();
    print_array("Before", work_arr, SORT_LEN);

    insertion_sort(work_arr, SORT_LEN);
    print_array("After", work_arr, SORT_LEN);

    error_index = check_sorted();
    if (error_index < 0) {
        put_str("Sort Test PASS\n");
        _STUB(STUB_PASS);
        return 0;
    }

    put_str("Sort Test FAIL\n");
    put_str("Mismatch index: ");
    put_int(error_index);
    put_char('\n');
    put_str("Expected: ");
    put_int(golden_arr[error_index]);
    put_char('\n');
    put_str("Actual: ");
    put_int(work_arr[error_index]);
    put_char('\n');

    _STUB(STUB_FAIL);
    while (1) {
    }
}

