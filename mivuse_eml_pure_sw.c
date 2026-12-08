/* Mi-V RV32 SOFTWARE-ONLY EML benchmark.
 * No 0x60010000 CORDIC MMIO used. CPU executes every CORDIC iteration.
 * Use same SoftConsole startup/linker project as the existing MMIO test.
 * Link cordic_sw.c alongside this file, with -march=rv32i -mabi=ilp32
 * (or target-equivalent flags that match the existing known-good Mi-V build).
 * This is source-only: CPU execution/cycle counts are NOT yet verified.
 */
#include <stdint.h>
#include "cordic_sw.h"

#define REG32(addr) (*(volatile uint32_t *)(uintptr_t)(addr))
#define RESULT_RAM 0x60001000u
#define DONE_RAM   0x60001040u
#define SW_DONE_OK 0xC0DE500Au
#define SW_DONE_BAD 0xBAD50002u
#define COUNT 10u

/* Volatile inputs prevent the compiler from evaluating known constants
 * at build time; actual CPU must load and calculate each input. */
static const volatile int32_t x_q12[COUNT] = {
    0, 0, 0, 914, -914, 2839, -2839, 1661, -1661, 482
};
static const volatile uint32_t y_q12[COUNT] = {
    4096, 8192, 2048, 4096, 4096, 2048, 8192, 6144, 3072, 4608
};
static const int32_t expected_q12[COUNT] = {
    4096, 1257, 6935, 5120, 3277, 11031, -791, 4484, 3909, 4125
};

int main(void)
{
    uint32_t failed = 0u;
    REG32(DONE_RAM) = 0u;
    for (uint32_t ch = 0u; ch < COUNT; ++ch)
        REG32(RESULT_RAM + 4u * ch) = 0u;

    for (uint32_t ch = 0u; ch < COUNT; ++ch) {
        cordic_result_t got = cordic_eml_sw_q12(x_q12[ch],y_q12[ch]);
        REG32(RESULT_RAM + 4u*ch) = (uint32_t)got.value;
        int32_t diff = got.value - expected_q12[ch];
        if (got.invalid || diff < -6 || diff > 6)
            ++failed;
    }
    REG32(DONE_RAM) = failed ? SW_DONE_BAD : SW_DONE_OK;
    for (;;) __asm__ volatile("nop");
}
