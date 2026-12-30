"""Assa os mapas de sangue e dano da luta no molde da cabeça e do tronco."""
import os
import numpy as np, time
from PIL import Image
from scipy import ndimage as nd
from mapa import *; from corre import *
SAI=SAIDA
def gs(P,s): return np.stack([nd.gaussian_filter(P[...,k],s) for k in range(3)],-1)
z=np.load(SAIDA+'/cab.npz'); P0=z['P']; P=gs(P0,3.); n,DU,DV=normais(P); H,W=P.shape[:2]
X,Y,Z=P[...,0],P[...,1],P[...,2]
MU=np.linalg.norm(DU,axis=-1).mean(); MV=np.linalg.norm(DV,axis=-1).mean()
def px(z_,y):
    d=(Y-y)**2+(Z-z_)**2+10*(X<.6); i=np.argmin(d); return i%W,i//W
FER=[('sup',.40,7.50),('maca',.46,7.09),('nariz',.072,6.965),('boca',.17,6.55)]
micro=lambda rng,e=5: ruido(H,W,e,rng,2)

def episodios(i,deit,semente):
    k,z_,y=FER[i]; u0,v0=px(z_,y)
    rng=np.random.default_rng(semente)
    larg=[13,9,2.5,3][i]; incl=[-.25,.3,0,.2][i]
    queixo=((Y<6.17+.60*Z*Z)|((n[...,1]<-.86)&(Y<6.4))).astype(float)
    if deit is not None: queixo=(X<-.15).astype(float)
    S=np.ones((H,W))
    # (atraso, gotas, inclinação lateral, raio, volume, desvio na ferida)
    if deit is None:
        ep=[(0.,520,0,.0082,1.1,0.),(.16,260,16,.0066,.9,.9),(.30,260,-17,.0068,.9,-.9),(.48,200,7,.0060,.8,.4),(.60,200,-28,.0058,.7,-1.4)]
    else:
        ep=[(0.,480,0,.0086,1.1,0.),(.2,260,18,.0070,.9,.8),(.42,220,-22,.0066,.8,-.9)]
    for j,(at,N,rol,raio,vol,des) in enumerate(ep):
        g=gravidade(N,rng,15,7,6,.012,deit)
        a=np.radians(rol); c,s=np.cos(a),np.sin(a)
        g=np.stack([g[:,0],g[:,1]*c-g[:,2]*s,g[:,1]*s+g[:,2]*c],-1)
        off=(rng.normal(0,.55,N)*np.linspace(.4,1,N)+des)*larg
        ini=np.stack([u0+off,v0+1+off*incl],-1)
        if i==2 and j%2==1:  # a outra narina
            uu,vv=px(-z_,y); ini=np.stack([uu+off,vv+1+0*off],-1)
        s_,_,D=filete(P,n,ini,g,raio,rng,N,vol0=vol,atrai=.75,rugoso=.46,escala=17,barra=queixo,Dmax=1.5 if deit is None else 1.7,bico=1.55)
        s_=np.where(s_<1,s_*(1-at)+at,1)
        S=np.minimum(S,s_)
    # a borda acompanha as linhas finas da pele
    S=np.where(S<1,np.clip(S+.016*micro(rng,4),0,.985),1.)
    return S

def curva(pts,W,H):
    return np.array(pts,float)

