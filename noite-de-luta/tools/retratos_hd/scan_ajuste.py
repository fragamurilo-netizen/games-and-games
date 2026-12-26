"""Ajusta doadores, medidas, cabelo e barba de um atleta aos marcos e ao recorte da foto."""
from scan_base import *
from scan_base import _yx
from scipy.optimize import lsq_linear
B=dict(np.load(SCAN+'/banco.npz')); bIDS=[str(i) for i in B['ids']]
w3=np.clip(PES,0,1); WR=np.stack([np.clip(1-w3.sum(1),0,None),w3[:,0],w3[:,1],w3[:,2]],1)  # base, olhos, nariz, boca
OFF=(FO-C[None])                               # doadores
# medidas que o corpo/idade/expressao controlam nao entram
FIXAS={'pescoco','papada','orelha_tam','orelha_lobulo'}
LIV=[k for k,n in enumerate(NOM) if n not in FIXAS]
PT=np.ones(702)*0; PT[:478]=1.0
OV=np.array(malha.OVAL); PT[OV]=2.2
for g,w in (([33,133,159,145,158,153,160,144,246,7,161,163,157,173,154,155, 362,263,386,374,385,380,387,373,466,249,388,390,384,398,381,382],3.0),
            ([70,63,105,66,107,55,65,52,53,46,300,293,334,296,336,285,295,282,283,276],2.2),
            ([61,185,40,39,37,0,267,269,270,409,291,375,321,405,314,17,84,181,91,146,13,14,78,308],2.4),
            ([98,327,97,326,2,4,1,48,278,64,294,129,358,5,195],2.4)): PT[g]=w
PT[478:484]=1.2
A_=(MOD[LIV]*PT[None,:,None]).reshape(len(LIV),-1).T.copy()
ATA=A_.T@A_; SD=np.array([1.0 if not NOM[k].startswith('scan_') else 1.1 for k in LIV]); SD[[i for i,k in enumerate(LIV) if NOM[k] in('desvio','queixo_lado','meio_sorriso')]]=.6
def medidas(T,parts=None,own=0.,giro=0.):
    s=(7.+.9*max(0.,abs(giro)-4))**2; r=((T-C)*PT[:,None]).reshape(-1)
    v=np.linalg.solve(ATA/s+np.diag(1/SD**2),A_.T@r/s).clip(-2.6,2.6); f=C+(MOD[LIV]*v[:,None,None]).sum(0); return v,f
def erro(T,f): return float(np.sqrt((((T-f)[:478])**2).sum(1).mean()))
# preview --------------------------------------------------------------
m1=[cv2.resize(cv2.imread(f'{W}/mascara{k}.png',-1),(N,N),interpolation=cv2.INTER_AREA).astype(np.float32)[...,[2,1,0,3]]/255 for k in (1,2,3)]
PELE=B['pel'].astype(np.float32)/255
LOW=np.stack([cv2.GaussianBlur(p[...,:3],(0,0),N/24*.8) for p in PELE])
TB=TOM[:,::-1]
BLUZ=np.array([max(.075,float((b[b[...,3]>140][:,:3]@np.array([.114,.587,.299])).mean()/255)) if (b[...,3]>140).sum()>10 else .22 for b in B['bar']])
def luma(c): return c@np.array([.114,.587,.299],np.float32)
def repinta(c,s,g,a):
    s=np.clip(s,.02,.96); k=np.clip(np.log(np.clip(g,.02,.96))/np.log(s),.62,1.55); p=np.clip(np.clip(c,.002,1)**k*g/s**k,0,1)
    return c+(p-c)*a
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def pele(parts,tom):
    b=parts[0]; c=PELE[b][...,:3]; low=LOW[b]; tb=TB[b]
    for r,ch in ((2,1),(3,2),(1,0)):
        i=parts[r]
        if i==b: continue
        m=m1[0][...,ch]; own=LOW[i]; aim=low+(repinta(own,TB[i],tb,1)-low)*(.62*ss(.35,1,m))[...,None]
        o=np.clip(PELE[i][...,:3]*aim/np.maximum(own,.012),0,1); c=c+(o-c)*ss(.12,.62,m)[...,None]
    globo,labio=m1[1][...,0],m1[1][...,2]
    return repinta(c,tb,tom,((1-.93*globo)*(1-.28*labio))[...,None]),PELE[b][...,3]
