"""check.py FRAMES OUT LOG gen4|gen5"""
import sys,os,glob,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); model=__import__(sys.argv[4])
def rd(p):                                                        # P6, its header on one line or several
    d=open(p,'rb').read(); t=d.split(maxsplit=4); w,h=int(t[1]),int(t[2]); return np.frombuffer(d[len(d)-w*h*3:],np.uint8).reshape(h,w,3)
src=sorted(glob.glob(sys.argv[1]+'/*.ppm')); out=sorted(glob.glob(sys.argv[2]+'/*.ppm')); bad=0; n=[0]*4
for i,(m,o) in enumerate(model.run([rd(p) for p in src])):
    if i>=len(out): break
    n[m]+=1; r=rd(out[i])
    if r.shape!=(232,256,3) or r[0].any() or r[-1].any(): print(src[i],'shape or lead/pad lines',r.shape); bad+=1; continue
    d=(r[1:-1]!=o).any(2)
    if d.any(): bad+=1; y,x=np.where(d); print(src[i],'mode',m,'wrong',d.sum(),'rows',y.min(),y.max(),'cols',x.min(),x.max())
log=open(sys.argv[3]).read().split('\n')[:-1]; print(log[-1]); print('frames',sum(n),'top/commands/moves/page',n,'wrong',bad); sys.exit(bad>0)
