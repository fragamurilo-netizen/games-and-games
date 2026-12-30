from lugar import em, JOGO, REPO
import numpy as np
from hm import HM
def game(v): return np.stack([-v[:,1],v[:,2],-v[:,0]],1)*10.0
def load(s,l):
    z=np.load(em('%s_%d.npz'%(s,l))); return z
def faces(z):
    off=np.concatenate([[0],np.cumsum(z['lt'])]); return [z['li'][off[i]:off[i+1]] for i in range(len(z['lt']))]
class Esc:
    """Escultura no nível base com as regiões marcadas pelo artista."""
    def __init__(s, sex):
        z=load(sex,0); s.v=game(z['v']); s.f=faces(z); s.fs=z['fs']
        s.reg={}
        for r in np.unique(s.fs): s.reg[int(r)]=set(np.concatenate([s.f[i] for i in np.where(s.fs==r)[0]]).tolist())
    def loop(s,a,b):
        i=np.array(sorted(s.reg[a]&s.reg[b])); assert len(i)>2,(a,b,len(i)); p=s.v[i]; return p, (p.min(0)+p.max(0))/2, p.mean(0)
    def tip(s,r,axis):
        p=s.v[np.array(sorted(s.reg[r]))]; return p[np.argmax(p@axis)]
# lado +Z (direito do atleta, "l" do jogo)
ARM=dict(sh=(1,20),el=(20,11),wr=(11,10))
FIN={1:(84,85,86,87),2:(88,89,90,91),3:(92,93,94,95),4:(96,97,98,99),5:(100,101,102,103)}
if __name__=='__main__':
    h=HM()
    for sex in ('male','female'):
        e=Esc(sex); print(sex, len(e.v))
        for n,(a,b) in dict(ombro=(1,20),cotovelo=(20,11),punho=(11,10),pescoco=(1,17),quadril=(18,23),cintura=(1,19),bacia=(19,18),joelho=(23,16),tornozelo=(16,13),dedosdope=(13,26)).items():
            try: p,c,m=e.loop(a,b); print('%-10s'%n, len(p), 'centro', c.round(2), 'média', m.round(2), 'tam', (p.max(0)-p.min(0)).round(2))
            except AssertionError as x: print(n,'sem',x)
        for f,(a,b,c,d) in FIN.items():
            print('dedo',f,[e.loop(x,y)[1].round(2).tolist() for x,y in ((10,a),(a,b),(b,c))], e.v[sorted(e.reg[d])].mean(0).round(2))
    for k in ['l-clavicle','l-shoulder','l-elbow','l-hand','l-upper-leg','l-knee','l-ankle','l-foot-1','l-foot-2','neck','head','head-2','spine-1','spine-2','spine-3','spine-4','pelvis']+['l-finger-%d-%d'%(i,j) for i in range(1,6) for j in range(1,5)]: print(k,h.joints[h.jid[k]].round(2))