def corte(rng):
    """Distância à fenda, em larguras da própria fenda: <1 aberta, 1 a 2 borda erguida, até 4 esfolado."""
    Q=np.full((H,W),4.)
    uu,vv=np.meshgrid(np.arange(W)+.5,np.arange(H)+.5)
    #  comprimento e largura em dm, curva, ângulo
    for (k,z_,y),(L,A,arco,ang) in zip(FER,[(.30,.017,.10,-.20),(.20,.014,-.16,.35),(.12,.010,.05,.10),(.10,.012,.06,1.42)]):
        if k=='nariz': z_,y=.055,7.13
        if k=='boca': z_,y=.17,6.60
        u0,v0=px(z_,y); iu,iv=int(u0),int(v0)
        su=np.linalg.norm(DU[iv,iu]); sv=np.linalg.norm(DV[iv,iu])
        dx=(uu-u0)*su; dy=-(vv-v0)*sv
        c,s=np.cos(ang),np.sin(ang)
        a=(dx*c+dy*s)/(L*.5); b=-dx*s+dy*c
        t=np.linspace(-1.3,1.3,240); j1=np.interp(a,t,nd.gaussian_filter1d(rng.normal(0,1,240),4)); j2=np.interp(a,t,nd.gaussian_filter1d(rng.normal(0,1,240),9))
        b=b-arco*L*(a*a-.4)-.006*j1*1.6-.010*j2
        lado=np.where(b>0,1.0,1.25)
        w=A*np.clip(1-a*a,0,1)**.62*(1+.25*np.interp(a,t,nd.gaussian_filter1d(rng.normal(0,1,240),6))*2)
        fora=np.clip(np.abs(a)-1,0,None)*L*.5
        q=np.where(np.abs(a)<1,np.abs(b)*lado/np.maximum(w,A*.18),np.hypot(np.abs(b),fora)/(A*.18))
        q=np.minimum(q,np.hypot(np.abs(b),fora)/(A*.55)+ (np.abs(a)>1)*.6)
        Q=np.minimum(Q,q)
    return np.clip(Q/4.,0,1)

