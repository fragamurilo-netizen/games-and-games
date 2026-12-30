import sys, os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'.'))
from lugar import em, JOGO, REPO
from punho import *
from scipy.spatial import cKDTree
from scipy.optimize import minimize
from registro import vnormals
name=sys.argv[1] if len(sys.argv)>1 else 'maoh'
H0=maos(em('%s.maos'%name)); reg=np.where(regiao(H0))[0]
used=np.zeros(len(H0['P']),bool); used[m.used]=1; reg=reg[used[reg]]
back=-np.ones(len(H0['P']),int); back[m.used]=np.arange(len(m.used)); inv=-np.ones(len(H0['P']),int); inv[reg]=np.arange(len(reg))
F0=m.used[m.F]; F=inv[F0[(inv[F0]>=0).all(1)]]
H=dict(H0,P=H0['P'][reg],B=H0['B'][reg],W=H0['W'][reg]); d=dono(H)
def prof(V,N,a,b):
    """profundidade de cada ponto de a dentro da pele b (positivo = entrou) e folga"""
    t=cKDTree(V[b]); dist,i=t.query(V[a],k=1); q=b[i]; s=np.einsum('ij,ij->i',V[a]-V[q],N[q]); near=dist<1.6
    return np.where(near,-s,-dist),dist
V_,J_=posa(H); N_=vnormals(V_,F); palma=np.where((d==HAND)&(N_[:,0]<-.35)&(V_[:,1]<9.6))[0]
def dedos():
    cl=[]
    for f in range(1,5):
        mine=np.where((d==FING+f*3+2)|(d==FING+f*3+1))[0]; best=None
        for mcp in (80,84,88):
            for pip in range(92,116,4):
                for dip in range(40,84,6):
                    c=[list(x) for x in CL]; c[f-1]=[mcp+[0,2,4,6][f-1],pip,dip]
                    V,J=posa(H,c); N=vnormals(V,F); p,_=prof(V,N,mine,palma)
                    w=np.where(d==FING+f*3+2)[0]; pp,_=prof(V,N,w,palma)
                    e=(p.max()-.10)**2*6+np.clip(p,0,None).mean()*3+((mcp-84)/60)**2+((pip-104)/60)**2+((dip-62)/60)**2
                    if best is None or e<best[0]: best=(e,c[f-1],p.max())
        cl.append(best[1]); print(f,best,flush=True)
    return cl
if __name__=='__main__':
    print(dedos())
