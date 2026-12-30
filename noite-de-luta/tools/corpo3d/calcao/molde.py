# Prepara o corpo do molde e a grade da bermuda para a simulação de pano no Blender.
import sys, os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../escultura'))
from lugar import em, JOGO, REPO
import numpy as np
from scipy.interpolate import griddata
from scipy.ndimage import gaussian_filter
from hm import HM
h=HM()
EASE=float(sys.argv[1]) if len(sys.argv)>1 else .34
OUT=sys.argv[2] if len(sys.argv)>2 else em('entrada.npz')
M=int(sys.argv[3]) if len(sys.argv)>3 else 130
TOP,HEM,TC=-.205,.945,.245
yof=lambda t: np.where(t<0,.486-5.404*t,.486-4.181*t)
tof=lambda y: np.where(y>.486,(.486-y)/5.404,(.486-y)/4.181)
def eixo(t):
    t=np.asarray(t,float)
    return np.where(t<0,.17-1.2*t,.17+.28*np.minimum(t,.5)), .89+.62*np.maximum(t,0)
# Raio da perna justa em volta do eixo, por ângulo e altura.
q=np.unique(h.rpos[h.info['parts']['body'][0]:h.info['parts']['body'][1]]); p=h.pos[q]
p=p[(p[:,1]<2.2)&(p[:,1]>-3.9)&(p[:,2]>-.02)&(np.abs(p[:,2])<2.6)]
# mãos ficam mais longe que 2,6 no molde
t=tof(p[:,1]); xc,zc=eixo(t); u=np.arctan2(p[:,2]-zc,p[:,0]-xc); r=np.hypot(p[:,2]-zc,p[:,0]-xc)
NU,NT=256,200
U=(np.arange(NU)+.5)/NU*2*np.pi-np.pi; T=np.linspace(-.34,1.02,NT)
pts=np.concatenate([np.c_[u+k*2*np.pi,t*2.2] for k in (-1,0,1)]); val=np.concatenate([r]*3)
gu,gt=np.meshgrid(U,T*2.2)
R=griddata(pts,val,(gu,gt),method='linear'); bad=np.isnan(R)
R[bad]=griddata(pts,val,(gu,gt),method='nearest')[bad]
R=gaussian_filter(R,(1.5,3),mode=('nearest','wrap'))
# Contorno que o pano enxerga: o máximo da vizinhança, sem entrar no sulco.
def raio(uu,tt):
    fu=((uu+np.pi)/(2*np.pi)*NU-.5)%NU; ft=np.clip((tt-T[0])/(T[1]-T[0]),0,NT-1.001)
    i=np.floor(fu).astype(int); a=fu-i; j=np.floor(ft).astype(int); b=ft-j; i2=(i+1)%NU; i%=NU
    return (R[j,i]*(1-a)+R[j,i2]*a)*(1-b)+(R[j+1,i]*(1-a)+R[j+1,i2]*a)*b
def ponto(uu,tt,extra):
    xc,zc=eixo(tt); rr=raio(uu,tt)+extra
    return np.stack([xc+rr*np.cos(uu),yof(tt),zc+rr*np.sin(uu)],-1)
def folga(uu,tt):
    fall=np.clip(tt/HEM,0,1); free=np.clip((fall-.0)/.97,0,1); free=free*free*(3-2*free)
    outer=np.clip((np.sin(uu)+.94)/.98,0,1); outer=outer*outer*(3-2*outer)
    s=.05+(.30+.70*outer)*EASE*(.16+.84*free)
    w=np.clip((tt-TOP-.075)/.12,0,1); w=w*w*(3-2*w)
    return .035*(1-w)+w*s
# Frente e costas no plano do meio.
trunk=h.pos[q]; trunk=trunk[(np.abs(trunk[:,2])<.06)&(trunk[:,1]>-.7)&(trunk[:,1]<2.4)]
def meio(tt,frente):
    s=trunk[(trunk[:,0]>.2)==frente]; s=s[np.argsort(s[:,1])]
    return np.interp(yof(np.atleast_1d(tt)),s[:,1],s[:,0])
ROWS_T=int(M*.30); ROWS_L=int(M*.78); K=int(M*.42)
tt=np.linspace(TOP,TC,ROWS_T)
tm=np.linspace(TOP,.20,60); from scipy.ndimage import gaussian_filter1d
xf=np.interp(tt,tm,gaussian_filter1d(meio(tm,True),4)); xb=np.interp(tt,tm,gaussian_filter1d(meio(tm,False),4))
verts=[]; mat=[]  # posição, (u,t,lado)
def add(P,u,t,s):
    verts.append(P); mat.append((u,t,s)); return len(verts)-1
