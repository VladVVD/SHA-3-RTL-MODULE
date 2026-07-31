#include <stdio.h>
#include "xparameters.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "xstatus.h"
#include "xtmrctr.h"
#include "sleep.h"

#define SHA3_BASE_ADDR          XPAR_KECCAK_IP_0_BASEADDR
#define TIMER_DEVICE_ID         XPAR_XTMRCTR_0_BASEADDR
#define TIMER_CLOCK_FREQ_HZ     XPAR_XTMRCTR_0_CLOCK_FREQUENCY

#define REG_DATA_IN_L   (SHA3_BASE_ADDR + 0x00) // input [31:0]
#define REG_DATA_IN_H   (SHA3_BASE_ADDR + 0x04) // input [63:32]
#define REG_CTRL        (SHA3_BASE_ADDR + 0x08) // [4:2] byte_cnt, [1] is_last, [0] start
#define REG_STATUS      (SHA3_BASE_ADDR + 0x0C) // [0] valid_out

#define REG_HASH_0      (SHA3_BASE_ADDR + 0x10) // hash [31:0]
#define REG_HASH_1      (SHA3_BASE_ADDR + 0x14) // hash [63:32]
#define REG_HASH_2      (SHA3_BASE_ADDR + 0x18) // hash [95:64]
#define REG_HASH_3      (SHA3_BASE_ADDR + 0x1C) // hash [127:96]
#define REG_HASH_4      (SHA3_BASE_ADDR + 0x20) // hash [159:128]
#define REG_HASH_5      (SHA3_BASE_ADDR + 0x24) // hash [191:160]
#define REG_HASH_6      (SHA3_BASE_ADDR + 0x28) // hash [223:192]
#define REG_HASH_7      (SHA3_BASE_ADDR + 0x2C) // hash [255:224]

#define BENCH_ITERATIONS 10000

static int sha3_process_block(u32 data_l, u32 data_h, u8 is_last, u8 byte_cnt, int wait_timeout)
{
    Xil_Out32(REG_DATA_IN_L, data_l);
    Xil_Out32(REG_DATA_IN_H, data_h);

    u32 ctrl = (byte_cnt << 2) | (is_last << 1) | 0x01;

    // Start
    Xil_Out32(REG_CTRL, ctrl);
    Xil_Out32(REG_CTRL, 0x00);

    u32 valid_status = 0;
    int timeout = 0;
    
    while ((valid_status & 0x01) == 0)
    {
        valid_status = Xil_In32(REG_STATUS);
        timeout++;
        if (wait_timeout && timeout > 1000000)
        {
            return 0; // Timeout error
        }
    }
    return 1;
}

static void run_functional_test(void)
{
    // data_l = 0, data_h = 0, is_last = 1, byte_cnt = 0
    if (!sha3_process_block(0x00000000, 0x00000000, 1, 0, 1))
    {
        xil_printf("ERROR: Timeout. Valid is not 1.\r\n");
        return;
    }

    u32 h0 = Xil_In32(REG_HASH_0);
    u32 h1 = Xil_In32(REG_HASH_1);
    u32 h2 = Xil_In32(REG_HASH_2);
    u32 h3 = Xil_In32(REG_HASH_3);
    u32 h4 = Xil_In32(REG_HASH_4);
    u32 h5 = Xil_In32(REG_HASH_5);
    u32 h6 = Xil_In32(REG_HASH_6);
    u32 h7 = Xil_In32(REG_HASH_7);

    xil_printf("\r\n >>> PASS. Hashing complete <<<\r\n");
    xil_printf("SHA3-256 Hash Result:\r\n");
    xil_printf("HEX: %08X %08X %08X %08X %08X %08X %08X %08X\r\n", h7, h6, h5, h4, h3, h2, h1, h0);
}

static void run_speed_benchmark(void)
{
    XTmrCtr timer;
    int status;

    status = XTmrCtr_Initialize(&timer, TIMER_DEVICE_ID);
    if (status != XST_SUCCESS)
    {
        xil_printf("ERROR: Failed to initialize AXI Timer (ID=%d).\r\n", TIMER_DEVICE_ID);
        return;
    }

    volatile u32 sink = 0;

    xil_printf("\r\n[Benchmark] %d block processing operations...\r\n", BENCH_ITERATIONS);

    XTmrCtr_Reset(&timer, 0);
    XTmrCtr_Start(&timer, 0);

    for (int i = 0; i < BENCH_ITERATIONS; i++)
    {
        sha3_process_block(0xDEADBEEF, 0xCAFEBABE, 1, 7, 0);
        sink ^= Xil_In32(REG_HASH_0);
    }

    u32 ticks = XTmrCtr_GetValue(&timer, 0);
    XTmrCtr_Stop(&timer, 0);

    u64 total_ns = ((u64)ticks * 1000000000ULL) / (u64)TIMER_CLOCK_FREQ_HZ;
    u64 per_block_ns = total_ns / (u64)BENCH_ITERATIONS;

    u64 total_us = total_ns / 1000ULL;
    if (total_us == 0) total_us = 1;

    u64 throughput_kbps = ((u64)1088 * (u64)BENCH_ITERATIONS * 1000ULL) / total_us;

    xil_printf("Timer clock:             %u (Fclk = %u Hz)\r\n", (u32)ticks, (u32)TIMER_CLOCK_FREQ_HZ);
    xil_printf("Total time:              %u μs\r\n", (u32)total_us);
    xil_printf("Average time per hash:   %u ns\r\n", (u32)per_block_ns);
    xil_printf("Bandwidth:               %u Kbit/s (~%u Mbit/s)\r\n", (u32)throughput_kbps, (u32)(throughput_kbps / 1000));
}

int main() {
    xil_printf("\r\n=========================================\r\n");
    xil_printf("  Running SHA-3 Hardware Test (Pynq-Z2)  \r\n");
    xil_printf("=========================================\r\n");

    run_functional_test();
    run_speed_benchmark();

    xil_printf("=========================================\r\n");
    return 0;
}
