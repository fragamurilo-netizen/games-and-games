"""Converte as simulações (bem.py) na tabela de perfis do jogo: camadas x linhas (fase) x colunas x (x,y,u,v).
x,y em alturas de onda (H), u,v em sqrt(gH), referencial da água parada, x relativo à crista de referência.
Fase p: -1..0 armando, 0..1 lábio caindo (0 = face vertical, 1 = lábio toca), 1..2 tubo fechando, 2..3 espumeiro."""
import numpy as np, json, sys
COLS=(88,112,24); N=sum(COLS); PRE,OV,CO,BO=48,56,40,16; ROWS=PRE+OV+CO+BO
WB,WF=5.0,4.6
def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def resample(x,y,u,v,ia,ib):
    """âncoras: C (borda de trás), A (ponta/crista), B (cavado), D (borda da frente)"""
    s=np.r_[0,np.cumsum(np.hypot(np.diff(x),np.diff(y)))]
    def seg(i0,i1,n,pw0,pw1,end):
        t=np.linspace(0,1,n,endpoint=end); 
        if pw0: t=1-(1-t)**pw0
        return s[i0]+(s[i1]-s[i0])*t
    q=np.r_[seg(0,ia,COLS[0],1.7,0,False),seg(ia,ib,COLS[1],0,0,False),seg(ib,len(x)-1,COLS[2],0,0,True)]
    if True: # frente: mais denso perto do cavado
        t=np.linspace(0,1,COLS[2]); q[-COLS[2]:]=s[ib]+(s[-1]-s[ib])*t**1.4
    return np.stack([np.interp(q,s,f) for f in (x,y,u,v)],1)
