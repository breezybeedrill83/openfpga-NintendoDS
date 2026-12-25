// nds_gba_cart's check while the Pocket's menu is open (chk): a cartridge goes in and out at any moment while the DS reads
// it. Every request must end, every word read from a cartridge that stays must be right, ok must follow the slot with
// the menu open, and must never drop while the cartridge is in.
#include "Vnds_gba_cart.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
int main(int c,char**v){ int seed=c>1?atoi(v[1]):1; srand(seed); auto*t=new Vnds_gba_cart; int in=0,ra=0,pcs=1,prd=1,bad=0,wait=0,word=0,since=0,stayed=0; long reads=0,saves=0,outs=0,drops=0,words=0; unsigned addr=0; int busy=0; // 1 rom 2 save
  const int TICK=4000; t->rst=1;t->en=1;t->chk=0;
  for(long n=0;n<12000000;n++){ t->rst=n<5; t->slow=n%TICK==0;
    if(n%(TICK*60)==0){ in=rand()%3!=0; since=0; stayed=0; if(!in)outs++; t->chk=rand()%4!=0; } if(t->slow){since++; stayed++;}
    // the DS asks only while ok, sometimes a few clocks after it went off
    static int okd=0; okd=okd<<1|t->ok;
    if(!busy&&(okd&15)&&rand()%40==0){ busy=1+rand()%2; if(busy==1){addr=rand()&0x1FFFFF;t->r_addr=addr;t->r_req=1;word=0;}else{t->x_req=1;t->x_we=0;t->x_addr=rand()&0xFFFF;} wait=0; }
    int junk=rand()&0xFFFF; int hw=ra==0x59?0x0096:(ra*40503u&0xFFFF);
    t->ad_i=in&&!t->n_cs&&!t->n_rd?hw:junk&0xFF00; t->a_i=in&&!t->n_cs2&&!t->n_rd?(t->ad_o*7&0xFF):0;
    t->clk=0;t->eval();
    int ack=t->r_ack; t->clk=1;t->eval();
    if(pcs&&!t->n_cs)ra=t->ad_o|t->a_o<<16; else if(!t->n_cs&&!prd&&t->n_rd)ra++; pcs=t->n_cs;prd=t->n_rd;
    if(ack&&t->r_req){t->r_req=0;}
    if(busy==1&&t->r_rvalid){ unsigned h=(addr<<3)+2*word; auto w=[&](unsigned a){return a==0x59?0x0096u:(a*40503u&0xFFFF);}; if(in&&stayed>1&&t->rdata!=(w(h)|w(h+1)<<16)){if(bad++<5)printf("word %08x at %x\n",t->rdata,h);} words++; if(++word==4){busy=0;reads++;} }
    if(busy==2&&t->x_ack){ if(in&&stayed>1&&(t->rdata&0xFF)!=(t->x_addr*7&0xFF)){if(bad++<5)puts("save byte");} t->x_req=0;busy=0;saves++; }
    if(busy&&++wait>5000){ printf("a request never ends (in %d ok %d)\n",in,t->ok); return 1; }
    static int pok=0; if(pok&&!t->ok){drops++; if(in){printf("dropped with the cartridge in, at %ld\n",n);bad++;}} pok=t->ok;
    if(t->slow&&since==30&&(in!=t->ok)&&(in||t->chk)){ printf("ok %d with the cartridge %s\n",t->ok,in?"in":"out"); bad++; }
  }
  printf("seed %d: %ld reads, %ld words, %ld save bytes, out %ld times, noticed %ld, %d wrong\n",seed,reads,words,saves,outs,drops,bad); return bad>0; }
