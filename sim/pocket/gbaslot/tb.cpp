// nds_gbaslot against a model of a GBA cartridge at its pins: a ROM with an address latch, and a 128 KiB Macronix
// flash (ID, 4 KiB sector erase, byte program, banks). Checks data, what may write, and that no pin is driven twice.
#include "Vnds_gbaslot.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <cstring>
#include <string>
static Vnds_gbaslot*t; static std::vector<unsigned char> rom(1<<20), fl(1<<17); static bool present=true; static long cyc=0; static int errs=0;
static unsigned lat=0; static bool pcs=1,prd=1,pwr=1; static int bank=0,st=0; static bool idm=false; static int adt=0,hit=0; static unsigned progs=0,erases=0; static int rdlow=0,minrd=1<<30,setup=0,minsetup=1<<30;
#define FAIL(...) do{printf("FAIL cyc %ld: ",cyc);printf(__VA_ARGS__);puts("");errs++;}while(0)
static void fwrite8(unsigned a,unsigned char d){ // flash commands
  if(st==5){st=0; // program
    fl[bank<<16|a]&=d;progs++;return;}
  if(st==6){st=0;bank=d&1;return;}
  if(d==0xF0){st=0;idm=false;return;}
  if(a==0x5555&&d==0xAA&&(st==0)){st=1;return;} if(a==0x2AAA&&d==0x55&&st==1){st=2;return;}
  if(st==2&&a==0x5555){st=0;if(d==0x90)idm=true;else if(d==0xA0)st=5;else if(d==0xB0)st=6;else if(d==0x80)st=10;return;}
  if(st==10&&a==0x5555&&d==0xAA){st=11;return;} if(st==11&&a==0x2AAA&&d==0x55){st=12;return;}
  if(st==12){st=0;if(d==0x30){memset(&fl[bank<<16|(a&0xF000)],0xFF,4096);erases++;}return;} st=0;}
static std::vector<unsigned char> mem(1<<21); static int mwait=0; static long mops=0;   // the VRAM port's window (mode 3), answering late
static void memtick(){t->m_ack=0;if(!t->m_req){mwait=0;return;}if(mwait==0){mwait=3+rand()%20;return;}if(--mwait)return;
  unsigned a=t->m_addr*4u;mops++;if(!(a>=0xC0000&&a<0xE0000)&&!(a>=0xE1000&&a<0xE1200))FAIL("memory %x",a);
  if(t->m_we){if(a>=0xE0000)FAIL("ROM written");for(int i=0;i<4;i++)if(t->m_be>>i&1)mem[a+i]=t->m_wdata>>i*8;}
  t->m_rdata=mem[a]|mem[a+1]<<8|mem[a+2]<<16|(unsigned)mem[a+3]<<24;t->m_ack=1;}
static void put(){for(int i=0;i<512;i++)mem[0xE1000+i]=rom[i];for(int i=0;i<131072;i++)mem[0xC0000+i]=fl[i];}
static std::vector<unsigned char> got(){return {mem.begin()+0xC0000,mem.begin()+0xE0000};}
static void tick(){
  // the cartridge's drive
  bool cs=t->cs_n||!t->on,cs2=t->cs2_n||!t->on,rd=t->rd_n,wr=t->wr_n; unsigned bus=t->ad_oe?t->ad_o:0xA5C3; unsigned hi=t->hi_oe?t->hi_o:0x5A;
  bool romd=present&&!cs&&!rd, fld=present&&!cs2&&!rd;
  if(romd){if(t->ad_oe||t->ad_dir)FAIL("AD driven against the ROM");bus=rom[lat*2]|rom[lat*2+1]<<8;}
  if(fld){if(t->hi_oe||t->hi_dir)FAIL("data driven against the flash");if(!t->ad_oe)FAIL("no address for the flash");unsigned a=t->ad_o;hi=idm&&a<2?(a?0x09:0xC2):fl[bank<<16|a];}
  if(t->ad_oe&&!t->ad_dir||t->hi_oe&&!t->hi_dir)FAIL("driving against an inward translator");
  if(!rd&&!wr)FAIL("/RD and /WR together"); if(!t->cs_n&&!t->cs2_n)FAIL("both selects");
  if(!t->on&&(!t->cs_n||!t->cs2_n||!rd||!wr||t->ad_oe||t->hi_oe))FAIL("pins move while off");
  if(!rd)rdlow++;else{if(!prd&&rdlow<minrd)minrd=rdlow;rdlow=0;}
  if(!cs&&pcs){if(!t->ad_oe||!t->hi_oe)FAIL("no address at /CS");lat=(t->hi_o<<16|t->ad_o)&(rom.size()/2-1);if(setup<minsetup)minsetup=setup;} setup=cs&&t->ad_oe?setup+1:0;
  if(wr&&!pwr&&!cs2){if(!t->hi_oe)FAIL("no data at /WR");fwrite8(t->ad_o,t->hi_o);hit++;} if(!wr&&!cs)FAIL("ROM write strobe");
  pcs=cs;prd=rd;pwr=wr; t->ad_i=bus;t->hi_i=hi; t->clk=1;t->eval();t->clk=0;t->eval();cyc++;memtick();t->eval();}
