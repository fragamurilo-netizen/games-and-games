from lugar import em, JOGO, REPO
import gzip, json, struct, numpy as np
P=JOGO+'/data/corpo3d/humano.bin'
class HM:
    def __init__(s, path=P):
        raw=gzip.decompress(open(path,'rb').read()); assert raw[:4]==b'NLH1'
        n=struct.unpack('<I',raw[4:8])[0]; s.info=json.loads(raw[8:8+n]); s.blob=raw[(8+n+3)&~3:]
        g=s.get
        s.pos=g('pos','<f4',3).astype(float); s.rpos=g('rpos','<i4'); s.uv=g('uv','<f4',2); s.bones=g('bones','<i4',4); s.w=g('weights','<f4',4); s.cloth=g('cloth','<f4',4)
        s.joints=g('joints','<f4',3).astype(float); s.tri={k:g('tri_'+k,'<i4',3) for k in s.info['parts']}; s.jid={k:i for i,k in enumerate(s.info['joints'])}; s.bid={k:i for i,k in enumerate(s.info['bones'])}
    def get(s,k,t,c=0):
        a,b=s.info['toc'][k]; x=np.frombuffer(s.blob[a:a+b],t); return x.reshape(-1,c) if c else x
    def delta(s,tag):
        d=np.zeros_like(s.pos); d[s.get(tag+'.i','<i4')]=s.get(tag+'.d','<f4',3); return d, s.get(tag+'.j','<f4',3).astype(float)
if __name__=='__main__':
    h=HM(); print(h.pos.shape, len(h.rpos), {k:v.shape for k,v in h.tri.items()}); print(h.info['bones']); print(h.info['joints']); print(h.info['macros'], h.info['expr']); print(len(h.info['morphs']), sorted(h.info['morphs'])[:200])
    print(h.pos.min(0), h.pos.max(0)); 
    for k in ('neck','head','pelvis','l-shoulder','l-elbow','l-hand','l-upper-leg','l-knee','l-ankle','l-foot-1','l-finger-3-1','l-finger-3-4','l-eye','r-shoulder'): print(k, h.joints[h.jid[k]].round(3))
    for m in h.info['macros']:
        d,_=h.delta('m:'+m); print(m, np.abs(d).max().round(3), np.linalg.norm(d,axis=1).mean().round(3))
