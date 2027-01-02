"""lote.py PARTE N [nomes...] : mede cada atleta e guarda os números em /root/work/lote/<nome>.npz"""
from cores import *
from pelo import completa
from iris import razao
LW_,LH_=40,56
RIM,RIM_A,RIM_Y=65,2.4,7.35
import json
FP=json.load(open('/root/work/fp.json')) if os.path.exists('/root/work/fp.json') else None
def frente(q):
    """plano da frente do molde (z,y) -> foto: giro dos olhos e uma escala por eixo (como HumanPortrait._front)"""
    ids=[i for i in FP if i<468]; at=AT; ang=np.arctan2(*(q[473]-q[468])[::-1]); c,s=np.cos(-ang),np.sin(-ang); R=np.array([[c,-s],[s,c]])
    a=np.stack([-at[ids,2],-at[ids,1]],1); b=q[ids]@R.T; cm,cp=a.mean(0),b.mean(0); S=((a-cm)*(b-cp)).sum(0)/((a-cm)**2).sum(0)
    return cm,cp,S,ang
def para_foto(m,z,y):
    cm,cp,S,ang=m; x=(np.stack([-z,-y],-1)-cm)*S+cp; c,s=np.cos(ang),np.sin(ang); return x@np.array([[c,-s],[s,c]]).T
