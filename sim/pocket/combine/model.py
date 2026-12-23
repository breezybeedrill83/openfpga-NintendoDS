"""Reference model of nds_video's combined picture for a run of frames."""
import numpy as np
def rng(*s): return [v for a,b in s for v in range(a,b+1)]
CMD=[(rng((22,27),(84,147),(230,235)), rng((34,43),(70,91),(121,126))),      # FIGHT
     (rng((0,11),(26,55),(66,79)),     rng((145,155),(163,176),(179,191))),  # BAG
     (rng((88,99),(114,143),(156,167)),rng((152,166),(170,184),(184,191))),  # RUN
     (rng((176,183),(190,243),(246,253)),rng((145,155),(163,176),(179,191)))]# POKeMON
CMDB=[(rng((22,27),(96,159),(230,235)),CMD[0][1])]+CMD[1:]                # FIGHT says BALL: no icon, the label in the middle
MOV=rng((25,32),(40,67),(72,78),(89,96),(104,131),(136,142))
ASK=[k+(127 if k>=37 else 110 if k>=24 else 91 if k>=19 else 74 if k>=18 else 57 if k>=5 else 39) for k in range(38)]  # two-button prompts
YN=[k+(102 if k>=36 else 91 if k>=23 else 83 if k>=22 else 80 if k>=19 else 73 if k>=17 else 62 if k>=4 else 54 if k>=3 else 51) for k in range(38)]
def classify(t,b,st):
    """st: mode, the chosen button (0 none, 1 FIGHT or the prompt's upper, 2 its lower), the rows of a full-width strip, then
    hold, look, mk, mk2, lone, gl, gc as in nds_combine.sv"""
    mode,_,_,hold,look,mk,mk2,lone,gl,gc=st; s=lambda a,y,x:[int(v) for v in a[y,x]]
    q=lambda p,*r: all(a<=v<=z for v,(a,z) in zip(p,r))          # Diamond and Pearl's shades
    red=lambda p:p[0]>=46 and p[1]<30 and p[2]<30 or q(p,(36,39),(20,23),(20,23))
    blue=lambda p:p[0]<16 and (p[2]>=38 and 23<=p[1]<50 or q(p,(8,11),(16,23),(20,31)))
    grey=lambda p:23<=p[0]<50 and abs(p[0]-p[1])<3 and abs(p[0]-p[2])<3
    R,ob,b1=red(s(b,60,128)),blue(s(b,130,40)),blue(s(b,166,128)); g0,g1=s(t,184,120),s(t,184,200)
    four=b1 and blue(s(b,166,40)) and blue(s(b,166,216)); ask=R and ob; fight=R and not ob and red(s(b,60,48))
    battle=ask or fight or four; mark=q(s(t,175,220),(60,63),(44,47),(48,51)); green=q(s(b,100,10),(4,7),(50,51),(28,31))
    yn=not battle and not hold and (mark or mk>1) and grey(s(b,85,20)) and grey(s(b,133,20))
    if green: look=all(q(p,(56,57),(58,59),(58,59)) for p in (g0,g1))
    over=max(g0)<4 and max(g1)<4; still=grey(g0) and grey(g1) and g1[0]>>1==gl
    bag=hold>0 and not green and not over and (still and gc==7 or mode==3 and min(g1)<59)
    mk2=mk>0 and (mk2 or mark and mk<16 and not hold); page=look or bag or mk2 and not green
    nx=(120 if battle or bag else 0 if over else max(hold-1,0),look,17 if mark else max(mk-1,0),mk2 and not(battle or yn or look or bag),lone+1 if fight and not b1 else 0,g1[0]>>1,min(gc+1,7) if still else 0)
    if ask: return (1,2 if red(s(b,113,9)) else int(red(s(b,42,9))),ASK)+nx
    if fight and b1: return (1,int(red(s(b,27,2))),CMDB if red(s(b,83,113)) else None)+nx
    if fight and lone>1: return (1,0,CMD[0][1])+nx               # the first battle: FIGHT alone
    if four: return (2 if s(b,50,124)[1]<32 else 3,0,None)+nx                          # moves, targets
    if yn: return (1,0,YN)+nx
    return (3 if page else 0,0,None)+nx
def x8(a): return (a<<2|a>>4).astype(np.uint8)                   # 6 bits as the live path sends them
def x565(a):                                                      # the buffered path: RGB565
    r,g,b=a[...,0]>>1,a[...,1],a[...,2]>>1
    return np.stack([r<<3|r>>2,g<<2|g>>4,b<<3|b>>2],-1).astype(np.uint8)
def run(frames):
    """frames: 384x256x3 arrays, 8 bits. Yields (mode, 230x256x3)."""
    st=(0,0,None,0,False,0,False,0,0,0)
    for f in frames:
        f=f>>2; t,b=f[:192],f[192:]; last=st[0]; st=classify(t,b,st); o=np.zeros((230,256,3),np.uint8)
        o[:192]=x8(b if last==3 else t)
        if last==2: o[144:]=x565(b[MOV])
        elif st[0]==1 and last!=3 and st[2] not in (None,CMDB):
            o[192:]=x565(b[st[2]]); n=st[1]
            if n: u,v=((19,37),(0,18))[n==1]; o[192+u:193+v,[0,1,254,255]]=255; o[[192+u,193+u,192+v]]=255
        elif st[0]==1 and last!=3:
            x=0
            for c,r in st[2] or CMD: o[192:,x:x+len(c)]=x565(b[np.ix_(r,c)]); x+=len(c)
            if st[1]: o[192:194,:76]=o[228:,:76]=o[192:,:2]=o[192:,74:76]=255
        yield st[0],o
