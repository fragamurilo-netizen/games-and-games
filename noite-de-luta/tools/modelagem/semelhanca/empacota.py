"""empacota.py SAIDA : junta as medidas de /root/work/lote num arquivo só de números (data/world/semelhanca3d.bin)."""
from pelo import *
import glob,json,zlib
sys.path.insert(0,'/root/work/scripts')
def ruled(q):
    a,b=q[468],q[473]; iod=np.linalg.norm(a-b); return (q-(a+b)/2)/iod
def pca(X,k,w=None,it=3):
    """componentes em int8, código em int8 (ou int16)"""
    m=X.mean(0) if w is None else (X*w).sum(0)/np.maximum(w.sum(0),1e-3)
    Y=X-m
    if w is not None: Y=np.where(w>.15,Y,0)
    for _ in range(it if w is not None else 1):
        U,S,Vt=np.linalg.svd(Y,full_matrices=False); C=U[:,:k]*S[:k]; R=C@Vt[:k]
        if w is not None: Y=np.where(w>.15,X-m,R)
    return m,C,Vt[:k],R+m,(S**2)[:k].sum()/(S**2).sum()
class Livro:
    def __init__(s): s.b=bytearray(); s.h={}
    def poe(s,nome,a,t):
        a=np.ascontiguousarray(a.astype({'u1':'u1','i1':'i1','i2':'<i2','f4':'<f4','i4':'<i4'}[t])); 
        while len(s.b)%4: s.b+=b'\0'
        s.h[nome]=[t,list(a.shape),len(s.b)]; s.b+=a.tobytes()
    def base(s,nome,X,k,w=None,cod='i1',info=''):
        m,C,B,R,ex=pca(X,k,w); top=abs(B).max(1)/127; span=abs(C).max(0)/(127 if cod=='i1' else 32767)
        Bi=np.round(B/top[:,None]); Ci=np.round(C/span); s.poe(nome+'_media',m,'f4'); s.poe(nome+'_base',Bi,'i1'); s.poe(nome+'_peso',top*span,'f4'); s.poe(nome+'_cod',Ci,cod)
        Rq=m+(Ci*(top*span))@Bi; print(f'{nome}: {k} medidas, explica {ex:.3f}, erro rms {np.sqrt(np.mean((Rq-X)[w>.15 if w is not None else slice(None)]**2)):.4f} máx {abs((Rq-X)[w>.15 if w is not None else slice(None)]).max():.3f}'); return Rq
    def grava(s,f):
        h=json.dumps(s.h,ensure_ascii=False,separators=(',',':')).encode(); 
        import zstandard
        z=zstandard.ZstdCompressor(level=19,write_content_size=True).compress(bytes(s.b)); 
        open(f,'wb').write(b'CPL1'+struct.pack('<3i',len(h),len(s.b),len(z))+h+z); print('arquivo',round((16+len(h)+len(z))/1024),'KB; aberto',round(len(s.b)/1024),'KB')
def corre(m):
    """máscara 128×128 em 4 níveis, por corridas: 2 bits de nível e 6 de comprimento"""
    q=np.clip(np.round(m*3),0,3).astype(int).ravel(); out=bytearray(); i=0
    ch=np.flatnonzero(np.diff(q))+1; ed=np.concatenate([[0],ch,[len(q)]])
    for a,b in zip(ed[:-1],ed[1:]):
        n=b-a
        while n>0: r=min(n,64); out.append((int(q[a])<<6)|(r-1)); n-=r
    return bytes(out)
