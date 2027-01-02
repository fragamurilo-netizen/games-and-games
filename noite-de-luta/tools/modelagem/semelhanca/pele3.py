"""Pele sem a luz do estúdio, 3ª versão: a barba sai da textura do fio, a sombra larga sai da pele."""
from pele2 import *
from barba_t import textura
LOWER=sm(.555,.62,vv); 
SIDEB=sm(.40,.50,vv)*sm(.13,.19,uu)            # costeleta
MOUTH_IN=poly(LIPS,W,H,0,1.0)
NOSTR=np.clip(poly(NOSE[0],W,H,0,2.),0,1)
ZONA=np.clip(np.maximum(LOWER*(1-MOUTH_IN),SIDEB)*(1-NOSTR),0,1)
SOCK=np.clip(sum(poly(q,W,H,0,3.5) for q in ([46,53,52,65,55,133,173,157,158,159,160,161,246,33],[276,283,282,295,285,362,398,384,385,386,387,388,466,263])),0,1)
BAG=np.clip(sum(poly(q,W,H,0,5.) for q in ([33,7,163,144,145,153,154,155,133,243,112,26,22,23,24,110,25,130],[263,249,390,373,374,380,381,382,362,463,341,256,252,253,254,339,255,359])),0,1)
def barba(l,c,T,geo,classe=None):
    lb=cv2.GaussianBlur(l.astype('f4'),(0,0),2.0); q=cv2.GaussianBlur((c[...,0]/np.maximum(c[...,2],.2)).astype('f4'),(0,0),2.0)
    tex=sm(.11,.22,T); dark=sm(.92,.55,lb); gold=sm(.90,.66,q)*sm(1.5,1.0,lb)
    p=tex*np.maximum(dark,gold*.9)
    solid=sm(.42,.22,lb)*sm(.07,.13,T); p=np.maximum(p,solid)          # barba preta cheia: dentro dela quase não há contraste
    return p*ZONA
def fecha(p,w):
    """densidade lisa: média local, sem buraco nem ilha"""
    a,b=nblur(p,np.clip(w,0,1)+1e-4,6.0); m=sm(.18,.62,a)
    k=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(17,17)); m=cv2.morphologyEx(m.astype('f4'),cv2.MORPH_CLOSE,k); m=cv2.morphologyEx(m,cv2.MORPH_OPEN,k)
    return cv2.GaussianBlur(m,(0,0),3.0)*np.clip(ZONA*1.3,0,1)
def pele(k,o=None,gate=1.):
    o=o or le(k); I,al,fr=o['I'],o['al'],o['fr']; hair=o['seg'][...,1]; face=o['seg'][...,3]
    A,gl=tom_brilho(I,al,fr,face)
    T=textura(I,A)
    for volta in range(2):
        den=DU*A+gl*GU; dif=(DU*A@Lw)/(den@Lw+1e-5)
        S=np.maximum(I-gl*GU*.97,I*.10); rho=S/np.maximum(DU*A,1e-4); l=rho@lw
        c=rho/np.maximum(l[...,None],.02); kc=sm(.58,.95,dif)*sm(.05,.35,l)
        c=1+(np.clip(c,.55,1.6)-1)*kc[...,None]; rho=c*l[...,None]
        geo=sm(.22,.45,fr)*sm(.9,.99,al)*VA; feat=np.maximum(BROWM,EYES_SOFT)
        conf=geo*np.maximum(sm(.40,.72,dif),feat*sm(.22,.40,dif))
        see=geo*sm(.30,.60,dif)*(1-sm(.3,.6,hair)*(vv<.5))
        pb=barba(l,c,T,geo); fur=fecha(pb,see)*gate
        skin=conf*(1-FE)*(1-np.clip(fur*1.8,0,1))*(1-sm(.1,.4,hair))
        lo=np.log(np.clip(rho,.012,3)); F=np.zeros_like(lo)
        for s,kL,kC in ((44,1.,.80),(18,.62,.40)):
            x=np.clip(lo-F,-1.1,.6); b,_=nblur(x,np.clip(skin,0,1),s); bl=(b@lw)[...,None]; F=F+bl*kL+(b-bl)*kC
        if volta==0:
            # o tom vem da pele que sobrou depois da correção larga: a barba e a sombra não puxam mais
            l=np.exp(lo@lw-F@lw); 
    lo=lo-F
    ll=lo@lw; hi=np.maximum(0,ll-.05); lo=lo-(hi*.65*(1-.6*FE))[...,None]
    ll=lo@lw; cc=lo-ll[...,None]; lo=lo-cc*(sm(.03,.25,hi)*.7)[...,None]
    # órbita: a sombra embaixo do osso da sobrancelha é luz, o fio dela não é
    ll=lo@lw; up=np.maximum(0,np.log(.80)-ll); lift=up*(.72*SOCK+.45*BAG*(1-SOCK)); lo=lo+lift[...,None]
    cc=lo-(lo@lw)[...,None]; lo=lo-cc*(.55*np.maximum(SOCK,BAG*.6))[...,None]
    # raiz do cabelo na testa: a sombra fica leve, para não desenhar um risco
    ll=lo@lw; rz=sm(.02,.18,hair)*(vv<.38); lo=lo+(np.maximum(0,-.10-ll)*.75*rz)[...,None]
    alb=np.exp(lo)
    m=1-cv2.dilate(EYEM,np.ones((3,3)))
    fill=enche(alb*1.0,m*conf.clip(0,1)+1e-4*0,(1.5,3,6,12,24)); alb=alb*m[...,None]+(1-m[...,None])*np.minimum(fill,1.)*.72
    hk=sm(.06,.42,hair)*(1-sm(.33,.37,vv)*sm(.20,.16,uu))
    earm=sm(.28,.33,uu); conf2=conf*(1-hk)*(1-.65*earm)
    return dict(alb=alb,conf=conf2,beard=fur*(1-earm),A=A,gl=gl,l=l,dif=dif,F=F,hair=hair,I=I,face=face,geo=geo,T=T,see=see,c=c)
if __name__=='__main__':
    ims=[]
    for k in sys.argv[2:]:
        e=pele(k); print(k,'tom',(srgb(e['A'])*255).round()[::-1],'brilho',round(float(e['gl']),2)); ims.append(np.vstack(ver(e)))
    rows=[np.hstack(ims[i:i+8]) for i in range(0,len(ims),8)]
    while rows[-1].shape[1]<rows[0].shape[1]: rows[-1]=np.hstack([rows[-1],np.zeros_like(ims[0])])
    cv2.imwrite(sys.argv[1],cv2.resize(np.vstack(rows),None,fx=.55,fy=.55,interpolation=cv2.INTER_AREA))
