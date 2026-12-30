"""Filetes de sangue: gotas que descem pela superfície do molde, seguem o caminho já molhado e param na pele seca.
O mapa guarda, em cada ponto, o quanto a frente precisa ter andado para molhar ali (0 na ferida, 1 no fim)."""
import numpy as np, numba as nb
from scipy import ndimage as nd

def ruido(H,W,esc,rng,oit=3):
    o=np.zeros((H,W)); a=1.; s=0
    for i in range(oit):
        h=max(2,int(H/esc*2**i)+2); w=max(2,int(W/esc*2**i)+2)
        g=rng.random((h,w))
        o+=a*nd.zoom(g,(H/h,W/w),order=3,mode='nearest')[:H,:W]; s+=a; a*=.5
    o/=s; return (o-o.mean())/(o.std()+1e-9)

@nb.njit(cache=True)
def _amostra(f,u,v):
    H,W=f.shape; u=min(max(u,0.),W-1.001); v=min(max(v,0.),H-1.001)
    x=int(u); y=int(v); fx=u-x; fy=v-y
    return (f[y,x]*(1-fx)+f[y,x+1]*fx)*(1-fy)+(f[y+1,x]*(1-fx)+f[y+1,x+1]*fx)*fy

@nb.njit(cache=True)
def corre(P,DU,DV,Nz,rx,ry,ini,G,raio,vol,rnd,F,S,Wm,passo,seco,molhado,atrai,rugoso,pingo,maxp,bico,dist0,barra):
    """ini: [n,2] ponto de partida; G: [n,3] gravidade no molde; F: fração da frente por gota."""
    n=ini.shape[0]; H,W=S.shape; D=np.zeros(n)
    best=0.
    for k in range(n):
        u=ini[k,0]; v=ini[k,1]; g=G[k]; vl=vol[k]; vu=0.; vv=0.; dist=0.
        t=F[k]
        for st in range(maxp):
            iu=int(u); iv=int(v)
            if iu<3 or iv<3 or iu>=W-4 or iv>=H-4: break
            a=DU[iv,iu]; b=DV[iv,iu]
            la=np.sqrt(a[0]**2+a[1]**2+a[2]**2)+1e-9; lb=np.sqrt(b[0]**2+b[1]**2+b[2]**2)+1e-9
            fu=(g[0]*a[0]+g[1]*a[1]+g[2]*a[2])/la; fv=(g[0]*b[0]+g[1]*b[1]+g[2]*b[2])/lb
            nn=Nz[iv,iu]; pend=nn[0]*g[0]+nn[1]*g[1]+nn[2]*g[2]
            fu+=rugoso*_amostra(rx,u,v); fv+=rugoso*.6*_amostra(ry,u,v)
            m=np.sqrt(vu*vu+vv*vv)+1e-9
            pu=-vv/m; pv=vu/m
            # sente o caminho molhado dos dois lados
            q=3.2*raio
            e=0.
            for f1 in (1.,1.9):
                e+=_amostra(Wm,u+(pu*q*f1+vu/m*q)/la,v+(pv*q*f1+vv/m*q)/lb)-_amostra(Wm,u+(-pu*q*f1+vu/m*q)/la,v+(-pv*q*f1+vv/m*q)/lb)
            e=max(-1.,min(1.,e))
            fu+=pu*e*atrai; fv+=pv*e*atrai
            vu=.80*vu+.20*fu; vv=.80*vv+.20*fv
            m=np.sqrt(vu*vu+vv*vv)
            if m<.03: break
            u+=vu/m*passo/la; v+=vv/m*passo/lb
            dist+=passo
            w=_amostra(Wm,u,v)
            vl-=passo*(seco*(1.-min(1.,w))+molhado)
            fim=vl<=0.
            if barra.size>1 and _amostra(barra,u,v)>.5: fim=True
            r=raio*(.62+.75*min(1.4,max(0.,vl))**.5)*(1.+.22*_amostra(rx,u*.7+11,v*.7+7))
            if fim: r*=bico
            R=2.1*r
            hx=int(R/la)+1; hy=int(R/lb)+1
            cu=int(u); cv=int(v)
            for y in range(max(0,cv-hy),min(H,cv+hy+1)):
                for x in range(max(0,cu-hx),min(W,cu+hx+1)):
                    dx=(x+.5-u)*la; dy=(y+.5-v)*lb
                    q2=(dx*dx+dy*dy)/(r*r)
                    if q2<4.4:
                        s=t+.055*q2
                        if s<S[y,x]: S[y,x]=s
                    if q2<1.: Wm[y,x]=min(1.5,Wm[y,x]+.10*(1-q2))
            if fim: break
            if pend>pingo and dist>.25 and vl<.75: break
        best=max(best,dist+dist0[k]); D[k]=best
    return D

def filete(P,n,ini,G,raio,rng,N,vol0=1.,passo=.0042,seco=2.4,molhado=.16,atrai=.9,rugoso=.34,pingo=.80,maxp=6000,bico=1.35,escala=26,dist0=None,barra=None,Dmax=None):
    H,W=P.shape[:2]
    du=np.gradient(P,axis=1); dv=np.gradient(P,axis=0)
    rx=ruido(H,W,escala,rng); ry=ruido(H,W,escala,rng)
    vol=vol0*(.45+1.1*rng.random(N))
    d0=np.zeros(N) if dist0 is None else dist0
    b=np.zeros((1,1)) if barra is None else barra
    def roda(F):
        S=np.full((H,W),9.); Wm=np.zeros((H,W))
        D=corre(P,du,dv,n,rx,ry,ini,G,raio,vol,None,F,S,Wm,passo,seco,molhado,atrai,rugoso,pingo,maxp,bico,d0,b)
        return S,D,Wm
    S,D,_=roda(np.linspace(0,1,N))
    dm=Dmax or D[-1]
    F=np.clip(D/dm,0,1); F=F-F[0]*np.linspace(1,0,N)
    # depois que a frente chega ao fim, os novos caminhos ainda alargam a mancha
    F=.86*F+.14*np.linspace(0,1,N)
    S,D2,Wm=roda(F)
    return np.clip(S,0,1),Wm,D

def gravidade(N,rng,base_pitch,var_pitch,var_roll,lento=.02,deitado=None):
    """Inclinação da cabeça que muda devagar de gota em gota."""
    a=np.zeros(N); b=np.zeros(N); x=y=0.
    for i in range(N):
        x+=-lento*x+np.sqrt(2*lento)*rng.normal(); y+=-lento*y+np.sqrt(2*lento)*rng.normal()
        a[i]=x; b[i]=y
    p=np.radians(base_pitch+var_pitch*a); r=np.radians(var_roll*b)
    g=np.stack([np.sin(p),-np.cos(p)*np.cos(r),np.cos(p)*np.sin(r)],-1)
    if deitado is not None:
        d=np.array(deitado,float); d/=np.linalg.norm(d)
        g=d+np.stack([.12*a,.22*b,.18*a],-1); g/=np.linalg.norm(g,axis=1,keepdims=True)
    return g