LABIO=(1-ss(.098,.128,np.abs(_yx[...,0]/1024-.501)))*ss(.515,.535,_yx[...,1]/1024)*(1-ss(.612,.634,_yx[...,1]/1024))
def monta(parts,f,tom,cab,ccab,bar,cbar,raspa=0.,olho=None,labio=0.):
    c,a=pele(parts,tom)
    a=a*(1-ss(.10,.5,m1[0][...,3]*ss(.615,.70,_yx[...,1]/1024)))
    if raspa>0:
        s=(m1[1][...,3]*raspa)[...,None]; c=c*(1-s)+(c*.62*.45+ccab*.55)*s
    if olho is not None:
        dd=np.minimum(np.hypot(_yx[...,0]/1024-.3975,_yx[...,1]/1024-.3848),np.hypot(_yx[...,0]/1024-.6025,_yx[...,1]/1024-.3848)); ri=(1-ss(.0175,.0225,dd))*(1-(1-ss(.0062,.0088,dd)))*m1[1][...,0]*.72; y=luma(c)[...,None]; c=c+(olho*(.42+2.1*y)+np.maximum(0,y-.62)*1.4-c)*ri[...,None]
    if bar>=0:
        x=B['bar'][bar].astype(np.float32)/255; y=np.minimum(.62,luma(x[...,:3])*.22/BLUZ[bar])[...,None]; q=x[...,3:]*(1-labio*LABIO[...,None]); c=c*(1-q)+np.clip(cbar*(.5+2.3*y)+.18*y*y,0,1)*q
    a=a[...,None]
    if cab>=0:
        x=B['cab'][cab].astype(np.float32)/255; q=x[...,3:]; w=(q[...,0]>.8); y0=luma(x[...,:3])[w].mean() if w.sum()>20 else .2
        s=ccab*np.clip(luma(x[...,:3])/max(.02,y0),0,1.6)[...,None]**.82; c=c*(1-q)+s*q; a=q+a*(1-q)
    c=c*a+.5*(1-a) ; return dobra([(np.clip(c,0,1)*255).astype(np.uint8)],f)[0]
def rosto(im,f): return embute([im],[f[CINCO]/Q-.5])[0]
# foto ---------------------------------------------------------------
import torch,torchvision
def alvo(k):
    d=np.load(SCAN+f'/m/{k}.npz'); im=cv2.imread(SCAN+f'/m/{k}.jpg'); p=d['p'].astype(np.float64); q,R=frontal(p)
    seg=cv2.resize(d['seg'],(1024,1024),interpolation=cv2.INTER_NEAREST)
    return dict(k=k,p=p,q=q,R=R,seg=seg,im=im,emb=embute([im],[p[CINCO,:2]/2-.5])[0],b=json.loads(str(d['b'])),esc=float(d['esc']))
_m2=importlib.import_module('2_marcos')
CABELO=13
rb=B['rb']; EXT0=M.extra_media
RES=torchvision.models.resnet18(weights='IMAGENET1K_V1').eval()
TRC=torch.nn.Sequential(RES.conv1,RES.bn1,RES.relu,RES.maxpool,RES.layer1,RES.layer2)
def textura(im,m):
    """assinatura do fio dentro da mascara: textura sem cor"""
    if m.sum()<150: return None
    g=luma(im.astype(np.float32)); w=m>0; g=(g-g[w].mean())/max(6.,g[w].std()); g=np.where(w,g,0)
    x=torch.from_numpy(np.repeat(g[None,None],3,1).astype(np.float32))
    with torch.inference_mode(): y=TRC(x)[0].numpy()
    mm=cv2.resize(cv2.erode(m.astype(np.uint8),np.ones((5,5))).astype(np.float32),(32,32),interpolation=cv2.INTER_AREA)
    if mm.sum()<4: mm=cv2.resize(m.astype(np.float32),(32,32),interpolation=cv2.INTER_AREA)
    v=(y*mm).sum((1,2))/mm.sum(); return v/np.linalg.norm(v)
