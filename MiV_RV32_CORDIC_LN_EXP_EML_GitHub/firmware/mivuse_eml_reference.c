/*
 * EML 10-lane MMIO control reference C (not the original full SoftConsole source).
 * This is a readable reproduction of the CPU flow used in the project.
 * To build exactly the published HEX, obtain the original mi-vuse project,
 * startup/linker configuration, and complete original mivuse.c.
 */
#include <stdint.h>

#define REG32(addr) (*(volatile uint32_t *)(uintptr_t)(addr))

#define EML_X_BASE    0x60010000u
#define EML_Y_BASE    0x60010040u
#define EML_START     0x60010080u
#define EML_STATUS    0x60010084u
#define EML_INVALID   0x60010088u
#define EML_OUT_BASE  0x60010100u

#define RAM_OUT_BASE  0x60001000u
#define RAM_DONE      0x60001040u
#define DONE_OK       0xC0DE300Au
#define DONE_TIMEOUT  0xBAD00001u
#define DONE_MISMATCH 0xBAD00002u
#define DONE_INVALID  0xBAD00003u
#define CHANNELS 10u

static const int32_t x_q12[CHANNELS] = {
    0, 0, 0, 914, -914, 2839, -2839, 1661, -1661, 482
};
static const uint32_t y_q12[CHANNELS] = {
    4096, 8192, 2048, 4096, 4096, 2048, 8192, 6144, 3072, 4608
};
static const int32_t expected_q12[CHANNELS] = {
    4096, 1257, 6935, 5120, 3277, 11031, -791, 4484, 3909, 4125
};

/*
 * Do not include _start here: some SoftConsole project templates already
 * provide startup code. Use the original project startup/linker arrangement.
 */
int main(void) {
    uint32_t ch;
    uint32_t status = 0u;
    uint32_t invalid;
    uint32_t mismatch_count = 0u;

    REG32(RAM_DONE) = 0u;
    for (ch = 0u; ch < CHANNELS; ch++)
        REG32(RAM_OUT_BASE + 4u * ch) = 0u;

    for (ch = 0u; ch < CHANNELS; ch++)
        REG32(EML_X_BASE + 4u * ch) = (uint32_t)x_q12[ch];
    for (ch = 0u; ch < CHANNELS; ch++)
        REG32(EML_Y_BASE + 4u * ch) = y_q12[ch];

    REG32(EML_START) = 1u;

    for (uint32_t tries = 0u; tries < 1000u; tries++) {
        status = REG32(EML_STATUS);
        if ((status & 1u) != 0u) break;
    }
    if ((status & 1u) == 0u || (status & 2u) != 0u) {
        REG32(RAM_DONE) = DONE_TIMEOUT;
        while (1) __asm__ volatile ("nop");
    }

    invalid = REG32(EML_INVALID);
    if (invalid != 0u) {
        REG32(RAM_DONE) = DONE_INVALID;
        while (1) __asm__ volatile ("nop");
    }

    for (ch = 0u; ch < CHANNELS; ch++) {
        int32_t actual = (int32_t)REG32(EML_OUT_BASE + 4u * ch);
        int32_t expected = expected_q12[ch];
        REG32(RAM_OUT_BASE + 4u * ch) = (uint32_t)actual;
        if (actual < expected - 6 || actual > expected + 6)
            mismatch_count++;
    }

    REG32(RAM_DONE) = mismatch_count == 0u ? DONE_OK : DONE_MISMATCH;
    while (1) __asm__ volatile ("nop");
}
