// Run the exact RV32I firmware via Unicorn. Each MMIO load/store drives the RTL over AXI4-Lite.
#define main peripheral_tests
#include "test_axi.cpp"
#undef main
#include <unicorn/unicorn.h>
#include <fstream>
#include <vector>
enum Fault {NONE, BAD_ID, BAD_RESULT, STUCK, INVALID};
static Fault fault;
static unsigned starts, reports, reads, writes;
static bool error_seen;
static void check_uc(uc_err r) {
    if(r!=UC_ERR_OK) {fprintf(stderr,"%s\n",uc_strerror(r));exit(2);}
}
static uint64_t load(uc_engine *, uint64_t o,unsigned size,void*) {
    CHECK(size==4 && !(o%4)); uint32_t v=rd(o,0,reads++%3);
    if (fault==BAD_ID && o==0x8c) return 0;
    if (fault==STUCK && o==0x84) return 2;
    if (fault==INVALID && o==0x88) return 8;
    if (fault==BAD_RESULT && o==0x118 && starts==2) return v^1;
    return v;
}
static void store32(uc_engine *cpu,uint64_t o,unsigned size,uint64_t val,void*) {
    CHECK(size==4 && !(o%4)); wr(o,val,writes++%3);
    if (o==0x80) ++starts;
    if (o==0x90) {
        ++reports;
        error_seen=val!=0xc0de300a;
        if (error_seen||reports==4) check_uc(uc_emu_stop(cpu));
    }
}
int main(){
    d.CPU_PLL_LOCK=0;d.SRAM_READY=0;
    reset();
    for(int i=0;i<45;i++)tick();
    CHECK(!d.CPU_RESETN && !d.DIAG_LED);
    d.CPU_PLL_LOCK=1;
    for(int i=0;i<45;i++)tick();
    CHECK(!d.CPU_RESETN);
    d.SRAM_READY=1;
    for(int i=0;i<31;i++)tick();
    CHECK(!d.CPU_RESETN);tick();CHECK(d.CPU_RESETN);
    d.CPU_PLL_LOCK=0;d.eval();CHECK(!d.CPU_RESETN);
    d.CPU_PLL_LOCK=1;
    puts("PASS reset held for missing lock or SRAM, release after 32 CPU clocks, lock loss");
    std::ifstream f("fw/boot.bin",std::ios::binary);
    std::vector<char> image((std::istreambuf_iterator<char>(f)),{});
    CHECK(image.size()>0 && image.size()<4096);
    uint32_t codes[]={0xc0de300a,0xe0010000,0xe0040106,0xe0020000,0xe0030008};
    for(Fault test : {NONE,BAD_ID,BAD_RESULT,STUCK,INVALID,NONE}) {
        fault=test; starts=reports=reads=writes=0; error_seen=false;
        reset();for(int i=0;i<35;i++) tick();CHECK(d.CPU_RESETN);
        uc_engine *cpu;
        check_uc(uc_open(UC_ARCH_RISCV,UC_MODE_RISCV32,&cpu));
        check_uc(uc_mem_map(cpu,0x60020000,65536,UC_PROT_ALL));
        check_uc(uc_mem_write(cpu,0x60020000,image.data(),image.size()));
        check_uc(uc_mmio_map(cpu,BASE,4096,load,nullptr,store32,nullptr));
        check_uc(uc_emu_start(cpu,0x60020000,0,0,250000));
        uint32_t log[28];check_uc(uc_mem_read(cpu,0x60021000,log,sizeof log));
        CHECK(log[0]==codes[test]);
        CHECK(rd(0x90)==(test==BAD_ID?0:codes[test]));
        if(test==NONE) {
            CHECK(log[1]==4 && starts==8 && !error_seen && reports==4);
            int gold[]={4096,1257,6935,5120,3277,11031,-791,4484,3909,4125};
            for(int i=0;i<10;i++)CHECK(log[8+i]==4096 && int32_t(log[18+i])==gold[i]);
            bool hi=false,lo=false;
            for(int i=0;i<300;i++){tick();hi|=d.DIAG_LED;lo|=!d.DIAG_LED;}
            CHECK(hi && lo);
            for(int i=0;i<8250;i++)tick();
            CHECK(!d.DIAG_LED);
        } else CHECK(!d.DIAG_LED && log[1]==0);
        printf("PASS scenario %d code=%08x tests=%u starts=%u reads=%u writes=%u\n",
               int(test),log[0],log[1],starts,reads,writes);
        check_uc(uc_close(cpu));
    }
    puts("PASS LED short divider and watchdog, ID/result/timeout/invalid fault handling, reboot");
    d.final();
}
