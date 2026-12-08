#ifndef CORDIC_SW_H
#define CORDIC_SW_H
#include <stdint.h>

/* Match the RTL input / output format: Q12 (4096 = 1.0).
 * Valid exp inputs: signed -2839..+2839.
 * Valid ln inputs : unsigned 2048..8192.
 * Error return: invalid=1 and result is zero.
 */
typedef struct { int32_t value; uint32_t invalid; } cordic_result_t;

cordic_result_t cordic_exp_sw_q12(int32_t x_q12);
cordic_result_t cordic_ln_sw_q12(uint32_t y_q12);
cordic_result_t cordic_eml_sw_q12(int32_t x_q12, uint32_t y_q12);
#endif