def amostra1(img,p): return cv2.remap(img.astype('f4'),p[...,0].astype('f4')-.5,p[...,1].astype('f4')-.5,cv2.INTER_LINEAR,borderMode=cv2.BORDER_CONSTANT,borderValue=0)
def silhueta(k,al,hp,q):
    m=frente(q); ang=(np.arange(RIM)/(RIM-1)*2-1)*RIM_A; s=np.arange(30,125)*.02
    z=np.sin(ang)[:,None]*s; y=np.cos(ang)[:,None]*s+RIM_Y; p=para_foto(m,z,y); a=amostra1(al,p); h=amostra1(hp,p)
    reach=np.zeros(RIM); cut=False
    for i in range(RIM):
        body=0.
        for j in range(len(s)):
            x,yy=p[i,j]
            if yy<2:
                if abs(ang[i])<1.2 and body>=s[j]-.041: cut=True; reach[i]=-1
                break
            if x<1 or x>=511 or yy>=511 or (abs(ang[i])>1.9 and j+30>75): break
            if a[i,j]>.45:
                body=s[j]
                if h[i,j]>.4: reach[i]=body
        if reach[i]>=0 and abs(ang[i])<1.25: reach[i]=body
    if cut: reach[reach<0]=reach.max()
    r=np.pad(reach,1,mode='edge'); reach=(r[:-2]+r[1:-1]+r[2:])/3
    for i in range(RIM//2):
        j=RIM-1-i; most=max(reach[i],reach[j])
        if min(reach[i],reach[j])<most*.6: reach[i]=reach[j]=most
    c,sn=np.cos(-m[3]),np.sin(-m[3]); R=np.array([[c,-sn],[sn,c]]); eye=(q[468]+q[473])/2; c0=para_foto(m,np.array(0.),np.array(RIM_Y))
    queixo=((q[152]-eye)@R.T)[1]/m[2][1]; olho=((eye-c0)@R.T)[1]/m[2][1]
    # pescoço: a menor meia largura abaixo do queixo
    chin=q[152]; c,sn=np.cos(m[3]),np.sin(m[3]); down=np.array([-sn,c]); side=np.array([c,sn]); nar=[]
    for row in range(-12,17):
        o=chin+down*m[2][1]*.03*row; half=[]; ok=True
        for g in (1,-1):
            n=np.arange(220); x=o+side*(n[:,None]*.01*m[2][0]*g); v=amostra1(al,x); bad=np.where((v<.5)|(x[:,0]<1)|(x[:,1]<1)|(x[:,0]>=511)|(x[:,1]>=511))[0]
            e=bad[0] if len(bad) else 220; half.append(e*.01); ed=o+side*((e-6)*.01*m[2][0]*g)
            if e>=220 or amostra1(hp,ed[None])[0]>.35: ok=False
        if ok and min(half)>.35: nar.append(sum(half)/2)
    nar.sort(); pesc=nar[1] if len(nar)>=5 else 0.
    # até onde o cabelo solto desce de cada lado
    queda=[7.2,7.2]
    yy=np.linspace(9.75,5.3,224); zz=np.linspace(1.9,-1.9,192); Z,Y=np.meshgrid(zz,yy); p=para_foto(m,Z,Y); h=sm(.55,.85,amostra1(hp,p))*sm(.6,.95,amostra1(al,p)); h[(Y<7)&(abs(Z)<.75)]=0
    for j,sel in enumerate((Z>.62,Z<-.62)):
        r=(h*sel).sum(1); on=np.where(r>3)[0]
        if len(on): queda[j]=min(7.2,yy[on[-1]])
    return reach,cut,queixo,olho,pesc,queda,h.sum()/h.size
def franja(hair):
    f=cv2.resize(hair.astype('f4'),(LW_,LH_),interpolation=cv2.INTER_AREA); out=np.full(LW_,8.2)
    for x in range(LW_):
        low=-1
        for y in range(LH_//2):
            if f[y,x]>.5: low=y
            elif low>=0: break
        if low>=0: out[x]=8.45-2.5*(low+1)/LH_
    return out
def mede(k):
    o=le(k); e=pele(k,o); a=foto(k); al=a[...,3]/255; s=np.load(f'/root/work/seg/{k}.npz')['m'].astype('f4').transpose(1,2,0)/255
    hp=cv2.resize(s[...,1],(512,512),interpolation=cv2.INTER_LINEAR); q=pts(k)[:,:2]
    flat=a[...,:3]*al[...,None]+np.array([0x96,0x8f,0x8b])*(1-al[...,None]); g=flat@np.array([.1,.6,.3]); sig=cv2.resize(g.astype('f4'),(8,8),interpolation=cv2.INTER_AREA)
    bd,lado,up=completa(e); half=(bd+bd[:,::-1])/2
    F=cv2.resize(e['F'].astype('f4'),(28,40),interpolation=cv2.INTER_AREA)
    w=e['conf']; lo=np.log(np.clip(e['alb'],.02,3)); wl=cv2.resize(w.astype('f4'),(112,160),interpolation=cv2.INTER_AREA); L=cv2.resize((lo*w[...,None]).astype('f4'),(112,160),interpolation=cv2.INTER_AREA)/np.maximum(wl,1e-3)[...,None]
    reach,cut,qx,ol,pe,qd,fios=silhueta(k,al,hp,q); fr=franja(e['hair'])
    h,hl,n=cabelo(k); ir=razao(k); bc,bl=barbac(k,e)
    N=lambda x: np.full(3,np.nan) if x is None else np.asarray(x)
    np.savez_compressed(f'/root/work/lote/{k}.npz',tom=e['A'],gl=e['gl'],F=F,barba=half[:,:28],lado=lado,up=up,hair=cv2.resize(hp,(128,128),interpolation=cv2.INTER_AREA),sig=sig,alb=L.astype('f2'),conf=wl.astype('f2'),
        reach=reach,cut=cut,queixo=qx,olho=ol,pescoco=pe,queda=qd,fios=fios,franja=fr,cabelo=N(h),cabelo_claro=N(hl),n_cabelo=n,iris=np.full(9,np.nan) if ir is None else ir,barba_c=N(bc),barba_l=N(bl),
        tex=float((e['beard']*e['see']).sum()/max(1,e['see'].sum())))
if __name__=='__main__':
    i,n=int(sys.argv[1]),int(sys.argv[2]); ks=sys.argv[3:] or [os.path.basename(f)[:-4] for f in sorted(__import__('glob').glob('/root/work/malhas/*.bin')) if not os.path.basename(f).startswith('_')]
    import time; t=time.time()
    for k in ks[i::n]:
        if os.path.exists(f'/root/work/lote/{k}.npz') and not sys.argv[3:]: continue
        try: mede(k)
        except Exception as x: print(k,'ERRO',type(x).__name__,x,flush=True)
    print('feito',len(ks[i::n]),round(time.time()-t),'s')
