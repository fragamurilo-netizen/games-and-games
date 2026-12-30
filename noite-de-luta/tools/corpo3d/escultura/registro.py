"""Veste o molde do jogo (HM08) na escultura CC0 do Blender Studio: pose por juntas, depois ajuste não rígido."""
from lugar import em, JOGO, REPO
import numpy as np, sys, time
from scipy import sparse
from scipy.sparse.linalg import splu
from scipy.optimize import least_squares
from scipy.spatial import cKDTree
import igl
from hm import HM
from juntas import Esc, load, game, FIN
from PIL import Image

def tris(z):
    li=z['li']; lt=z['lt']; off=np.concatenate([[0],np.cumsum(lt)[:-1]])
    a=off; t=[np.stack([li[a],li[a+1],li[a+2]],1)]; q=lt==4; t.append(np.stack([li[a[q]],li[a[q]+2],li[a[q]+3]],1)); return np.concatenate(t).astype(np.int64)

def vnormals(V,F):
    n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); o=np.zeros_like(V)
    for k in range(3): np.add.at(o,F[:,k],n)
    return o/np.maximum(np.linalg.norm(o,axis=1,keepdims=True),1e-12)

def frame(a,b,hint):
    y=(b-a)/np.linalg.norm(b-a); x=hint-y*(hint@y); x/=np.linalg.norm(x); return np.stack([x,y,np.cross(x,y)],1)

class Molde:
    def __init__(s,h):
        s.h=h; T=np.concatenate([h.tri['head'],h.tri['body']]); s.used=np.unique(h.rpos[T]); s.map=-np.ones(len(h.pos),int); s.map[s.used]=np.arange(len(s.used))
        s.F=s.map[h.rpos[T]]; s.F=s.F[:,[0,2,1]]  # volta ao sentido anti-horário
        s.V=h.pos[s.used].copy(); s.B=h.bones[s.used]; s.W=h.w[s.used].astype(float); s.W/=s.W.sum(1,keepdims=True)
        s.J={k:h.joints[i].copy() for k,i in h.jid.items()}
        # parte dominante
        nb=len(h.info['bones']); s.WM=np.zeros((len(s.V),nb)); np.add.at(s.WM,(np.repeat(np.arange(len(s.V)),4),s.B.ravel()),s.W.ravel())
        s.dom=s.WM.argmax(1); s.names=h.info['bones']
    def g(s,*n): return s.WM[:,[s.h.bid[x] for x in n]].sum(1)

def uvpoint(h,uv):
    """Ponto do molde sob uma coordenada da textura."""
    T=np.concatenate([h.tri['head'],h.tri['body']]); a,b,c=[h.uv[T[:,k]].astype(float) for k in range(3)]; p=np.array(uv,float)
    d=(b[:,0]-a[:,0])*(c[:,1]-a[:,1])-(c[:,0]-a[:,0])*(b[:,1]-a[:,1]); d[np.abs(d)<1e-14]=1e-14
    u=((p[0]-a[:,0])*(c[:,1]-a[:,1])-(c[:,0]-a[:,0])*(p[1]-a[:,1]))/d; v=((b[:,0]-a[:,0])*(p[1]-a[:,1])-(p[0]-a[:,0])*(b[:,1]-a[:,1]))/d
    i=np.where((u>=-1e-6)&(v>=-1e-6)&(u+v<=1+1e-6))[0][0]; P=h.pos[h.rpos[T[i]]]; return P[0]*(1-u[i]-v[i])+P[1]*u[i]+P[2]*v[i]

if __name__=='__main__':
    h=HM(); m=Molde(h); print('molde',m.V.shape,m.F.shape)
    im=np.array(Image.open(JOGO+'/assets/corpo3d/pele.png').convert('RGB')).astype(float)
    # mamilos e umbigo pela mancha da textura
    def dark(cx,cy,r=60):
        x0,y0=int(cx*2048),int(cy*2048); w=im[y0-r:y0+r,x0-r:x0+r]; k=np.maximum(0,(w[...,0]-w[...,2])-np.median(w[...,0]-w[...,2])-14)+np.maximum(0,np.median(w.sum(2))-w.sum(2)-90)*.3
        yy,xx=np.mgrid[y0-r:y0+r,x0-r:x0+r]; return (xx*k).sum()/k.sum()/2048,(yy*k).sum()/k.sum()/2048
    for n,c in dict(mamiloE=(.324,.300),mamiloD=(.437,.300),umbigo=(.380,.437)).items():
        u=dark(*c); print(n,np.round(u,4),uvpoint(h,u).round(3))
    V=m.V; mid=np.abs(V[:,2])<.02; print('linha do meio na frente'); q=V[mid&(V[:,1]<3)&(V[:,1]>-1.5)]; q=q[np.argsort(q[:,1])]; print(q[:60:3].round(2).tolist())
    for sx in ('male','female'):
        e=Esc(sx); v=e.v; q=v[(np.abs(v[:,2])<.02)&(v[:,1]<10.6)&(v[:,1]>7)]; q=q[np.argsort(q[:,1])]; print(sx,q[::3].round(2).tolist())
        t=v[sorted(e.reg[1])]; f=t[t[:,0]>.6]; 
        z1=load(sx,1); v1=game(z1['v']); n1=vnormals(v1,tris(z1))
        # mamilo: maior curvatura convexa no peito
        c=np.where((v1[:,1]>11)&(v1[:,1]<13)&(v1[:,0]>.6)&(np.abs(v1[:,2])>.6)&(np.abs(v1[:,2])<1.6))[0]
        T=tris(z1); L=igl.cotmatrix(v1,T); M=igl.massmatrix(v1,T,igl.MASSMATRIX_TYPE_VORONOI); H=np.einsum('ij,ij->i',-(L@v1),n1)/M.diagonal()
        for sg in (1,-1):
            k=c[v1[c,2]*sg>0]; b=k[np.argsort(-H[k])[:6]]; print(sx,'mamilo',sg,v1[b].mean(0).round(3),v1[b].std(0).round(3))
        c=np.where((v1[:,1]>9.3)&(v1[:,1]<11)&(v1[:,0]>.5)&(np.abs(v1[:,2])<.3))[0]; b=c[np.argsort(H[c])[:8]]; print(sx,'umbigo',v1[b].mean(0).round(3),v1[b].std(0).round(3))