def larga(im,seg):
    """cor da pele continuada das bochechas para baixo do rosto"""
    y=_yx[...,1]; s=np.isin(seg,(1,2))&(rb<.05)&(y>C[159,1]+26)&(y<C[454,1]+120); s=cv2.erode(s.astype(np.uint8),np.ones((3,3))).astype(np.float32)
    out=0;w=0;im=im.astype(np.float32)
    for g in (4,9,20,45,90):
        n=cv2.GaussianBlur(im*s[...,None],(0,0),g);d=cv2.GaussianBlur(s,(0,0),g); k=(1-w)*np.clip(d*12,0,1); out=out+n/np.maximum(d,1e-4)[...,None]*np.expand_dims(k,-1); w=w+k
    return out/np.maximum(w,1e-4)[...,None] if hasattr(w,'shape') else im
def pelos(im,seg):
    """mapa da barba: quanto cada ponto escurece em relacao a pele"""
    l=larga(im,seg); r=np.clip(1-luma(im.astype(np.float32))/np.maximum(luma(l),8),0,1)
    r=r*(rb>.5)*~np.isin(seg,(11,12,10,0,18,16)); return cv2.GaussianBlur(r.astype(np.float32),(0,0),1.5)
CM=(B['cab'][...,3]/255.).astype(np.float32); TEMC=CM.mean((1,2))>.004
CT=[textura(B['cab'][i][...,:3],CM[i]>.5) if TEMC[i] else None for i in range(len(bIDS))]
BP=np.stack([pelos(B['im'][i],B['seg'][i]) for i in range(len(bIDS))]); TEMB=(B['bar'][...,3]/255.).mean((1,2))>.004
# peso do cabelo: silhueta e linha da testa contam mais do que a queda ate o ombro
PH=np.where(_yx[...,1]<560,1.,.35).astype(np.float32)
def cabeleira(im,seg):
    h=(seg==CABELO); h=h&(_yx[...,1]<900); return cv2.GaussianBlur(h.astype(np.float32),(0,0),1.)
TEX=[FICHA[i].get('cabeleira',{}).get('tex','') for i in bIDS]
def fio_ficha(cut):
    """tipo de fio anotado na ficha do atleta (os mesmos nomes do banco)"""
    tx,bk,fr=(cut.get(k) or '' for k in('tx','bk','fr'))
    if bk=='braids' or tx in('braid','braid_zig') or fr in('dutch','braid_locks'): return 'tranca'
    if tx=='locs' or bk=='dreads' or fr=='locs_top': return 'locs'
    if bk=='afro' or tx in('coil','waves'): return 'crespo'
    return {'curl':'cacho','wavy':'ondulado','str':'liso'}.get(tx,'')
PERTO={('liso','ondulado'):.05,('ondulado','cacho'):.06,('cacho','crespo'):.08,('locs','tranca'):.10,('crespo','locs'):.16,('liso','cacho'):.08,('liso','tranca'):.10,('ondulado','tranca'):.10}
def longe(a,b): return 0. if not a or not b or a==b else PERTO.get((a,b),PERTO.get((b,a),.28))
def acha_cabelo(H,tx,cor,fem,n=8,quer=''):
    if (H*(_yx[...,1]<330)).mean()<.006: return [-1],[0]
    inter=(np.minimum(CM,H)*PH).sum((1,2)); uni=(np.maximum(CM,H)*PH).sum((1,2)); s=1-inter/np.maximum(uni,1e-3)
    s=s+.9*np.array([1.0 if t is None or tx is None else 1-float(t@tx) for t in CT])
    lc=np.array([FICHA[i].get('cabeleira',{}).get('cor',[.2,.2,.2]) for i in bIDS]); s=s+.35*np.abs(np.sqrt(lc@[.299,.587,.114])-np.sqrt(luma(cor)))
    s=s+np.array([longe(quer,t) for t in TEX]); s=np.where(TEMC,s,9)+.17*(FEM!=fem); o=np.argsort(s)[:n]; return list(o),list(s[o])
