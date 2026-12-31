// Reuse the provided bus driver, increasing its timeout for many batches.
#define main original_test_main
#include "test_axi.cpp"
#undef main
#include <cmath>
extern "C" {
#include "../sw/cordic_sw.h"
}
int main() {
    reset();
    int mismatches=0, bad=0, n=0;
    double maxerr=0;
    for(int batch=0; batch<615; ++batch) {
        int x[10],y[10];
        for(int i=0;i<10;i++){
            int k=batch*10+i;
            x[i]=(k%5679)-2839;
            y[i]=2048+(k%6145);
            wr(4*i,x[i],k%3); wr(64+4*i,y[i],(k+1)%3);
        }
        wr(0x80,1,2);
        while(rd(0x84)!=1){}
        CHECK(rd(0x88)==0);
        for(int i=0;i<10;i++){
            int got=(int32_t)rd(0x100+4*i,0,i%4);
            auto sw=cordic_eml_sw_q12(x[i],y[i]);
            if(got!=sw.value||sw.invalid)mismatches++;
            double e=std::fabs(got-4096*(std::exp(x[i]/4096.0)-std::log(y[i]/4096.0)));
            if(e>maxerr)maxerr=e;
            if(e>6) bad++;
            n++;
        }
    }
    printf("AXI batches=615 pairs=%d mismatches_vs_C=%d over_6LSB=%d max_abs_LSB=%.9f\n",n,mismatches,bad,maxerr);
    CHECK(n==6150 && bad==0 && mismatches==0);
    return 0;
}
