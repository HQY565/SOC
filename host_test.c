/* Host smoke-test: gcc -std=c11 -O2 -Wall -Wextra cordic_sw.c host_test.c -lm -o host_test
 * This verifies C numerical behavior on the host, NOT Mi-V CPU cycle timing.
 */
#include <stdint.h>
#include <stdio.h>
#include <math.h>
#include "cordic_sw.h"

static const int32_t X[10] = {0,0,0,914,-914,2839,-2839,1661,-1661,482};
static const uint32_t Y[10] = {4096,8192,2048,4096,4096,2048,8192,6144,3072,4608};
static const int32_t EXPECTED[10] = {4096,1257,6935,5120,3277,11031,-791,4484,3909,4125};
int main(void)
{
    int errors = 0;
    for (int ch = 0; ch < 10; ++ch) {
        cordic_result_t got = cordic_eml_sw_q12(X[ch],Y[ch]);
        int diff = got.value - EXPECTED[ch];
        double exact = exp((double)X[ch]/4096.0) - log((double)Y[ch]/4096.0);
        printf("CH%d x=%d y=%u sw=%d expected=%d diff=%d reference=%+.8f %s\n",
               ch,X[ch],Y[ch],got.value,EXPECTED[ch],diff,exact,
               (!got.invalid && diff >= -6 && diff <= 6) ? "PASS":"FAIL");
        if (got.invalid || diff < -6 || diff > 6) ++errors;
    }
    cordic_result_t invalid1 = cordic_eml_sw_q12(3000,4096);
    cordic_result_t invalid2 = cordic_eml_sw_q12(0,1024);
    if (invalid1.invalid != 1 || invalid2.invalid != 1) ++errors;
    printf("%s: host pure-C CORDIC smoke test (not CPU benchmark)\n", errors?"FAIL":"PASS");
    return errors ? 1:0;
}