def _norma(P): return P/max(.25,np.percentile(P[rb>.5],96))
BN=np.stack([_norma(b) for b in BP]); BA=(B['bar'][...,3]/255.).astype(np.float32)
def acha_barba(P,n=6):
    P=_norma(P); m=(rb>.5); e=((BN-P)**2*m).sum((1,2))/m.sum(); ba=np.stack([cv2.GaussianBlur(x,(0,0),1.5) for x in BA]); e=np.sqrt(e+.6*((np.clip(ba*1.15,0,1)-P)**2*m).sum((1,2))/m.sum())
    e=np.where(TEMB&~FEM,e,9); o=np.argsort(e)[:n]; return P[m].mean(),0,list(o),list(e[o])
def analisa(a):
    ex=_m2.extras(a['seg'],a['p']); ex=np.where(np.isnan(ex)|(np.abs(ex-EXT0)>90),EXT0,ex); fo=M.forma(a['p'],ex); a['forma']=fo; a['ex']=ex
    im=desdobra(cv2.resize(a['im'],(1024,1024)),fo); sg=desdobra(a['seg'],fo,cv2.INTER_NEAREST); a['cim'],a['cseg']=im,sg
    s=np.isin(sg,(1,2))&(rb<.05)&(_yx[...,1]>300)&(_yx[...,1]<620); a['tom']=np.median(im[s],0)/255. if s.sum()>50 else np.array([.5,.55,.7])
    H=cabeleira(im,sg); a['H']=H; w=H>.6; a['ccab']=np.median(im[w],0)/255 if w.sum()>60 else np.array([.1,.1,.12]); a['tx']=textura(im,w)
    a['P']=pelos(im,sg); w=a['P']>.35; a['cbar']=np.percentile(im[w],22,axis=0)/255 if w.sum()>40 else a['ccab']*.8
    return a
HUES=[(.22,1.370,.872,.690),(.36,1.360,.876,.690),(.47,1.350,.881,.690),(.57,1.300,.898,.742),(.64,1.260,.910,.780),(.72,1.205,.927,.845)]
FOTO=[(.3,1.50,.83,.57),(.46,1.42,.857,.634),(.58,1.341,.884,.70),(.62,1.31,.896,.72),(.66,1.29,.902,.742),(.72,1.24,.919,.79)]
ELE=json.load(open(SCAN+'/elenco.json')) if os.path.exists(SCAN+'/elenco.json') else {}
X_,Y_=np.abs(_yx[...,0]-513),_yx[...,1]
ZON=[(X_<95)&(Y_>572)&(Y_<604),(X_<70)&(Y_>692)&(Y_<770),(X_>118)&(X_<205)&(Y_>600)&(Y_<725),(X_<105)&(Y_>795)&(Y_<870),(X_>150)&(X_<225)&(Y_>500)&(Y_<585)]
PZ=np.array([1.5,1.5,1.7,1.5,.7])
def zonas(m): return np.array([m[z].mean() for z in ZON])
DB=np.stack([zonas(b) for b in BA]); DBN=np.clip(DB/np.percentile(DB[TEMB&~FEM],97,axis=0),0,1.1)
def barba_ficha(e,P,clara=True):
    """barba pedida: anotacao do atleta (tipo e densidade) dosada pelo que se ve na foto"""
    op=min(1,e['op']/.92); lip=min(1,e['mu']*.9)*op; chin=min(1,e['cn'])*op; ch=min(1,e.get('sd',0)*.85)*min(1,e['cn'])*op; ln=min(1,e['ln']*3.2)*chin
    q=np.array([lip,chin,ch,.12*chin+.88*ln,min(1,e.get('sd',0))*op*.8]); f=np.clip(zonas(P)/np.array([.62,.66,.62,.75,.6]),0,1.05); f[3]=np.clip((P[ZON[3]]-.5)/.25,0,1).mean()*np.clip(1.6*f[1],0,1); sabe=e.get('sabe',[1,1])[1]; f=np.where(q<.05,0,f) if sabe else f
    if not sabe: q=f
    w=np.array([.5,.45,.55,.7 if clara else .3,.5]); q0=q.copy(); q=q*(1-w)+f*w; k=np.clip((q[3]-.55)/.25,0,1); q[1:3]=q[1:3]*(1-k)+np.maximum(q[1:3],q0[1:3])*k; pz=PZ.copy(); pz[3]+=1.2*q[3]; pz[0]=0 if sabe and e['mu']==0 else pz[0]; return q,np.where(TEMB&~FEM,((np.abs(DBN-q)*pz).sum(1)+k*2*np.maximum(0,q[3]-DBN[:,3])),99)