static unsigned acc(bool we,unsigned a,int be,unsigned w=0){t->we=we;t->addr=a&0x3FFFFFF;t->be=be;t->wdata=w;t->req=1;int n=0;do{tick();if(++n>60000){FAIL("hang");break;}}while(!t->done);unsigned q=t->q;t->req=0;tick();tick();return q;}
static unsigned char sb9(unsigned a){return acc(0,0x2000000|(a&~3u),15)>>(a&3)*8;}           // as the ARM9 reads a byte
static unsigned char sb7(unsigned a){return acc(0,0x2000000|a,1<<(a&3))>>(a&3)*8;}             // as the ARM7 does
static void wb(unsigned a,unsigned char d){acc(1,0x2000000|a,1<<(a&3),d*0x01010101u);}
static void cmd(unsigned char d){wb(0x5555,0xAA);wb(0x2AAA,0x55);wb(0x5555,d);}
#define CHK(c,...) do{if(!(c))FAIL(__VA_ARGS__);}while(0)
static std::vector<unsigned char> load(const char*f){std::vector<unsigned char> v;FILE*p=fopen(f,"rb");if(!p){perror(f);exit(1);}int c;while((c=fgetc(p))!=EOF)v.push_back(c);fclose(p);return v;}
// tb replay MODE ROM SAVE WANTED TRACE...: a game's accesses as an emulator logged them (R/r/w address value cCPU)
static int replay(int n,char**v){rom=load(v[3]);fl=load(v[4]);auto want=load(v[5]);auto was=fl;long nr=0,nw=0,bad=0;t->rst=1;t->eval();for(int i=0;i<10;i++)tick();t->rst=0;t->mode=atoi(v[2]);bool file=t->mode==3;if(file)put();for(int i=0;i<4;i++)tick();
  for(int k=6;k<n;k++){FILE*f=fopen(v[k],"r");char c;unsigned a,d,cpu;while(fscanf(f," %c %x %x c%u",&c,&a,&d,&cpu)==4){a&=0x3FFFFFF;
    if(c=='R'){unsigned q=acc(0,a,cpu?(a&2?12:3):15)>>((a&2)*8)&0xFFFF;nr++;bad+=q!=d;}
    else if(c=='r'){unsigned q=cpu?sb7(a&0xFFFF):sb9(a&0xFFFF);nr++;bad+=q!=d;if(q!=d&&bad<6)printf("%s read %x: %x, the emulator %x\n",v[k],a,q,d);}
    else if(c=='w'){wb(a&0xFFFF,d);nw++;}else acc(1,a,a&2?12:3,d*0x10001u);}fclose(f);}
  if(file)fl=got();
  printf("mode %s: %ld reads (%ld differ), %ld writes, %u bytes programmed, %u sectors erased; save %s the emulator's, %s the original; %.2f s of bus time; errors %d\n",v[2],nr,bad,nw,progs,erases,fl==want?"equals":"differs from",fl==was?"equals":"differs from",cyc/67.03e6,errs);return errs!=0;}
