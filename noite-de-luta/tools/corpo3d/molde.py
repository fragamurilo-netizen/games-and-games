"""Lê o molde do corpo do jogo (data/corpo3d/humano.bin)."""
import gzip, json, os, struct, numpy as np
MOLDE=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../data/corpo3d/humano.bin')
def carrega(p=MOLDE):
    raw=gzip.decompress(open(p,'rb').read())
    n=struct.unpack('<I',raw[4:8])[0]
    info=json.loads(raw[8:8+n]); b=raw[(8+n+3)&~3:]
    def g(k,t): a=info['toc'][k]; return np.frombuffer(b[a[0]:a[0]+a[1]],t)
    return info,g
if __name__=='__main__':
    info,g=carrega()
    pos=g('pos','<f4').reshape(-1,3)
    print(info['parts'],len(pos),pos.min(0),pos.max(0))
    for k in info['parts']:
        t=g('tri_'+k,'<i4').reshape(-1,3); q=pos[g("rpos","<i4")[t.ravel()]]
        print(k,len(t),q.min(0),q.max(0))
