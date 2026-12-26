"""check.py FRAMES OUT LOG gen4|gen5|bw2"""
import sys,os,glob,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); B2=sys.argv[4]=='bw2'; model=__import__('gen5' if B2 else sys.argv[4])
def rd(p):                                                        # P6, its header on one line or several
    d=open(p,'rb').read(); t=d.split(maxsplit=4); w,h=int(t[1]),int(t[2]); return np.frombuffer(d[len(d)-w*h*3:],np.uint8).reshape(h,w,3)
ICON=int(os.environ.get('ICON','0')); ART='00011111111111111111111000 01122222222222222222222330 12222222222222222222222223 12223333333333333333332223 12223222222222222222232223 12223333333333333333332223 12222222222222222222222223 12244444444444444444444223 12245555555555555555554223 12245222255555555555554223 12245222255555555555554223 03345555555555555555554330 01245555555555555555554230 01244444444444444444444230 01222222222222222222222230 03333333333333333333333330'.split(); PAL=[None, ['000000', 'B0B0C8', '80809A', '4C4C62', 'F0F0E8', 'C8C8D0'], ['000000', 'F07088', 'C01838', '700820', 'F0F0E8', 'C8C8D0'], ['000000', '78A8F8', '2050D0', '102878', 'F0F0E8', 'C8C8D0'], ['000000', '60E0A0', '109058', '085030', 'F0F0E8', 'C8C8D0'], ['000000', 'FFA070', 'E84818', '902808', 'F0F0E8', 'C8C8D0'], ['000000', 'C8F078', '70C030', '407018', 'F0F0E8', 'C8C8D0']]
src=sorted(glob.glob(sys.argv[1]+'/*.ppm')); out=sorted(glob.glob(sys.argv[2]+'/*.ppm')); bad=0; n=[0]*4; seq=[]
for i,(m,o) in enumerate(model.run([rd(p) for p in src],*([True] if B2 else []))):
    if i>=len(out): break
    n[m]+=1; seq.append(m); r=rd(out[i])
    if r.shape!=(232,256,3) or r[0].any() or r[-1].any(): print(src[i],'shape or lead/pad lines',r.shape); bad+=1; continue
    if ICON:                                                      # the cartridge, on top of everything
        for y,l in enumerate(ART):
            for x,c in enumerate(l): o[212+y,2+x]=tuple(bytes.fromhex(PAL[ICON][int(c)]))
    d=(r[1:-1]!=o).any(2)
    if d.any(): bad+=1; y,x=np.where(d); print(src[i],'mode',m,'wrong',d.sum(),'rows',y.min(),y.max(),'cols',x.min(),x.max())
if 'SEQ' in os.environ: import itertools; print(' '.join(f"{'TCMP'[k]}{len(list(g))}" for k,g in itertools.groupby(seq)))
log=open(sys.argv[3]).read().split('\n')[:-1]; print(log[-1]); print('frames',sum(n),'top/commands/moves/page',n,'wrong',bad); sys.exit(bad>0)
