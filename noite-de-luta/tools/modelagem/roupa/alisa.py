"""Subdivisão Catmull-Clark em matrizes: cada ponto do desenho vira uma soma de pontos da malha de controle."""
import numpy as np, scipy.sparse as sp
def arestas(Q):
    E={}; 
    for f,q in enumerate(Q):
        for k in range(4):
            a,b=int(q[k]),int(q[(k+1)%4]); E.setdefault((min(a,b),max(a,b)),[]).append(f)
    return E
def passo(S,Q,U):
    """S: refinado×controle; Q: quadros; U: uv por canto (nq,4,2)"""
    n=S.shape[0]; nq=len(Q); E=arestas(Q); ek={e:i for i,e in enumerate(E)}; ne=len(E)
    F=sp.csr_matrix((np.full(nq*4,.25),(np.repeat(np.arange(nq),4),Q.ravel())),shape=(nq,n))
    r,c,v=[],[],[]; borda=[[] for _ in range(n)]
    for (a,b),i in ek.items():
        fs=E[(a,b)]
        if len(fs)==1: r+=[i,i]; c+=[a,b]; v+=[.5,.5]; borda[a].append(b); borda[b].append(a)
        else: r+=[i,i]; c+=[a,b]; v+=[.25,.25]
    Ea=sp.csr_matrix((v,(r,c)),shape=(ne,n)); r,c,v=[],[],[]
    for (a,b),i in ek.items():
        if len(E[(a,b)])==2:
            for f in E[(a,b)]: r.append(i); c.append(f); v.append(.25)
    Ef=sp.csr_matrix((v,(r,c)),shape=(ne,nq)); EP=Ea+Ef@F
    viz=[set() for _ in range(n)]; fv=[[] for _ in range(n)]
    for a,b in ek: viz[a].add(b); viz[b].add(a)
    for f,q in enumerate(Q):
        for a in q: fv[a].append(f)
    r,c,v=[],[],[]; r2,c2,v2=[],[],[]
    for a in range(n):
        if borda[a]:
            if len(fv[a])==1: r.append(a); c.append(a); v.append(1.); continue
            r+=[a]*(1+len(borda[a])); c+=[a]+borda[a]; v+=[.75]+[.25/len(borda[a])]*len(borda[a])
        else:
            m=len(viz[a]); r.append(a); c.append(a); v.append((m-2)/m)
            for b in viz[a]: r.append(a); c.append(b); v.append(1/m/m)
            for f in fv[a]: r2.append(a); c2.append(f); v2.append(1/m/m)
    VP=sp.csr_matrix((v,(r,c)),shape=(n,n))+sp.csr_matrix((v2,(r2,c2)),shape=(n,nq))@F
    T=sp.vstack([VP,EP,F]).tocsr(); nQ=[];nU=[]
    for f,q in enumerate(Q):
        u=U[f]; m=[(u[k]+u[(k+1)%4])/2 for k in range(4)]; cen=u.mean(0); e=[n+ek[(min(q[k],q[(k+1)%4]),max(q[k],q[(k+1)%4]))] for k in range(4)]; cc=n+ne+f
        for k in range(4): nQ.append([q[k],e[k],cc,e[(k-1)%4]]); nU.append([u[k],m[k],cen,m[(k-1)%4]])
    return (T@S).tocsr(),np.array(nQ),np.array(nU),np.repeat(np.arange(nq),4)
def limite(S,Q):
    """projeta os pontos na superfície limite"""
    n=S.shape[0]; E=arestas(Q); viz=[[] for _ in range(n)]; bor=[[] for _ in range(n)]; op=[[] for _ in range(n)]
    for (a,b),f in E.items():
        viz[a].append(b); viz[b].append(a)
        if len(f)==1: bor[a].append(b); bor[b].append(a)
    for q in Q:
        for k in range(4): op[q[k]].append(q[(k+2)%4])
    r,c,v=[],[],[]
    for a in range(n):
        if bor[a]:
            r+=[a]*(1+len(bor[a])); c+=[a]+bor[a]; v+=[4/6]+[2/6/len(bor[a])]*len(bor[a])
        else:
            m=len(viz[a]); d=m*(m+5); r+=[a]*(1+2*m); c+=[a]+viz[a]+op[a]; v+=[m*m/d]+[4/d]*m+[1/d]*m
    return (sp.csr_matrix((v,(r,c)),shape=(n,n))@S).tocsr()
def reduz(S,K=16,soma1=True):
    S=S.tocsr(); n=S.shape[0]; I=np.zeros((n,K),int); W=np.zeros((n,K))
    for i in range(n):
        a,b=S.indptr[i],S.indptr[i+1]; d=S.data[a:b]; x=S.indices[a:b]; o=np.argsort(-abs(d))[:K]; w=d[o]; w=w/w.sum() if soma1 else w
        I[i,:len(o)]=x[o]; W[i,:len(o)]=w
    return I,W
