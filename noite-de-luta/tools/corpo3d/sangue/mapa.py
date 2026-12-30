"""Rasteriza o molde em mapas de posição (cabeça e tronco) para assar sangue e dano."""
import os, sys
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'))
SAIDA=os.environ.get('SANGUE_TMP','/tmp/sangue'); os.makedirs(SAIDA,exist_ok=True)
import numpy as np, numba as nb
from molde import carrega
from scipy import ndimage as nd

@nb.njit(cache=True)
def raster(uv,pos,rad,W,H,img,zb,wrap):
    for t in range(uv.shape[0]):
        a=uv[t]; 
        if wrap and (abs(a[0,0]-a[1,0])>W*.4 or abs(a[1,0]-a[2,0])>W*.4 or abs(a[0,0]-a[2,0])>W*.4): continue
        x0=max(0,int(np.floor(min(a[0,0],a[1,0],a[2,0])))); x1=min(W-1,int(np.ceil(max(a[0,0],a[1,0],a[2,0]))))
        y0=max(0,int(np.floor(min(a[0,1],a[1,1],a[2,1])))); y1=min(H-1,int(np.ceil(max(a[0,1],a[1,1],a[2,1]))))
        d=(a[1,1]-a[2,1])*(a[0,0]-a[2,0])+(a[2,0]-a[1,0])*(a[0,1]-a[2,1])
        if abs(d)<1e-9: continue
        for y in range(y0,y1+1):
            for x in range(x0,x1+1):
                px=x+.5; py=y+.5
                l0=((a[1,1]-a[2,1])*(px-a[2,0])+(a[2,0]-a[1,0])*(py-a[2,1]))/d
                l1=((a[2,1]-a[0,1])*(px-a[2,0])+(a[0,0]-a[2,0])*(py-a[2,1]))/d
                l2=1-l0-l1
                if l0<-1e-3 or l1<-1e-3 or l2<-1e-3: continue
                r=l0*rad[t,0]+l1*rad[t,1]+l2*rad[t,2]
                if r>zb[y,x]:
                    zb[y,x]=r
                    for k in range(3): img[y,x,k]=l0*pos[t,0,k]+l1*pos[t,1,k]+l2*pos[t,2,k]

def mapa(W,H,eixo,arco,topo,alt,partes,cond=None,suave=2.):
    info,g=carrega()
    P=g('pos','<f4').reshape(-1,3).astype(np.float64); rp=g('rpos','<i4')
    T=np.concatenate([rp[g('tri_'+k,'<i4')].reshape(-1,3) for k in partes])
    q=P[T]
    if cond is not None: q=q[cond(q)]
    ang=np.arctan2(q[...,2],q[...,0]-eixo); rad=np.hypot(q[...,2],q[...,0]-eixo)
    uv=np.stack([(.5-ang/arco)*W,(topo-q[...,1])/alt*H],-1)
    img=np.zeros((H,W,3)); zb=np.full((H,W),-1.)
    raster(uv,q,rad,W,H,img,zb,True)
    ok=zb>0
    idx=nd.distance_transform_edt(~ok,return_distances=False,return_indices=True)
    img=img[idx[0],idx[1]]
    if suave>0:
        img=np.stack([nd.gaussian_filter(img[...,k],suave) for k in range(3)],-1)
    return img,ok

def normais(img):
    du=np.gradient(img,axis=1); dv=np.gradient(img,axis=0)
    n=np.cross(du,dv); n/=np.linalg.norm(n,axis=-1,keepdims=True)+1e-12
    s=np.sign((n*np.stack([img[...,0]-.4,0*img[...,0],img[...,2]],-1)).sum(-1,keepdims=True)); 
    return n*np.where(s==0,1,s),du,dv
CW,CH=896,704
def cabeca(): return mapa(CW,CH,.45,3.5,8.45,2.5,['head','body'],lambda q:(q[...,1].min(1)>5.7)&(abs(q[...,2]).max(1)<1.3))
TW,TH=768,768
TAX,TARC,TTOP,TALT=.12,4.6,6.55,6.4
def tronco(): return mapa(TW,TH,TAX,TARC,TTOP,TALT,['body','head'],lambda q:(q[...,1].max(1)<6.7)&(q[...,1].min(1)>.0)&(abs(q[...,2]).max(1)<2.05),suave=2.5)
if __name__=='__main__':
    from PIL import Image
    for nome,f in(('cab',cabeca),('tro',tronco)):
        P,ok=f(); n,du,dv=normais(P); L=np.array([.7,.55,.45]); L/=np.linalg.norm(L)
        s=np.clip((n@L),0,1)*220+20; s=np.where(ok,s,s*.4)
        # grade a cada 0,25 dm em y e z
        y=P[...,1]; 
        Image.fromarray(s.astype(np.uint8)).save(f'{SAIDA}/{nome}.png')
        np.savez_compressed(f'{SAIDA}/{nome}.npz',P=P,ok=ok)
        print(nome,ok.mean(),np.linalg.norm(du,axis=-1).mean(),np.linalg.norm(dv,axis=-1).mean())
