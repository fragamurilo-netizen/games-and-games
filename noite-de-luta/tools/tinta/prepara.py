"""Gravuras CC0 (Openclipart) e a onda do Hokusai viram chapas de tinta: 0 = pele, 1 = tinta cheia.

As fontes ficam fora do repositório. Primeiro baixar, depois montar o pacote do jogo:
    python3 tools/tinta/baixar.py PASTA
    python3 tools/tinta/prepara.py PASTA data/tinta/chapas.bin [prancha.jpg]
Cada `chapa('123')` abaixo é o número da gravura em openclipart.org/detail/123.
Precisa de numpy, scipy e Pillow com WebP. O formato está em `scripts/generation/ink_plate.gd`.
"""
import sys, os, json, struct, io
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
PASTA=sys.argv[1] if len(sys.argv)>1 else '.'; G=os.path.join(PASTA,'g','')
def cinza(i):
    im=Image.open(G+('%s.png'%i)).convert('RGBA'); bg=Image.new('RGBA',im.size,'white'); bg.alpha_composite(im); return np.asarray(bg.convert('L')).astype(np.float32)/255.
def nivel(a,lo=.12,hi=.92,g=1.): return np.clip((a-lo)/(hi-lo),0,1)**g
def recorta(d,folga=6,lim=.12):
    ys=np.where((d>lim).sum(1)>2)[0]; xs=np.where((d>lim).sum(0)>2)[0]
    d=d[max(0,ys[0]-folga):ys[-1]+folga,max(0,xs[0]-folga):xs[-1]+folga]; return d
def tam(d,lado,nitido=.35):
    h,w=d.shape; k=lado/max(h,w); s=max(0.,.42/k-.3); d=nd.gaussian_filter(d,s) if s>0 else d
    im=Image.fromarray((np.clip(d,0,1)*255).astype(np.uint8)).resize((max(1,round(w*k)),max(1,round(h*k))),Image.LANCZOS); return np.asarray(im).astype(np.float32)/255.
def chapa(i,lado=512,inv=False,lo=.10,hi=.86,g=1.,corte=None,gira=0,som=0.,espelha=False):
    a=cinza(i); 
    if corte: h,w=a.shape; a=a[int(corte[1]*h):int(corte[3]*h),int(corte[0]*w):int(corte[2]*w)]
    d=nivel(a if inv else 1-a,lo,hi,g)
    if gira: d=nd.rotate(d,gira,order=1,reshape=True)
    d=tam(recorta(d),lado)
    if espelha: d=d[:,::-1]
    if som: # meia-tinta por baixo do traço: sombreado de agulha magnum
        s=nd.gaussian_filter(d,lado*.018); d=np.maximum(d,np.clip(s*som,0,.55))
    return d
def silhueta(d,f=9):
    m=d>.18; m=nd.binary_closing(np.pad(m,f+2),iterations=f)[f+2:-(f+2),f+2:-(f+2)]; m=nd.binary_fill_holes(m); return nd.binary_opening(m,iterations=2)
def corpo(d,f=9,k=.42):
    """Sombreado de agulha magnum dentro do contorno: sem ele, gravura só de linha lê como rabisco a dois metros."""
    h,w=d.shape; s=nd.gaussian_filter(silhueta(d,f).astype(np.float32),max(h,w)*.006); dentro=np.clip(nd.distance_transform_edt(s>.5)/(max(h,w)*.05),0,1)
    y,x=np.mgrid[0:h,0:w].astype(np.float32); luz=np.clip(.62+.55*(x/w-.5)+.35*(y/h-.5),0,1); return np.maximum(d,np.clip(s*k*(1-.55*dentro*(1-luz))*(.55+.45*luz),0,.62))
rng=np.random.default_rng(11)
def fumaca(h,w,seed=0):
    r=np.random.default_rng(seed); n=np.zeros((h,w),np.float32); amp=1.
    for s in (90,46,22,10): n+=amp*nd.gaussian_filter(r.standard_normal((h,w)),s,mode='wrap')/ (.28/s); amp*=.55
    n=(n-n.mean())/n.std(); d=np.clip(.40+.27*n,0,1); d=d*d*(3-2*d); pontos=r.random((h,w)); return np.clip(d*.80,0,1)*(.70+.30*(pontos<d*1.2))
