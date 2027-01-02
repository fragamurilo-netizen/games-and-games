"""entra.py DADOS.bin NIVEL : quanto o pano entra no corpo, por região (mm; negativo = dentro da pele)"""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, pickle, json
from scipy.spatial import cKDTree
import os
D=os.environ.get('PANO','/tmp/pano').rstrip('/')+'/'
B=np.fromfile(D+'bones.i32','i4').reshape(-1,4); W=np.fromfile(D+'weights.f32','f4').reshape(-1,4); T=np.fromfile(D+'tris_body.i32','i4').reshape(-1,3)
def le(f):
    b=open(f,'rb').read(); nv,nc,nb,ns=np.frombuffer(b,'<i4',4); a=16
    def v(n):
        nonlocal a
        r=np.frombuffer(b,'<f4',n*3,a).reshape(-1,3); a+=n*12; return r
    P=v(nv); R=v(nc); S=[]
    for _ in range(ns): m=v(nb*4).reshape(nb,4,3); S.append((m,v(nc)))
    return P,R,S
def pele(P,m):
    q=np.zeros_like(P)
    for k in range(4): x=m[B[:,k]]; q+=W[:,k:k+1]*(x[:,0]*P[:,:1]+x[:,1]*P[:,1:2]+x[:,2]*P[:,2:3]+x[:,3])
    n=np.zeros_like(q); f=np.cross(q[T[:,1]]-q[T[:,0]],q[T[:,2]]-q[T[:,0]])
    for k in range(3): np.add.at(n,T[:,k],f)
    return q,n/(np.linalg.norm(n,axis=1,keepdims=True)+1e-9)
if __name__=='__main__':
    P,R0,S=le(sys.argv[1]); R=pickle.load(open(D+f'camiseta_{sys.argv[2]}.pkl','rb')); usa=np.unique(T)
    # sentido da face
    q,n=pele(P,S[0][0]); c=q[usa].mean(0); sg=np.sign(((q[usa]-c)*n[usa]).sum(1).mean())
    carta=R['carta']; 
    for s,(m,X) in enumerate(S):
        q,n=pele(P,m); n=n*sg; t=cKDTree(q[usa]); w=R['W']; d=(X[R['I']]*w[...,:1]).sum(1); dist,i=t.query(d,k=1); j=usa[i]; sd=((d-q[j])*n[j]).sum(1)/3.85*1000
        rest=(R0[R['I']]*w[...,:1]).sum(1); reg={'ombro':(carta==0)&(rest[:,1]>.44),'peito':(carta==0)&(rest[:,1]>.28)&(rest[:,1]<=.44),'barriga':(carta==0)&(rest[:,1]>.08)&(rest[:,1]<=.28),'quadril':(carta==0)&(rest[:,1]<=.08),'gola':carta==1,'manga':carta>=2}
        print(s,' '.join(f"{k} {100*(sd[v]<0).mean():.0f}% dentro, p1 {np.percentile(sd[v],1):.0f} p50 {np.median(sd[v]):.0f} |" for k,v in reg.items()))
