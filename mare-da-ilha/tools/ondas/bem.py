"""Escoamento potencial não linear 2D (integral de contorno, Lagrangiano) para gerar perfis
reais de onda quebrando. Unidades: g=1, k=1 (período 2pi). Fundo plano em y=-d."""
import numpy as np, sys, time
from scipy.linalg import lu_factor, lu_solve

class Bem:
    def __init__(s, d, a, N=320):
        s.N=N; s.d=d; h=2*np.pi/N; s.xi=np.arange(N)*h; n=N//2
        t=s.xi; m=np.arange(1,n)
        R=-(2*np.pi/n)*(np.cos(np.outer(t,m))/m).sum(1)-(np.pi/n**2)*np.cos(n*t)
        idx=(np.arange(N)[:,None]-np.arange(N)[None,:])%N
        s.R=0.5*R[idx]; s.h=h
        sn=4*np.sin((s.xi[:,None]-s.xi[None,:])/2)**2; np.fill_diagonal(sn,1.0); s.lsn=np.log(sn)
        s.kk=np.fft.rfftfreq(N,1.0/N); 
        w=np.sqrt(np.tanh(d))
        x=s.xi.copy(); y=a*np.cos(x)
        phi=a/w*np.cosh(y+d)/np.cosh(d)*np.sin(x)
        s.X=np.array([x-s.xi,y,phi]); s.t=0.0
        s.filt=np.exp(-36*(s.kk/s.kk[-1])**10)
    def D(s,f,o=1):
        return np.fft.irfft((1j*s.kk)**o*np.fft.rfft(f)*(s.kk<s.kk[-1]),s.N)
    def rhs(s,X,want=False):
        px,y,phi=X; x=px+s.xi; N=s.N
        xp=s.D(px)+1; yp=s.D(y); xpp=s.D(px,2); ypp=s.D(y,2); php=s.D(phi)
        J2=xp**2+yp**2; J=np.sqrt(J2)
        dx=x[:,None]-x[None,:]; dy=y[:,None]-y[None,:]; S=y[:,None]+y[None,:]+2*s.d
        c=np.cos(dx); sn=np.sin(dx)
        A=2*(np.cosh(dy)-c); np.fill_diagonal(A,1.0); A2=2*(np.cosh(S)-c)
        nx=-yp; ny=xp
        Kd=(-sn*nx-np.sinh(dy)*ny)/A; np.fill_diagonal(Kd,-(-xpp*yp+ypp*xp)/(2*J2))
        Kd+=(-sn*nx+np.sinh(S)*ny)/A2
        Ls=0.5*(np.log(A)-s.lsn); np.fill_diagonal(Ls,0.5*np.log(J2)); Ls+=0.5*np.log(A2)
        # pi phi = Kd phi h - (R + Ls h) (phin J)
        M=s.R+Ls*s.h
        b=(Kd@phi)*s.h-np.pi*phi
        q=np.linalg.solve(M,b)   # q = phi_n * J
        u=(php*xp-q*yp)/J2; v=(php*yp+q*xp)/J2
        if want: return u,v
        return np.array([u,v,0.5*(u*u+v*v)-y])
    def step(s,dt):
        X=s.X; k1=s.rhs(X); k2=s.rhs(X+dt/2*k1); k3=s.rhs(X+dt/2*k2); k4=s.rhs(X+dt*k3)
        s.X=X+dt/6*(k1+2*k2+2*k3+k4); s.t+=dt
        s.X=np.fft.irfft(np.fft.rfft(s.X,axis=1)*s.filt,s.N,axis=1)

def run(d,a,N=320,tmax=9.0,log=False):
    b=Bem(d,a,N); fr=[]; t0=time.time(); nxt=0
    while b.t<tmax:
        x=b.X[0]+b.xi; y=b.X[1]
        u,v=b.rhs(b.X,True)
        ds=np.hypot(np.diff(np.r_[x,x[0]+2*np.pi]),np.diff(np.r_[y,y[0]]))
        spd=np.hypot(u,v)
        fr.append((b.t,x.copy(),y.copy(),u,v))
        if not np.isfinite(y).all() or spd.max()>12: fr.pop(); break
        # toque: algum ponto da frente do jato abaixo da superfície à frente
        i=np.argmax(u); over=np.any(np.diff(x)<0)
        if over:
            # auto-interseção: ponta do jato vs superfície à frente
            j=np.argmax(np.where(np.r_[np.diff(x),1]<0,x,-1e9)) 
            xf=x[(j+int(0.02*N)):(j+N//2)] if j+N//2<N else np.r_[x[j+int(0.02*N):],x[:max(0,j+N//2-N)]+2*np.pi]
            yf=np.r_[y,y][j+int(0.02*N):j+N//2]
            k=np.argmax(xf>x[j]+0.001) if (xf>x[j]).any() else 0
            m=np.where((xf[:-1]<=x[j])&(xf[1:]>x[j]))[0]
            if len(m) and y[j]<=yf[m[-1]]+0.004: break
        dt=min(0.02,0.35*(ds/(spd+0.3)).min()*1.0,0.02)
        dt=max(dt,3e-4)
        b.step(dt)
    if log: print(f"d={d} a={a} frames={len(fr)} t={b.t:.3f} over={over} {time.time()-t0:.1f}s ymax={y.max():.3f} ymin={y.min():.3f} umax={u.max():.2f}",flush=True)
    return fr
if __name__=="__main__":
    d=float(sys.argv[1]); a=float(sys.argv[2]); N=int(sys.argv[3]) if len(sys.argv)>3 else 320
    fr=run(d,a,N,log=True)
    np.savez(f"run_{d}_{a}.npz",t=np.array([f[0] for f in fr]),x=np.array([f[1] for f in fr]),y=np.array([f[2] for f in fr]),u=np.array([f[3] for f in fr]),v=np.array([f[4] for f in fr]),d=d,a=a)
