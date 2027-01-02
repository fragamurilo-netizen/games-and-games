"""Mapa da barba completo (28×40 por lado, simétrico), com a lateral que a foto de frente não vê."""
from pele3 import *
GW,GH=56,80
gv=((np.arange(GH)+.5)/GH); gx=abs((np.arange(GW)+.5)/GW-.5)
def completa(e):
    """densidade da barba em 56×80 (meia resolução do mapa antigo), lados casados"""
    w=cv2.resize((e['see']*(1-sm(.20,.24,uu)*np.ones((H,1)))).astype('f4'),(GW,GH),interpolation=cv2.INTER_AREA)
    f=cv2.resize((e['beard']*e['see']).astype('f4'),(GW,GH),interpolation=cv2.INTER_AREA)/np.maximum(w,.03)*sm(.03,.15,w)
    # os dois lados do rosto dizem a mesma coisa: fica a média de quem foi visto
    wf=w[:,::-1]; ff=f[:,::-1]; s=(f*w+ff*wf)/np.maximum(w+wf,1e-3); ws=np.maximum(w,wf)
    sym=.35*f*sm(.1,.4,w)+(1-.35*sm(.1,.4,w))*s
    # perfil da borda vista
    band=(gx>.105)&(gx<.165); q=(s*ws)[:,band].sum(1)/np.maximum(ws[:,band].sum(1),.05); q=q*sm(.05,.3,ws[:,band].mean(1)); q=cv2.GaussianBlur(q.astype('f4')[:,None],(1,0),0,sigmaY=1.5)[:,0]
    have=(gv>.60)&(gv<.86)
    lado=float(np.clip(q[have].max(),0,1)); 
    # linha de cima da barba na bochecha
    up=.66
    if lado>.15:
        on=np.where((q>lado*.5)&(gv>.50))[0]; up=float(np.clip(gv[on[0]],.52,.80)) if len(on) else .66
    out=sym*(ws>.02)
    for c in range(GW):
        x=gx[c]
        if x<.13: continue
        # bochecha: quase reta até a costeleta, que sobe na frente da orelha (a orelha do molde começa em .40)
        U=up+(.615-up)*float(sm(.15,.27,x)); U=U+(.385-U)*float(sm(.300,.352,x))
        L=.915-.105*(x/.36)**2
        fundo=1-sm(.0,.022,x-(.398-.045*sm(.58,.76,gv)))
        d=lado*sm(U-.02,U+.03,gv)*(1-sm(L-.02,L+.03,gv))*fundo
        k=float(sm(.135,.175,x)); out[:,c]=out[:,c]*(1-k)+np.maximum(d,0)*k
    # embaixo do queixo a foto não vê: a barba do queixo continua para o pescoço
    r=int(.835*GH); base=out[r-3:r+1].max(0)
    for y in range(r+1,GH): out[y]=np.maximum(out[y],base*(1-sm(.895,.945,gv[y]+.10*(gx/.36)**2)))
    out=cv2.GaussianBlur(cv2.morphologyEx(out.astype('f4'),cv2.MORPH_CLOSE,np.ones((5,5))),(0,0),.6)
    out*=(1-sm(.93,.99,gv))[:,None]
    return np.clip(out,0,1),lado,up
if __name__=='__main__':
    ims=[]
    for k in sys.argv[2:]:
        e=pele(k); m,l,u=completa(e); print(k,round(l,2),round(u,3)); ims.append(np.vstack([cv2.resize(ver(e)[1],(224,320)),cv2.applyColorMap((cv2.resize(m.astype('f4'),(224,320))*255).astype('uint8'),cv2.COLORMAP_VIRIDIS)]))
    rows=[np.hstack(ims[i:i+8]) for i in range(0,len(ims),8)]
    cv2.imwrite(sys.argv[1],np.vstack(rows))
