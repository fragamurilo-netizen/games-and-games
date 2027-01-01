import subprocess,sys,os,math
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from PIL import Image,ImageDraw,ImageFilter,ImageFont
import numpy as np
F='/tmp/vd/assets/fontes/';FPS=30;CREME=(255,244,220);AM=(255,201,63)
LG=[f for f in os.listdir(F) if f.startswith('LeagueGothic') and f.endswith('.ttf')][0]
@lru_cache(None)
def fo(t): return ImageFont.truetype(F+LG,t)
def ease(x): x=min(1,max(0,x)); return 1-(1-x)**3
@lru_cache(200)
def letra(txt,tam,cor,lim):
    while True:
        f=fo(tam); esp=tam*.035; w=sum(f.getlength(l)+esp for l in txt)
        if w<=lim: break
        tam-=4
    im=Image.new('RGBA',(int(w)+tam//2,int(tam*1.5)),(0,0,0,0)); d=ImageDraw.Draw(im); m=tam//4
    for p in (0,1):
        x=m
        for l in txt:
            if p==0: d.text((x,m+tam*.045),l,font=f,fill=(8,5,13,235),stroke_width=int(tam*.07),stroke_fill=(8,5,13,235))
            else: d.text((x,m),l,font=f,fill=cor+(255,))
            x+=f.getlength(l)+esp
    return im
def soco(img,txt,s,y,tam,cor=CREME,sai=99,lim=960,cx=None):
    if s<0 or s>sai: return
    u=min(1,s/.16); e=(1.55+(1-1.55)*(1-(1-u)**3))+s*.008
    L=letra(txt,tam,cor,lim); im=L.resize((int(L.width*e),int(L.height*e)),Image.BICUBIC)
    if u<1: im.putalpha(im.getchannel('A').point(lambda a:int(a*u)))
    img.paste(im,(int((cx or img.width/2)-im.width/2),int(y-im.height/2)),im)
@lru_cache(4)
def mask(w,h,r):
    m=Image.new('L',(w*2,h*2),0); ImageDraw.Draw(m).rounded_rectangle([0,0,w*2-1,h*2-1],r*2,fill=255); return m.resize((w,h),Image.LANCZOS)
@lru_cache(4)
def corpo(w,h):
    b=12; im=Image.new('RGBA',(w+2*b,h+2*b),(0,0,0,0)); ImageDraw.Draw(im).rounded_rectangle([0,0,im.width-1,im.height-1],int(w*.115),fill=(20,17,20,255),outline=(150,120,80,255),width=3); return im
def fone(img,q,x,y,w):
    h=int(w*1784/824); b=corpo(w,h); img.paste(b,(int(x-w/2-12),int(y-12)),b); img.paste(q.resize((w,h),Image.LANCZOS),(int(x-w/2),int(y)),mask(w,h,int(w*.1)))
@lru_cache(8)
def fundo(W,H,tom):
    yy,xx=np.mgrid[0:H//8,0:W//8]; a=np.ones((H//8,W//8,3))*np.array([14,9,13.])
    for cx,cy,c,r in ((.5,.22,tom,.8),(.5,1.0,(70,30,14),.7)):
        d=np.hypot(xx/(W//8)-cx,((yy/(H//8))-cy)*H/W)/r; a+=np.clip(1-d,0,1)[...,None]**1.5*np.array(c)
    return Image.fromarray(np.clip(a,0,255).astype('uint8')).resize((W,H),Image.BICUBIC)
def quadro(p,i):
    n=len(os.listdir(p)); return Image.open(f'{p}/{min(max(0,i),n-1):05d}.jpg').convert('RGB')
def corte(q,cx,W,H,z=1.0,cy=.5):
    h=q.height/z; w=h*W/H; x=min(max(0,cx*q.width-w/2),q.width-w); y=min(max(0,cy*q.height-h/2),q.height-h); return q.resize((W,H),Image.BICUBIC,box=(x,y,x+w,y+h))
def escuro(img,y0,y1,k=.72):
    a=np.zeros((img.height,1)); y=np.arange(img.height); c=(y0+y1)/2; a[:,0]=np.clip(1-np.abs(y-c)/((y1-y0)*.75),0,1)**.8*255*k
    img.paste((6,4,8),(0,0),Image.fromarray(np.repeat(a,img.width,1).astype('uint8')))
def flash(img,s,k=.5): return Image.blend(img,Image.new('RGB',img.size,(255,255,255)),k*(1-s/.12)) if 0<=s<.12 else img
LOGO=Image.open('/tmp/vd/assets/marca/logo.png').convert('RGBA'); LOGO=LOGO.crop((0,60,LOGO.width,522))
def fim(W,H,s,l3):
    img=fundo(W,H,(120,52,20)).copy(); e=1+1.2*(1-ease(s/.3))+s*.006; w=int(940*e); L=LOGO.resize((w,int(w*LOGO.height/LOGO.width)),Image.LANCZOS)
    img.paste(L,((W-w)//2,int(H*.36-L.height/2)),L)
    soco(img,'RUN A MOVIE STUDIO',s-.5,H*.53,118); soco(img,'ON YOUR PHONE',s-.8,H*.595,118,AM)
    soco(img,l3,s-1.4,H*.70,66); return flash(img,s,.8)
# cena: dict(t='fone'|'corte'|'fim'|'trio', p=pasta, de=segundo inicial, dur, vel, txt=[(quando,texto,y,tam,cor,sai)], cx=[(t,cx)])
def desenha(c,s,W,H):
    if c['t']=='fim': return fim(W,H,s,c['l3'])
    if c['t']=='trio':
        img=fundo(W,H,(96,42,26)).copy()
        for bl,ps in enumerate(c['ps']):
            u=s-bl*c['dur']/len(c['ps'])
            if u<0 or u>=c['dur']/len(c['ps']): continue
            for k in (0,2,1):
                p,de=ps[k]; en=ease((u-.12*k)/.45); w=[400,440,400][k]
                fone(img,quadro(p,int((de+u)*30)),W/2+(k-1)*520,[90,40,90][k]+(1-en)*1100,w)
        escuro(img,H*.70,H*1.02,.85)
    elif c['t']=='fone':
        img=fundo(W,H,c.get('tom',(110,46,22))).copy(); en=ease(s/.4)
        fone(img,quadro(c['p'],int((c['de']+s*c.get('vel',1))*30)),W/2,470+(1-en)*300*(0 if c.get('segue') else 1),690)
    else:
        cx=[x for t,x in c['cx'] if s>=t][-1]; cy=c.get('cy',.5)
        img=corte(quadro(c['p'],int((c['de']+s*c.get('vel',1))*30)),cx,W,H,c.get('z',1.0)+s*c.get('anda',.012),cy)
        ys=[q[2] for q in c.get('txt',[])]
        if ys: escuro(img,min(ys)-190,max(ys)+190,c.get('esc',.62))
    for q in c.get('txt',[]): soco(img,q[1],s-q[0],q[2],q[3],q[4] if len(q)>4 else CREME,q[5] if len(q)>5 else 99,lim=int(W*.88))
    return flash(img,s,.35) if not c.get('segue') else img
def cena(a):
    c,out,W,H=a; n=round(c['dur']*30)
    e=subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r','30','-i','-','-c:v','libx264','-preset','fast','-crf','14','-pix_fmt','yuv420p',out],stdin=subprocess.PIPE)
    for i in range(n): e.stdin.write(desenha(c,i/30,W,H).tobytes())
    e.stdin.close(); assert e.wait()==0; return out
C='/tmp/vv/cl/';M='/tmp/vv/mu/';A=AM
T=lambda q,a,b=None,s=99:[(q,a,170,150,CREME,s)]+([(q+.35,b,318,150,A,s)] if b else [])
SOON='SOON ON ANDROID  ·  FREE TO START'
V={
'trio':(1920,1080,[dict(t='trio',dur=8,ps=[[(C+'capas',0),(C+'casa',.5),(C+'elenco',0)],[(C+'lugares',.6),(C+'marca',.8),(C+'aberto',0)]],txt=[(.4,'A WHOLE MOVIE STUDIO',930,190,CREME,3.5),(4.4,'IN YOUR POCKET',930,210,A)])]),
'short1':(1080,1920,[
 dict(t='corte',p=M+'visao',de=3.0,dur=1.9,cx=[(0,.31)],txt=[(.1,'YOUR MOVIE HAS',1240,170),(.5,'A VISION',1410,190,A)]),
 dict(t='corte',p=M+'visao',de=4.9,dur=1.6,cx=[(0,.70)],txt=[(.05,'YOUR BANK HAS',1240,170),(.4,'QUESTIONS',1410,190,A)]),
 dict(t='fone',p=C+'casa',de=.6,dur=3.5,txt=T(.1,'RUN YOUR OWN','MOVIE STUDIO')),
 dict(t='fone',p=C+'elenco',de=.4,dur=3,tom=(20,80,76),txt=T(.1,'SIGN','THE CAST')),
 dict(t='fone',p=C+'lugares',de=.4,dur=3,tom=(24,66,100),txt=T(.1,'SHOOT ALL','OVER THE WORLD')),
 dict(t='fone',p=C+'estreia',de=.3,dur=5,vel=1.3,tom=(110,24,34),txt=T(.1,'THEN SURVIVE','OPENING NIGHT')),
 dict(t='fim',dur=4,l3=SOON)]),
'short2':(1080,1920,[
 dict(t='corte',p=M+'capas',de=0,dur=3,cx=[(0,.1475),(.75,.3825),(1.5,.6175),(2.25,.8525)],anda=0,z=1.12,txt=[(.05,'PART 1',1690,170,CREME,.68),(.8,'PART 2',1690,170,CREME,.68),(1.55,'PART 5',1690,170,CREME,.68),(2.3,'PART 11',1690,200,A)]),
 dict(t='corte',p=M+'capas',de=3,dur=2.5,cx=[(0,.5)],anda=0,txt=[(.4,'EVERY MOVIE YOU MAKE',880,150),(.8,'GETS A POSTER',1040,190,A)]),
 dict(t='fone',p=C+'capas',de=.2,dur=3,txt=T(.1,'TAP ONCE','12 POSTERS')),
 dict(t='fone',p=C+'capas',de=3.2,dur=5,segue=1,txt=T(.1,"HATE THEM?",'TAP AGAIN')),
 dict(t='fone',p=C+'titulos',de=.3,dur=3.5,tom=(70,44,100),txt=T(.1,'NO TITLE?','THE NOTEBOOK HELPS')),
 dict(t='fim',dur=4,l3=SOON)]),
'short3':(1080,1920,[
 dict(t='corte',p=M+'tomadas',de=0,dur=4.5,cx=[(0,.48),(1,.53),(2,.49),(2.5,.52),(3,.5)],txt=[(a,b,1450,250,CREME if b!='TAKE 47' else A,c) for a,b,c in ((0,'TAKE 1',.97),(1,'TAKE 2',.97),(2,'TAKE 9',.47),(2.5,'TAKE 23',.47),(3,'TAKE 38',.47),(3.5,'TAKE 47',1))]),
 dict(t='corte',p=M+'tomadas',de=4.5,dur=2.5,cx=[(0,.5)],txt=[(.95,'PERFECT.',1450,230,CREME,.6),(1.6,'ONE MORE.',1450,250,A)]),
 dict(t='corte',p=M+'elenco',de=2.5,dur=2,cx=[(0,.35)],txt=[(.3,'SIGN A',1380,170),(.6,'NOBODY',1550,230,A)]),
 dict(t='corte',p=M+'elenco',de=4.5,dur=3.5,cx=[(0,.35)],txt=[(.2,'MAKE HIM',1380,170,CREME,1.95),(.2,'A LEGEND',1550,230,A,1.95),(2.25,"HE WON'T",1380,170),(2.25,'RETIRE',1550,230,A)]),
 dict(t='corte',p=M+'mae',de=0,dur=4,cx=[(0,.5)],txt=[(.4,'TICKETS SOLD: 1',1380,150),(1.75,'THANKS, MOM',1550,210,A)]),
 dict(t='fim',dur=4,l3=SOON)])}
if __name__=='__main__':
    v,modo=sys.argv[1:3]; W,H,cs=V[v]; os.makedirs('/tmp/vv/s',exist_ok=True)
    if modo=='folha':
        ts=[(c,x) for c in cs for x in (c['dur']*.35,c['dur']*.85)]
        w=W//4 if H>W else W//3; h=H*w//W; S=Image.new('RGB',(w*len(ts),h))
        for i,(c,x) in enumerate(ts):
            try: S.paste(desenha(c,x,W,H).resize((w,h)),(i*w,0))
            except Exception as e: print(c.get('p'),repr(e)[:80])
        S.save(f'/tmp/vv/s/{v}.jpg')
    else:
        with ProcessPoolExecutor(int(os.environ.get('J',3))) as ex: l=list(ex.map(cena,[(c,f'/tmp/vv/s/{v}_{i}.mp4',W,H) for i,c in enumerate(cs)]))
        open(f'/tmp/vv/s/{v}.txt','w').write(''.join(f"file '{x}'\n" for x in l))
        subprocess.run(['ffmpeg','-v','error','-y','-f','concat','-safe','0','-i',f'/tmp/vv/s/{v}.txt','-c','copy',f'/tmp/vv/s/{v}.mp4'],check=True); print(v,sum(c['dur'] for c in cs))
