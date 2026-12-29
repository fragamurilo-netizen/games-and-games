"""Ruído 3D das nuvens (Perlin-Worley em ladrilho). Uso: python3 nuvens3d.py SAIDA
Grava fatias empilhadas em PNG: forma (96³, RG = forma, erosão) e o mapa de cobertura 2D."""
import numpy as np, sys
from scipy.spatial import cKDTree
from PIL import Image
out=sys.argv[1]; rng=np.random.default_rng(5)
def worley(N,m):
    g=np.stack(np.meshgrid(*[np.arange(m)]*3,indexing='ij'),-1).reshape(-1,3); p=(g+rng.random((m**3,3)))/m
    P=np.concatenate([p+[i,j,k] for i in(-1,0,1) for j in(-1,0,1) for k in(-1,0,1)]); P=P[((P>-.2)&(P<1.2)).all(1)] if m>5 else P
    q=np.stack(np.meshgrid(*[(np.arange(N)+.5)/N]*3,indexing='ij'),-1).reshape(-1,3).astype(np.float32)
    d,_=cKDTree(P).query(q,workers=4); return np.clip(1-d.reshape(N,N,N)*m/1.1,0,1).astype(np.float32)
def fbm(N,b,al,d=3,seed=0):
    r=np.random.default_rng(seed); f=np.fft.fftfreq(N)*N; k=np.sqrt(sum(x**2 for x in np.meshgrid(*[f]*d,indexing='ij')))
    a=np.where(k>=b,(np.maximum(k,1)/b)**-al,0)*np.exp(-(k/(N*.3))**2)
    z=np.fft.ifftn(a*np.exp(2j*np.pi*r.random(k.shape))).real; z/=z.std(); return z.astype(np.float32)
def remap(v,a,b,c,d): return c+(v-a)/(b-a)*(d-c)
N=96
p=np.clip(fbm(N,3,2.6,seed=1)*.17+.5,0,1)
w1,w2,w3=worley(N,5),worley(N,10),worley(N,20)
wf=w1*.625+w2*.25+w3*.125
forma=np.clip(remap(p,0,1,wf,1),0,1)            # couve-flor por fora, massa contínua por dentro
eros=np.clip(worley(N,12)*.6+worley(N,24)*.3+worley(N,40)*.1,0,1)
norm=lambda a:(np.clip((a-np.percentile(a,.5))/(np.percentile(a,99.5)-np.percentile(a,.5)),0,1)*255).astype(np.uint8)
F=norm(forma); E=norm(eros); Z=np.zeros_like(F)
im=np.stack([F,E,Z],-1).transpose(2,0,1,3).reshape(N*N,N,3)
Image.fromarray(im,'RGB').save(out+'/nuvem3d.png')
# cobertura: grupos grandes com vazios, alinhados pelo vento
M=512; a=fbm(M,3,1.5,2,11); b=fbm(M,9,1.7,2,12); c=fbm(M,2,2.2,2,13)
cov=norm(a*.7+b*.55); tipo=norm(c); cir=norm(fbm(M,4,1.9,2,14)+.6*fbm(M,18,1.4,2,15))
Image.fromarray(np.stack([cov,tipo,cir],-1),'RGB').save(out+'/cobertura.png')
print('ok',im.shape,forma.mean(),eros.mean())
