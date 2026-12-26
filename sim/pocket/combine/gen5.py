"""Reference model of nds_video's combined picture for a run of frames: Black and White; BW2 (run.sh bw2): Black 2, White 2."""
import numpy as np
def rng(*s): return [v for a,b in s for v in range(a,b+1)]
# the command menu's buttons, each its edges and label: (columns, the 38 rows); side by side, 256 wide
CMD=[(rng((48,53),(96,159),(202,207)), rng((60,65),(76,99),(108,115))),      # FIGHT
     (rng((0,5),(24,55),(66,79)),      rng((130,141),(158,177),(186,191))),  # BAG
     (rng((92,99),(112,143),(156,167)),rng((146,157),(166,191))),            # RUN
     (rng((176,185),(190,255)),        rng((130,141),(158,177),(186,191)))]  # POKeMON
TILE=[]; _x=0
for _c,_ in CMD: TILE.append((_x,_x+len(_c)-1)); _x+=len(_c)
CMD2=[(rng((84,171)),rng((77,114))),(rng((20,57),(68,79)),rng((145,154),(158,176),(181,189))),
      (rng((96,105),(112,143),(150,159)),rng((154,191))),(rng((178,185),(190,247)),rng((145,154),(158,176),(181,189)))]
MOV2=rng((34,76),(82,124))
WIN2=[(29,0),(149,0),(157,88),(149,176)]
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
def classify2(t,b,hold,pc,m,bw2=True,base=None,last=(0,False,0)):
    """Black 2, White 2: the battle's panels; for all four the menus outside battles, m=(look,sub,ok,was,fst,lt)."""
    P=lambda a,y,x:[int(v) for v in a[y,x]]
    near=lambda p,q:all(v>>1==w>>1 for v,w in zip(p,q))
    blk1=lambda p:max(p)<4
    wh=lambda p:min(p)>=60
    blu=lambda p:p[0]<16 and p[1]>>3==5 and p[2]>=56
    look,sub,ok,was,fst,lt=m
    if bw2:
        y=P(b,160,60); y=y[0]>=56 and y[1]>>3==6 and y[2]<16
        g=P(b,160,185); g=[v>>3 for v in g]==[3,6,1]
        cmd=y and g and blu(P(b,173,128)); mov=blu(P(b,160,185)) and near(P(b,126,128),(14,14,14)) and not y
        dims=near(P(b,4,40),(6,6,6)) and near(P(b,4,128),(6,6,6)); idle=dims and near(P(b,60,128),(14,4,4))
        c=[any(near(P(b,yy,x),(58,28,36)) for x in range(x0,x0+8)) for yy,x0 in WIN2]
    else: cmd,mov,idle,dims,c=base
    bb=blk1(P(b,100,128)) and blk1(P(b,150,128))
    blk=bb and blk1(P(b,188,255)) and blk1(P(t,188,128)) and blk1(P(t,176,20)) and blk1(P(t,184,200))
    bar=wh(P(t,176,20)) and wh(P(t,188,20)) and wh(P(t,184,200)) and near(P(t,182,128),(20,20,20))
    foot=near(P(b,172,255),(18,18,18)) and blk1(P(b,188,255))
    pg=hold>0 and not cmd and not mov and not dims and not bb
    page=pg and pc==15; keep=bw2 and last[0] in(1,2) and dims and not idle and not cmd and not mov and pc!=15
    if cmd or mov or idle: nl,ns=False,False; n=(nl,ns,ok,blk,fst,lt)
    elif bar: n=(True,False,ok,blk,fst,lt)
    elif blk: n=(look,True,False,True,look and not sub,0) if not was else (look,sub,ok,True,fst,lt)
    elif not sub: n=(look and not bb,sub,ok,False,fst,lt)
    elif foot: n=(True,sub,True,False,fst,lt)
    elif not ok and not fst: n=(look and lt!=15,lt!=15,ok,False,fst,(lt+1)&15)
    else: n=(look,sub,ok,False,fst,lt)
    mode=1 if cmd else 2 if mov else last[0] if keep else 3 if page or look else 0
    cur=3 if c[3] else 2 if c[2] else 1 if c[1] else 0
    sel=cmd and any(c)
    if keep: sel,cur=last[1:]
    return mode,sel,cur,(120 if cmd or mov or page or idle else 0 if blk else max(hold-1,0)),(min(pc+1,15) if pg or keep else 0),n
def x8(a): return (a<<2|a>>4).astype(np.uint8)                   # 6 bits as the live path sends them
def x565(a):                                                      # the buffered path: RGB565
    r,g,b=a[...,0]>>1,a[...,1],a[...,2]>>1
    return np.stack([r<<3|r>>2,g<<2|g>>4,b<<3|b>>2],-1).astype(np.uint8)
def run(frames,bw2=False):
    """frames: 384x256x3 arrays, 8 bits. Yields (mode, 230x256x3)."""
    st=(0,False,0,0,0); mn=(False,False,False,False,False,0)
    cm,mv=(CMD2,MOV2) if bw2 else (CMD,MOV)
    tl=[]; x=0
    for c,_ in cm: tl.append((x,x+len(c)-1)); x+=len(c)
    for f in frames:
        f=f>>2; t,b=f[:192],f[192:]; last=st[0]
        if bw2: *st,mn=classify2(t,b,st[3],st[4],mn,last=tuple(st[:3]))
        else:
            look=mn[0]; st=classify(t,b,st[3],st[4]); *_,mn=classify2(t,b,0,0,mn,False,(st[0]==1,st[0]==2,False,False,[0]*4))
            if look and st[0]==0: st=(3,)+tuple(st[1:])
        o=np.zeros((230,256,3),np.uint8)
        o[:192]=x8(b if last==3 else t)
        if last==2: o[144:]=x565(b[mv])
        elif st[0]==1 and last!=3:
            x=0
            for c,r in cm: o[192:,x:x+len(c)]=x565(b[np.ix_(r,c)]); x+=len(c)
            if st[1]:
                a,z=tl[st[2]]; o[192:194,a:z+1]=o[228:,a:z+1]=o[192:,a:a+2]=o[192:,z-1:z+1]=255
        yield st[0],o
