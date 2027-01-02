"""gera.py : monta o arquivo da camiseta (malhas de controle e de desenho). Saída: $PANO/camiseta_{nivel}.npz"""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, scipy.sparse as sp
from molde import *; from alisa import *
def uvs(g):
    """coordenadas do tecido aberto (m): tronco contínuo (frente em s=0, costas em s=C/2), t da costura do ombro para baixo"""
    V,Q,P,nm,c=g['V'],g['Q'],g['P'],g['nome'],g['cfg']; NF,NS,RT,RY,RS,NR,ds,ns=[c[k] for k in('NF','NS','RT','RY','RS','NR','ds','ns')]; C=NR*ds; s0=-NF/2*ds; TA=.262; U=np.zeros((len(Q),4,2)); i=0
    DY=(np.mean([V[nm[('t',RT,k)]][1]-V[nm[('t',0,k)]][1] for k in range(NR)]))/RT
    for r in range(RT):
        for cc in range(NR):
            ta=TA+(RT-r)*DY; tb=ta-DY; a,b=s0+cc*ds,s0+(cc+1)*ds; U[i]=[[a,ta],[b,ta],[b,tb],[a,tb]]; i+=1
    for lado in 'fb':
        pos=np.array([[V[nm[(lado,r,j)]] for j in range(NF+1)] for r in range(RY+1)]); dx=np.linalg.norm(np.diff(pos,axis=1),axis=2); S=np.zeros((RY+1,NF+1)); S[:,1:]=np.cumsum(dx,1); S-=S[:,[NF//2]]; S[0]=(np.arange(NF+1)-NF/2)*ds
        dy=np.linalg.norm(np.diff(pos,axis=0),axis=2); Tt=np.full((RY+1,NF+1),TA); Tt[1:]-=np.cumsum(dy,0)
        for r in range(RY):
            for j in range(NF):
                q=np.array([[S[r,j],Tt[r,j]],[S[r,j+1],Tt[r,j+1]],[S[r+1,j+1],Tt[r+1,j+1]],[S[r+1,j],Tt[r+1,j]]])
                if lado=='b': q=q[::-1].copy(); q[:,0]=C/2-q[:,0] # as costas seguem a volta
                U[i]=q; i+=1
    ng=(P=='g').sum(); qs=Q[i:i+ng]; L=np.concatenate([[0],np.cumsum(np.linalg.norm(V[qs[:,1]]-V[qs[:,0]],axis=1))])
    for k in range(ng): U[i]=[[L[k],0],[L[k+1],0],[L[k+1],.02],[L[k],.02]]; i+=1
    for s in range(2):
        n=NS+2*RY; io=NS+RY; cir=.46; ant=None; T0=np.zeros(n)
        loop=[None]*n
        for r in range(1,RS+1):
            for k in range(n):
                q=Q[i]; sg=s==0; qq=q if sg else q[::-1]; a,b=(k-io)/n*cir,(k+1-io)/n*cir
                l=np.linalg.norm(V[qq[3]]-V[qq[0]]),np.linalg.norm(V[qq[2]]-V[qq[1]])
                if r==1: t0,t1=0.,0.
                else: t0,t1=ant[k],ant[(k+1)%n]
                u=np.array([[a,t0],[b,t1],[b,t1+l[1]],[a,t0+l[0]]]); U[i]=u if sg else u[::-1]; loop[k]=t0+l[0]; i+=1
            ant=list(loop)
    assert i==len(Q); return U
def solta(g,niv):
    from afasta import afasta
    Q=g['Q']; S=sp.identity(len(g['V']),format='csr'); U=np.zeros((len(Q),4,2))
    for _ in range(min(niv,1)): S,Q,U,_u=passo(S,Q,U)
    S=sp.csr_matrix(limite(S,Q)); n=np.diff(S.indptr); K=n.max(); I=np.zeros((S.shape[0],K),int); W=np.zeros((S.shape[0],K))
    for i in range(S.shape[0]): a,b=S.indptr[i],S.indptr[i+1]; I[i,:b-a]=S.indices[a:b]; W[i,:b-a]=S.data[a:b]
    return afasta(g['V'],g['Q'],lambda V:(S@V,I,W))
CARTA={'t':0,'f':0,'b':0,'g':1,'e':2,'d':3}
def monta(cfg,niv,K=16):
    g=camiseta(**cfg); g['V']=solta(g,niv); U=uvs(g); n=len(g['V']); S=sp.identity(n,format='csr'); Q=g['Q']; pai=np.arange(len(Q)); P=g['P']
    for _ in range(niv): S,Q,U,up=passo(S,Q,U); pai=pai[up]
    S=limite(S,Q); carta=np.array([CARTA[p] for p in P])[pai]; C=g['cfg']['NR']*g['cfg']['ds']
    # cópias por carta e uv
    key={};idx=np.zeros_like(Q);vs=[]
    for f in range(len(Q)):
        for k in range(4):
            kk=(Q[f,k],carta[f],round(U[f,k,0],4),round(U[f,k,1],4))
            if kk not in key: key[kk]=len(vs); vs.append((Q[f,k],carta[f],U[f,k,0],U[f,k,1]))
            idx[f,k]=key[kk]
    vs=np.array(vs); vid=vs[:,0].astype(int); nr=len(vs)
    # derivadas em s e t por mínimos quadrados, usando os vizinhos da mesma carta (com a emenda da volta)
    viz=[{} for _ in range(nr)]; porv={}
    for i in range(nr): porv.setdefault((vid[i],int(vs[i,1])),[]).append(i)
    for f in range(len(Q)):
        for k in range(4):
            for m in (1,2,3): viz[idx[f,k]][Q[f,(k+m)%4]]=U[f,(k+m)%4]-U[f,k]
    for (v,ct),l in porv.items(): # costura da volta: mesmos pontos, s deslocado de uma volta
        for a in l:
            for b in l:
                if a!=b and abs(vs[a,3]-vs[b,3])<1e-3 and abs(abs(vs[a,2]-vs[b,2])-C)<2e-3 or (a!=b and ct>0 and abs(vs[a,3]-vs[b,3])<2e-2 and abs(vs[a,2]-vs[b,2])>.2):
                    for w,d in list(viz[b].items()): viz[a].setdefault(w,d)
    r,c,ws,wt=[],[],[],[]
    for i in range(nr):
        it=list(viz[i].items()); A=np.array([d for _,d in it]); w=1/np.maximum(np.hypot(*A.T),1e-5); G=np.linalg.pinv((A*w[:,None]))*w  # 2×k
        r+=[i]*(len(it)+1); c+=[vid[i]]+[k for k,_ in it]; ws+=[-G[0].sum()]+list(G[0]); wt+=[-G[1].sum()]+list(G[1])
    nS=S.shape[0]; Sv=S[vid]; Ss=sp.csr_matrix((ws,(r,c)),shape=(nr,nS))@S; St=sp.csr_matrix((wt,(r,c)),shape=(nr,nS))@S
    # influências: os K maiores pesos de posição; as derivadas usam os mesmos pontos
    I=np.zeros((nr,K),int);W=np.zeros((nr,K,3)); Sv,Ss,St=Sv.tocsr(),Ss.tocsr(),St.tocsr(); cheio=0
    todos=[]; soma={}
    for i in range(nr):
        d={}
        for m,X in enumerate((Sv,Ss,St)):
            for j,v in zip(X.indices[X.indptr[i]:X.indptr[i+1]],X.data[X.indptr[i]:X.indptr[i+1]]): d.setdefault(j,np.zeros(3))[m]=v
        todos.append(d); q=soma.setdefault(vid[i],{})
        for j,v in d.items(): q[j]=max(q.get(j,0),abs(v[0])+.012*(abs(v[1])+abs(v[2])))
    for i in range(nr): # cópias do mesmo ponto usam os mesmos pontos de controle: sem isso a costura abre
        d=todos[i]; q=soma[vid[i]]; ks=sorted(q,key=lambda j:(-q[j],j))[:K]; cheio=max(cheio,len(q)); w=np.array([d.get(j,np.zeros(3)) for j in ks]); w[:,0]/=w[:,0].sum()
        for m in(1,2): w[:,m]-=w[:,m].sum()*w[:,0]
        I[i,:len(ks)]=ks; W[i,:len(ks)]=w
    tri=np.concatenate([idx[:,[0,1,2]],idx[:,[0,2,3]]]); R=dict(ctrl=g['V'],cq=g['Q'],cp=g['P'],I=I,W=W,uv=vs[:,2:4],carta=vs[:,1].astype(int),tri=tri,quad=idx,C=C,nome=g['nome'],cfg=g['cfg']); R['cheio']=cheio; return R
def avalia(R,X):
    w=R['W']; p=(X[R['I']]*w[...,:1]).sum(1); a=(X[R['I']]*w[...,1:2]).sum(1); b=(X[R['I']]*w[...,2:3]).sum(1); n=np.cross(a,b); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9; return p,a,b,n
# Outras peças do mesmo molde. Roupão: até a coxa, aberto em V, cinto na cintura, manga larga até o punho da luva. Moletom: manga comprida, barra no quadril.
PECAS={'roupao':{'corte':dict(hem=-.34,ax=.142,az=.224,punho=.074,longa=.17,abre=.16,cinto=(.13,.13),decote=(.116,.385)),'celular':dict(RT=15,RS=8),'medio':dict(RT=18,RS=11)},
 'moletom':{'corte':dict(hem=-.10,ax=.138,az=.218,punho=.050,longa=.245),'celular':dict(RT=9,RS=9),'medio':dict(RT=11,RS=12)}}
NIV={'celular':(dict(NF=10,NS=4,RT=10,RY=5,RS=5,NN=6),1),'medio':(dict(NF=12,NS=4,RT=12,RY=6,RS=6,NN=6),2),**{f'{r}_{n}':(dict(**b,**PECAS[r][n],**PECAS[r]['corte']),s) for r in PECAS for n,b,s in (('celular',dict(NF=10,NS=4,RY=5,NN=6),1),('medio',dict(NF=12,NS=4,RY=6,NN=6),2))},'pc':(dict(NF=16,NS=6,RT=16,RY=8,RS=8,NN=8),2)}
if __name__=='__main__':
    import pickle,time
    for k in (sys.argv[1:] or NIV):
        t=time.time(); R=monta(*NIV[k]); p,a,b,n=avalia(R,R['ctrl']); la,lb=np.linalg.norm(a,axis=1),np.linalg.norm(b,axis=1)
        tn=np.cross(p[R['tri'][:,1]]-p[R['tri'][:,0]],p[R['tri'][:,2]]-p[R['tri'][:,0]]); tn/=np.linalg.norm(tn,axis=1,keepdims=True)+1e-12; mn=n[R['tri']].mean(1); dot=(tn*mn).sum(1)
        print(k,len(R['ctrl']),'controle',len(p),'desenho',len(R['tri']),'triângulos; máx influências',R['cheio'],'| ds %.2f±%.2f dt %.2f±%.2f'%(la.mean(),la.std(),lb.mean(),lb.std()),'| normal×triângulo',{c:(round(dot[R['carta'][R['tri'][:,0]]==c].mean(),2),round(dot[R['carta'][R['tri'][:,0]]==c].min(),2)) for c in range(4)},'%.1fs'%(time.time()-t))
        pickle.dump(R,open(D+f'camiseta_{k}.pkl','wb'))
