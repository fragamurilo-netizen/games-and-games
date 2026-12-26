"""Formas de todo o elenco e os modos que as medidas com nome nao alcancam.
Entrada: SCAN/pontos478.npz (marcos do MediaPipe por foto, chave `atleta|fonte`).
Saidas: SCAN/formas.npz e OBRA/modos_scan.npz, que o 4_molde.py acrescenta como
`scan_1` a `scan_12`. Rode com um molde ainda sem esses modos e refaca o molde."""
from scan_ajuste import *
Zp=np.load(SCAN+'/pontos478.npz'); sl=[str(s) for s in Zp['slugs']]; P=Zp['p'].astype(np.float64)
best={}
for s,p in zip(sl,P):
    k,f=s.split('|')[:2]; q,R=frontal(p); yaw=np.degrees(np.arctan2(R[0,2],R[2,2])); pit=np.degrees(np.arcsin(np.clip(R[1,2],-1,1)))
    larg=np.hypot(*(p[468,:2]-p[473,:2])); nota=abs(yaw)+.7*abs(pit)+(12 if f!='espn' else 0)+(8 if larg<45 else 0)
    if k not in best or nota<best[k][0]: best[k]=(nota,q[:,:2],yaw,pit,f,larg)
ks=sorted(best); T=np.stack([np.concatenate([best[k][1],C[478:]]) for k in ks]); print(len(ks),'yaw',np.percentile([abs(best[k][2]) for k in ks],[50,90]),'pit',np.percentile([abs(best[k][3]) for k in ks],[50,90]))
res=[];V=[];E0=[]
for t in T:
    v,f=medidas(t,[0]*4,0.); V.append(v); res.append((t-f)[:478]); E0.append(erro(t,f))
V=np.stack(V);res=np.stack(res);E0=np.array(E0)
print('erro medio',E0.mean(),np.percentile(E0,[50,90,99]),'|v|',np.percentile(np.abs(V),[50,90,99]))
bias=np.median(res,0); print('vies',np.abs(bias).max(), 'media elenco x molde',np.sqrt(((np.median(T,0)-C)[:478]**2).sum(1).mean()))
ok=E0<np.percentile(E0,92); w=PT[:478,None]
X=((res-0)*w)[ok].reshape(ok.sum(),-1); U,S,Vt=np.linalg.svd(X,full_matrices=False)
for n in (4,8,12,16,24,32):
    r=X-(X@Vt[:n].T)@Vt[:n]; print(n,round(float(np.sqrt(((r.reshape(-1,478,2)/w)**2).sum(2).mean(1)).mean()),2))
np.savez(SCAN+'/formas.npz',ks=ks,T=T,V=V,E0=E0,Vt=Vt[:32],S=S[:32],fonte=[best[k][4] for k in ks],yaw=[best[k][2] for k in ks],pit=[best[k][3] for k in ks],larg=[best[k][5] for k in ks])
# os 12 modos viram campos da malha inteira
F2=np.load(SCAN+'/formas.npz'); Vt=F2['Vt'][:12]; S=F2['S'][:12]
n=len(F2['ks'])
fs=[]
ext=np.arange(478,702)
src_i=np.array(sorted(set(malha.OVAL)|set([10,152,234,454])))
borda=np.array([k for k in range(702) if C[k,0]<2 or C[k,1]<2 or C[k,0]>1022 or C[k,1]>1022])
for k in range(12):
    d=(Vt[k].reshape(478,2)/PT[:478,None])*S[k]/np.sqrt(n)      # 1 desvio do elenco
    f=RBFInterpolator(np.concatenate([C[src_i],C[borda]]),np.concatenate([d[src_i],np.zeros((len(borda),2))]),kernel='thin_plate_spline',smoothing=20,degree=1)
    dd=np.zeros((702,2)); dd[:478]=d; dd[478:]=f(C[478:]); dd[borda]=0
    r=np.hypot((C[:,0]-513)/255,(C[:,1]-480)/330); dd[478:]*=(1-np.clip((r[478:]-1.15)/.75,0,1))[:,None]
    fs.append(dd)
fs=np.stack(fs); np.savez(W+'/modos_scan.npz',modos=fs,nomes=[f'scan_{k+1}' for k in range(12)]); print(np.abs(fs).max((1,2)).round(1))
