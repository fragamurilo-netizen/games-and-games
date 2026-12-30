"""Ajusta os pesos do ombro e do quadril ao alvo sem beliscão (delta mush), com ossos de meio giro."""
from lugar import em, JOGO, REPO
import numpy as np, sys, os
from etapas import m, h
import mush
from mush import Mush, viz
ET=em('')
F=m.F; U=m.used; N=len(U)
PEL,CHE,HEA,WAI,SPI,NEC=0,1,2,13,14,15
def lado(s): return dict(ua=3+5*s,fa=4+5*s,th=5+5*s,sh=6+5*s,cl=16+s,utw=56+s)
def carrega(path):
    b=open(path,'rb').read(); n,k=np.frombuffer(b[:8],'<i4'); o=8
    p=np.frombuffer(b[o:o+12*n],'<f4').reshape(-1,3).astype(float); o+=12*n
    R=np.frombuffer(b[o:o+48*k],'<f4').reshape(k,4,3).astype(float); o+=48*k
    B=np.frombuffer(b[o:o+16*n],'<i4').reshape(-1,4); o+=16*n; W=np.frombuffer(b[o:o+16*n],'<f4').reshape(-1,4).astype(float); o+=16*n
    P=np.frombuffer(b[o:],'<f4').reshape(-1,k,4,3).astype(float)
    def M4(A): M=np.zeros(A.shape[:-2]+(4,4)); M[...,:3,:4]=np.swapaxes(A,-1,-2); M[...,3,3]=1; return M
    R4=M4(R); P4=M4(P); inv=np.linalg.inv(R4); S=P4@inv
    return dict(p=p,rest=R4,B=B,W=W,pose=P4,S=S,nb=k)
def quat(R):
    # matriz -> quaternion (w,x,y,z), em lote
    m00,m11,m22=R[...,0,0],R[...,1,1],R[...,2,2]
    q=np.stack([1+m00+m11+m22,1+m00-m11-m22,1-m00+m11-m22,1-m00-m11+m22],-1); i=np.argmax(q,-1)
    out=np.zeros(R.shape[:-2]+(4,)); a=R
    c=[np.stack([q[...,0],a[...,2,1]-a[...,1,2],a[...,0,2]-a[...,2,0],a[...,1,0]-a[...,0,1]],-1),
       np.stack([a[...,2,1]-a[...,1,2],q[...,1],a[...,0,1]+a[...,1,0],a[...,0,2]+a[...,2,0]],-1),
       np.stack([a[...,0,2]-a[...,2,0],a[...,0,1]+a[...,1,0],q[...,2],a[...,1,2]+a[...,2,1]],-1),
       np.stack([a[...,1,0]-a[...,0,1],a[...,0,2]+a[...,2,0],a[...,1,2]+a[...,2,1],q[...,3]],-1)]
    for k in range(4): out[i==k]=c[k][i==k]
    return out/np.linalg.norm(out,axis=-1,keepdims=True)
def mat(q):
    w,x,y,z=np.moveaxis(q,-1,0); return np.stack([np.stack([1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y)],-1),np.stack([2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x)],-1),np.stack([2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)],-1)],-2)
def orto(R):
    R=R[...,:3,:3]/np.linalg.norm(R[...,:3,:3],axis=-2,keepdims=True); return R
def slerp1(q,f):
    q=np.where(q[...,:1]<0,-q,q); a=np.arccos(np.clip(q[...,0],-1,1)); s=np.sin(a); k=np.where(s>1e-6,np.sin(a*f)/np.maximum(s,1e-9),f)
    return np.concatenate([np.cos(a*f)[...,None],q[...,1:]*k[...,None]],-1)
FR=(1/3,2/3)
def ajudantes(d):
    """Matrizes de pele dos ossos extras: ombro e quadril, 1/3 e 2/3 do giro. Ordem: ombro e/d x fr, quadril e/d x fr."""
    out=[]; S=d['S']; Rest=d['rest']; P=d['pose']
    for tipo in ('ombro','quadril'):
        for f in FR:
            for s in (0,1):
                L=lado(s); pai=CHE if tipo=='ombro' else PEL; filho=L['utw'] if tipo=='ombro' else L['th']; piv=L['ua'] if tipo=='ombro' else L['th']
                Rp=orto(P[:,pai])@np.swapaxes(orto(Rest[pai]),-1,-2); Rf=orto(P[:,filho])@np.swapaxes(orto(Rest[filho]),-1,-2)
                D=np.swapaxes(Rp,-1,-2)@Rf; R=Rp@mat(slerp1(quat(D),f)); x0=Rest[piv][:3,3]; x=P[:,piv][:,:3,3]
                M=np.zeros((len(R),4,4)); M[:,3,3]=1; M[:,:3,:3]=R; M[:,:3,3]=x-np.einsum('nij,j->ni',R,x0); out.append(M)
    return np.stack(out,1)
def lbs(p,S,B,W):
    ph=np.c_[p,np.ones(len(p))]; q=np.zeros((len(S),len(p),3))
    for c in range(B.shape[1]):
        q+=W[:,c][None,:,None]*np.einsum('tnij,nj->tni',S[:,B[:,c],:3,:],ph)
    return q
def regiao(d):
    p=d['p'][U]; r=np.zeros(N)
    for s in (0,1):
        L=lado(s)
        for piv,a,b in ((d['rest'][L['ua']][:3,3],.62,.98),(d['rest'][L['th']][:3,3],.55,.92)):
            q=np.linalg.norm(p-piv,axis=1); r=np.maximum(r,np.clip((b-q)/(b-a),0,1))
    # cabeça e pescoço ficam de fora
    ny=d['rest'][CHE][1,3]; r*=np.clip((ny+.10-p[:,1])/.18,0,1); return r*r*(3-2*r)
def alvo(d,poses,B,W,it=22):
    r=regiao(d); mu=Mush(d['p'][U],it,w=r); q=lbs(d['p'][U],d['S'][poses],B[U],W[U]); t=np.stack([mu.pose(x) for x in q]); return q,q+(t-q)*(r[None,:,None]>0),r
if __name__=='__main__':
    from foto import shot
    from PIL import Image
    from concurrent.futures import ProcessPoolExecutor