yb=8.45-(np.arange(80)+.5)/80*2.5; zb=np.abs(((np.arange(28)+.5)/56-.5)*3.5) # altura no molde e ângulo em volta do rosto
def barbado(b,t):
    """a barba medida, só onde o tipo de barba deixa ter pelo"""
    b=np.clip(b,0,1).astype('f4').copy(); Y=yb[:,None]; A=zb[None]
    bigode=sm(6.58,6.66,Y)*sm(.62,.48,A); queixo=sm(6.60,6.50,Y)*sm(.50,.36,A); canto=sm(.55,.42,A)*sm(6.90,6.84,Y)
    if t==0: return b*0
    if t==1: b*=.40*np.where(canto>.5,1.,.65)
    elif t==2: b*=np.clip(bigode+.12,0,1)
    elif t==3: b*=np.clip(np.maximum(bigode,np.maximum(queixo,canto))+.16,0,1)
    elif t==4: b*=.62+.30*canto
    elif t==7: b*=1-.80*bigode
    if t in(5,6,7): # a cheia fecha na mandíbula inteira
        alto=6.80+.45*sm(.50,1.12,A) # a linha da bochecha desce da costeleta ao canto da boca
        c=sm(alto+.05,alto-.20,Y)*sm(.45,.62,A)*sm(1.30,1.16,A)*sm(6.10,6.22,Y); b=np.maximum(b,.86*c)
    mo=sm(6.60,6.67,Y)*sm(6.92,6.84,Y)*sm(.50,.34,A); b=np.maximum(b,mo*{2:.80,3:.55,4:.55,5:.82,6:.82}.get(t,0.))
    g=np.hstack([b,b[:,::-1]]); g=cv2.GaussianBlur(g,(0,0),1.1); return g[:,:28]