xc,zc=eixo(tt)
low=np.clip((tt-.0)/.2,0,1)
uf=np.arctan2(-zc,xf+.06-xc); ub=np.arctan2(-zc,xb-.06-xc)+2*np.pi
grid={}
for i in range(ROWS_T):
    for s in (1,-1):
        us=np.linspace(uf[i],ub[i],M+1)
        P=ponto(us,np.full(M+1,tt[i]),folga(us,np.full(M+1,tt[i])))
        P[0]=[xf[i]+.06+.05*low[i],yof(tt[i]),0]; P[-1]=[xb[i]-.06-.05*low[i],yof(tt[i]),0]
        # Juntar o vizinho do meio para o painel nascer liso.
        for k in range(1,8):
            w=1-k/8; w=w*w*(3-2*w); P[k]=P[k]*(1-w)+np.array([P[0][0]-.012*(k),P[k][1],P[k][2]])*w; P[-1-k]=P[-1-k]*(1-w)+np.array([P[-1][0]+.012*k,P[-1-k][1],P[-1-k][2]])*w
        for j in range(M+1):
            if s==-1 and j in (0,M): grid[i,s,j]=grid[i,1,j]; continue
            x=P[j].copy(); x[2]=max(x[2],0.)*s; grid[i,s,j]=add(x,us[j],tt[i],s)
faces=[]
for i in range(ROWS_T-1):
    for s in (1,-1):
        for j in range(M):
            a,b,c,d=grid[i,s,j],grid[i,s,j+1],grid[i+1,s,j+1],grid[i+1,s,j]; faces.append((a,b,c,d) if s==1 else (a,d,c,b))
# Costura do entrepernas: de trás para a frente, no plano do meio.
i=ROWS_T-1; back=np.array(verts[grid[i,1,M]]); fro=np.array(verts[grid[i,1,0]]); crotch=[grid[i,1,M]]
for k in range(1,K):
    w=k/K; x=back*(1-w)+fro*w; x[1]=min(x[1],-.60)-.10*np.sin(np.pi*w); x[1]=yof(TC)*(1-min(1,4*w*(1-w)*1.6))+x[1]*min(1,4*w*(1-w)*1.6)
    crotch.append(add(x,ub[-1]+(uf[-1]+2*np.pi-ub[-1])*w,TC,0))
crotch.append(grid[i,1,0])
tl=np.linspace(TC,HEM,ROWS_L+1)[1:]
prev={s:[grid[i,s,j] for j in range(M+1)]+crotch[1:-1] for s in (1,-1)}
u0={s:np.array([mat[k][0] for k in prev[s][:M+1]]+list(np.linspace(ub[-1],uf[-1]+2*np.pi,K+1)[1:-1])) for s in (1,-1)}
n=M+K
for r_,t_ in enumerate(tl):
    for s in (1,-1):
        us=u0[1]; P=ponto(us,np.full(n,t_),folga(us,np.full(n,t_)))
        P[:,2]=np.maximum(P[:,2],.05)
        g=min(1,(r_+1)/12); g=g*g*(3-2*g); base=np.array([verts[k] for k in crotch[1:-1]])
        j=np.arange(M+1,n); P[j,0]=P[j,0]*g+base[:,0]*(1-g); P[j,2]=P[j,2]*g+base[:,2]*(1-g); P[j,1]=P[j,1]+(base[:,1]-yof(TC))*(1-g)
        lat=np.r_[np.arange(0,9),np.arange(M-8,M+1)]; dist=np.r_[np.arange(0,9),np.arange(8,-1,-1)]/9; low_=np.array([verts[grid[ROWS_T-1,1,q_]] for q_ in lat]); w=((1-dist)*(1-g))[:,None]
        P[lat,0]=P[lat,0]*(1-w[:,0])+low_[:,0]*w[:,0]; P[lat,2]=P[lat,2]*(1-w[:,0])+low_[:,2]*w[:,0]
        ids=[]
        for k in range(n):
            x=P[k].copy(); x[2]*=s; ids.append(add(x,us[k],t_,s))
        for k in range(n):
            a,b,c,d=prev[s][k],prev[s][(k+1)%n],ids[(k+1)%n],ids[k]; faces.append((a,b,c,d) if s==1 else (a,d,c,b))
        prev[s]=ids
V=np.array(verts); mat=np.array(mat,float); F=np.array(faces)
pin=np.clip(1-(mat[:,1]-(TOP+.060))/.018,0,1)
print('grade',V.shape,F.shape,'pinos',int((pin>.5).sum()))
bt=h.tri['body']; ids=h.rpos[bt]; ht=h.rpos[h.tri['head']]
# corpo: poses por ossos
names=h.info["bones"]
W=np.zeros((len(h.pos),4))
def grupo(b):
    n_=names[b]
    s=0 if n_.startswith('l-') or n_.endswith('_n') else 1
    return n_
gr={}
import collections
np.savez(OUT,V=V,F=F,mat=mat,pin=pin,B=h.pos,BF=ids,bones=h.bones,weights=h.w,names=np.array(names),jn=np.array(h.info['joints']),joints=h.joints)
