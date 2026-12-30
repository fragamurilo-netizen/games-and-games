# algum corpo trocou de lado com o outro? compara o tronco com a ficha crua (rodada solta)
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from caps import *
for p in sorted(glob.glob(sys.argv[1]+'/*.json')):
    e=json.load(open(p)); g=sys.argv[2]+'/'+os.path.basename(p)
    if not os.path.exists(g): continue
    c=json.load(open(g)); bad=[];mx=0
    for q,r in zip(e['quadros'],c['quadros']):
        A=[f(q['pontos'][i]).reshape(-1,3) for i in(0,1)];B=[f(r['pontos'][i]).reshape(-1,3) for i in(0,1)]
        m=lambda X:(X[0][0]+X[0][1])/2-(X[1][0]+X[1][1])/2
        x,y=m(A),m(B); mx=max(mx,*(np.linalg.norm(A[i][:17]-B[i][:17],axis=1).max() for i in(0,1)))
        if x@y/np.linalg.norm(x)/np.linalg.norm(y)<.6: bad.append('%.1f'%q['t'])
    print('%-26s maior desvio %.1f '%(e['nome'],mx),'TROCOU '+' '.join(bad) if bad else '')