int main(int argc,char**argv){t=new Vnds_gbaslot;if(argc>1&&std::string(argv[1])=="replay")return replay(argc,argv);srand(3);for(auto&b:rom)b=rand();for(auto&b:fl)b=rand();rom[0xB2]=0x96;std::vector<unsigned char> keep=fl;
  auto w32=[&](unsigned a){return rom[a]|rom[a+1]<<8|rom[a+2]<<16|(unsigned)rom[a+3]<<24;};
  t->rst=1;t->eval();for(int i=0;i<10;i++)tick();t->rst=0;t->mode=0;tick();tick();
  CHK(acc(0,0,15)==~0u,"off reads ones");cmd(0x90);CHK(hit==0,"off writes");
  t->mode=1;for(int i=0;i<4;i++)tick();
  for(int i=0;i<3000;i++){unsigned a=(rand()&0xFFFFC);CHK(acc(0,a,15)==w32(a),"rom word %x",a);a|=(rand()&1)*2;unsigned h=acc(0,a,a&2?12:3);CHK((h>>((a&2)*8)&0xFFFF)==(unsigned)(rom[a]|rom[a+1]<<8),"rom half %x",a);}
  for(int i=0;i<3000;i++){unsigned a=rand()&0xFFFF;CHK(sb9(a)==fl[a],"save byte (ARM9) %x",a);CHK(sb7(a)==fl[a],"save byte (ARM7) %x",a);}
  rom[0xAC]='X';rom[0xAD]='X';acc(0,0xAC,15);acc(0,0xB0,15);cmd(0x90);CHK(hit==0,"read only writes to a cartridge that may have save RAM");
  // read only with a Pokemon cartridge: identifies, changes banks, and nothing can alter the save
  rom[0xAC]='B';rom[0xAD]='P';acc(0,0xAC,15);cmd(0x90);CHK(sb9(0)==0xC2&&sb9(1)==0x09,"flash ID, read only");cmd(0xF0);CHK(sb9(0)==fl[0],"ID left");
  cmd(0xB0);wb(0,1);CHK(sb9(0x77)==fl[0x10077],"bank 1, read only");cmd(0xB0);wb(0,0);
  for(int i=0;i<20000;i++){static const unsigned char D[]={0xAA,0x55,0x90,0xA0,0x80,0x30,0x10,0xB0,0xF0,0,1};static const unsigned A[]={0x5555,0x2AAA,0,0x3000,0x5000};
    if(i&1){cmd(D[rand()%11]);wb(A[rand()%5],D[rand()%11]);}else if(rand()%8==0)acc(1,0x2000000|A[rand()%5],rand()&15,rand());else wb(rand()&0xFFFF,rand());}
  for(int i=0;i<200;i++){cmd(0xA0);wb(i,0);cmd(0x80);wb(0x5555,0xAA);wb(0x2AAA,0x55);wb(0x3000,0x30);wb(0x5555,0x10);}
  CHK(fl==keep&&!progs&&!erases,"read only changed the save");cmd(0xF0);cmd(0xB0);wb(0,0);hit=0;
  t->mode=0;for(int i=0;i<4;i++)tick();t->mode=2;for(int i=0;i<4;i++)tick();
  cmd(0x90);CHK(hit==0,"writes before the header was read");
  rom[0xB2]=0x97;acc(0,0xB0,15);cmd(0x90);CHK(hit==0,"writes with a wrong header");
  rom[0xB2]=0x96;acc(0,0xB0,15);cmd(0x90);CHK(hit==3,"ID command");CHK(sb9(0)==0xC2&&sb9(1)==0x09,"flash ID");wb(0x5555,0xF0);
  acc(1,0x12345,15,0xFFFFFFFF);                                                                 // a ROM write: dropped
  // what a migration does: choose a bank, erase a sector, program it, read it back; the rest of the save untouched
  for(int b=0;b<2;b++){cmd(0xB0);wb(0,b);unsigned s=0x3000+b*0x9000;cmd(0x80);wb(0x5555,0xAA);wb(0x2AAA,0x55);wb(s,0x30);
    for(int i=0;i<4096;i++)CHK(i%97||sb9(s+i)==0xFF,"erased");
    for(int i=0;i<4096;i++){cmd(0xA0);wb(s+i,(i*7+b)&255);keep[b<<16|(s+i)]=(i*7+b)&255;}
    for(int i=0;i<4096;i++)CHK(sb9(s+i)==((i*7+b)&255),"programmed");}
  CHK(fl==keep,"the rest of the save changed");CHK(progs==8192&&erases==2,"progs %u erases %u",progs,erases);
  present=false;acc(0,0xB0,15);hit=0;cmd(0x90);CHK(hit==3||hit==0,"x");                            // pulled out: nothing hangs
  // the files in place of a cartridge
  t->mode=0;for(int i=0;i<4;i++)tick();for(auto&b:fl)b=rand();keep=fl;put();t->mode=3;for(int i=0;i<4;i++)tick();present=true;hit=0;
  for(int i=0;i<2000;i++){unsigned a=rand()&0x1FC;CHK(acc(0,a,15)==w32(a),"file rom %x",a);}CHK(acc(0,0x200,15)==~0u&&acc(0,0xFFFFFC,15)==~0u,"past the ROM's start");
  cmd(0x90);CHK(sb9(0)==0xC2&&sb7(1)==0x09,"file ID");CHK(sb9(5)==keep[5],"beside the ID");cmd(0xF0);CHK(sb9(0)==keep[0],"file ID left");
  wb(0x1234,0);wb(0x5555,0xA0);wb(0x10,0);cmd(0x30);CHK(got()==keep,"written without its command");
  for(int b=0;b<2;b++){cmd(0xB0);wb(0,b);unsigned s=0x3000+b*0xC000;for(int i=0;i<999;i++){unsigned a=rand()&0xFFFF;CHK(sb9(a)==keep[b<<16|a]&&sb7(a)==keep[b<<16|a],"file save %x",a);}
    cmd(0x80);wb(0x5555,0xAA);wb(0x2AAA,0x55);wb(s,0x30);for(int i=0;i<4096;i++){CHK(sb9(s+i)==0xFF,"file erased");keep[b<<16|(s+i)]=0xFF;}CHK(got()==keep,"file erase beyond its sector");
    for(int i=0;i<4096;i++){cmd(0xA0);wb(s+i,(i*5+b)&255);keep[b<<16|(s+i)]=(i*5+b)&255;}CHK(got()==keep,"file programmed");}
  CHK(hit==0&&!t->on,"pins used with files");t->mode=0;for(int i=0;i<4;i++)tick();t->mode=2;for(int i=0;i<4;i++)tick();present=false;
  long c0=cyc;acc(0,0,15);long c1=cyc;acc(0,0x2000000,15);long c2=cyc;
  printf("/RD low %d clk, address before /CS %d clk, ROM word %ld clk, save word %ld clk, errors %d\n",minrd,minsetup,c1-c0,c2-c1,errs);return errs!=0;}
