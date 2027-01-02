"""Cores medidas na foto: cabelo (meio e iluminado), barba, sobrancelha e íris, em sRGB 0..1 (RGB)."""
from pele3 import *
def pic(k):
    a=foto(k); al=a[...,3]/255; s=np.load(f'/root/work/seg/{k}.npz')['m'].astype('f4').transpose(1,2,0)/255
    s=cv2.resize(s,(a.shape[1],a.shape[0]),interpolation=cv2.INTER_LINEAR); return a[...,:3][...,::-1]/255.,al,s
LR=np.array([.2126,.7152,.0722])
def cabelo(k):
    c,al,s=pic(k); I=lin(c); p=pts(k)[:,:2]; d=np.linalg.norm(p[468]-p[473]); e=(p[468]+p[473])/2
    yy,xx=np.mgrid[:c.shape[0],:c.shape[1]]
    core=cv2.erode((al>.97).astype('uint8'),np.ones((9,9)))
    m=(s[...,1]>.8)&(core>0)&(yy<e[1]-.25*d)&(abs(xx-e[0])<1.15*d)
    n=int(m.sum()); 
    if n<60: return None,None,n/d/d
    x=I[m]; L=x@LR; o=np.argsort(L); q=lambda a,b: x[o[int(a*n):max(int(b*n),int(a*n)+1)]].mean(0)
    return srgb(q(.25,.60)),srgb(q(.65,.90)),n/d/d
def iris(k):
    """Cor da íris: anel entre a pupila e a borda, longe do reflexo; a esclera diz quanta luz havia ali."""
    c,al,s=pic(k); I=lin(c); q=np.load(f'/root/work/medidas/std/{k}.npz')['p'][:,:2]; out=[];bri=[]
    for ctr,ring,eye in ((468,[469,470,471,472],EYES[0]),(473,[474,475,476,477],EYES[1])):
        o=q[ctr]; r=np.mean([np.linalg.norm(q[i]-o) for i in ring]); 
        yy,xx=np.mgrid[int(o[1]-2.6*r):int(o[1]+2.6*r)+1,int(o[0]-3*r):int(o[0]+3*r)+1]
        op=np.zeros(c.shape[:2],'uint8'); cv2.fillPoly(op,[np.round(q[eye]).astype(int)],1)
        R=np.hypot(xx-o[0],yy-o[1])/r; inn=op[yy,xx]>0; v=I[yy,xx]; L=v@LR
        m=inn&(R>.42)&(R<.86)&(yy>o[1]-.45*r)
        if m.sum()<8: continue
        x=v[m]; l=L[m]; lo,hi=np.percentile(l,[20,70]); x=x[(l>=lo)&(l<=hi)]; out.append(np.median(x,0))
        w=inn&(R>1.15); 
        if w.sum()>6: bri.append(np.percentile(L[w],80))
    if not out: return None,None
    return np.mean(out,0),(float(np.mean(bri)) if bri else None)
def barbac(k,e=None):
    """cor do fio da barba: o escuro dela, no que a luz larga deixa ver"""
    e=e or pele(k); w=e['beard']*e['see']*(e['dif']>.75)*(vv>.62)
    if (w>.6).sum()<400: return None,None
    a=e['rho'] if 'rho' in e else None
    x=(e['alb']*e['A'])[w>.6][:,::-1]; L=x@LR; o=np.argsort(L); n=len(o); q=lambda a,b: x[o[int(a*n):int(b*n)]].mean(0)
    return srgb(q(.15,.50)),srgb(q(.60,.88))
if __name__=='__main__':
    for k in sys.argv[1:]:
        h,l,n=cabelo(k); i,b=iris(k); e=pele(k); bd,bl=barbac(k,e); f=lambda x: None if x is None else (np.array(x)*255).round().astype(int).tolist()
        print(f'{k:22s} cabelo {f(h)} {f(l)} {n:.2f} | iris {f(srgb(i)) if i is not None else None} escl {None if b is None else round(b,2)} | barba {f(bd)} {f(bl)}')