def poe(base,d,cx,cy,halo=5,fundo=1.,f=9):
    h,w=base.shape; dh,dw=d.shape; y0=int(cy*h-dh/2); x0=int(cx*w-dw/2); s=silhueta(d,f); out=nd.gaussian_filter(nd.binary_dilation(np.pad(s,halo+4),iterations=halo).astype(np.float32),1.6)
    dd=np.pad(d,halo+4)
    for y in range(dd.shape[0]):
        yy=y0-halo-4+y
        if 0<=yy<h:
            xs=(np.arange(dd.shape[1])+x0-halo-4)%w; base[yy,xs]=base[yy,xs]*(1-out[y]*fundo)+0; base[yy,xs]=np.maximum(base[yy,xs],dd[y])
    return base
def manga(pecas,seed,w=640,h=560,topo=.10,pe=.05):
    b=fumaca(h,w,seed)
    y=np.linspace(0,1,h)[:,None]; borda=np.clip(y/topo,0,1)*np.clip((1-y)/pe,0,1); b*=borda**.8
    for (i,lado,cx,cy,o) in pecas: poe(b,chapa(i,lado,**o) if not isinstance(i,np.ndarray) else tam(i,lado),cx,cy)
    return np.clip(b,0,1)
def onda(corte,lado):
    a=np.asarray(Image.open(G+'hokusai.jpg').convert('RGB')).astype(np.float32)/255.; h,w,_=a.shape; a=a[int(corte[1]*h):int(corte[3]*h),int(corte[0]*w):int(corte[2]*w)]
    k=1400/a.shape[1]; a=np.asarray(Image.fromarray((a*255).astype(np.uint8)).resize((1400,int(a.shape[0]*k)),Image.LANCZOS)).astype(np.float32)/255.
    L=a.mean(2); loc=nd.gaussian_filter(L,40); d=np.clip((.60-L)/.36,0,1); d=np.maximum(d,np.clip((loc-L-.05)*4.2,0,1)); return tam(d,lado)
def letra(txt,fonte,lado=640,curva=0.,peso=0):
    f=ImageFont.truetype(os.path.join(PASTA,'f','%s.ttf'%fonte),220); 
    if fonte=='Cinzel':
        try: f.set_variation_by_axes([700])
        except Exception: pass
    x0,y0,x1,y1=f.getbbox(txt); im=Image.new('L',(x1-x0+80,y1-y0+80),0); ImageDraw.Draw(im).text((40-x0,40-y0),txt,font=f,fill=255); d=np.asarray(im).astype(np.float32)/255.
    if peso: d=np.clip(nd.gaussian_filter(nd.grey_dilation(d,(peso,peso)),.8),0,1)
    if curva: 
        h,w=d.shape; dy=(np.linspace(-1,1,w)**2*curva*h); H=int(h+abs(curva)*h)+2; o=np.zeros((H,w),np.float32)
        for x in range(w): s=int(dy[x]) if curva>0 else int(dy[x]-curva*h); o[s:s+h,x]=d[:,x][:H-s]
        d=o
    return tam(recorta(d),lado)