def estrias(ang,comp,larg,rng):
    """Ruído esticado numa direção: rastro de luva e raspão."""
    g=rng.normal(0,1,(H,W)); g=nd.gaussian_filter(g,(larg,comp)); g=nd.rotate(np.pad(g,((H//2,H//2),(W//2,W//2)),mode='reflect'),ang,reshape=False,order=1)[H//2:H//2+H,W//2:W//2+W]
    return (g-g.mean())/g.std()

def mancha(c,raio,rng,ang,k=.30):
    """Película espalhada em volta de um ponto (z,y): limiar que cresce com a distância e se rompe em estrias."""
    d=np.full((H,W),9.)
    for z_,y,rz,ry in c:
        d=np.minimum(d,np.sqrt(((Z-z_)/rz)**2+((Y-y)/ry)**2+4*(X<.1)))
    e=estrias(ang,9,1.3,rng); f=ruido(H,W,60,rng,3); p=ruido(H,W,6,rng,2)
    return np.clip(.10+.62*d+k*(.26*e+.40*f+.16*p),0.02,1)

def respingos(rng,N=520,escala=1.):
    S=np.ones((H,W)); uu,vv=np.meshgrid(np.arange(W)+.5,np.arange(H)+.5)
    zs=rng.normal(.1,.45,N); ys=rng.uniform(6.15,8.0,N)
    for i in range(N):
        d=(Y-ys[i])**2+(Z-zs[i])**2+10*(X<.35); j=np.argmin(d); u0,v0=j%W,j//W
        if d.flat[j]>.0006: continue
        su=np.linalg.norm(DU[v0,u0])+1e-6; sv=np.linalg.norm(DV[v0,u0])+1e-6
        r=.0045*np.exp(rng.normal(0,.62))*escala; r=min(r,.028)
        t=rng.random()**.8
        a=rng.normal(-1.35,.5); al=1+rng.random()**2*2.2
        R=int(r*al*3/min(su,sv))+3
        y0,y1,x0,x1=max(0,v0-R),min(H,v0+R+1),max(0,u0-R),min(W,u0+R+1)
        dx=(uu[y0:y1,x0:x1]-u0-.5)*su; dy=-(vv[y0:y1,x0:x1]-v0-.5)*sv
        p=(dx*np.cos(a)+dy*np.sin(a)); q=(-dx*np.sin(a)+dy*np.cos(a))
        p=np.where(p>0,p/al,p)
        th=np.arctan2(q,p); r2=(p*p+q*q)/(r*(1+.07*np.sin(2*th+i)+.05*np.sin(5*th+2*i)))**2
        S[y0:y1,x0:x1]=np.minimum(S[y0:y1,x0:x1],np.where(r2<2.2,t*.93+.07*r2/2.2,1.))
    return S

def gauss(z_,y,rz,ry,ang=0.):
    dz=Z-z_; dy=Y-y; c,s=np.cos(ang),np.sin(ang)
    return np.exp(-1.0*(((dz*c+dy*s)/rz)**2+((-dz*s+dy*c)/ry)**2)-6*np.clip(.3-X,0,1)**2)

def roxos(rng):
    """R olho, G maçã, B nariz, A boca: densidade do sangue preso sob a pele."""
    f1=ruido(H,W,70,rng,4); f2=ruido(H,W,22,rng,3); f3=ruido(H,W,7,rng,2)
    warp=.05*ruido(H,W,90,rng,2); warp2=.05*ruido(H,W,90,rng,2)
    global Z,Y
    Z0,Y0=Z,Y; Z=Z0+warp; Y=Y0+warp2
    e=(Z-.31); arco=Y-7.28
    olho=.62*gauss(.32,7.27,.27,.22)+.55*gauss(.30,7.385,.20,.060)+.62*gauss(.31,7.165,.21,.070)+.42*gauss(.16,7.22,.07,.11)+.28*gauss(.44,7.08,.19,.13)
    # o osso da órbita segura o sangue: a borda de baixo é nítida
    olho*=1-.35*nd.gaussian_filter((Y<7.02).astype(float),6)
    maca=.92*gauss(.50,7.03,.22,.15,.3)+.35*gauss(.58,6.86,.20,.16)
    nar=.95*gauss(.0,7.10,.10,.20)+.45*gauss(.13,7.20,.09,.07)+.4*gauss(.05,6.96,.14,.07)
    boc=.80*gauss(.16,6.66,.20,.075)+.62*gauss(.10,6.55,.19,.07)+.45*gauss(.46,6.52,.20,.17)
    Z,Y=Z0,Y0
    quebra=np.clip(1+.24*f1+.20*f2+.10*f3,.15,1.8)
    return np.stack([np.clip(m*quebra*.86,0,1) for m in (olho,maca,nar,boc)],-1)

def esfolado(rng):
    e=estrias(28,9,1.0,rng); e2=estrias(-12,7,1.0,rng); f=ruido(H,W,34,rng,3); p=ruido(H,W,3.2,rng,1)
    m=np.minimum.reduce([np.sqrt(((Z-a)/b)**2+((Y-c)/d)**2) for a,b,c,d in ((.50,.20,7.06,.13),(.40,.17,7.52,.085),(.0,.10,7.12,.16),(.20,.16,7.80,.10),(.12,.12,6.42,.08),(.46,.13,6.60,.10))])
    return np.clip(.20+.55*m-.20*np.maximum(e,e2*.8)-.12*f+.10*p+3*(X<.3),0,1)

def petequia(rng):
    a=ruido(H,W,9,rng,1); b=ruido(H,W,34,rng,3); c=ruido(H,W,4.5,rng,1)
    pts=np.clip((c-1.1)*1.3,0,1)*np.clip(.6+.5*b,0,1)
    r=np.abs(ruido(H,W,15,rng,2)); veia=np.clip(1-r*7,0,1)*np.clip(.5+.7*b,0,1)
    return np.clip(.40+.16*b+.10*a+.5*pts+.22*veia-.08,0,1)

def q8(a): return np.clip(np.round(a*255),0,255).astype(np.uint8)
def cabeca_mapas():
    t=time.time()
    A=np.stack([episodios(i,None,11+i) for i in range(4)],-1); print('em pé',round(time.time()-t,1),flush=True)
    B=np.stack([episodios(i,(-.80,-.45,.34),61+i) for i in range(4)],-1); print('deitado',round(time.time()-t,1),flush=True)
    r=np.random.default_rng(5)
    C=np.stack([corte(r),
        mancha([(.36,7.24,.30,.34),(.52,6.95,.26,.26),(.20,7.05,.18,.24)],1,r,62),
        mancha([(.0,6.70,.24,.18),(.05,6.46,.26,.20),(.30,6.52,.26,.20)],1,r,-20),
        respingos(r)],-1); print('ferida',round(time.time()-t,1),flush=True)
    D=roxos(r); E=np.stack([esfolado(r),petequia(r)],-1)
    for k,v in dict(A=A,B=B,C=C,D=D,E=E).items(): np.save(f'{SAI}/{k}.npy',q8(v))
    print('cabeça',round(time.time()-t,1),flush=True)
if __name__=='__main__':
    cabeca_mapas()
