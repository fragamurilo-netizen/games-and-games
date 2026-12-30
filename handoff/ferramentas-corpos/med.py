import json,base64,sys,glob,os,numpy as np
from scipy.spatial import cKDTree
from multiprocessing import Pool
def f(s,t=np.float32): return np.frombuffer(base64.b64decode(s),dtype=t)
def part(b):
    # indices from human_3d.gd
    if b in(3,8): return 'braço'
    P={0:'quadril',1:'peito',2:'cabeça'}
    return NOME.get(b,'?%d'%b)
NOME={0:'bacia',1:'peito',2:'cabeça',13:'barriga',14:'barriga',15:'pescoço',16:'ombro',17:'ombro'}
for a,n in[((3,8),'braço'),((4,9),'antebraço'),((5,10),'coxa'),((6,11),'canela'),((7,12),'pé'),((18,19),'antebraço'),((20,21),'mão'),((22,23),'pé'),((56,57),'braço'),((58,59),'braço'),((60,61),'coxa'),((62,63),'antebraço')]:
    for k in a: NOME[k]=n
for k in range(24,54): NOME[k]='mão'
for k in(54,55): NOME[k]='cabeça'
import trimesh
from trimesh.ray.ray_pyembree import RayMeshIntersector
DIR=np.array([[.31,.92,.24],[-.71,.35,-.61],[.55,-.42,.72],[-.2,-.9,-.3],[.9,.1,-.4],[-.8,-.3,.5]]); DIR/=np.linalg.norm(DIR,axis=1,keepdims=True)
def wind(p,v,t):
    # a face mais proxima na direcao do raio esta de costas = dentro (maioria de 3 raios)
    m=trimesh.Trimesh(v,t,process=False); r=RayMeshIntersector(m,scale_to_box=False); vote=np.zeros(len(p))
    for d in DIR:
        f=r.intersects_first(p,np.tile(d,(len(p),1))); ok=f>=0
        tri=v[t[f[ok]]]; n=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]); x=np.zeros(len(p)); x[ok]=np.sign(n@d); vote+=SG*x
    return np.where(vote>4.5,1.,0.)
SG=-1. # Godot: horario visto de fora
def load(m):
    V=[];N=[];B=[];W=[];I=[];c=0
    for k in('corpo','cabeca'):
        p=m[k]; I.append(f(p['i'],np.int32).reshape(-1,3)+c); c+=len(f(p['v']))//3; V.append(f(p['v']).reshape(-1,3));N.append(f(p['n']).reshape(-1,3));B.append(f(p['b'],np.int32).reshape(-1,4));W.append(f(p['w']).reshape(-1,4))
    V,N,B,W=map(np.concatenate,(V,N,B,W)); W=W/np.maximum(W.sum(1,keepdims=True),1e-6)
    return V,N,B,W,np.array([part(int(b)) for b in B[np.arange(len(B)),W.argmax(1)]]),np.concatenate(I)
def skin(m,o):
    V,N,B,W,P,_=m; T=f(o).reshape(-1,4,3); 
    M=T[:,:3].transpose(0,2,1); t=T[:,3]
    v=np.zeros_like(V);n=np.zeros_like(N)
    for k in range(4):
        v+=W[:,k:k+1]*(np.einsum('nij,nj->ni',M[B[:,k]],V)+t[B[:,k]]); n+=W[:,k:k+1]*np.einsum('nij,nj->ni',M[B[:,k]],N)
    return v,n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-6)
def depth(va,vb,nb,tb,ib):
    d,j=tb.query(va,k=4,distance_upper_bound=1.2)
    ok=np.isfinite(d).all(1); out=np.zeros(len(va)); jj=np.zeros(len(va),int)
    i=np.where(ok)[0]; 
    if len(i)==0:return out,jj
    s=np.einsum('nkj,nkj->nk',va[i][:,None]-vb[j[i]],nb[j[i]])
    c=np.where((s[:,0]<0)&(d[i,0]>.05))[0]
    ins=np.zeros(len(i),bool)
    if len(c): ins[c]=np.abs(wind(va[i[c]].astype(np.float64),vb.astype(np.float64),ib))>.5
    out[i[ins]]=d[i[ins],0]; jj[i]=j[i,0]
    return out,jj
def run(path):
    d=json.load(open(path)); 
    if not d['malha']: return []
    ms=[load(m) for m in d['malha']]; u=np.mean(d['u']); rows=[]
    for q in d['quadros']:
        sk=[skin(ms[i],q['ossos'][i]) for i in(0,1)]
        tr=[cKDTree(s[0]) for s in sk]; best={}
        for a in(0,1):
            b=1-a; dp,j=depth(sk[a][0],sk[b][0],sk[b][1],tr[b],ms[b][5])
            for i in np.where(dp>0.08*u)[0]:
                key=(('T' if a==q['topo'] else 'B')+' '+ms[a][4][i], ('T' if b==q['topo'] else 'B')+' '+ms[b][4][j[i]])
                key=tuple(sorted(key)); best[key]=max(best.get(key,0),dp[i]/u*21.5)
        rows.append((q['t'],q['k'],q['e'],q['m'],best))
    return d['nome'],rows
if __name__=='__main__':
    ps=sorted(glob.glob(sys.argv[1])); det='-v' in sys.argv
    with Pool(4) as pool:
        for nome,rows in filter(None,pool.imap(run,ps)):
            tot={}
            for t,k,e,m,b in rows:
                for kk,v in b.items():
                    if v>tot.get(kk,(0,))[0]: tot[kk]=(v,t)
                if det: print('   %.2f %s:%s %.1f'%(t,k,e,m),' | '.join('%s×%s %.0f'%(*kk,v) for kk,v in sorted(b.items(),key=lambda x:-x[1])[:6] if v>2.5))
            print('%-32s pior %.1f média %.1f  '%(nome,max([v[0] for v in tot.values()],default=0),np.mean([max(b.values(),default=0) for *_,b in rows])),' | '.join('%s×%s %.0f@%.1f'%(*kk,*v) for kk,v in sorted(tot.items(),key=lambda x:-x[1][0])[:7] if v[0]>3))
