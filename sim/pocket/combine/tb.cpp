// Drives nds_video with recorded DS frames (256x384 PPMs, top screen over bottom) and writes what leaves for the
// APF scaler.  usage: tb GEN5 FLIP OUTDIR frame.ppm...   Prints each frame's DE lines and scaler slot.
#include "Vnds_video.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <string>
#include <deque>
typedef std::vector<unsigned char> V;
static V rd(const char*p){FILE*f=fopen(p,"rb");int w,h,m;if(!f||fscanf(f,"P6 %d %d %d",&w,&h,&m)!=3)exit(2);fgetc(f);V d(w*h*3);if(fread(d.data(),1,d.size(),f)!=d.size())exit(3);fclose(f);return d;}
int main(int c,char**v){
  auto*t=new Vnds_video;int g5=atoi(v[1]),flip=atoi(v[2]);std::string out=v[3];std::vector<unsigned>mem(1<<22);srand(1);
  std::vector<V>fr;for(int i=4;i<c;i++)fr.push_back(rd(v[i]));
  t->reset=1;t->swap=1;t->flip=flip;t->gen5=g5!=0;t->bw2=g5==2;t->icon=getenv("ICON")?atoi(getenv("ICON")):0;t->clk=0;long cyc=0;
  std::deque<unsigned>rq;int rwait=0,wwait=0;std::vector<unsigned>line;std::vector<std::vector<unsigned>>pic;int slot=-1,fidx=0;bool pde=false,pvs=false;
  int vc=255,hc=0;const V*cur=&fr[0];int fi=-1;
  auto flush=[&](){ if(fidx>0&&!pic.empty()){char p[300];snprintf(p,300,"%s/%04d.ppm",out.c_str(),fidx-1);FILE*f=fopen(p,"wb");int h=pic.size();fprintf(f,"P6\n256 %d\n255\n",h);int bad=0;for(auto&l:pic){if(l.size()!=256)bad++;for(int x=0;x<256;x++){unsigned q=x<(int)l.size()?l[x]:0xFF00FF;fputc(q>>16&255,f);fputc(q>>8&255,f);fputc(q&255,f);}}fclose(f);printf("frame %d lines %d badlen %d slot %d underruns %d\n",fidx-1,h,bad,slot,(int)t->underruns);}pic.clear();fidx++;};
  while(fi<(int)fr.size()){
    t->line_start=hc==0;t->vcount=vc;t->reset=cyc<20;
    if(hc==0&&vc==0){fi++;if(fi<(int)fr.size())cur=&fr[fi];}
    int px=hc-3100;t->px_valid=0;                       // both engines' line vc during its HBlank
    if(vc<192&&px>=0&&px<1024&&(px&1)==0){int e=px>>9,x=(px>>1)&255;const unsigned char*q=&(*cur)[((e?192:0)+vc)*256*3+x*3];t->px_valid=1;t->px_eng=e;t->px_line=vc;t->px_x=x;t->px_rgb=(q[2]>>2)<<12|(q[1]>>2)<<6|q[0]>>2;}
    if((cyc&3)==0)t->vid_t=!t->vid_t;
    t->w_ack=0;if(t->w_req){if(wwait==0)wwait=4+rand()%20;else if(--wwait==0){mem[t->w_addr&0x3FFFFF]=t->w_data;t->w_ack=1;}}
    t->r_ack=0;t->r_rvalid=0;
    if(!rq.empty()){if(rwait>0)rwait--;else{t->r_rvalid=1;t->r_rdata=rq.front();rq.pop_front();}}
    else if(t->r_req){if(rand()%6==0){t->r_ack=1;rwait=8+rand()%10;for(int i=0;i<4;i++)rq.push_back(mem[(t->r_addr+i)&0x3FFFFF]);}}
    t->clk=1;t->eval();t->clk=0;t->eval();
    if((cyc&3)==0){ // a clk_vid sample, midway between changes
      if(t->vs&&!pvs)flush();
      if(t->de)line.push_back(t->rgb);else if(pde){pic.push_back(line);line.clear();slot=t->rgb>>13;}
      pde=t->de;pvs=t->vs;}
    cyc++;if(++hc==4260){hc=0;if(++vc==263)vc=0;}
  }
  return 0;}
