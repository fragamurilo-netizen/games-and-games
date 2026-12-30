import numpy as np, sys, struct
from hm import HM
from registro import Molde, vnormals
from foto import shot, strip
from concurrent.futures import ProcessPoolExecutor
h=HM(); m=Molde(h)
def ler(path):
    b=open(path,'rb').read(); n,k=struct.unpack('<II',b[:8]); a=np.frombuffer(b[8:],'<f4').reshape(-1,3).astype(float); return a[:n],a[n:n+k]
def uma(a):
    path,ang,w,hh=a; p,j=ler(path); V=p[m.used]; y0=V[:,1].min(); y1=V[:,1].max(); return shot(V,m.F,ang,w,hh,box=(np.array([0,y0,0]),np.array([0,y1,0])),tint=(190,186,180))
if __name__=='__main__':
    out=sys.argv[1]; angs=[int(x) for x in sys.argv[2].split(',')]; ps=sys.argv[3:]
    with ProcessPoolExecutor(4) as ex: ims=list(ex.map(uma,[(p,a,430,760) for a in angs for p in ps]))
    from PIL import Image
    n=len(ps); W=430*n+6*(n-1); o=Image.new('RGB',(W,760*len(angs)+6*(len(angs)-1)),'white')
    for i,im in enumerate(ims): o.paste(im,((i%n)*436,(i//n)*766))
    o.save(out,quality=92); print(out,o.size)
