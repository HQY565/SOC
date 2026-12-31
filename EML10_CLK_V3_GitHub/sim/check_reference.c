/* Check all in-range Q12 pairs against double precision.
 * Software model only. Does not execute the RTL or the board. */
#include "../sw/cordic_sw.h"
#include <inttypes.h>
#include <math.h>
#include <stdio.h>
int main(void) {
    double ref_log[6145];
    for (int y=2048; y<=8192; y++) ref_log[y-2048] = log(y/4096.0);
    int worst_x=0, worst_y=0, worst_r=0;
    double peak=0;
    uint64_t n=0, over=0;
    for(int x=-2839; x<=2839; x++) {
        double ref_exp=exp(x/4096.0);
        for(int y=2048; y<=8192; y++) {
            cordic_result_t r=cordic_eml_sw_q12(x,y);
            if (r.invalid) return 2;
            double e=fabs(r.value-4096.0*(ref_exp-ref_log[y-2048]));
            if(e>peak){peak=e;worst_x=x;worst_y=y;worst_r=r.value;}
            over+=(e>6.0);
            n++;
        }
    }
    printf("Software C model only, all in-range Q12 pairs vs double precision\n");
    printf("pairs=%" PRIu64 " over_6LSB=%" PRIu64 " max_abs_LSB=%.9f max_abs_real=%.12f\n",n,over,peak,peak/4096.0);
    printf("one worst case in Q12: X=%d Y=%d result=%d\n",worst_x,worst_y,worst_r);
    return n!=5679ULL*6145 || over!=0;
}