BOCA=np.array([1. if NOM[k] in('sorriso','meio_sorriso','boca_larg','labio_s','labio_i','boca_y') else .75 if NOM[k].startswith('scan_') else .5 if NOM[k] in('bochecha','nariz_larg','asa','queixo_y') else 0. for k in LIV])
def riso(b): return float(np.clip((max(.5*(b.get('mouthSmileLeft',0)+b.get('mouthSmileRight',0)),1.6*b.get('jawOpen',0))-.32)/.35,0,1))
def sem_riso(v,k):
    """foto sorrindo ou de boca aberta: o banco tem boca fechada, entao a boca volta ao comum"""
    v=v*(1-k*BOCA); return v,C+(MOD[LIV]*v[:,None,None]).sum(0)
# afinidade de cada origem do jogo com os grupos do banco (StudioPortrait)
PARENTE=[{'euro': 1.0}, {'euro': 1.0, 'medi': 0.5}, {'medi': 1.0, 'euro': 0.6}, {'medi': 1.0}, {'lati': 1.0, 'medi': 0.6}, {'lati': 1.0, 'ocea': 0.5, 'asia': 0.3}, {'lati': 1.0, 'afro': 0.6, 'medi': 0.5}, {'afro': 1.0}, {'asia': 1.0}, {'suda': 1.0}, {'afro': 1.0, 'suda': 0.7}, {'ocea': 1.0}, {'ocea': 1.0, 'asia': 0.7}, {'euro': 1.0}, {'medi': 0.9, 'euro': 0.9}, {'euro': 1.0}, {'medi': 1.0, 'euro': 0.4}, {'medi': 1.0, 'lati': 0.5}, {'asia': 1.0, 'medi': 0.7}, {'afro': 1.0}, {'afro': 0.9, 'ocea': 0.8}, {'afro': 1.0}]
PFORA=np.array([.06,.13,.05,.05])   # olho de outra origem engana mais que o resto
def estranho(eth):
    k=PARENTE[eth]; v=np.array([max([x*FICHA[i]['origem'].get(g,0.) for g,x in k.items()]) for i in bIDS]); return np.clip(1-v,0,1)
# escolhas revistas a olho, que o ajuste automatico errava
MAO={'amanda-nunes':dict(cabelo='w330'),'khamzat-chimaev':dict(barba='m300'),
     'weili-zhang':dict(cabelo='m327'),'jean-silva':dict(cabelo=''),'brendan-allen':dict(cabelo='m309'),'quillan-salkilld':dict(cabelo='m317'),'paddy-pimblett':dict(cabelo='m309'),'rafael-fiziev':dict(eth=0),'manel-kape':dict(cor=(.09,.08,.08))}