def polinesia(w=640,h=560,seed=3):
    k=3; im=Image.new('L',(w*k,h*k),0); D=ImageDraw.Draw(im); r=np.random.default_rng(seed); y=0
    def faixa(y0,y1,tipo,n):
        c=w*k/n; H=y1-y0
        for i in range(n):
            x=i*c
            if tipo=='dente': D.polygon([(x,y1),(x+c/2,y0),(x+c,y1)],fill=255)
            elif tipo=='dente2':
                D.rectangle((x,y0,x+c,y1),fill=255); D.polygon([(x+c*.12,y0),(x+c*.5,y1-H*.12),(x+c*.88,y0)],fill=0)
            elif tipo=='zig':
                D.line([(x,y1-4),(x+c/2,y0+4),(x+c,y1-4)],fill=255,width=int(H*.30))
            elif tipo=='losango':
                D.rectangle((x,y0,x+c,y1),fill=255); D.polygon([(x+c/2,y0+H*.08),(x+c*.92,y0+H/2),(x+c/2,y1-H*.08),(x+c*.08,y0+H/2)],fill=0); D.polygon([(x+c/2,y0+H*.28),(x+c*.72,y0+H/2),(x+c/2,y1-H*.28),(x+c*.28,y0+H/2)],fill=255)
            elif tipo=='gente': # enata: figuras de mãos dadas
                D.ellipse((x+c*.38,y0+H*.05,x+c*.62,y0+H*.05+c*.24),fill=255); D.polygon([(x,y0+H*.30),(x+c/2,y0+H*.55),(x+c,y0+H*.30),(x+c,y0+H*.46),(x+c*.62,y0+H*.68),(x+c*.95,y1),(x+c*.72,y1),(x+c*.5,y0+H*.82),(x+c*.28,y1),(x+c*.05,y1),(x+c*.38,y0+H*.68),(x,y0+H*.46)],fill=255)
            elif tipo=='onda':
                D.rectangle((x,y0,x+c,y1),fill=255); D.pieslice((x+c*.05,y0+H*.12,x+c*1.05,y0+H*1.7),180,300,fill=0); D.pieslice((x+c*.28,y0+H*.36,x+c*1.0,y0+H*1.5),180,300,fill=255)
            elif tipo=='grade':
                m=6
                for q in range(m): 
                    if (q%2)==0: D.rectangle((x+c*q/m,y0,x+c*(q+1)/m,y0+H/2),fill=255)
                    else: D.rectangle((x+c*q/m,y0+H/2,x+c*(q+1)/m,y1),fill=255)
    pl=[('dente',22,.050),('cheio',0,.018),('losango',12,.095),('vao',0,.010),('zig',26,.040),('vao',0,.010),('onda',9,.125),('cheio',0,.014),('dente2',18,.060),('vao',0,.012),('gente',16,.090),('cheio',0,.018),('grade',10,.055),('vao',0,.010),('dente',14,.085),('cheio',0,.022),('losango',18,.065),('dente2',26,.045),('vao',0,.010),('onda',12,.090),('cheio',0,.014),('zig',20,.050)]
    tot=sum(p[2] for p in pl); y=0.
    for t,n,a in pl:
        y1=y+a/tot*h*k
        if t=='cheio': D.rectangle((0,y,w*k,y1),fill=255)
        elif t!='vao': faixa(y+2,y1-2,t,n)
        y=y1
    return np.asarray(im.resize((w,h),Image.LANCZOS)).astype(np.float32)/255.
O=dict
def disco(d):
    h,w=d.shape; y,x=np.mgrid[0:h,0:w]; r=np.hypot((x-w/2)/(w/2),(y-h/2)/(h/2)); return d*np.clip((.985-r)/.012,0,1)
def vinheta(d,m=.07):
    h,w=d.shape; y,x=np.mgrid[0:h,0:w].astype(np.float32); u=np.minimum(x/w,1-x/w); v=np.minimum(y/h,1-y/h); r=np.random.default_rng(2); n=nd.gaussian_filter(r.standard_normal((h,w)),h*.02); n/=np.abs(n).max(); return d*np.clip((np.minimum(u,v)+n*.035)/m,0,1)
