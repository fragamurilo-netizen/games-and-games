"""ruga.py : relevo das rugas finas da malha, ao longo de v; azulejo de 0,50 m em 256 px. R altura, G dh/du, B dh/dv"""
import numpy as np
from scipy.ndimage import gaussian_filter
def faz(N=512,L=.50,n=58,semente=5):
    g=np.random.default_rng(semente); px=L/N; y,x=np.mgrid[0:N,0:N]*px; H=np.zeros((N,N))
    for i in range(n):
        cx,cy=g.uniform(0,L,2); comp=g.uniform(.09,.30); larg=g.uniform(.0055,.0135); alt=larg*g.uniform(.45,.95); incl=g.normal(0,.20); curva=g.normal(0,2.2); cau=g.uniform(-.5,.5)
        dy=(y-cy+L/2)%L-L/2; dx=(x-cx-incl*dy-curva*dy*dy+L/2)%L-L/2
        along=np.clip(1-(np.abs(dy)/(comp/2))**2,0,1); w=larg*(.55+.45*along)*(1+cau*dy/(comp/2)*.6)
        q=np.abs(dx)/np.maximum(w,1e-4); perfil=np.exp(-.5*(q*1.25)**2)-.30*np.exp(-.5*((q-2.1)/.75)**2)   # crista e as duas calhas
        f=alt*perfil*along**.8; H=np.where(np.abs(f)>np.abs(H)*.6,np.maximum(H,f)*.75+(H+f)*.25,H+f*.5)
    H=gaussian_filter(H,1.8,mode='wrap'); H-=H.mean(); H=H.reshape(N//2,2,N//2,2).mean((1,3)); d=L/(N//2)
    du=(np.roll(H,-1,1)-np.roll(H,1,1))/(2*d); dv=(np.roll(H,-1,0)-np.roll(H,1,0))/(2*d); return H,du,dv
if __name__=='__main__':
    H,du,dv=faz(); print('altura mm',np.percentile(H*1000,(1,50,99)).round(1),'inclinação',np.percentile(du,(1,50,99)).round(2),np.percentile(dv,(1,99)).round(2))
    C=np.stack([H/.014*.5+.5,du/2.2*.5+.5,dv/2.2*.5+.5],-1); u8=(np.clip(C,0,1)*255+.5).astype('u1'); np.save(D+'ruga.npy',u8)
