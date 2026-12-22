"""Gera as texturas do mar: marola animada em laço (espectro direcional com dispersão real),
renda de espuma, turbulência do espumeiro. Uso: python3 texturas_mar.py SAIDA"""
import numpy as np, sys, os
from concurrent.futures import ThreadPoolExecutor
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter, map_coordinates
from PIL import Image
out=sys.argv[1]; os.makedirs(out,exist_ok=True); rng=np.random.default_rng(7)
def marola(N=256,F=48,L=24.0,Tl=8.0,U=6.0):
    k1=2*np.pi*np.fft.fftfreq(N,L/N); kx,kz=np.meshgrid(k1,k1); k=np.hypot(kx,kz); k[0,0]=1
    g=9.81; w=np.sqrt(g*k*(1+(k/370)**2)); w=np.round(w*Tl/(2*np.pi))*2*np.pi/Tl
    kp=g/U**2*0.9; S=np.exp(-1.25*(kp/k)**2)/k**4; S*=np.exp(-(k*L/N*0.42)**2*2)
    S*=(1+0.0*k)*(k**0.35)
    th=np.arctan2(kz,kx); D=np.cos((th-0.35)/2)**6+0.12
    S=S*D; S[0,0]=0; S[k<2*np.pi/L*1.5]=0
    h0=np.sqrt(S/2)*(rng.normal(size=S.shape)+1j*rng.normal(size=S.shape))
    h0m=np.conj(np.roll(np.flip(h0),1,(0,1)))
    fr=[]
    for f in range(F):
        t=f*Tl/F; h=h0*np.exp(1j*w*t)+h0m*np.exp(-1j*w*t)
        I=lambda a: np.fft.ifft2(a).real*N*N
        Dx,Dz=I(-1j*kx/k*h),I(-1j*kz/k*h); H=I(h); sx,sz=I(1j*kx*h),I(1j*kz*h)
        jxx=I(kx*kx/k*h); jzz=I(kz*kz/k*h); jxz=I(kx*kz/k*h)
        fr.append((H,sx,sz,Dx,Dz,jxx,jzz,jxz))
    A=np.array(fr); s=np.sqrt((A[:,1]**2+A[:,2]**2).mean()); A*=0.17/s   # inclinação média quadrática
    H=A[:,0]; sx=A[:,1]/(1+.55*A[:,5]).clip(.35); sz=A[:,2]/(1+.55*A[:,6]).clip(.35)
    J=(1-.9*A[:,5])*(1-.9*A[:,6])-(.9*A[:,7])**2
    hs=H.std(); print('marola altura rms',hs,'incl',np.abs(sx).max())
    enc=lambda a,m: (np.clip(a/m*.5+.5,0,1)*255+.5).astype(np.uint8)
    R=np.stack([enc(sx,.8),enc(sz,.8),enc(H,hs*4),(np.clip(1.15-J,0,1)*255).astype(np.uint8)],-1)
    # guarda 8x6 quadros em um atlas PNG
    at=R.reshape(6,8,N,N,4).transpose(0,2,1,3,4).reshape(6*N,8*N,4)
    Image.fromarray(at,'RGBA').save(out+'/marola.png'); return hs*4
def worley(N,n,seed,warp=0.0,wx=None,wy=None,kk=2):
    r=np.random.default_rng(seed); m=int(np.sqrt(n)); g=(np.stack(np.meshgrid(np.arange(m),np.arange(m)),-1).reshape(-1,2)+r.random((m*m,2))*.95)/m
    P=np.concatenate([g+[i,j] for i in(-1,0,1) for j in(-1,0,1)]); P=P[((P>-.25)&(P<1.25)).all(1)]
    y,x=np.mgrid[0:N,0:N]/N; q=np.stack([x+(wx*warp if wx is not None else 0),y+(wy*warp if wy is not None else 0)],-1).reshape(-1,2)%1.0
    d,_=cKDTree(P).query(q,k=kk,workers=4); return d.reshape(N,N,kk)*m
def tnoise(N,b,seed,al=1.8):
    r=np.random.default_rng(seed); f=np.fft.fftfreq(N)*N; kx,ky=np.meshgrid(f,f); k=np.hypot(kx,ky); a=np.where((k>=b),(np.maximum(k,1)/b)**-al,0)*np.exp(-(k/(N*.35))**2)
    z=np.fft.ifft2(a*np.exp(2j*np.pi*r.random((N,N)))).real; return z/z.std()