def load(f):
    r=np.load(f); T=r['t']; n=len(T); sp=np.hypot(r['u'],r['v']).max(1)
    last=[i for i in range(n) if sp[i]<2.6][-1]
    i0=next(i for i in range(n) if (np.diff(r['x'][i])<0).any())
    H=r['y'][i0].max()-r['y'][i0].min(); sH=np.sqrt(H)
    # velocidade de referência da crista: entre armar e virar
    cx=np.array([r['x'][i][np.argmax(r['y'][i])] for i in range(n)]);
    sel=(T>T[i0]-1.5)&(T<T[i0]); c=np.polyfit(T[sel],cx[sel],1)[0]
    xref0=r['x'][i0][np.argmax(r['y'][i0])]
    # referência = parede da onda à meia altura (a face fica em x=0); a velocidade dela é a do jogo
    def wall(i):
        x,y=r['x'][i],r['y'][i]; X=np.r_[x,x+2*np.pi]; Y=np.r_[y,y]; a=int(np.argmax(y)); b=a+int(np.argmin(Y[a:a+len(x)])) if True else 0
        b=a+int(np.argmin(Y[a:a+len(x)//2])); mid=(Y[a]*.35+Y[b]*.65); k=np.where((Y[a:b]>=mid)&(Y[a+1:b+1]<mid))[0]
        k=a+(k[-1] if len(k) else (b-a)//2); return X[k]
    wx=np.array([wall(i) for i in range(last+1)]); wx=np.unwrap(wx,period=2*np.pi)
    pf=np.polyfit(T[:last+1]-T[i0],wx,6); cw=np.polyval(np.polyder(pf),0)/sH; ce=np.polyval(np.polyder(pf),T[last]-T[i0])/sH
    print(f,'c crista',round(c/sH,3),'c parede',round(cw,3),'no toque',round(ce,3)); c=cw*sH; xref0=0
    info=dict(H=float(H),d=float(r['d']),c=float(c/sH),T_ov=float((T[last]-T[i0])/sH),T_pre=float(T[i0]/sH),Hd=float(H/r['d']))
    def frame(t):
        i=int(np.clip(np.searchsorted(T,t),1,last)); w=np.clip((t-T[i-1])/(T[i]-T[i-1]+1e-12),0,1)
        g=lambda k:r[k][i-1]*(1-w)+r[k][i]*w
        x,y,u,v=g('x'),g('y'),g('u'),g('v'); ref=np.polyval(pf,t-T[i0])
        X=np.r_[x-2*np.pi,x,x+2*np.pi]; Y,U,V=(np.r_[f,f,f] for f in (y,u,v))
        X=(X-ref)/H; Y=Y/H; U=U/sH; V=V/sH
        m=(X>-WB-.6)&(X<WF+.6)
        a,b=np.where(m)[0][[0,-1]]; X,Y,U,V=X[a:b+1],Y[a:b+1],U[a:b+1],V[a:b+1]
        w=smooth(-WB,-WB*.45,X)*(1-smooth(WF*.35,WF,X)); Y,U,V=Y*w,U*w,V*w
        k=(X>=-WB)&(X<=WF); a,b=np.where(k)[0][[0,-1]]
        X,Y,U,V=X[a:b+1],Y[a:b+1],U[a:b+1],V[a:b+1]; X[0]=-WB;X[-1]=WF;Y[0]=Y[-1]=0;U[0]=U[-1]=V[0]=V[-1]=0
        near=np.abs(X)<3.0
        # A: média suave dos pontos mais rápidos (vira a ponta do lábio)
        uu=np.where(near,U,-9); ww=np.exp((uu-uu.max())/0.03); ia=int(round((ww*np.arange(len(X))).sum()/ww.sum()))
        if (np.diff(X)<0).any(): 
            j=np.where(np.r_[np.diff(X)<0,False])[0][0]; ia=j
        rest=np.arange(len(X))>ia; ib=int(np.argmin(np.where(rest&(X<3.2),Y,9)))
        # cavado: ponto bem à frente, estável
        return resample(X,Y,U,V,ia,max(ib,ia+6))
    fr=[frame(T[i0]*(k/PRE)) for k in range(PRE)]+[frame(T[i0]+(T[last]-T[i0])*k/(OV-1)) for k in range(OV)]
    return np.array(fr),info
def bore(P1,h,ang,toe,xa=-.75):
    """perfil do espumeiro com as mesmas colunas: costas suaves, frente turbulenta inclinada"""
    n=len(P1); out=P1.copy(); a,b=COLS[0],COLS[0]+COLS[1]
    xb=toe; yb=P1[b,1]*.75
    q=P1[:a,0]; t=(q-q[0])/(q[-1]-q[0]); 
    X=-WB+(WB+xa)*t**1.0; sh=np.exp(-((X-xa)/1.9)**2)
    out[:a,0]=X; out[:a,1]=h*sh*smooth(-WB,-WB*.4,X)
    t=np.linspace(0,1,COLS[1],endpoint=False); 
    yy=h+(yb-h)*(t**ang); 
    out[a:b,0]=xa+(xb-xa)*(t**.85); out[a:b,1]=yy
    t=np.linspace(0,1,COLS[2]); out[b:,0]=xb+(WF-xb)*t**1.4; out[b:,1]=yb*(1-smooth(0,1,t))
    out[:,2]=np.clip(out[:,1],0,1)*1.0; out[:,3]=0
    out[a:b,2]=0.95*(1-t0(COLS[1])*.5)
    return out
def t0(n): return np.linspace(0,1,n,endpoint=False)
def finish(fr,soft=0.0):
    P1=fr[-1]; B1=bore(P1,.50,1.2,.95); B2=bore(P1,.40,1.05,1.3)
    col=[]
    for k in range(1,CO+1):
        t=k/CO; e=t*t*(3-2*t)
        # o tubo anda para a frente enquanto fecha; o teto desce antes de a parede sumir
        n=len(P1); j=np.arange(n); a,b=COLS[0],COLS[0]+COLS[1]
        w=np.full((n,1),e)
        col.append(P1*(1-w)+B1*w)
    bo=[B1*(1-k/BO)+B2*(k/BO) for k in range(1,BO+1)]
    return np.concatenate([fr,np.array(col),np.array(bo)])
L=[];I=[]
for f in ('run_0.7_0.32','run_0.5_0.22','run_0.35_0.24'):
    fr,i=load(f+'.npz'); L.append(finish(fr)); i['fonte']=f; I.append(i)
# camada 0: onda gorda; a crista esfarela (derramante): do quase vertical direto ao espumeiro
s=L[0].copy(); B1=bore(s[PRE+OV-1],.66,1.0,.75,-.55); k0=PRE-10
for r in range(k0,ROWS):
    t=(r-k0)/(PRE+OV+CO*.4-k0); e=float(smooth(0,1,t)); tgt=B1 if r<PRE+OV+CO else s[r]
    s[r]=L[0][k0]*(1-e)+B1*e
    if r>=PRE+OV+CO*.4: e2=float(smooth(PRE+OV+CO*.4,ROWS-1,r)); s[r]=B1*(1-e2)+L[0][-1]*e2
i0=dict(I[0]); i0['fonte']='derramante'
A=np.array([s]+L,dtype=np.float32)
# alisa um pouco entre fases e colunas (a borda do jato fica)
K=np.array([1,2,1.])/4
B=A.copy(); B[:,1:-1]=K[0]*A[:,:-2]+K[1]*A[:,1:-1]+K[2]*A[:,2:]; A=B
A.tofile('perfis.bin'); json.dump(dict(camadas=4,linhas=ROWS,colunas=N,cols=COLS,pre=PRE,ov=OV,co=CO,bo=BO,wb=WB,wf=WF,info=[i0]+I),open('perfis.json','w'),indent=1)
print(A.shape,A.nbytes); print(json.dumps([i0]+I,indent=0))
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
fig,ax=plt.subplots(4,2,figsize=(16,13))
for l in range(4):
    for k,r in enumerate(range(0,PRE+OV,8)): ax[l,0].plot(A[l,r,:,0],A[l,r,:,1],lw=.8,marker='.',ms=1.5)
    for r in range(PRE+OV-1,ROWS,7): ax[l,1].plot(A[l,r,:,0],A[l,r,:,1],lw=.8)
    for q in (0,1): ax[l,q].set_aspect('equal'); ax[l,q].set_xlim(-2.5,2.5)
plt.tight_layout(); plt.savefig('perfis.png',dpi=60)
