import sys, os, numpy as np; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../escultura'))
from lugar import em
from PIL import Image
from scipy.ndimage import gaussian_filter
d=np.load(sys.argv[1]); out=sys.argv[2]
W,H=1024,512
def borr(x,s):
    return np.hstack([gaussian_filter(x[:,:W//2],s,mode=('nearest','wrap')),gaussian_filter(x[:,W//2:],s,mode=('nearest','wrap'))])
rng=np.random.default_rng(3)
def cod(x,lim): return np.clip(np.clip(x/lim,-1,1)*.49*255+128+rng.uniform(-.5,.5,x.shape),0,255)
def luz(h):
    # fundo de dobra em três larguras, em dm por pixel (~0,011)
    s=0
    for sg,w in ((4,.45),(9,.35),(18,.20)): s=s+w*np.maximum(0,borr(h,sg)-h)/(sg*.011)
    return np.exp(-2.6*s)
lim=1.0
a=np.dstack([cod(d['Aa'],lim),cod(d['Ab'],lim),cod(d['Ba'],lim),cod(d['Bb'],lim)]).round().astype('u1')
Image.fromarray(a,'RGBA').save(out+'/dobras.png',optimize=True)
hl=.16
b=np.dstack([cod(d['Ah'],hl),cod(d['Bh'],hl),luz(d['Bh'])*255,luz(d['Ah'])*255]).clip(0,255).round().astype('u1')
Image.fromarray(b,'RGBA').save(out+'/dobras_sombra.png',optimize=True)
print('sombra A p1/p10/p50',np.percentile(luz(d['Ah']),[1,10,50]).round(2),'B',np.percentile(luz(d['Bh']),[1,10,50]).round(2),'corte',[(np.abs(d[k])>lim).mean().round(4) for k in ('Aa','Ab','Ba','Bb')])
# folha para olhar: luz de lado e a sombra
v=[]
for p in 'AB':
    n=np.dstack([-d[p+'a'],d[p+'b'],np.ones((H,W))]); n/=np.linalg.norm(n,axis=-1,keepdims=True); li=np.clip((n*np.array([-.45,-.55,.7])).sum(-1),0,1)
    v.append(li*255); v.append(luz(d[p+'h'])*255)
Image.fromarray(np.vstack(v).clip(0,255).astype('u1')).save(em('dobras_ver.png'))
