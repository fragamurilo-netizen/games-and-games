"""Assa no mapa do atleta (HM08) as normais e os sulcos da escultura CC0 do Blender Studio."""
from lugar import em, JOGO, REPO
import numpy as np, sys, time
sys.argv=[sys.argv[0]]+sys.argv[1:]
SEX=sys.argv[1]; N=int(sys.argv[2]) if len(sys.argv)>2 else 2048
from hm import HM
from juntas import load, game
from registro import tris, vnormals, Molde
import trimesh
from trimesh.ray.ray_pyembree import RayMeshIntersector
import numba as nb
h=HM(); m=Molde(h); f=np.load(em('fit_%s.npz'%SEX)); X=f['X']; F=m.F; NX=vnormals(X,F)
T=np.concatenate([h.tri['head'],h.tri['body']])[:,[0,2,1]]; UV=h.uv.astype(float)[T]     # mesma ordem de m.F
assert (m.map[h.rpos[T]]==F).all()
z=load(SEX,3); SV=game(z['v']).astype(np.float64); SF=tris(z); SN=vnormals(SV,SF); print('escultura',SV.shape,SF.shape)
t0=time.time()
@nb.njit(cache=True)
def raster(uv,N,pad):
    own=-np.ones((N,N),np.int32); bar=np.zeros((N,N,2),np.float32); best=np.full((N,N),-9.,np.float32)
    for i in range(len(uv)):
        a=uv[i]*N; d=(a[1,0]-a[0,0])*(a[2,1]-a[0,1])-(a[2,0]-a[0,0])*(a[1,1]-a[0,1])
        if abs(d)<1e-9: continue
        x0=max(0,int(np.floor(a[:,0].min()-pad))); x1=min(N-1,int(np.ceil(a[:,0].max()+pad))); y0=max(0,int(np.floor(a[:,1].min()-pad))); y1=min(N-1,int(np.ceil(a[:,1].max()+pad)))
        for y in range(y0,y1+1):
            for x in range(x0,x1+1):
                px=x+.5; py=y+.5
                u=((px-a[0,0])*(a[2,1]-a[0,1])-(a[2,0]-a[0,0])*(py-a[0,1]))/d; v=((a[1,0]-a[0,0])*(py-a[0,1])-(px-a[0,0])*(a[1,1]-a[0,1]))/d
                w=1-u-v; q=min(u,v,w)
                if q>-.15 and q>best[y,x]:
                    best[y,x]=q; own[y,x]=i; bar[y,x,0]=u; bar[y,x,1]=v
    return own,bar,best
own,bar,best=raster(UV,N,1.5)
ok=own>=0; inside=best>=-1e-4; print('texels',ok.sum(),'dentro',inside.sum(),round(time.time()-t0,1))
i=own[ok]; b=np.concatenate([1-bar[ok].sum(1,keepdims=True),bar[ok]],1).astype(np.float64)
P=np.einsum('ij,ijk->ik',b,X[F[i]]); Nn=np.einsum('ij,ijk->ik',b,NX[F[i]]); Nn/=np.linalg.norm(Nn,axis=1,keepdims=True)
# superfície curva entre os vértices (Phong): evita facetas na projeção
pr=np.zeros_like(P)
for k in range(3):
    vk=X[F[i,k]]; nk=NX[F[i,k]]; pr+=b[:,k:k+1]*(P-np.einsum('ij,ij->i',P-vk,nk)[:,None]*nk)
P=P*.4+pr*.6
tm=trimesh.Trimesh(SV,SF,process=False); ray=RayMeshIntersector(tm,scale_to_box=False)
def cast(o,d):
    loc,ri,ti=None,None,None
    ti=np.empty(len(o),np.int64)
    for s in range(0,len(o),400000): ti[s:s+400000]=ray.intersects_first(o[s:s+400000],d[s:s+400000])
    return ti
def plane(o,d,ti):
    a=SV[SF[ti,0]]; n=np.cross(SV[SF[ti,1]]-a,SV[SF[ti,2]]-a); den=np.einsum('ij,ij->i',n,d); den[np.abs(den)<1e-15]=1e-15
    return np.einsum('ij,ij->i',n,a-o)/den, n
R=.30
res_t=np.full(len(P),np.inf); res_i=-np.ones(len(P),np.int64)
o=P+Nn*R; ti=cast(o,-Nn); g=ti>=0; t,n=plane(o[g],-Nn[g],ti[g]); front=np.einsum('ij,ij->i',n,Nn[g])>0; dist=t-R
idx=np.where(g)[0]; good=front&(np.abs(dist)<R); res_t[idx[good]]=dist[good]; res_i[idx[good]]=ti[g][good]
# de dentro para fora, para dobras onde o raio de fora bate antes em outra parte
o=P-Nn*R*.5; ti=cast(o,Nn); g=ti>=0; t,n=plane(o[g],Nn[g],ti[g]); front=np.einsum('ij,ij->i',n,Nn[g])>0; dist=t-R*.5
idx=np.where(g)[0]; good=front&(np.abs(dist)<np.abs(res_t[idx])); res_t[idx[good]]=-dist[good]; res_i[idx[good]]=ti[g][good]
hit=res_i>=0; print('projetados %.4f'%hit.mean(), 'dist média %.4f'%np.abs(res_t[hit]).mean(),round(time.time()-t0,1))
C=P-Nn*np.where(hit,res_t,0)[:,None]
def bary(ti,q):
    a,b_,c=SV[SF[ti,0]],SV[SF[ti,1]],SV[SF[ti,2]]; v0,v1,v2=b_-a,c-a,q-a
    d00=np.einsum('ij,ij->i',v0,v0);d01=np.einsum('ij,ij->i',v0,v1);d11=np.einsum('ij,ij->i',v1,v1);d20=np.einsum('ij,ij->i',v2,v0);d21=np.einsum('ij,ij->i',v2,v1)
    den=d00*d11-d01*d01; v=(d11*d20-d01*d21)/den; w=(d00*d21-d01*d20)/den; return np.stack([1-v-w,v,w],1)
