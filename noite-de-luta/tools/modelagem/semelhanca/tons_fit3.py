import glob,re,numpy as np
from scipy.optimize import least_squares
X=[];Y=[]
for f in glob.glob('/root/work/tons_*.log'):
    for l in open(f):
        m=re.match(r'TOM \S+ (\S+) (\S+) (\S+) -> (\S+) (\S+) (\S+)',l)
        if m:
            v=list(map(float,m.groups())); X.append(v[:3]); Y.append(v[3:])
X=np.array(X);Y=np.array(Y)
def f(p,x):
    S=p[:3];a=p[3:6];g=p[6:9];b=p[9:12]
    return S*(1-np.exp(-(a*np.maximum(x,1e-4)**g+b)))
p0=np.r_[1,1,1,2.5,2.5,2.5,1.2,1.2,1.2,0,0,0]
r=least_squares(lambda p:(f(p,X)-Y).ravel(),p0,bounds=(np.r_[np.full(9,.3),np.zeros(3)],np.r_[np.full(3,1.05),np.full(3,9),np.full(3,3.),np.full(3,.25)]))
p=r.x; e=f(p,X)-Y
print('erro rms',np.sqrt((e**2).mean(0))*255,'max',abs(e).max(0)*255); print(np.round(p,4).tolist())
def inv(t):
    S=p[:3];a=p[3:6];g=p[6:9];b=p[9:12]
    L=np.maximum(-np.log(np.maximum(1-t/S,.02))-b,1e-4); return (L/a)**(1/g)
def s(l): return np.where(l<=.0031308,12.92*l,1.055*np.maximum(l,1e-9)**(1/2.4)-.055)
def want(c):
    y=c@[.3,.6,.1]; return np.clip((y+(c-y)*.93)*.93,0,1)
for k in open('/root/work/scripts/grupo.sh').read().split('"')[1].split():
    t=s(np.load(f'/root/work/lote/{k}.npz')['tom'][::-1]); w=want(t); m=inv(w)
    print(f'{k:22s} foto {(t*255).round()} quero {(w*255).round()} material {np.round(m,3)} g/r {m[1]/m[0]:.2f} b/r {m[2]/m[0]:.2f}')
