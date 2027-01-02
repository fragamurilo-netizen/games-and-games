# Fatora a luz do estúdio: I[k,i,c] = A[k,c]*D[i,c] + g[k]*G[i,c] (A cor da pele, g brilho de cada um)
from proto import *
z=np.load('/root/work/todos_uv.npz'); A_=z['a'].astype('f4'); S=z['s'].astype('f4')/255; K=z['k']; n,h,w,_=A_.shape
I=A_[...,:3]; al=A_[...,3]; face=S[...,2]; Lw=np.array([.0722,.7152,.2126],'f4')
def box(v0,v1,u0,u1): return (slice(int(v0*h),int(v1*h)),slice(int(u0*w),int(u1*w)))
T0=np.median(np.concatenate([I[(slice(None),)+b].reshape(n,-1,3) for b in [box(.50,.60,.33,.42),box(.50,.60,.58,.67)]],1),1)
ty=T0@Lw
chin=np.median(I[(slice(None),)+box(.80,.86,.45,.55)].reshape(n,-1,3),1)@Lw/ty; beard=chin<.66
yy=(np.arange(h)+.5)/h
W=((face>.85)&(al>.97)).astype('f4'); W[np.ix_(beard,yy>.58)]=0
# só pontos com gente bastante
ok=W.sum(0)>40; idx=np.where(ok.ravel())[0]; print('pontos',len(idx),'limpos',(~beard).sum())
Y=I.reshape(n,-1,3)[:,idx]; W0=W.reshape(n,-1)[:,idx]
A=T0.copy(); g=np.ones(n,'f4'); D=np.ones((len(idx),3),'f4'); G=np.zeros((len(idx),3),'f4'); H_=np.ones_like(W0)
# região que define a escala: bochecha sem brilho
uv=np.stack([(idx%w+.5)/w,(idx//w+.5)/h],1); ref=((abs(uv[:,0]-.5)>.08)&(abs(uv[:,0]-.5)<.17)&(uv[:,1]>.50)&(uv[:,1]<.60))
for it in range(14):
    ww=W0*H_
    # campos D,G por ponto e canal: mínimos quadrados 2x2
    for c in range(3):
        a=A[:,c:c+1]; b=g[:,None]
        saa=(ww*a*a).sum(0)+1e-3; sbb=(ww*b*b).sum(0)+1e-2; sab=(ww*a*b).sum(0); sya=(ww*a*Y[...,c]).sum(0); syb=(ww*b*Y[...,c]).sum(0)
        det=saa*sbb-sab**2; D[:,c]=(sya*sbb-syb*sab)/det; G[:,c]=np.maximum(0,(syb*saa-sya*sab)/det)
        D[:,c]=np.where(G[:,c]==0,sya/saa,D[:,c])
    D=np.clip(D,.02,3); s=np.median(D[ref],0); D/=s; A*=s
    # cor e brilho de cada atleta
    for c in range(3): A[:,c]=(ww*D[None,:,c]*(Y[...,c]-g[:,None]*G[None,:,c])).sum(1)/((ww*D[None,:,c]**2).sum(1)+1e-3)
    R=Y-A[:,None]*D[None]; gg=(G**2).sum(1)
    g=np.clip((ww[...,None]*R*G[None]).sum((1,2))/((ww*gg[None]).sum(1)+1e-4),0,4); g/=np.median(g)
    E=((Y-A[:,None]*D[None]-g[:,None,None]*G[None])@Lw)/(A@Lw)[:,None]
    sc=np.median(np.abs(E[W0>0]))*1.48; u=E/(1.5*sc); H_=1/np.maximum(1,np.abs(u)); H_=np.where(u<-1,H_*.4,H_)
    if it%4==1 or it==13: print(it,'resto',round(float(sc),4),'brilho',np.percentile(g,[5,50,95]).round(2))
Df=np.full((h*w,3),np.nan,'f4'); Gf=Df.copy(); Df[idx]=D; Gf[idx]=G; Df=Df.reshape(h,w,3); Gf=Gf.reshape(h,w,3)
np.savez('/root/work/luz.npz',D=Df,G=Gf,cnt=W.sum(0),A=A,g=g,K=K,beard=beard)
f=lambda m,s: np.clip(np.nan_to_num(m)*s,0,255).astype('uint8')
cv2.imwrite('/root/work/out/luz.png',cv2.resize(np.hstack([f(Df,150),f(Gf,255*3)]),None,fx=5,fy=5,interpolation=cv2.INTER_CUBIC))