def scan(k,fem,passos=1,larg=6):
    a=analisa(alvo(k)); e=ELE.get(k)
    if e:
        lf=float(luma(a['tom'])); hf=a['tom'][::-1]/lf; g=np.array(e['tom']); lg=float(g@[.299,.587,.114]); of=os.path.exists(SCAN+f'/fotos/{k}.png'); wl,wh=(.5,.75) if of else (.25,.3)
        l2=np.exp((1-wl)*np.log(lg)+wl*np.log(np.clip(.926*lf,.12,.72))); cv=lambda T,x:np.array([np.interp(x,[t[0] for t in T],[t[c] for t in T]) for c in (1,2,3)])
        hue=cv(HUES,l2)*np.clip(hf/cv(FOTO,lf),.86,1.16)**wh; pig=np.clip(hue*l2/float(hue@[.299,.587,.114]),.02,.97); a['tom']=pig[::-1]
        a['olho']=np.array(e['olho'])[::-1]; a['olho']=a['olho']+(luma(a['olho'])*.8-a['olho'])*.4; wc=.75 if of else .45; a['ccab']=wc*a['ccab']+(1-wc)*np.array(e['cab'])[::-1]
    T=np.concatenate([a['q'][:,:2],a['ex'],C[488:]]); a['giro']=np.degrees(np.arctan2(a['R'][0,2],a['R'][2,2])); v,f=medidas(T,giro=a['giro']); a['erro']=erro(T,f); v,f=sem_riso(v,riso(a['b'])); a['v'],a['f']=v,f
    if e and not fem and (e['bd']>0 or not e.get('sabe',[1,1])[1]) and not (not e.get('sabe',[1,1])[1] and zonas(a['P'])[:4].mean()<.16):
        q,t=barba_ficha(e,a['P'],luma(a['tom'])>.36); fio=np.array([sum(np.array(FICHA[i].get('cor'))) for i in bIDS]); t=t+.25*np.abs(np.log((TOM@[.299,.587,.114])/luma(a['tom']))); bb=list(np.argsort(t)[:6]); a['bb']=bb; a['bq']=t[bb]; a['bw']=q
    cb,sb=acha_cabelo(a['H'],a['tx'],a['ccab'],fem,quer=(fio_ficha(e['cut']) or ('liso' if luma(a['tom'])>.42 else '')) if e and e.get('sabe',[1,1])[0] else ''); fr,zero=0,0; bb=a.get('bb',[-1]); barba=a['bb'][0] if 'bb' in a else -1
    m=MAO.get(k,{}); cb=[bIDS.index(m['cabelo']) if m['cabelo'] else -1]+cb if 'cabelo' in m else cb; a['ccab']=np.array(m['cor'])[::-1] if 'cor' in m else a['ccab']; barba=bIDS.index(m['barba']) if 'barba' in m else barba
    a.update(cabs=cb,scab=sb,bars=bb,sbar=a.get('bq',[0]),zero=zero,dens=fr,barba=barba,cabelo=cb[0])
    ok=np.where(FEM==fem)[0]; tt=np.abs(np.sqrt(TOM[ok]@[.299,.587,.114])-np.sqrt(luma(a['tom'])))
    ok=ok[tt<np.sort(tt)[min(len(ok)-1,34)]+1e-6]; fora=estranho(MAO.get(k,{}).get('eth',e['eth'])) if e else np.zeros(len(bIDS)); sim=B['emb'][ok]@a['emb']-.18*fora[ok]; cand=list(ok[np.argsort(-sim)][:larg+5])
    pt=[f[CINCO]/Q-.5]; a['raspa']=1. if e and e['mu']==0 and e.get('sabe',[1,1])[1] else 0.
    def nota(ps):
        ims=[monta(p,f,a['tom'],cb[0],a['ccab'],barba,a['cbar'],0.,a.get('olho'),a['raspa']) for p in ps]; return embute(ims,pt*len(ims))@a['emb']-np.array([fora[list(p)]@PFORA for p in ps])
    s=nota([[c]*4 for c in cand]); o=np.argsort(-s); best=[cand[o[0]]]*4; bs=s[o[0]]; cand=[cand[i] for i in o[:larg]]; a['s0']=float(bs)
    for _ in range(passos):
        antes=bs
        for r in (1,2,3,0):
            ps=[best[:r]+[c]+best[r+1:] for c in cand if c!=best[r]]; s=nota(ps); j=int(np.argmax(s))
            if s[j]>bs+.002: best,bs=ps[j],s[j]
        if bs-antes<.004: break
    a['parts'],a['s']=best,float(bs); return a