def main(saida):
    fs=sorted(glob.glob('/root/work/lote/*.npz')); K=[os.path.basename(f)[:-4] for f in fs]; Z=[dict(np.load(f)) for f in fs]; n=len(K); L=Livro(); print(n,'atletas')
    L.h['nomes']=K
    A=np.stack([z['tom'] for z in Z])[:,::-1]; L.poe('tom',np.clip(np.sqrt(np.clip(A,0,1))*65535/2,0,32767),'i2'); L.poe('brilho',np.clip(np.array([z['gl'] for z in Z])*60,0,255).round(),'u1')
    P=np.stack([ruled(pts(k)[:,:2]) for k in K]).reshape(n,-1); L.base('pontos',P,48,cod='i2')
    ol=np.stack([np.concatenate([pts(k)[468,:2],pts(k)[473,:2]]) for k in K]); L.poe('olhos',(ol*32).round(),'i2')
    L.poe('marca',np.stack([z['sig'] for z in Z]).reshape(n,-1).round().clip(0,255),'u1')
    F=np.stack([z['F'][...,::-1] for z in Z]).reshape(n,-1); L.base('larga',F,40)
    R=json.load(open('/root/work/rotulos_final.json')); OL=json.load(open('/root/work/olhos.json')); CB=np.load('/root/work/cabelo.npz',allow_pickle=True); ci={k:i for i,k in enumerate(CB['k'])}
    tipo=np.array([int(R[k][1]) for k in K]); corte=np.array(['CRSPTFXAKNDMLBU'.index(R[k][0]) for k in K]); L.poe('corte',corte,'u1'); L.poe('barba_tipo',tipo,'u1'); L.poe('iris',np.array([OL[k] for k in K]),'u1')
    B=np.stack([barbado(z['barba'],t) for z,t in zip(Z,tipo)]).reshape(n,-1); L.base('barba',B,40)
    med=lambda q,c: np.median(CB[q][corte==c]); cm=[]
    for i,k in enumerate(K):
        j=ci[k]; c=corte[i]; a,l=CB['alto'][j],CB['lado'][j]; ma,ml=med('alto',c),med('lado',c); va,vl=np.var(CB['alto'][corte==c]),np.var(CB['lado'][corte==c])
        sa=max(.25,min(.95,1-.36/max(va,.01))); sl=max(.35,min(.97,1-.10/max(vl,.01))); cm.append([max(0,ma+(a-ma)*sa),max(0,ml+(l-ml)*sl),np.clip((7.93-CB['testa'][j])/.33,0,1)])
    L.poe('cabelo_cm',(np.array(cm)*[30,30,200]).round().clip(0,255),'u1')
    NK=json.load(open('/root/work/pescoco.json')); nk=[]
    for k in K:
        m=np.array([x for x in NK[k] if -.19<=x[0]<=.16])[:,1:].mean(1).min(); nk.append(m*200 if .45<=m<=.84 and R[k][0] not in 'LU' else 0)
    L.poe('pescoco',np.array(nk).round(),'u1')
    r=[corre(z['hair']) for z in Z]; L.poe('fio_de',np.cumsum([0]+[len(x) for x in r]),'i4'); L.poe('fio',np.frombuffer(b''.join(r),'u1'),'u1')
    L.poe('raio',np.stack([z['reach'] for z in Z]).__mul__(100).round().clip(0,255),'u1'); L.poe('franja',((8.45-np.stack([z['franja'] for z in Z]))*100).round().clip(0,255),'u1')
    L.poe('medidas',np.stack([[z['queixo'],z['olho'],z['queda'][0],z['queda'][1],z['fios'],z['lado']] for z in Z]).astype('f8'),'f4')
    cor=np.stack([np.concatenate([z['cabelo'],z['cabelo_claro'],z['barba_c'],z['barba_l']]) for z in Z]); L.poe('cores',np.nan_to_num(cor*255,nan=0).round().clip(0,255),'u1')
    L.poe('tem',np.stack([~np.isnan(z['cabelo'][0]),~np.isnan(z['barba_c'][0])],1).astype('u1') if False else np.array([[~np.isnan(z['cabelo'][0]),~np.isnan(z['barba_c'][0])] for z in Z]),'u1')
    # pele sem foto: claridade ponto a ponto e cor pela metade, só onde o estúdio deixa ver em quase todo mundo
    C=np.stack([z['conf'].astype('f4') for z in Z]); AL=np.stack([z['alb'].astype('f4') for z in Z])[...,::-1]; lwr=np.array([.2126,.7152,.0722])
    C=(C+C[:,:,::-1]*0); mc=C.mean(0); on=np.flatnonzero(mc>.30); yy,xx=np.divmod(on,112); L.poe('pele_onde',on,'i4'); L.poe('pele_vale',(sm(.30,.75,mc.ravel()[on])*255).round(),'u1')
    lum=AL@lwr; Lx=lum.reshape(n,-1)[:,on].clip(-3,.5); wx=C.reshape(n,-1)[:,on]
    c2=(yy//2)*56+xx//2; uc,inv=np.unique(c2,return_inverse=True); L.poe('cor_onde',inv,'i4')
    ch=AL-lum[...,None]; cw=C[...,None]; ch=(ch*cw).reshape(n,80,2,56,2,3).sum((2,4))/np.maximum(cw.reshape(n,80,2,56,2,1).sum((2,4)),1e-3); cv=C.reshape(n,80,2,56,2).mean((2,4))
    Cx=ch.reshape(n,-1,3)[:,uc].clip(-.6,.6).reshape(n,-1); cwx=np.repeat(cv.reshape(n,-1)[:,uc],3,axis=1)
    L.base('pele_luz',Lx,96,wx); L.base('pele_cor',Cx,32,cwx)
    sq=lambda x: np.clip(np.sqrt(np.clip(x,0,2)/2)*255,0,255).round()
    va=cv2.resize(VA.astype('f4'),(112,160),interpolation=cv2.INTER_AREA)
    L.poe('luz_d',np.dstack([sq(DS[...,::-1]),va*255]),'u1'); L.poe('luz_g',np.dstack([sq(GS[...,::-1]),va*255]),'u1')
    half=lambda x: cv2.resize(x.astype('f4'),(W//2,H//2),interpolation=cv2.INTER_AREA)
    L.poe('sinais',(np.dstack([half(cv2.dilate(EYEM,np.ones((3,3)))),half(SOCK),half(BAG),half(FE)])*255).round().clip(0,255),'u1')
    L.grava(saida)
if __name__=='__main__': main(sys.argv[1])
