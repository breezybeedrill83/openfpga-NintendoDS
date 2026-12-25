"""frames.py gen4|gen5 SEED N OUTDIR: made-up frames that walk nds_combine through its panels: noise, with the sampled
pixels set as each panel has them (now and then one of them wrong), each panel for a random number of frames."""
import sys,os,numpy as np
gen,seed,n,out=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),sys.argv[4]; R=np.random.default_rng(seed); os.makedirs(out,exist_ok=True)
T,B=0,192
RED,BLU,GRY,MID=(50,10,10),(5,30,45),(30,30,30),(35,35,35); W=(63,63,63); K=(0,0,0)
r2,b2=(38,20,20),(10,20,28)
def p4():
    r,b=[(RED,BLU),(r2,b2)][R.integers(2)]; c=lambda:[(20,20,20),r][R.integers(2)]
    return [
     {(B+60,128):r,(B+60,48):r,(B+130,40):K,(B+166,40):b,(B+166,128):b,(B+166,216):K,(B+27,2):c(),(B+83,113):c()},
     {(B+60,128):r,(B+60,48):r,(B+130,40):K,(B+166,128):K},
     {(B+60,128):r,(B+130,40):b,(B+42,9):c(),(B+113,9):c()},
     {(B+60,128):K,(B+166,40):b,(B+166,128):b,(B+166,216):b,(B+50,124):(5,10,5)},
     {(B+60,128):K,(B+166,40):b,(B+166,128):b,(B+166,216):b,(B+50,124):(5,50,5)},
     {(184,120):MID,(184,200):MID,(B+60,128):K,(B+100,10):K,(B+166,128):K,(B+130,40):K},
     {(184,200):W,(B+60,128):K,(B+166,128):K,(B+130,40):K},{(184,200):K,(B+60,128):K,(B+166,128):K,(B+130,40):K},
     {(184,120):(56,58,58),(184,200):(56,58,58),(B+100,10):(6,50,28),(B+60,128):K,(B+166,128):K,(B+130,40):K},
     {(175,220):(62,46,48),(B+60,128):K,(B+166,128):K,(B+100,10):K,(B+85,20):GRY,(B+133,20):[GRY,K][R.integers(2)],(B+130,40):K},{}]
def p5():
    m={(25,8):None,(145,8):None,(153,96):None,(145,184):None}; q=list(m)[R.integers(4)]; cur={(B+q[0],q[1]+int(R.integers(8))):(62,0,36)} if R.integers(4) else {}
    red=(188,128); dim={(B+4,40):(6,6,6),(B+4,128):(6,6,6)}
    return [{(B+40,128):(44,0,10),(B+125,128):(54,54,56),(B+170,40):(8,8,8),**cur},
     {(B+60,20):W,(B+40,128):(20,18,18),(B+170,40):(54,54,56)},
     {red:(37,19,18),(B+4,40):W,(B+40,128):W},{red:(37,19,18),(B+40,128):W,**dim},{red:K,(B+40,128):W},{red:W,(B+40,128):W},
     {red:(37,19,18),(B+100,128):K,(B+150,128):K,(B+40,128):W},{}]
i=0
while i<n:
    P=(p4 if gen=='gen4' else p5)(); s=P[R.integers(len(P))]; bad=R.integers(6)==0
    for _ in range(int(R.choice([1,2,3,5,9,20,30]))):
        if i>=n: break
        f=np.kron(R.integers(0,64,(48,32,3)),np.ones((8,8,1),int))^R.integers(0,4,(384,256,3)); L=list(s)
        for y,x in L: f[y,x]=s[(y,x)]
        if bad and L: f[L[0]]=(33,1,60)
        open(f'{out}/{i:05d}.ppm','wb').write(b'P6\n256 384\n255\n'+(f<<2).astype(np.uint8).tobytes()); i+=1
