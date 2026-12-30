# para os piores pontos da malha: parte, cápsula própria mais próxima e quanto passa dela
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from caps import *
def sd(v,P,u):
    best=np.full(len(v),9.); w=np.zeros(len(v),int)
    for k,((a,b),(ra,rb)) in enumerate(zip(C,G)):
        A,B=P[a],P[b]; ab=B-A; L=ab@ab; t=np.clip((v-A)@ab/L,0,1) if L>1e-9 else np.zeros(len(v))
        x=np.linalg.norm(v-A-t[:,None]*ab,axis=1)/u-(ra+t*(rb-ra)); c=x<best; best[c]=x[c]; w[c]=k
    return best,w
d=json.load(open(sys.argv[1])); ms=[load(m) for m in d['malha']]; T0=[float(x) for x in sys.argv[2].split(',')]
for q in d['quadros']:
    if min(abs(q['t']-x) for x in T0)>.11: continue
    sk=[skin(ms[i],q['ossos'][i]) for i in(0,1)]; P=[full(f(q['pontos'][i]).reshape(-1,3),d['u'][i],f(q['coluna'][i]).reshape(-1,3)) for i in(0,1)]
    r=res(P[1-q['topo']],P[q['topo']],np.mean(d['u'])); print('%.2f'%q['t'],q['k'],' | '.join('%s×%s %.0f'%(m,n,-x) for x,m,n in r[:5]))
    for a in(0,1):
        b=1-a; tr=cKDTree(sk[b][0]); dp,j=depth(sk[a][0],sk[b][0],sk[b][1],tr,ms[b][5]); k=np.where(dp>.12)[0]
        if not len(k): continue
        k=k[dp[k].argsort()[::-1]]; own,wo=sd(sk[a][0][k],P[a],d['u'][a]); oth,wt=sd(sk[a][0][k],P[b],d['u'][b]); os,ws=sd(sk[b][0][j[k]],P[b],d['u'][b])
        seen=set()
        for z in range(len(k)):
            key=(ms[a][4][k[z]],ms[b][4][j[k[z]]])
            if key in seen or len(seen)>4: continue
            seen.add(key); print('   %s %-9s em %-9s fundo %.0fcm | própria %s %+.2f | dentro da cápsula %s %+.2f | pele do outro passa %s %+.2f'%('T' if a==q['topo'] else 'B',*key,dp[k[z]]*21.5,N[wo[z]],own[z],N[wt[z]],oth[z],N[ws[z]],os[z]))
