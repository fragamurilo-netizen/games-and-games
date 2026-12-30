# Transforma o pano simulado em mapa de inclinação (pose em pé e quadril dobrado), altura e sombra.
# uso: dobras.py entrada.npz saida.npz [W H]
import sys, numpy as np, scipy.sparse as sp
from scipy.interpolate import LinearNDInterpolator
from scipy.ndimage import gaussian_filter
from PIL import Image
e=np.load(sys.argv[1]); s=np.load(sys.argv[2]); OUT=sys.argv[3]
F=e['F']; mat=e['mat']; N=len(mat); TOP,HEM=-.205,.945; W,H=1024,512
E=np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,3]],F[:,[3,0]]]); A=sp.coo_matrix((np.ones(len(E)*2),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),(N,N)).tocsr(); A.data[:]=1; D=sp.diags(1/np.asarray(A.sum(1)).ravel()); L=D@A
borda=(mat[:,1]<=TOP+1e-6)|(mat[:,1]>=HEM-1e-6)
# a barra e o cós só alisam ao longo da própria linha
B=A.copy().tocoo(); ok=(~borda[B.row])|(borda[B.row]&borda[B.col]); B=sp.coo_matrix((B.data[ok],(B.row[ok],B.col[ok])),(N,N)).tocsr(); L=sp.diags(1/np.asarray(B.sum(1)).ravel())@B
def alisa(P,n):
    for _ in range(n): P=.5*P+.5*(L@P)
    return P
T=np.concatenate([F[:,[0,1,2]],F[:,[0,2,3]]])
def normais(P):
    n=np.zeros_like(P); f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]])
    for k in range(3): np.add.at(n,T[:,k],f)
    return n/(np.linalg.norm(n,axis=1)[:,None]+1e-12)
esc=np.median(np.linalg.norm(s['A'][F[:,0]]-s['A'][F[:,1]],axis=1)); n_=int((float(sys.argv[4]) if len(sys.argv)>4 else .34)**2/(esc**2*.25)); print('lado médio',esc,'voltas',n_)
uu=np.mod((mat[:,0]+np.pi/2)/(2*np.pi),1.); vv=(mat[:,1]-TOP)/(HEM-TOP); lado=mat[:,2]
gx,gy=np.meshgrid((np.arange(W//2)+.5)/(W//2),(np.arange(H)+.5)/H)
def grade(val,sd):
    m=(lado==sd)|(lado==0); u=uu[m]; v=vv[m]; x=val[m]; pu=np.concatenate([u-1,u,u+1]); pv=np.concatenate([v]*3); px=np.concatenate([x]*3); k=(pu>-.12)&(pu<1.12)
    global fora
    out=LinearNDInterpolator(np.c_[pu[k]*2.2,pv[k]],px[k])(np.c_[gx.ravel()*2.2,gy.ravel()]); out=np.nan_to_num(out).reshape(H,W//2,-1); return out
TC=.245; m_=(lado==1)|(lado==0); ut=np.unique(mat[(mat[:,1]<TC-1e-9),1]); ufs=np.array([mat[(mat[:,1]==k)&m_,0].min() for k in ut]); ubs=np.array([mat[(mat[:,1]==k)&m_,0].max() for k in ut])
res={}
for nome in ('A','B'):
    P=alisa(s[nome].astype(float),2); Q=alisa(P,n_); nq=normais(Q); np_=normais(P)
    if (nq*(Q-Q.mean(0)))[:, [0]].mean()<0: nq=-nq; np_=-np_
    h=((P-Q)*nq).sum(1); h-=0
    par=[]
    for sd in (1,-1):
        gP=grade(P,sd); gQ=grade(Q,sd); gn=grade(np_,sd); gm=grade(nq,sd)
        gn/=np.linalg.norm(gn,axis=-1,keepdims=True)+1e-9; gm/=np.linalg.norm(gm,axis=-1,keepdims=True)+1e-9
        Qs=np.stack([gaussian_filter(gQ[...,k],1.5,mode=('nearest','wrap')) for k in range(3)],-1)
        Pu=(np.roll(Qs,-1,1)-np.roll(Qs,1,1))/2*(W/2); Pv=np.gradient(Qs,axis=0)*H
        X=np.cross(Pu,Pv); den=(gm*X).sum(-1,keepdims=True); den=np.where(np.abs(den)<1e-6,1e-6,den)
        gu=np.cross(Pv,gm)/den; gv=np.cross(gm,Pu)/den; mx=np.maximum(np.linalg.norm(gu,axis=-1),np.linalg.norm(gv,axis=-1))
        c=np.clip((gn*gm).sum(-1,keepdims=True),.25,1); d=gn/c-gm; d-=gm*(d*gm).sum(-1,keepdims=True)
        a=(d*Pu).sum(-1)*mx; b=(d*Pv).sum(-1)*mx
        # Fora do pano (miolo entre as pernas, acima do gancho) e na costura do meio o mapa fica neutro.
        tt=TOP+gy*(HEM-TOP); z=np.abs(grade(e['V'][:,2:3],sd)[...,0]); ang=gx*2*np.pi-np.pi/2
        uf=np.interp(tt,ut,ufs); ub=np.interp(tt,ut,ubs); dentro=np.where(tt<TC,(ang>uf)&(ang<ub),True)
        w=np.clip((z-.03)/.24,0,1); w=w*w*(3-2*w); w=np.where(tt<TC+.02,w*dentro,np.maximum(w,np.clip((tt-TC-.02)/.10,0,1)))
        hh_=grade(h[:,None],sd)[...,0]; base=gaussian_filter(np.where(w>0,hh_,0),12)/np.maximum(gaussian_filter((w>0).astype(float),12),.05)
        par.append((a*w,b*w,hh_*w))
    a=np.hstack([p[0] for p in par]); b=np.hstack([p[1] for p in par]); hh=np.hstack([p[2] for p in par]); res[nome]=(a,b,hh)
    print(nome,'inclinação p50/p90/p99',np.percentile(np.hypot(a,b),[50,90,99]).round(3),'altura dm',np.percentile(hh,[1,10,50,90,99]).round(3))
np.savez(OUT,**{k+c:v for k,x in res.items() for c,v in zip('abh',x)})
