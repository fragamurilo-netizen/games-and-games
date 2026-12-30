import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from caps import *
NM='HIP NECK HEAD SH0 SH1 EL0 EL1 WR0 WR1 HP0 HP1 KN0 KN1 AN0 AN1 TO0 TO1'.split()
for p in sorted(glob.glob(sys.argv[1]+'/*.json')):
    d=json.load(open(p)); X=np.array([[f(q['pontos'][i]).reshape(-1,3)[:17] for i in(0,1)] for q in d['quadros'] if float(sys.argv[2])<q['t']<float(sys.argv[3])])
    s=np.linalg.norm(np.diff(X,axis=0),axis=-1).sum(0); r=np.linalg.norm(X.max(0)-X.min(0),axis=-1); k=np.dstack(np.unravel_index(np.argsort(-s.ravel())[:4],s.shape))[0]
    print('%-26s'%d['nome'],' '.join('%s%s anda %.1f'%('T' if a==d['top'] else 'B',NM[b],s[a,b]) for a,b in k))
