// Freestanding RV32I. Each access is an aligned word. No libc or debugger required.
typedef unsigned int u32;
typedef signed int i32;
_Static_assert(sizeof(u32)==4, "need 32-bit int");
#define REG(o) (*(volatile u32 *)(0x60010000u + (o)))
#define LOG ((volatile u32 *)0x60021000u)
static inline void order(void) { __asm__ volatile("fence iorw,iorw" ::: "memory"); }
static const i32 x[] = {0,0,0,914,-914,2839,-2839,1661,-1661,482};
static const i32 y[] = {4096,8192,2048,4096,4096,2048,8192,6144,3072,4608};
static const i32 expected[] = {4096,1257,6935,5120,3277,11031,-791,4484,3909,4125};
__attribute__((noreturn)) static void stop(u32 code, int report) {
    LOG[0] = code;
    order();
    if (report) REG(0x90) = code;
    for (;;) __asm__ volatile("nop");
}
void run_tests(void) {
    u32 rounds=0;
    LOG[0]=0xb0070001u; LOG[1]=0; LOG[3]=0;
    order();
    u32 id=REG(0x8c);
    LOG[2]=id;
    if(id!=0x454d4c31u) stop(0xe0010000u,0);
    for (;;) {
        for (u32 phase=0;phase<2;++phase) {
            LOG[3]=phase;
            for(u32 i=0;i<10;++i) {
                REG(i*4)=phase?(u32)x[i]:0u;
                REG(64+i*4)=phase?(u32)y[i]:4096u;
            }
            order(); REG(0x80)=1; order();
            u32 n=0;
            while ((REG(0x84)&3u)!=1u)
                if(++n>=10000u) stop(0xe0020000u|phase,1);
            order();
            u32 invalid=REG(0x88);
            LOG[4]=invalid;
            if(invalid) stop(0xe0030000u|invalid,1);
            for(u32 i=0;i<10;++i) {
                u32 got=REG(0x100+i*4);
                LOG[8+phase*10+i]=got;
                if(got!=(phase?(u32)expected[i]:4096u))
                    stop(0xe0040000u|(phase<<8)|i,1);
            }
        }
        LOG[1]=++rounds; LOG[0]=0xc0de300au;
        order(); REG(0x90)=0xc0de300au; order();
    }
}