def tudo():
    P={}
    def ad(n,*L): P[n]=list(L)
    ad('lion',chapa('337353')); ad('tiger',chapa('337351'),chapa('327234')); ad('wolf',chapa('337357')); ad('fox',chapa('337356')); ad('panther',chapa('348604',lo=.3))
    ad('skull',chapa('340578'),corpo(chapa('369'),14,.36)); ad('crown',corpo(chapa('308015'),12,.40),corpo(chapa('369'),14,.36)); ad('snake',chapa('327019',gira=90)); ad('koi',chapa('352197'),chapa('26761',gira=62)); ad('storm_dragon',chapa('15011',corte=(0,0,1,.845),som=.8))
    ad('crane',corpo(chapa('352188',som=.5),8,.36)); ad('owl',chapa('339173')); ad('raven',chapa('217509',lo=.25,hi=.95)); ad('swallow',chapa('192723')); ad('moth',chapa('339484')); ad('scarab',chapa('326071'))
    ad('kraken',chapa('316052')); ad('clock',corpo(chapa('320482',som=.35),12,.34)); ad('hourglass',corpo(chapa('318468'),12,.36)); ad('compass',corpo(chapa('319582',corte=(.12,0,.88,1),som=.5),12,.42)); ad('dagger',corpo(chapa('346758',som=.6),12,.62)); ad('anchor',corpo(chapa('321460'),7,.66))
    ad('rose',corpo(chapa('336361'),8,.30),corpo(chapa('312999'),8,.34)); ad('peony',chapa('175534',som=.6)); ad('botan',chapa('175534',som=.9)); ad('lotus',chapa('240302',som=.7)); ad('sunflower',chapa('300010',lo=.12,hi=.7)); ad('sakura',chapa('298467',lo=.08,hi=.5)); ad('fern',chapa('266685')); ad('bamboo',chapa('110671')); ad('leaves',chapa('202710')); ad('palm',chapa('353346',corte=(0,0,1,.84))); ad('nautilus',chapa('117895',lo=.15))
    ad('mandala',disco(chapa('344245',inv=True,lo=.18,hi=.9)),chapa('220718')); ad('geo',chapa('177017',lo=.25),chapa('220718')); ad('sun',chapa('336512')); ad('moons',chapa('3271',lo=.35)); ad('crescent',chapa('3271',lo=.35)); ad('cross',corpo(chapa('291101'),12,.46)); ad('web',chapa('216895',som=.6)); ad('iris',chapa('338127'))
    ad('virgin',chapa('325826'),chapa('314839',som=.6)); ad('portrait',chapa('332452'),chapa('325881')); ad('rosary',chapa('348323',lo=.05,hi=.80,g=1.3)); ad('neck_rosary',chapa('348323',lo=.05,hi=.80,g=1.3)); ad('heart',chapa('195869',lo=.1)); ad('prism',chapa('221374',lo=.06,hi=.55))
    ad('wings',chapa('306687',640)); ad('eagle',chapa('319650',768),chapa('3874',560)); ad('tribal',chapa('181430'),chapa('168398'),chapa('223009'),chapa('4586',lo=.45)); ad('warrior_crest',vinheta(chapa('27166',corte=(.02,0,.88,.96))),chapa('255311')); ad('orca',chapa('287994')); ad('lighthouse',vinheta(chapa('339496'))); ad('balloon',corpo(chapa('181807'),14,.40)); ad('cards',corpo(chapa('214114',lo=.15),14,.40))
    ad('waves',vinheta(onda((.125,.03,.66,.90),640))); ad('tide',vinheta(onda((.125,.03,.66,.90),640)))
    ad('script',*[letra(t,f,768,c,p) for t,f,c,p in (('Invictus','GreatVibes',0,5),('Amor Fati','GreatVibes',0,5),('Carpe Diem','Pinyon',0,7),('Familia','GreatVibes',0,5),('Fearless','Monsieur',0,5),('Honor et Fides','Pinyon',0,7))])
    ad('blackletter',*[letra(t,f,768,c,p) for t,f,c,p in (('Fortis','Fraktur',.28,0),('Honor','Fraktur',.28,0),('Veritas','Pirata',.22,0),('Legacy','Fraktur',.28,0),('Loyalty','Pirata',.22,0))])
    ad('roman',*[letra(t,'Cinzel',768,0,0) for t in ('XII · VII · MMI','MCMXCIV','IX · III · XCVI','VII · XI · MMIV')])
    pol=polinesia(); ad('polinesio',pol,np.roll(pol[::-1],80,1))
    esc=dict(lo=.10,hi=.86)
    ad('manga',
        manga([('336361',250,.80,.78,{}),('336361',230,.18,.86,{'espelha':True}),('320482',250,.62,.34,{'som':.35,'gira':-14}),('337353',400,.30,.42,{}),('217509',220,.96,.30,{'lo':.25,'hi':.95})],5),
        manga([('175534',300,.72,.74,{'som':.9}),('175534',280,.05,.30,{'som':.9,'espelha':True}),('15011',600,.36,.52,{'corte':(0,0,1,.845),'som':.8})],8),
        manga([('336361',250,.70,.80,{}),('336361',240,.02,.76,{}),('327019',300,.72,.30,{'gira':20}),('340578',380,.32,.42,{})],13),
        manga([('317292',300,.78,.40,{}),('336361',230,.05,.82,{}),('348323',250,.98,.30,{'lo':.05,'hi':.80,'g':1.3}),('325826',430,.36,.48,{})],21),
        manga([('319582',240,.74,.30,{'corte':(.12,0,.88,1),'som':.5}),('321460',260,.74,.78,{}),('20058',240,.02,.70,{'som':.5}),('316052',430,.32,.44,{})],34),
        manga([('337357',330,.72,.42,{}),('336361',220,.52,.86,{}),('339173',330,.02,.46,{}),('337351',380,.32,.42,{})],42))
    P['manga_onda']=[onda_manga()]; P['manga_tribal']=[manga_tribal()]; P['manga_geo']=[manga_geo(P)]
    ad('pano', # peito fechado: asas abertas, rosas nos ombros e fumaça
        peito(['319650',760],['336361',300],3),peito(['340578',330],['306687',700],7))
    return P
