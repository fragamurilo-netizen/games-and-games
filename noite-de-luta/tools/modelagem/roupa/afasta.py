"""afasta.py : tira o molde de dentro do corpo médio, sem deixar bico (empurra para fora da pele e alisa)"""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.spatial import cKDTree
from molde import corpo, D
T=np.fromfile(D+'tris_body.i32','i4').reshape(-1,3)
def pele(g=0):
    c,P,J=corpo(g); n=np.zeros_like(P); f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]])
    for k in range(3): np.add.at(n,T[:,k],f)
    n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9; u=np.unique(T); n*=np.sign(((P[u]-P[u].mean(0))*n[u]).sum(1).mean()); return P[u],n[u]
def dentro(X,S,N,t): # distância com sinal, pela média das 3 peles vizinhas
    d,i=t.query(X,k=3); w=1/np.maximum(d,1e-4); w/=w.sum(1,keepdims=True); p=(S[i]*w[...,None]).sum(1); n=(N[i]*w[...,None]).sum(1); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9; return ((X-p)*n).sum(1),n
def afasta(V,Q,avalia,folga=.010,voltas=40):
    """avalia(V) → pontos do desenho liso e, para cada um, os pontos de controle (índices e pesos)"""
    S,N=pele(0); t=cKDTree(S); V=V.copy(); viz=[set() for _ in V]
    for q in Q:
        for k in range(4): viz[q[k]]|={q[(k+1)%4],q[(k+3)%4]}
    for it in range(voltas):
        p,I,W=avalia(V); sd,n=dentro(p,S,N,t); falta=np.clip(folga*.7-sd,0,.03)*(sd>-.09); emp=np.zeros_like(V); peso=np.zeros(len(V))
        w=np.clip(W,0,None); np.add.at(emp,I,(w*falta[:,None])[...,None]*n[:,None]); np.add.at(peso,I,w*(falta[:,None]>0)); emp/=np.maximum(peso,1e-6)[:,None]
        sv,nv=dentro(V,S,N,t); emp2=np.clip(folga-sv,0,.03)[:,None]*nv; m=np.linalg.norm(emp2,axis=1)>np.linalg.norm(emp,axis=1); emp[m]=emp2[m]
        for _ in range(2): emp=np.array([.5*emp[i]+.5*emp[list(viz[i])].mean(0) for i in range(len(V))])
        V+=emp*1.2
        if it%10==9 or it==0: print('  volta',it,'dentro %.0f%% p1 %.0f mm'%(100*(sd<0).mean(),np.percentile(sd,1)*1000))
    return V
