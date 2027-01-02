"""razao.py PASTA : compara retrato desenhado e foto no molde; grava razao.npz"""
import sys; sys.path.insert(0,'/root/work/r2d'); from banco import *
from multiprocessing import Pool
import os
G=160; d=sys.argv[1]; C=canon/1024*G; PT=json.load(open('/root/work/pontos.json'))
T=tri[(tri<468).all(1)]
# mapa do molde
idx=np.full((G,G),-1,'i4'); bar=np.zeros((G,G,3),'f4')
yy,xx=np.mgrid[:G,:G]+.5
for n,t in enumerate(T):
    a,b,c=C[t]; den=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
    if abs(den)<1e-6: continue
    u=((xx-a[0])*(c[1]-a[1])-(c[0]-a[0])*(yy-a[1]))/den; v=((b[0]-a[0])*(yy-a[1])-(xx-a[0])*(b[1]-a[1]))/den
    m=(u>=-1e-4)&(v>=-1e-4)&(u+v<=1.0001); idx[m]=n; bar[m]=np.stack([1-u-v,u,v],-1)[m]
ok=idx>=0
def abre(im,p):
    q=p[T[np.maximum(idx,0)]]; xy=(q*bar[...,None]).sum(2).astype('f4'); return cv2.remap(im,xy[...,0]-.5,xy[...,1]-.5,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
CAP={k:v['cap'] for k,v in json.load(open('/root/work/r2d/casa.json')).items()}
BRB={k:v['beard'] for k,v in json.load(open('/root/work/r2d/casa.json')).items()}
def um(k):
    ph=cv2.imread('/root/work/std/%s.png'%k,-1); r=cv2.imread('/root/work/r2d/%s/%s.png'%(d,k),-1)
    if r is None or ph is None: return None
    p=np.array(PT[k]['p'],'f4')[:,:2]; m=np.fromfile('/root/work/r2d/%s/%s.pts'%(d,k),'<f4').reshape(-1,2)/1024
    m=np.c_[.5+(m[:,0]-.5)*.893,.019+m[:,1]*.893]*r.shape[1]
    # a foto tem mais resolução que o retrato: mesma régua
    s=r.shape[1]*1.; 
    C2=canon/1024*G; A=np.linalg.lstsq(np.c_[p[:468],np.ones(468)],C2[:468],rcond=None)[0].T.astype('f4'); B=np.linalg.lstsq(np.c_[m[:468],np.ones(468)],C2[:468],rcond=None)[0].T.astype('f4')
    sg=cv2.resize(np.load('/root/work/seg/'+k+'.npz')['m'][1],(512,512)); wa=lambda a,M: cv2.warpAffine(a,M,(G,G),flags=cv2.INTER_AREA)
    hf=wa(ph[...,:3],A); hs=wa(sg,A); hr=wa(r,B); cap=CAP.get(k,-1); cor=np.zeros(6)
    if cap>=0:
        z=(cv2.resize(full(P[cap]['cabelo'],G)[...,3],(G,G))>215)&(hs>200)&(hr[...,3]>240)
        if z.sum()>60: cor=np.r_[hf[z][:,::-1].mean(0),hr[z][:,2::-1].mean(0)]
    livre=np.ones((G,G),'f4'); hm=abre(sg,p).astype('f4')/255
    livre-=hm
    if cap>=0: livre=np.minimum(livre,1-cv2.resize(full(P[cap]['cabelo'],G)[...,3],(G,G))/255.)
    livre=np.where(np.mgrid[:G,:G][0]<.42*G,cv2.erode((livre>.85).astype('f4'),np.ones((5,5),'u1')),1)
    bc=np.zeros(6); be=BRB.get(k,-1)
    if be>=0:
        z=(full(P[be]['barba'],G)[...,3]>170)&ok; z&=np.mgrid[:G,:G][0]>.60*G
        if z.sum()>60: u=abre(ph[...,:3],p)[z]; v=abre(r[...,:3],m)[z]; g=u.sum(1); e=g<np.percentile(g,60); bc=np.r_[u[e][:,::-1].mean(0),v[e][:,::-1].mean(0)]
    return k,abre(cv2.GaussianBlur(ph[...,:3],(0,0),.8),p)[...,::-1],abre(r[...,:3],m)[...,::-1],cor,livre,bc
if __name__=='__main__':
    K=sorted(x[:-4] for x in os.listdir('/root/work/r2d/'+d) if x.endswith('.png'))
    with Pool(4) as p: R=[x for x in p.map(um,K,chunksize=8) if x]
    np.savez('/root/work/r2d/%s_molde.npz'%d,k=np.array([x[0] for x in R]),foto=np.stack([x[1] for x in R]),ret=np.stack([x[2] for x in R]),ok=ok,cor=np.stack([x[3] for x in R]),livre=np.stack([x[4] for x in R]),bc=np.stack([x[5] for x in R]))
    o=np.concatenate([np.concatenate([x[1],x[2]],1) for x in R if x[0] in('alex-pereira','conor-mcgregor','weili-zhang','charles-oliveira','islam-makhachev')],0); cv2.imwrite('/root/work/r2d/molde.png',o[...,::-1]); print(len(R))