def onda_manga(w=640,h=560):
    b=fumaca(h,w,55); y=np.linspace(0,1,h)[:,None]; b*=(np.clip(y/.10,0,1)*np.clip((1-y)/.05,0,1))**.8; o=onda((.125,.03,.66,.90),470); o=vinheta(o,.05)
    poe(b,o,.33,.46,halo=2,f=5); poe(b,o[:,::-1],.86,.60,halo=2,f=5); poe(b,chapa('175534',250,som=.9),.62,.22); poe(b,chapa('352197',240),.08,.20); return np.clip(b,0,1)
def manga_tribal(w=640,h=560):
    b=np.zeros((h,w),np.float32); poe(b,chapa('181430',545),.34,.50); poe(b,chapa('181430',545,espelha=True),.84,.50); poe(b,chapa('220731',230),.60,.20); poe(b,chapa('220731',230),.09,.78); return b
def manga_geo(P,w=640,h=560):
    pol=P['polinesio'][0]; b=np.zeros((h,w),np.float32); b[:70]=np.roll(pol,60,1)[40:110]; b[-86:]=pol[210:296]; m=P['mandala'][0]; poe(b,m[::1,::1],.34,.50,halo=6); poe(b,P['mandala'][1],.84,.50,halo=6); return np.clip(b,0,1)
def peito(centro,lados,seed,w=1024,h=480):
    b=fumaca(h,w,seed); x=np.linspace(-1,1,w)[None]; y=np.linspace(-1,1,h)[:,None]; m=np.clip((1-np.maximum(np.abs(x)**2.2,np.abs(y)**2.4))*3.2,0,1); b*=m
    if lados[0]=='336361': poe(b,chapa('336361',lados[1]),.12,.56); poe(b,chapa('336361',lados[1],espelha=True),.88,.56)
    else: poe(b,chapa(lados[0],lados[1]*1),.5,.5)
    poe(b,chapa(centro[0],centro[1]),.5,.50); return np.clip(b,0,1)
def folha(P,out,s=230,n=10):
    L=[(k,d) for k,v in P.items() for d in v]; o=Image.new('RGB',(n*(s+4),((len(L)+n-1)//n)*(s+4)),(60,60,60)); D=ImageDraw.Draw(o); pele=np.array([.62,.40,.28]); tinta=pele*np.array([.20,.235,.26])+.012
    for i,(k,d) in enumerate(L):
        h,w=d.shape; q=s/max(h,w); im=np.asarray(Image.fromarray((d*255).astype(np.uint8)).resize((max(1,int(w*q)),max(1,int(h*q))),Image.LANCZOS))[...,None]/255.
        c=pele*(1-im*.92)+tinta*im*.92; c=np.where(c<.0031,c*12.92,1.055*np.clip(c,1e-6,1)**(1/2.4)-.055); bg=np.ones((s,s,3))*(1.055*pele**(1/2.4)-.055); y0=(s-c.shape[0])//2; x0=(s-c.shape[1])//2; bg[y0:y0+c.shape[0],x0:x0+c.shape[1]]=c
        o.paste(Image.fromarray((np.clip(bg,0,1)*255).astype(np.uint8)),((i%n)*(s+4),(i//n)*(s+4))); D.text(((i%n)*(s+4)+4,(i//n)*(s+4)+3),k,fill=(255,255,255))
    o.save(out,quality=88); print(len(L),o.size)
def grava(P,out):
    toc={}; blob=bytearray()
    for k,L in P.items():
        toc[k]=[]
        for d in L:
            h,w=d.shape; a=(np.clip(d,0,1)*255).astype(np.uint8); a[a<10]=0; a=(a//8*8); im=Image.fromarray(np.dstack([np.full((h,w,3),255,np.uint8),a]),'RGBA'); f=io.BytesIO(); im.save(f,'WEBP',quality=20,alpha_quality=62,method=6,exact=True); b=f.getvalue(); toc[k].append([len(blob),len(b),w,h]); blob+=b
    js=json.dumps(toc,separators=(',',':')).encode(); open(out,'wb').write(b'NLT1'+struct.pack('<I',len(js))+js+bytes(blob)); print(out,len(blob)//1024,'KB',sum(len(v) for v in toc.values()),'chapas')
if __name__=='__main__':
    if len(sys.argv)<3: sys.exit(__doc__)
    P=tudo(); grava(P,sys.argv[2])
    if len(sys.argv)>3: folha(P,sys.argv[3])
