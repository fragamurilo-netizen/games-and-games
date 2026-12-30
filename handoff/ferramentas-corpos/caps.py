import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from med import *
N='troncoE troncoD pescoço cabeça coxaE coxaD canelaE canelaD péE péD braçoE braçoD anteE anteD mãoE mãoD ombros altoE altoD miolo'.split()
C=[(17,26),(18,27),(1,2),(21,29),(9,11),(10,12),(30,13),(31,14),(13,24),(14,25),(3,5),(4,6),(5,7),(6,8),(7,22),(8,23),(3,4),(26,19),(27,20),(28,1)]
G=[(.45,.50)]*2+[(.27,.25),(.39,.39)]+[(.43,.25)]*2+[(.31,.19)]*2+[(.22,.16)]*2+[(.26,.18)]*2+[(.19,.16)]*2+[(.19,.20)]*2+[(.3,.3)]+[(.50,.46)]*2+[(.52,.32)]
nrm=lambda v:v/np.linalg.norm(v)
def full(p,u,sp=None):
    o=np.zeros((32,3)); o[:17]=p[:17]; up=nrm(p[1]-p[0]); h=p[9]-p[10]; h=nrm(h-up*(h@up))*.18*u; c=p[3]-p[4]; c=nrm(c-up*(c@up))*.28*u; top=p[0]+(p[1]-p[0])*.8
    for s,g in((0,1),(1,-1)): o[17+s]=p[0]+h*g; o[19+s]=top+c*g; o[22+s]=p[7+s]+nrm(p[7+s]-p[5+s])*.26*u; o[24+s]=p[15+s]+nrm(p[15+s]-p[13+s])*.14*u
    for s in(0,1):
        l=nrm(p[13+s]-p[11+s]); b=(p[9+s]-p[11+s]); b=(b-l*(b@l))/u*.4; k=np.linalg.norm(b); b=b*min(1,.13/max(k,1e-6)); o[30+s]=p[11+s]+l*.25*u+b*u
    if sp is None: sp=np.array([up,up,[0,0,0]])
    L=np.linalg.norm(p[1]-p[0]); w=(p[0]+nrm(sp[0])*L*.55+p[1]-nrm(sp[1])*L*.45)/2; o[26]=w+c; o[27]=w-c; o[28]=w
    o[21]=p[2]+sp[2]*.12*u-nrm(p[2]-p[1])*.08*u; o[29]=p[2]-sp[2]*.17*u; return o
def res(P,Q,u):
    r=[]
    T=np.linspace(0,1,21)
    for m in range(20):
        a=P[C[m][0]]+T[:,None]*(P[C[m][1]]-P[C[m][0]]); ra=G[m][0]+T*(G[m][1]-G[m][0])
        for n in range(20):
            b=Q[C[n][0]]+T[:,None]*(Q[C[n][1]]-Q[C[n][0]]); rb=G[n][0]+T*(G[n][1]-G[n][0])
            d=np.linalg.norm(a[:,None]-b[None],axis=2)/u-ra[:,None]-rb[None]
            if d.min()<-.12: r.append((d.min()*21.5,N[m],N[n]))
    return sorted(r)
if __name__=='__main__':
    d=json.load(open(sys.argv[1])); u=np.mean(d['u'])
    for q in d['quadros']:
        P=[full(f(q[sys.argv[2] if len(sys.argv)>2 else 'pontos'][i]).reshape(-1,3),d['u'][i],f(q['coluna'][i]).reshape(-1,3)) for i in(0,1)]
        o=(1-q['topo'],q['topo']); r=res(P[o[0]],P[o[1]],u)
        print('%.2f'%q['t'],' | '.join('B %s×T %s %.0f'%(m,n,-x) for x,m,n in r[:7]))
