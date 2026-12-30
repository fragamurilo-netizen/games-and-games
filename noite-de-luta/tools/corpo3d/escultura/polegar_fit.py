import sys, os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'.'))
from lugar import em, JOGO, REPO
import punho_fit as pf
from punho_fit import *
import trimesh
CLN=[[84,98,44],[88,98,46],[90,92,38],[94,90,38]]
V0,J0=posa(H,CLN); N0=vnormals(V0,F)
dd=np.isin(d,list(range(FING+3,FING+15)))|((d==HAND)&(N0[:,0]<-.2)&(V0[:,1]<9.5)&(V0[:,2]<1.2))
# superfície alvo adensada (dedos + palma)
f=F[dd[F].all(1)]; tm=trimesh.Trimesh(V0,f,process=False)
S,fi=trimesh.sample.sample_surface_even(tm,9000,seed=1); SN=np.cross(V0[f[fi,1]]-V0[f[fi,0]],V0[f[fi,2]]-V0[f[fi,0]]); SN/=np.linalg.norm(SN,axis=1,keepdims=True)
s=np.sign((SN*np.array([N0[f[i,0]] for i in fi])).sum(1)); SN*=s[:,None]
tree=cKDTree(S)
th1=np.where(d==FING+1)[0]; th2=np.where(d==FING+2)[0]
# eixo da dobra: a largura do polegar em repouso
Hi=np.linalg.inv(H['M'][FING+2]); loc=(np.c_[H['P'][th2],np.ones(len(th2))]@Hi.T)[:,:3]; loc-=loc.mean(0)
c=np.cov(loc[:,[0,2]].T); w,e=np.linalg.eigh(c); larg=np.array([e[0,1],0,e[1,1]]); print('largura no osso da ponta',larg,'razão',np.sqrt(w))
nat=[]
up=HAND
for q in range(3):
    L=np.linalg.inv(H['M'][up])@H['M'][FING+q]; B=L[:3,:3]/np.linalg.norm(L[:3,:3],axis=0); nat.append(B); up=FING+q
def monta(x):
    """x: direção dos três segmentos (ângulos) + giro do metacarpo"""
    v=[np.array([np.cos(x[2*q])*np.cos(x[2*q+1]),np.sin(x[2*q])*np.cos(x[2*q+1]),np.sin(x[2*q+1])]) for q in range(3)]
    return v,(x[6],0,0)
def ini(th): 
    o=[]
    for t in th:
        t=np.array(t,float)/np.linalg.norm(t); o+=[np.arctan2(t[1],t[0]),np.arcsin(t[2])]
    return np.array(o+[0.])
def eixos(v,g):
    par=np.eye(3); out=[]
    for q in range(3):
        t=arc(nat[q][:,1],par.T@v[q]); fist=t@nat[q]
        if g[q]: fist=fist@R.from_rotvec([0,np.radians(g[q]),0]).as_matrix()
        out.append(R.from_matrix(nat[q].T@fist).as_rotvec()); par=par@fist
    return out,par
def custo(x,full=False):
    v,g=monta(x); V,J=posa(H,CLN,v,g)
    e=0; info={}
    for k,(idx,wt) in enumerate(((th1,1.),(th2,1.))):
        dist,i=tree.query(V[idx]); s=np.einsum('ij,ij->i',V[idx]-S[i],SN[i]); pen=np.where((dist<1.8)&(s<0),-s,0)
        e+=wt*(np.clip(pen-.12,0,None)**2).sum()*.35
        info['pen%d'%k]=pen.max(); info['folga%d'%k]=np.where(s>0,dist,0)[s>0].min() if (s>0).any() else 0
        if k==1: gap=dist
    # a polpa encosta no indicador e no médio
    tip=J[0,3]; ip=J[0,2]; mcp=J[0,1]
    alvo_i=(J[1,1]*.35+J[1,2]*.65); alvo_m=(J[2,1]*.35+J[2,2]*.65)
    mid=(ip+tip)/2
    e+=.5*(tip[2]-(-.6))**2+.25*(ip[2]-2.6)**2+.9*(ip[1]-(J[1,2,1]+.15))**2+.9*(tip[1]-(J[2,2,1]-.1))**2
    g_=np.sort(gap)[:12].mean(); e+=3*max(0,g_-.10)**2
    rv,par=eixos(v,g); 
    # ponta dobra só no eixo da largura; o nó aceita um pouco de lado
    a=rv[2]; fora=a-larg*(a@larg); e+=2.5*(fora@fora); fl=abs(a@larg); e+=1.2*max(0,fl-1.35)**2
    b=rv[1]; fora=b-larg*(b@larg); e+=1.0*(fora@fora); e+=1.0*max(0,abs(b@larg)-1.0)**2
    c_=rv[0]; e+=.30*(c_@c_)+.0004*x[6]**2*.3
    if full: return e,info,v,g,np.degrees(rv),J[0],g_
    return e
if __name__=='__main__':
    best=None
    for th in (TH,[[-3.1,1.55,.5],[-3.0,2.3,-1.6],[.25,-.5,-3.0]],[[-2.6,2.4,1.2],[-2.5,2.5,-2.2],[.3,-.3,-3.0]]):
        x=ini(th); r=None
        for _ in range(3):
            r=minimize(custo,x if r is None else r.x,method='Powell',options=dict(maxiter=30,xtol=1e-3,ftol=1e-4))
        print(round(custo(x),3),'->',round(r.fun,3))
        if best is None or r.fun<best.fun: best=r
    e,info,v,g,rv,J,gp=custo(best.x,True)
    print(info,'folga polpa',gp); print('direções',[np.round(a,3).tolist() for a in v],'giro',round(g[0],1)); print('rotações',np.round(rv,0).tolist()); print(np.round(J,2).tolist())
    folha(em('punho2_'+name+'.png'),H0,[(CL,TH,(0,0,0)),(CLN,v,g)])
