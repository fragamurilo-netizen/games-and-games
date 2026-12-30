import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from med import *
for n in ['passa_costas_lateral','raspa_lateral']:
    A=[json.load(open(f'/tmp/{d}/{n}_M77.json'))['quadros'] for d in('fi_s','fi_b')]
    print(n)
    for q,r in zip(*A):
        if q['t']>.95: break
        P=[f(q['pontos'][i]).reshape(-1,3) for i in(0,1)]; R=[f(r['pontos'][i]).reshape(-1,3) for i in(0,1)]
        g=lambda P:(P[0][:2].mean(0)-P[1][:2].mean(0)).round(1)
        print('%.2f'%q['t'],'solto',g(P),'sep',g(R),'| 0 bacia',P[0][0].round(1),R[0][0].round(1),'pesc',P[0][1].round(1),R[0][1].round(1),'| 1 bacia',P[1][0].round(1),R[1][0].round(1),'pesc',P[1][1].round(1),R[1][1].round(1))
