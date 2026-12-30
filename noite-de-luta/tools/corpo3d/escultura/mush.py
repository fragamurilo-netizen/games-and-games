"""Compara a pele por pesos (LBS) com o alvo sem beliscão (delta mush) nas poses despejadas do jogo."""
import numpy as np, sys, scipy.sparse as sp
from etapas import m, h
F=m.F; U=m.used; N=len(U)
def osso(path):
    b=open(path,'rb').read(); n,k=np.frombuffer(b[:8],'<i4'); o=8
    p=np.frombuffer(b[o:o+12*n],'<f4').reshape(-1,3).astype(float); o+=12*n
    M=np.frombuffer(b[o:o+48*k],'<f4').reshape(k,4,3).astype(float); o+=48*k
    B=np.frombuffer(b[o:o+16*n],'<i4').reshape(-1,4); o+=16*n; W=np.frombuffer(b[o:o+16*n],'<f4').reshape(-1,4).astype(float)
    return p,M,B,W
def lbs(p,M,B,W):
    out=np.zeros_like(p)
    for k in range(4):
        m_=M[B[:,k]]; out+=W[:,k:k+1]*(m_[:,0]*p[:,0:1]+m_[:,1]*p[:,1:2]+m_[:,2]*p[:,2:3]+m_[:,3])
    return out
def viz(F,N):
    i=np.r_[F[:,0],F[:,1],F[:,2]]; j=np.r_[F[:,1],F[:,2],F[:,0]]; A=sp.coo_matrix((np.ones(len(i)*2),(np.r_[i,j],np.r_[j,i])),(N,N)).tocsr(); A.data[:]=1
    return A
def frames(V,F):
    n=np.zeros_like(V); fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])
    for k in range(3): np.add.at(n,F[:,k],fn)
    n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-12
    return n
class Mush:
    def __init__(s,rest,it=24,w=None):
        s.A=viz(F,N); d=np.asarray(s.A.sum(1)).ravel(); s.L=sp.diags(1/d)@s.A; s.it=it; s.w=np.ones(N) if w is None else w
        s.first=np.array([s.A.indices[s.A.indptr[i]] for i in range(N)])
        # vizinho fixo para a tangente
        s.s0=s.smooth(rest); s.R0=s.basis(s.s0); s.d=np.einsum('nji,nj->ni',s.R0,rest-s.s0)
    def smooth(s,V):
        V=V.copy()
        for _ in range(s.it): V+=(s.L@V-V)*s.w[:,None]
        return V
    def basis(s,V):
        n=frames(V,F); t=V[s.first]-V; t-=n*(t*n).sum(1,keepdims=True); t/=np.linalg.norm(t,axis=1,keepdims=True)+1e-12
        return np.stack([t,np.cross(n,t),n],2)
    def pose(s,V):
        q=s.smooth(V); return q+np.einsum('nij,nj->ni',s.basis(q),s.d)
def grava(path,p,V):
    out=p.copy(); out[U]=V; open(path,'wb').write(np.array([len(p),0],'<i4').tobytes()+out.astype('<f4').tobytes())
if __name__=='__main__':
    for path in sys.argv[2:]:
        p,M,B,W=osso(path); q=lbs(p,M,B,W); mu=Mush(p[U],int(sys.argv[1])); dm=mu.pose(q[U]); e=np.linalg.norm(dm-q[U],axis=1)
        cm=178/7.05; print(path, 'desvio medio %.2f cm, p99 %.2f, max %.2f'%(e.mean()*cm,np.percentile(e,99)*cm,e.max()*cm))
        grava(path.replace('.osso','_dm.bin'),p,dm)
