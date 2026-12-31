// Verilator AXI4-Lite master. Values and tolerance from tb_miv_cpu_eml10_mmio.sv.
#include "Vpb2_eml10_axi4lite.h"
#include <cstdint>
#include <stdexcept>
#include <cstdio>
#include <cstdlib>
static Vpb2_eml10_axi4lite d;
static int cycles;
static const uint32_t BASE=0x60010000u;
#define CHECK(expr) do { if (!(expr)) { std::fprintf(stderr,"cycle %d, line %d: %s\n",cycles,__LINE__,#expr); std::exit(1); } } while(0)
void tick(){
    CHECK(++cycles<3000000);
    d.CPU_CLK=0;d.ACLK=0; d.eval();
    d.CPU_CLK=1;d.ACLK=1; d.eval();
    d.CPU_CLK=0;d.ACLK=0; d.eval();
}
void reset(){
    d.ARESETN=0; d.AWVALID=d.WVALID=d.ARVALID=d.BREADY=d.RREADY=0;
    d.AWPROT=d.ARPROT=0; tick();tick();
    CHECK(!d.BVALID && !d.RVALID);
    d.ARESETN=1; tick();
}
void aw(int off){
    d.AWADDR=BASE+off; d.AWVALID=1; d.eval();
    while(!d.AWREADY) tick();
    tick(); d.AWVALID=0; d.AWADDR=0;
}
void wd(uint32_t data,int st){
    d.WDATA=data; d.WSTRB=st; d.WVALID=1; d.eval();
    while(!d.WREADY) tick();
    tick(); d.WVALID=0; d.WDATA=0xdeadbeef; d.WSTRB=0;
}
void ar(int off){
    d.ARADDR=BASE+off; d.ARVALID=1; d.eval();
    while(!d.ARREADY) tick();
    tick(); d.ARVALID=0; d.ARADDR=0;
}
void b(int expected,int stall){
    while(!d.BVALID) tick();
    while(stall-->0){ CHECK(d.BVALID && d.BRESP==expected); tick(); }
    CHECK(d.BVALID && d.BRESP==expected);
    d.BREADY=1; tick(); d.BREADY=0; CHECK(!d.BVALID);
}
uint32_t r(int expected,int stall){
    while(!d.RVALID) tick();
    uint32_t data=d.RDATA;
    while(stall-->0){CHECK(d.RVALID && d.RDATA==data && d.RRESP==expected); tick();}
    CHECK(d.RVALID && d.RDATA==data && d.RRESP==expected);
    d.RREADY=1; tick(); d.RREADY=0; CHECK(!d.RVALID);
    return data;
}
void wr(int off,uint32_t data,int order=0,int st=15,int expect=0){
    if(order==0){aw(off);tick();wd(data,st);}
    else if(order==1){wd(data,st);tick();aw(off);}
    else{
        CHECK(d.AWREADY&&d.WREADY);
        d.AWADDR=BASE+off; d.WDATA=data; d.WSTRB=st;
        d.AWVALID=d.WVALID=1;tick();d.AWVALID=d.WVALID=0;
    }
    b(expect,order);
}
uint32_t rd(int off,int expect=0,int stall=0){ar(off);return r(expect,stall);}
int main(){
    reset();
    CHECK(rd(0x84)==0); rd(0x100,2);rd(0x89,2);rd(0xffc,2);
    wr(0x84,1,0,15,2);wr(0x80,1,1,3,2);wr(0x80,1,2,0); CHECK(rd(0x84)==0);
    aw(4); CHECK(rd(0x84)==0); wd(0,15); b(0,3);
    wd(0,15); reset(); CHECK(d.WREADY && d.AWREADY);
    // Simultaneous read and write, both responses stalled, opposite acceptance orders.
    for(int j=0;j<2;j++){
        d.AWADDR=BASE;d.WDATA=0;d.WSTRB=15;d.ARADDR=BASE+0x84;
        d.AWVALID=d.WVALID=d.ARVALID=1;
        CHECK(d.AWREADY && d.ARREADY && d.WREADY);tick();
        d.AWVALID=d.WVALID=d.ARVALID=0;
        while(!d.RVALID || !d.BVALID) tick();
        if(j){ b(0,3); CHECK(r(0,3)==0); } else {CHECK(r(0,3)==0); b(0,3);}
    }
    // Always-ready master, then a second request held VALID during the first response.
    d.BREADY=d.RREADY=1;
    d.AWADDR=BASE;d.WDATA=0;d.WSTRB=15;d.ARADDR=BASE+0x84;
    d.AWVALID=d.WVALID=d.ARVALID=1;
    int aws=0,ws=0,ars=0,bs=0,rs=0;
    while(bs<2 || rs<2) {
        d.eval();
        if(d.AWVALID && d.AWREADY) ++aws;
        if(d.WVALID && d.WREADY) ++ws;
        if(d.ARVALID && d.ARREADY) ++ars;
        if(d.BVALID) {CHECK(d.BRESP==0); ++bs;}
        if(d.RVALID) {CHECK(d.RRESP==0 && d.RDATA==0); ++rs;}
        tick();
        if(aws==2) d.AWVALID=0;
        if(ws==2) d.WVALID=0;
        if(ars==2) d.ARVALID=0;
    }
    CHECK(aws==2 && ws==2 && ars==2 && bs==2 && rs==2);
    d.BREADY=d.RREADY=0;
    const int x[]={0,0,0,914,-914,2839,-2839,1661,-1661,482};
    const int y[]={4096,8192,2048,4096,4096,2048,8192,6144,3072,4608};
    const int expected[]={4096,1257,6935,5120,3277,11031,-791,4484,3909,4125};
    for(int i=0;i<10;i++){wr(i*4,x[i],i%3);wr(64+i*4,y[i],(i+1)%3);}
    wr(0x80,1,2);CHECK(rd(0x84)==2);wr(0x80,1,2,15,2);
    while(rd(0x84)!=1) {}
    CHECK(rd(0x88)==0);
    for(int i=0;i<10;i++){
        int32_t got=int32_t(rd(0x100+4*i,0,i%4));
        printf("CH%d Q12=%d expected=%d\n",i,got,expected[i]);
        CHECK(got>=expected[i]-6 && got<=expected[i]+6);
    }
    wr(0x40,0);wr(0x80,1);CHECK(rd(0x84)==2);
    while(rd(0x84)!=1) {}
    CHECK(rd(0x88)==1 && rd(0x100)==0);
    ar(0x84); while(!d.RVALID) tick(); reset();CHECK(rd(0x84)==0);
    printf("PASS: ten channels, ordering, stalls, errors, restart, invalid mask, reset (%d clocks)\n",cycles);
    d.final();
    return 0;
}
