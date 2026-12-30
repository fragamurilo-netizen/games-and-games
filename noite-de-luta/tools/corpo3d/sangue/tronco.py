import os
import numpy as np, time
from PIL import Image
from scipy import ndimage as nd
import mapa; from mapa import *; from corre import *
SAI=SAIDA
z=np.load(SAIDA+'/tro.npz'); P0=z['P']
P=np.stack([nd.gaussian_filter(P0[...,k],6.) for k in range(3)],-1); n,DU,DV=normais(P); H,W=P.shape[:2]
X,Y,Z=P[...,0],P[...,1],P[...,2]
uu,vv=np.meshgrid(np.arange(W)+.5,np.arange(H)+.5)
ANG=(.5-uu/W)*TARC
def px(ang,y): return (.5-ang/TARC)*W,(TTOP-y)/TALT*H
def desce(sem):
    rng=np.random.default_rng(sem); S=np.ones((H,W))
    fim=(Y<.35).astype(float)
    # filetes que vêm do queixo: do lado do corte, do meio e do outro lado
    ep=[(0.,420,.30,0,.0105,1.2),(.07,360,.05,4,.0095,1.1),(.16,300,.55,-6,.0090,1.0),(.27,260,-.22,3,.0085,1.),(.38,220,.42,8,.0080,.9),(.5,200,-.45,-5,.0080,.8),(.62,160,.16,-9,.0075,.8)]
    for at,N,ang,rol,raio,vol in ep:
        g=gravidade(N,rng,13,5,6,.012); a=np.radians(rol); c,s=np.cos(a),np.sin(a)
        g=np.stack([g[:,0],g[:,1]*c-g[:,2]*s,g[:,1]*s+g[:,2]*c],-1)
        u0,v0=px(ang,6.12); ini=np.stack([u0+rng.normal(0,5,N),np.full(N,v0)],-1)
        s_,_,D=filete(P,n,ini,g,raio*1.18,rng,N,vol0=vol*1.7,passo=.009,seco=1.15,molhado=.10,atrai=.8,rugoso=.42,escala=15,barra=fim,Dmax=5.4,bico=1.5,pingo=.97)
        S=np.minimum(S,np.where(s_<1,s_*(1-at)+at,1)); print(at,D[-1].round(2),end=' ')
    S=np.where(S<1,np.clip(S+.014*ruido(H,W,5,rng,2),0,.985),1.)
    return S
def respingo(rng,N=1500):
    S=np.ones((H,W))
    ys=6.1-4.9*rng.random(N)**1.5; an=rng.normal(.06,.62,N)
    grupos=[(rng.normal(0,.45),4.9-2.*rng.random(),rng.uniform(.1,.35),rng.uniform(-2.2,-.9)) for _ in range(9)]
    for i in range(N):
        u0,v0=px(an[i],ys[i]); dirc=rng.normal(-1.45,.6)
        if i%3==0:
            g=grupos[i//3%9]; u0,v0=px(g[0]+rng.normal(0,g[2]*.55),g[1]+rng.normal(0,g[2]*1.3)); dirc=g[3]+rng.normal(0,.18)
        iu,iv=int(u0),int(v0)
        if iu<4 or iv<4 or iu>W-5 or iv>H-5: continue
        su=np.linalg.norm(DU[iv,iu])+1e-6; sv=np.linalg.norm(DV[iv,iu])+1e-6
        if su>.02: continue
        r=min(.0085*np.exp(rng.normal(0,.60)),.055); t=rng.random()**.75
        al=1+rng.random()**2*2.4; R=int(r*al*3/min(su,sv))+3
        y0,y1,x0,x1=max(0,iv-R),min(H,iv+R+1),max(0,iu-R),min(W,iu+R+1)
        dx=(uu[y0:y1,x0:x1]-u0)*su; dy=-(vv[y0:y1,x0:x1]-v0)*sv
        p=dx*np.cos(dirc)+dy*np.sin(dirc); q=-dx*np.sin(dirc)+dy*np.cos(dirc); p=np.where(p>0,p/al,p)
        th=np.arctan2(q,p); r2=(p*p+q*q)/(r*(1+.07*np.sin(2*th+i)+.05*np.sin(5*th+2*i)))**2
        S[y0:y1,x0:x1]=np.minimum(S[y0:y1,x0:x1],np.where(r2<2.2,t*.93+.07*r2/2.2,1.))
        if r>.02 and rng.random()<.45:  # a gota grande escorre um pouco
            L=r*rng.uniform(3,11); m=int(L/sv)
            for k in range(m):
                yy=iv+k; w=r*.34*(1-.5*k/m)/su
                if yy>=H: break
                xx=u0+1.6*np.sin(k*.09+i)*min(1,k/12)
                a0,a1=int(xx-w-1),int(xx+w+2); xs=np.arange(max(0,a0),min(W,a1))
                q2=((xs+.5-xx)/max(w,.6))**2
                S[yy,xs]=np.minimum(S[yy,xs],np.where(q2<1.6,min(.97,t*.93+.05+.10*k/m)+.05*q2,1.))
    return S
def estrias(ang,comp,larg,rng):
    g=rng.normal(0,1,(H,W)); g=nd.gaussian_filter(g,(larg,comp)); g=nd.rotate(np.pad(g,((H//2,H//2),(W//2,W//2)),mode='reflect'),ang,reshape=False,order=1)[H//2:H//2+H,W//2:W//2+W]
    return (g-g.mean())/g.std()
def ver(S,sp,sm,am,rs):
    base=np.array([.70,.47,.37])*np.ones(P.shape)
    h=np.sqrt(np.clip((am-S)/.08,0,1)); h=np.maximum(h,np.clip((rs-sp)/.05,0,1)*.85); h=np.maximum(h,np.clip((rs*.7-sm)/.2,0,1)*.3)
    base=base*np.exp(-h[...,None]**1.25*np.array([1.05,6.5,6.2]))+np.array([.115,.004,.004])*(1-np.exp(-2.6*h))[...,None]
    L=np.array([.75,.55,.35]);L/=np.linalg.norm(L); return np.clip(base*(np.clip(n@L*.85+.15,0,1)*.95+.1)[...,None],0,1)
if __name__=='__main__':
    t=time.time(); S=desce(3); r=np.random.default_rng(8); sp=respingo(r)
    f=ruido(H,W,90,r,4); f2=ruido(H,W,200,r,2); e=estrias(35,14,2.,r); e2=estrias(-52,14,2.,r); p=ruido(H,W,6,r,2)
    # película de contato: braço, peito e luva do outro passando por cima
    borr=np.clip(.56-.24*f-.07*np.where(f2>0,e,e2)-.07*p,0,1)
    pet=np.clip(.40+.16*ruido(H,W,40,r,3)+.10*ruido(H,W,12,r,1)+.55*np.clip(ruido(H,W,5,r,1)-1.1,0,1),0,1)
    F=np.stack([S,sp,borr,pet],-1); np.save(SAI+'/F.npy',np.clip(np.round(F*255),0,255).astype(np.uint8)); print('tronco',round(time.time()-t,1))
    ims=[ver(S,sp,borr,*a) for a in ((.35,.2),(.7,.5),(1.,.9))]
    Image.fromarray((np.concatenate([i[:620,150:620] for i in ims],1)*255).astype(np.uint8)).save(SAIDA+'/ver2.png')
