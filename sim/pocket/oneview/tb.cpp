// nds_controls' one-screen view: SELECT + L or R turns it; a page (Bag ...) turns by itself and ends so; the games'
// soft reset (L + R + START + SELECT, any order) reaches the game and leaves the view alone.
#include "Vnds_controls.h"
#include "verilated.h"
#include <cstdio>
#include <algorithm>
static Vnds_controls*t; static int bad=0;
static void clk(int n){while(n--){t->clk=0;t->eval();t->clk=1;t->eval();}}
static void fr(int n){while(n--){t->frame=1;clk(1);t->frame=0;clk(20);}}
static void keys(int k,int f=2){t->apf_keys=k;fr(f);}
static void is(int bottom,const char*w){int b=t->layout==2;if(b!=bottom){printf("FAIL %s: bottom %d\n",w,b);bad++;}}
int main(){t=new Vnds_controls;t->apf_type=1;t->gest=1;t->dpad=2;t->reset=1;clk(10);t->reset=0;fr(3);
  const int SEL=1<<14,ST=1<<15,L=1<<8,R=1<<9,A=1<<4;
  is(0,"start"); keys(SEL);keys(SEL|L);keys(SEL);keys(0,4); is(1,"SELECT+L"); keys(SEL);keys(SEL|R);keys(0,4); is(0,"SELECT+R");
  keys(SEL);keys(SEL|L);keys(SEL|L|R);keys(0,4); is(0,"both");
  t->page=1;fr(2); is(0,"page"); keys(SEL);keys(SEL|L);keys(0,4); is(1,"page turned"); t->page=0;fr(2); is(0,"page over");
  t->page=1;fr(2);is(0,"next page");t->page=0;fr(2);
  int o[4]={0,1,2,3},b[4]={SEL,ST,L,R},n=0; do{ int u[4]={0,1,2,3}; do{ int k=0; for(int i:o){k|=b[i];keys(k,1);} fr(3);
      if((t->ds_keys&(SEL|ST|L|R))!=(SEL|ST|L|R)){printf("FAIL soft reset hidden\n");bad++;} for(int i:u){k&=~b[i];keys(k,1);} keys(0,70); is(0,"soft reset"); n++;
    }while(std::next_permutation(u,u+4)); }while(std::next_permutation(o,o+4));
  keys(SEL);keys(SEL|A);keys(0,4); if(!t->touch){puts("FAIL touch on");bad++;} keys(SEL);keys(SEL|A);keys(0,4); if(t->touch){puts("FAIL touch off");bad++;}
  printf("%d reset orders, %d wrong\n",n,bad); return bad>0;}