H=Nn.copy(); bb=np.clip(bary(res_i[hit],C[hit]),0,1); bb/=bb.sum(1,keepdims=True)
H[hit]=np.einsum('ij,ijk->ik',bb,SN[SF[res_i[hit]]]); H/=np.linalg.norm(H,axis=1,keepdims=True)
disp=np.zeros(len(P)); disp[hit]=np.einsum('ij,ij->i',C[hit]-P[hit],Nn[hit])
# inclinação no quadro que o shader monta: grad(u), grad(v) sobre a face, escala pelo maior
A,Bv,Cv=X[F[i,0]],X[F[i,1]],X[F[i,2]]; e1,e2=Bv-A,Cv-A; du1=UV[i,1]-UV[i,0]; du2=UV[i,2]-UV[i,0]
fn=np.cross(e1,e2); a2=np.linalg.norm(fn,axis=1); fnn=fn/a2[:,None]
gu=(np.cross(fnn,e1)*(du2[:,0:1])-np.cross(fnn,e2)*(du1[:,0:1]))/a2[:,None]
gv=(np.cross(fnn,e1)*(du2[:,1:2])-np.cross(fnn,e2)*(du1[:,1:2]))/a2[:,None]
# confere: grad.e1 = du1
chk=np.abs(np.einsum('ij,ij->i',gu,e1)-du1[:,0]).max(); print('grad ok',chk)
sc=1/np.maximum(np.maximum(np.linalg.norm(gu,axis=1),np.linalg.norm(gv,axis=1)),1e-9); Tn=gu*sc[:,None]; Bn=gv*sc[:,None]
Tn-=Nn*np.einsum('ij,ij->i',Tn,Nn)[:,None]; Bn-=Nn*np.einsum('ij,ij->i',Bn,Nn)[:,None]
hn=np.einsum('ij,ij->i',H,Nn); hn=np.maximum(hn,.25); s=H/hn[:,None]-Nn; s-=Nn*np.einsum('ij,ij->i',s,Nn)[:,None]
g11=np.einsum('ij,ij->i',Tn,Tn);g12=np.einsum('ij,ij->i',Tn,Bn);g22=np.einsum('ij,ij->i',Bn,Bn);b1=np.einsum('ij,ij->i',Tn,s);b2=np.einsum('ij,ij->i',Bn,s)
det=np.maximum(g11*g22-g12*g12,1e-4); sx=(g22*b1-g12*b2)/det; sy=(g11*b2-g12*b1)/det
# Oclusão curta na escultura: sulco entre músculos, sem a sombra do braço ou da virilha
rng=np.random.default_rng(5); K=48; dirs=rng.normal(size=(K,3)); dirs/=np.linalg.norm(dirs,axis=1,keepdims=True)
sub=np.unique(SF[res_i[hit]].ravel()); O=SV[sub]+SN[sub]*.012; occ=np.zeros(len(sub)); tot=np.zeros(len(sub)); RNG=.55
for d in dirs:
    c=SN[sub]@d; q=c>.08; D=np.repeat(d[None],q.sum(),0); ti=cast(O[q],D); g=ti>=0; t=np.full(q.sum(),9.); tt,_=plane(O[q][g],D[g],ti[g]); t[g]=tt
    occ[q]+=c[q]*np.clip(1-t/RNG,0,1)**.7; tot[q]+=c[q]
aov=np.ones(len(SV)); aov[sub]=1-occ/np.maximum(tot,1e-6); print('oclusão',aov[sub].mean(),np.percentile(aov[sub],[1,5,25,50]).round(3),round(time.time()-t0,1))
ao=np.ones(len(P)); ao[hit]=np.einsum('ij,ij->i',bb,aov[SF[res_i[hit]]])
w=np.einsum('ij,ij->i',b,f['data'][F[i]])*hit
out=np.zeros((N,N,6),np.float32); out[...,2]=1
q=np.stack([sx*w,sy*w,1-(1-ao)*w,disp*w,w,inside[ok]],1).astype(np.float32); out[ok]=q
np.savez(em('mapa_%s.npz'%SEX),m=out,own=own,ok=ok,inside=inside); print('inclinação p50 p95 p99',np.percentile(np.hypot(sx,sy)[w>.9],[50,95,99]).round(3),'altura',np.percentile(disp[w>.9],[1,50,99]).round(4),round(time.time()-t0,1))
