/* Pure SOFTWARE translation of the previously validated EXP/LN RTL recurrence.
 * No MMIO, no CORDIC accelerator, no floating-point math library.
 * 16 hyperbolic CORDIC iterations with repeated shifts 4 and 13.
 * The shift of negative signed integers is arithmetic with the GCC/Clang
 * RISC-V targets used here; verify if porting to a different C compiler.
 * In-range internal X/Y/Z are chosen to fit int32_t.
 */
#include "cordic_sw.h"

static const uint8_t shifts[16] = {
    1, 2, 3, 4, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 13, 14
};
static const int32_t angles_q28[15] = {
    0,
    0x08C9F53D, 0x04162BBE, 0x0202B124, 0x01005589,
    0x00800AAC, 0x00400155, 0x0020002B, 0x00100005,
    0x00080001, 0x00040000, 0x00020000, 0x00010000,
    0x00008000, 0x00004000
};

cordic_result_t cordic_exp_sw_q12(int32_t input_q12)
{
    cordic_result_t r = {0, 0};
    if (input_q12 < -2839 || input_q12 > 2839) {
        r.invalid = 1;
        return r;
    }
    int32_t x = INT32_C(324135026); /* Q28, hyperbolic gain compensation */
    int32_t y = 0;
    int32_t z = input_q12 * INT32_C(65536); /* signed Q12 -> signed Q28 */
    for (int i = 0; i < 16; ++i) {
        const uint32_t s = shifts[i];
        const int32_t angle = angles_q28[s];
        int32_t xn, yn, zn;
        if (z >= 0) {
            xn = x + (y >> s);
            yn = y + (x >> s);
            zn = z - angle;
        } else {
            xn = x - (y >> s);
            yn = y - (x >> s);
            zn = z + angle;
        }
        x = xn;
        y = yn;
        z = zn;
    }
    /* Copy RTL rounding: (X+Y+32768) >>> 16 */
    r.value = (x + y + INT32_C(32768)) >> 16;
    return r;
}

cordic_result_t cordic_ln_sw_q12(uint32_t input_q12)
{
    cordic_result_t r = {0, 0};
    if (input_q12 < 2048u || input_q12 > 8192u) {
        r.invalid = 1;
        return r;
    }
    /* ln(a)=2*atanh((a-1)/(a+1)), X/Y in Q26, Z in Q28. */
    int32_t x = ((int32_t)input_q12 + 4096) * 16384;
    int32_t y = ((int32_t)input_q12 - 4096) * 16384;
    int32_t z = 0;
    for (int i = 0; i < 16; ++i) {
        const uint32_t s = shifts[i];
        const int32_t angle = angles_q28[s];
        int32_t xn = x, yn = y, zn = z;
        if (y > 0) {
            xn = x - (y >> s);
            yn = y - (x >> s);
            zn = z + angle;
        } else if (y < 0) {
            xn = x + (y >> s);
            yn = y + (x >> s);
            zn = z - angle;
        }
        x = xn;
        y = yn;
        z = zn;
    }
    /* Copy RTL symmetric rounding: round(Z / 2^15). */
    if (z >= 0)
        r.value = (z + 16384) >> 15;
    else
        r.value = -(((-z) + 16384) >> 15);
    return r;
}

cordic_result_t cordic_eml_sw_q12(int32_t x_q12, uint32_t y_q12)
{
    cordic_result_t e = cordic_exp_sw_q12(x_q12);
    cordic_result_t l = cordic_ln_sw_q12(y_q12);
    cordic_result_t result = {0, e.invalid | l.invalid};
    if (!result.invalid)
        result.value = e.value - l.value;
    return result;
}
