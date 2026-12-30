"""Pesos do ombro resolvidos contra a pele sem beliscão, já com a guarda erguida e o osso auxiliar corrigido."""
import sys, os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'.'))
from lugar import em, JOGO, REPO
from pesos import *
import scipy.sparse as sp, time
from concurrent.futures import ProcessPoolExecutor
ARQ=['ge_%s_%d.pos'%(k,i) for k in 'abcdegh' for i in (0,1)]
def escolhe(d,n=27):
    P=d['pose']; f=[]
    for s in (0,1):
        L=lado(s); Rp=orto(P[:,CHE]); y=P[:,L['ua']][:,:3,1]; y=y/np.linalg.norm(y,axis=1,keepdims=True); f.append(np.einsum('nji,nj->ni',Rp,y))
        x=np.einsum('nji,nj->ni',Rp,P[:,L['ua']][:,:3,3]-P[:,CHE][:,:3,3]); f.append(3*x)
    f=np.concatenate(f,1); c=list(range(31)); dist=np.linalg.norm(f[:,None]-f[None,c],axis=2).min(1)
    for _ in range(n): i=int(np.argmax(dist)); c.append(i); dist=np.minimum(dist,np.linalg.norm(f-f[i],axis=1))
    return c
def dados(a):
    d=carrega(ET+a); ps=escolhe(d); q,t,r=alvo(d,ps,d['B'],d['W']); return dict(p=d['p'][U],S=d['S'][ps],t=t,q=q,r=r,B=d['B'],W=d['W'],rest=d['rest'])
if __name__=='__main__':
    t0=time.time()
    with ProcessPoolExecutor(4) as ex: D=list(ex.map(dados,ARQ))
    print('dados %.0f s'%(time.time()-t0)); d0=D[0]; NB=d0['S'].shape[1]
    B=d0['B'][U]; W=d0['W'][U]
    # só o ombro
    r=np.zeros(N)
    for d in D:
        q=np.minimum(*[np.linalg.norm(d['p']-d['rest'][lado(s)['ua']][:3,3],axis=1) for s in (0,1)]); r=np.maximum(r,np.where(q<1.02,d['r'],0))
    idx=np.where(r>.002)[0]; print('ossos',NB,'vértices',len(idx))
    W0=np.zeros((N,NB))
    for c in range(4): np.add.at(W0,(np.arange(N),B[:,c]),W[:,c])
    perm=W0>.004
    for s in (0,1):
        L=lado(s); a=np.mean([np.linalg.norm(d['p']-d['rest'][L['ua']][:3,3],axis=1) for d in D],0)
        for k in (CHE,SPI,L['cl'],L['ua'],L['utw']): perm[a<1.05,k]=True
    G=np.zeros((len(idx),NB,NB)); C=np.zeros((len(idx),NB)); Y=np.zeros(len(idx)); T=0
    for d in D:
        ph=np.c_[d['p'][idx],np.ones(len(idx))]; X=np.einsum('tbij,nj->ntbi',d['S'][:,:,:3,:],ph); y=np.swapaxes(d['t'][:,idx],0,1); o=X.mean(2,keepdims=True)*0
        G+=np.einsum('ntbi,ntci->nbc',X,X); C+=np.einsum('ntbi,nti->nb',X,y); Y+=(y**2).sum((1,2)); T+=X.shape[1]
    G/=T; C/=T; Y/=T
    def simplex(v,mask):
        v=np.where(mask,v,-1e9); u=-np.sort(-v,1); cs=np.cumsum(u,1)-1; k=np.arange(1,v.shape[1]+1); ok=u-cs/k>0; rho=ok.sum(1); th=cs[np.arange(len(v)),rho-1]/rho; return np.maximum(v-th[:,None],0)*mask
    def resolve(prior,lam,mask,it=900):
        H=G+lam*np.eye(NB); c=C+lam*prior; L=np.linalg.norm(H,axis=(1,2)); w=simplex(prior,mask); z=w.copy(); t=1.
        for _ in range(it):
            g=np.einsum('nbc,nc->nb',H,z)-c; w2=simplex(z-g/L[:,None],mask); t2=(1+np.sqrt(1+4*t*t))/2; z=w2+(t-1)/t2*(w2-w); w=w2; t=t2
        return w
    def erro(w): return np.sqrt(np.maximum(np.einsum('nb,nbc,nc->n',w,G,w)-2*np.einsum('nb,nb->n',w,C)+Y,0))
    A=viz(F,N); deg=np.asarray(A.sum(1)).ravel(); LL=sp.diags(1/deg)@A
    def suaviza(M,k,f=.5):
        full=W0.copy(); full[idx]=M; rr=np.clip(r*3,0,1)[:,None]*f
        for _ in range(k): full+=(LL@full-full)*rr
        return full[idx]
    def corta(M,k=4):
        o=np.argsort(-M,1)[:,k:]; M=M.copy(); np.put_along_axis(M,o,0,1); return M/M.sum(1,keepdims=True)
    cm=25.5
    def rel(nome,w): e=erro(w)*cm; print('%-14s rms médio %.3f cm  p95 %.3f  p99 %.3f  máx %.2f'%(nome,e.mean(),np.percentile(e,95),np.percentile(e,99),e.max()))
    base=W0[idx]; rel('hoje',base); pm=perm[idx]
    w=resolve(base,2e-4,pm); rel('livre',w); w=suaviza(w,3); w4=corta(w); rel('4 pesos',w4)
    w5=resolve(w4,3e-4,w4>0,500); w5=corta(suaviza(w5,2)); rel('final',w5)
    np.savez(em('pesos_ombro.npz'),idx=idx,w=w5,U=U,NB=NB,r=r)