def espuma(N=1024):
    wx,wy=tnoise(N,3,1,2.2),tnoise(N,3,2,2.2)
    a=worley(N,90,3,.020,wx,wy); b=worley(N,900,4,.010,wx,wy); c=worley(N,9000,5,.004,wx,wy)
    # renda: paredes entre bolhas grandes, com paredes menores dentro
    ea=np.exp(-((a[...,1]-a[...,0])*4.2)); eb=np.exp(-((b[...,1]-b[...,0])*3.6)); ec=np.exp(-((c[...,1]-c[...,0])*3.0))
    big=tnoise(N,2,9,1.6)
    lace=np.maximum(ea,eb*(.62+.25*np.tanh(big)))*(.82+.18*ec)
    r=np.argsort(np.argsort(lace.ravel())).reshape(N,N)/(N*N)       # histograma uniforme: limiar = cobertura
    bub=1-np.clip(c[...,0]*1.25,0,1); fine=worley(N,40000,6)[...,0]; bub=.55*bub+.45*(1-np.clip(fine*1.2,0,1))
    # turbulência do espumeiro: couve-flor (soma de bolhas em escalas)
    t=np.zeros((N,N)); amp=1.; 
    for i,n in enumerate((30,160,800,4000,18000)):
        w=worley(N,n,20+i,.018/(i+1),wx,wy)[...,0]; t+=amp*np.sqrt(np.clip(1-w*w*.9,0,1)); amp*=.55
    t=(t-t.min())/(t.max()-t.min())
    # estrias alongadas em y (água puxada parede acima)
    s=tnoise(N,4,31,1.0); f=np.fft.fftfreq(N)*N; kx,ky=np.meshgrid(f,f); F=np.fft.fft2(tnoise(N,2,33,.55))*np.exp(-(ky/5)**2-(kx/170)**2); s=np.fft.ifft2(F).real; s=np.argsort(np.argsort(s.ravel())).reshape(N,N)/(N*N)
    im=np.stack([r,(bub-bub.min())/(np.ptp(bub)),t,s],-1); Image.fromarray((im*255).astype(np.uint8),'RGBA').save(out+'/espuma.png')
    gx=(np.roll(t,-1,1)-np.roll(t,1,1))*N/70; gy=(np.roll(t,-1,0)-np.roll(t,1,0))*N/70
    gx2=(np.roll(r*.5+bub*.3,-1,1)-np.roll(r*.5+bub*.3,1,1))*N/220; gy2=(np.roll(r*.5+bub*.3,-1,0)-np.roll(r*.5+bub*.3,1,0))*N/220
    nn=np.stack([np.clip(gx*.5+.5,0,1),np.clip(gy*.5+.5,0,1),np.clip(gx2*.5+.5,0,1),np.clip(gy2*.5+.5,0,1)],-1)
    Image.fromarray((nn*255).astype(np.uint8),'RGBA').save(out+'/espuma_n.png')
def nevoa(N=256):
    """nuvem de gotículas: bordas rasgadas por turbulência torcida, sem miolo liso"""
    y,x=np.mgrid[0:N,0:N]/N-.5; w1,w2=tnoise(N,2,50,2.0),tnoise(N,2,51,2.0); c=[(np.arange(N)[:,None]+w1*16)%N,(np.arange(N)[None]+w2*16)%N]
    n=map_coordinates(tnoise(N,3,52,1.35),c,order=1,mode='wrap'); f=map_coordinates(tnoise(N,12,53,.9),c,order=1,mode='wrap'); r=np.hypot(x*1.05,y)*2*(1+.16*w1)
    im=np.clip(np.clip(1-r,0,1)**.8*1.25+n*.20+f*.06-.42,0,1)*np.clip(1.12-r,0,1)**.5; Image.fromarray((np.clip(im*1.25,0,1)*255).astype(np.uint8),'L').save(out+'/nevoa.png')
def ruido():
    ch=[tnoise(512,b,60+i,a) for i,(b,a) in enumerate(((2,1.9),(6,1.7),(3,1.25),(2,2.4)))]; im=np.stack([np.clip(c*.16+.5,0,1) for c in ch],-1); Image.fromarray((im*255).astype(np.uint8),'RGBA').save(out+'/ruido.png')
so=sys.argv[2:]                     # nomes para refazer só alguns
if not so or 'marola' in so: hs=marola(); open(out+'/marola.txt','w').write(str(hs))
for f in (espuma,nevoa,ruido):
    if not so or f.__name__ in so: f()
