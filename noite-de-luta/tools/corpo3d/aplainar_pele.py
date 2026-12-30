#!/usr/bin/env python3
"""Tira do detalhe da pele as manchas largas de luz e cor que vieram da foto (faixa clara e esverdeada ao lado
da coluna). Mede a mancha em cima do corpo, não no mapa aberto: assim ela não muda na emenda das ilhas.

    python3 tools/corpo3d/aplainar_pele.py ENTRADA.png assets/corpo3d/pele.png
Roda depois de assar_pele.py, uma vez só. Precisa de numpy, scipy e Pillow, e lê data/corpo3d/humano.bin.
"""
import gzip, json, os, struct, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree


class HM:
    """O pedaço de humano.bin que esta conta usa: posições, mapa de vértices, UV e triângulos do corpo."""

    def __init__(self):
        raw = gzip.decompress(open(os.path.join(os.path.dirname(__file__), '../../data/corpo3d/humano.bin'), 'rb').read())
        n = struct.unpack('<I', raw[4:8])[0]
        info, blob = json.loads(raw[8:8 + n]), raw[(8 + n + 3) & ~3:]

        def read(k, t, c):
            a, b = info['toc'][k]
            x = np.frombuffer(blob[a:a + b], t)
            return x.reshape(-1, c) if c else x
        self.pos = read('pos', '<f4', 3).astype(float)
        self.rpos = read('rpos', '<i4', 0)
        self.uv = read('uv', '<f4', 2)
        self.tri = {'body': read('tri_body', '<i4', 3)}


src,dst=sys.argv[1:3]; h=HM(); a=np.asarray(Image.open(src).convert('RGB')).astype(np.float32)/255*2
N=a.shape[0]; P=h.pos[h.rpos]; uv=h.uv; tri=h.tri['body']
q=nd.uniform_filter(a,(7,7,1)); vid=np.unique(tri)
px=np.clip((uv[:,0]*N).astype(int),0,N-1); py=np.clip((uv[:,1]*N).astype(int),0,N-1); C=q[py,px]
pid=h.rpos[vid]; n=len(h.pos); S=np.zeros((n,3)); K=np.zeros(n); np.add.at(S,pid,C[vid]); np.add.at(K,pid,1); use=np.where(K>0)[0]; S=S[use]/K[use,None]; X=h.pos[use]
# área de cada vértice, para a média não pender para onde a malha é densa
t=h.rpos[tri]; ar=np.linalg.norm(np.cross(h.pos[t[:,1]]-h.pos[t[:,0]],h.pos[t[:,2]]-h.pos[t[:,0]]),axis=1)/2; A=np.zeros(n); [np.add.at(A,t[:,k],ar/3) for k in range(3)]; A=A[use]
T=cKDTree(X); L=np.zeros_like(S); sig=.42
for i,js in enumerate(T.query_ball_point(X,sig*2.6)):
    js=np.array(js); w=np.exp(-((X[js]-X[i])**2).sum(1)/(2*sig*sig))*A[js]; L[i]=(S[js]*w[:,None]).sum(0)/w.sum()
lum=L@np.array([.3,.55,.15]); print('mancha larga: brilho %.3f a %.3f | verde/vermelho %.3f a %.3f'%(np.percentile(lum,1),np.percentile(lum,99),np.percentile(L[:,1]/L[:,0],1),np.percentile(L[:,1]/L[:,0],99)))
m=lambda x,e0,e1: (lambda t:t*t*(3-2*t))(np.clip((x-e0)/(e1-e0),0,1))
corpo=(1-m(X[:,1],5.7,6.3))*m(X[:,1],-7.3,-6.7)*(1-m(np.abs(X[:,2]),4.1,4.6))
alvo=np.median(lum[corpo>.9]); F=1/L*(alvo/1.0); F=1+(F-1)*corpo[:,None]; print('alvo',alvo.round(3))
full=np.ones((n,3)); full[use]=F; G=full[h.rpos]
# abre o fator no mapa
M=np.zeros((N,N,3),np.float32); ok=np.zeros((N,N),bool); U=uv[tri]*N
for f in range(len(tri)):
    p=U[f]; x0,y0=np.floor(p.min(0)).astype(int); x1,y1=np.ceil(p.max(0)).astype(int); x0=max(x0,0); y0=max(y0,0); x1=min(x1,N-1); y1=min(y1,N-1)
    if x1<x0 or y1<y0: continue
    gx,gy=np.meshgrid(np.arange(x0,x1+1)+.5,np.arange(y0,y1+1)+.5); d=(p[1,1]-p[2,1])*(p[0,0]-p[2,0])+(p[2,0]-p[1,0])*(p[0,1]-p[2,1])
    if abs(d)<1e-9: continue
    u=((p[1,1]-p[2,1])*(gx-p[2,0])+(p[2,0]-p[1,0])*(gy-p[2,1]))/d; v=((p[2,1]-p[0,1])*(gx-p[2,0])+(p[0,0]-p[2,0])*(gy-p[2,1]))/d; w=1-u-v; k=(u>-.02)&(v>-.02)&(w>-.02)
    if not k.any(): continue
    g=G[tri[f]]; M[y0:y1+1,x0:x1+1][k]=(u[...,None]*g[0]+v[...,None]*g[1]+w[...,None]*g[2])[k]; ok[y0:y1+1,x0:x1+1][k]=True
ind=nd.distance_transform_edt(~ok,return_distances=False,return_indices=True); M=M[ind[0],ind[1]]
# longe das ilhas do corpo (cabeça e o resto) nada muda
longe=nd.distance_transform_edt(~ok); M=1+(M-1)*np.clip(1-(longe-10)/14,0,1)[...,None]
o=np.clip(a*M/2,0,1); Image.fromarray((o*255+.5).astype(np.uint8)).save(dst,optimize=True); print('gravado',dst)
