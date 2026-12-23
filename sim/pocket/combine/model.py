"""Reference model of nds_video's combined picture for a run of frames: BreezyDS2, Pokemon Black and White."""
import numpy as np
def rng(*s): return [v for a,b in s for v in range(a,b+1)]
# the command menu's buttons, each its edges and label: (columns, the 38 rows); side by side, 256 wide
CMD=[(rng((48,53),(96,159),(202,207)), rng((60,65),(76,99),(108,115))),      # FIGHT
     (rng((0,5),(24,55),(66,79)),      rng((130,141),(158,177),(186,191))),  # BAG
     (rng((92,99),(112,143),(156,167)),rng((146,157),(166,191))),            # RUN
     (rng((176,185),(190,255)),        rng((130,141),(158,177),(186,191)))]  # POKeMON
TILE=[]; _x=0
for _c,_ in CMD: TILE.append((_x,_x+len(_c)-1)); _x+=len(_c)
MOV=rng((32,74),(80,122))                                         # the moves' two rows (or targets, or a prompt's bars)
WIN=[(25,8),(145,8),(153,96),(145,184)]                           # the cursor's windows (row, x of 8): FIGHT BAG RUN POKeMON
def classify(t,b,hold,pc):
    s=lambda a,y,x:[int(v) for v in a[y,x]]
    red=lambda p:p[0]>=40 and p[1]<4 and 6<=p[2]<14
    light=lambda p:p[0]>=50 and p[1]>=50 and p[2]>=52
    dark=lambda p:max(p)<12
    white=lambda p:min(p)>=60
    mdark=lambda p:p[0]>>1==10 and p[1]>>1==9 and p[2]>>1==9
    dim=lambda p:all(v>>1==3 for v in p)
    black=lambda p:max(p)<4
    mag=lambda p:p[0]>=58 and p[1]<8 and 30<=p[2]<42
    m=s(t,188,128); mb=m[0]-m[1]>=12 and -2<=m[1]-m[2]<=2
    cmd=red(s(b,40,128)) and light(s(b,125,128)) and dark(s(b,170,40))
    mov=white(s(b,60,20)) and mdark(s(b,40,128)) and light(s(b,170,40))
    end=black(m) or white(m)
    pg=hold>0 and not end and mb and not cmd and not mov and not(dim(s(b,4,40)) and dim(s(b,4,128))) and not(black(s(b,100,128)) and black(s(b,150,128)))
    page=pg and pc==15
    c=[any(mag(s(b,y,x)) for x in range(x0,x0+8)) for y,x0 in WIN]
    mode=1 if cmd else 2 if mov else 3 if page else 0
    cur=3 if c[3] else 2 if c[2] else 1 if c[1] else 0
    return mode,(cmd and any(c)),cur,(120 if mode else 0 if end else max(hold-1,0)),(min(pc+1,15) if pg else 0)
def x8(a): return (a<<2|a>>4).astype(np.uint8)                   # 6 bits as the live path sends them
def x565(a):                                                      # the buffered path: RGB565
    r,g,b=a[...,0]>>1,a[...,1],a[...,2]>>1
    return np.stack([r<<3|r>>2,g<<2|g>>4,b<<3|b>>2],-1).astype(np.uint8)
def run(frames):
    """frames: 384x256x3 arrays, 8 bits. Yields (mode, 230x256x3)."""
    st=(0,False,0,0,0)
    for f in frames:
        f=f>>2; t,b=f[:192],f[192:]; last=st[0]; st=classify(t,b,st[3],st[4]); o=np.zeros((230,256,3),np.uint8)
        o[:192]=x8(b if last==3 else t)
        if last==2: o[144:]=x565(b[MOV])
        elif st[0]==1 and last!=3:
            x=0
            for c,r in CMD: o[192:,x:x+len(c)]=x565(b[np.ix_(r,c)]); x+=len(c)
            if st[1]:
                a,z=TILE[st[2]]; o[192:194,a:z+1]=o[228:,a:z+1]=o[192:,a:a+2]=o[192:,z-1:z+1]=255
        yield st[0],o
