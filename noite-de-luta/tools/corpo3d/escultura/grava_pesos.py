"""Leva os pesos resolvidos do ombro para o humano.bin, simétricos, na pele e no pano que a cobre."""
import sys, os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'.'))
from lugar import em, JOGO, REPO
import gzip, struct, json, numpy as np
from scipy.spatial import cKDTree
from hm import HM, P
h=HM(); Z=np.load(em('pesos_ombro.npz')); U=Z['U']; NB=int(Z['NB']); nb=len(h.info['bones'])
n=len(h.pos); W0=np.zeros((n,NB))
for c in range(4): np.add.at(W0,(np.arange(n),h.bones[:,c]),h.w[:,c])
W0/=W0.sum(1,keepdims=True)
W1=W0.copy(); ids=U[Z['idx']]
# as dobradiças (58 em diante) nascem no jogo a partir dos pesos: aqui devolve a parte delas aos dois ossos
w=Z['w'].copy(); extra=w[:,nb:].sum(); print('peso em dobradiça na região: %.3f'%extra)
ok=w[:,nb:].sum(1)<1e-6; ids=ids[ok]; w=w[ok]; W1[ids]=w; print('vértices',len(ids))
nome={k:i for i,k in enumerate(h.info['bones'])}; tro=np.arange(NB)
for k,i in nome.items():
    if k.endswith('_l'): j=nome[k[:-2]+'_r']; tro[i]=j; tro[j]=i
corpo=np.unique(h.rpos[h.tri['body']]); T=cKDTree(h.pos[corpo]); dd,jj=T.query(h.pos[corpo]*[1,1,-1]); print('espelho: maior distância %.4f'%dd.max())
par=np.arange(n); par[corpo]=corpo[jj]
S=W1.copy(); S[corpo]=(W1[corpo]+W1[par[corpo]][:,tro])/2; print('assimetria média %.4f'%np.abs(W1[ids]-S[ids]).sum(1).mean())
# nada muda fora da região
mex=np.zeros(n,bool); mex[ids]=True; mex[par[ids]]=True; S[~mex]=W0[~mex]
pano=np.unique(h.rpos[h.tri['cloth']]); d3,j3=T.query(h.pos[pano],k=4); k3=1/(d3+.01); k3/=k3.sum(1,keepdims=True)
delta=np.einsum('nk,nkb->nb',k3,(S-W0)[corpo[j3]]); S[pano]=np.maximum(W0[pano]+delta,0); muda=np.abs(delta).sum(1)>1e-3; print('pano que acompanha',muda.sum(),'distância média à pele %.3f'%d3[muda,0].mean())
S[pano[~muda]]=W0[pano[~muda]]
o=np.argsort(-S,1)[:,:4]; w4=np.take_along_axis(S,o,1); w4/=w4.sum(1,keepdims=True)
b4=h.bones.copy(); v4=h.w.copy(); tocar=np.where(mex)[0].tolist()+pano[muda].tolist(); b4[tocar]=o[tocar]; v4[tocar]=np.where(w4[tocar]<.004,0,w4[tocar]); b4[v4==0]=np.where(v4==0,0,b4)[v4==0]; v4/=v4.sum(1,keepdims=True)
raw=gzip.decompress(open(P,'rb').read()); m=struct.unpack('<I',raw[4:8])[0]; base=(8+m+3)&~3; out=bytearray(raw)
for k,x,t in (('bones',b4,'<i4'),('weights',v4,'<f4')):
    a,b=h.info['toc'][k]; by=x.astype(t).tobytes(); assert len(by)==b,(k,len(by),b); out[base+a:base+a+b]=by
alvo=sys.argv[1] if len(sys.argv)>1 else P
open(alvo,'wb').write(gzip.compress(bytes(out),9,mtime=0)); print('gravado',alvo,len(open(alvo,'rb').read()))
