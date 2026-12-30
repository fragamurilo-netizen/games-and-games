"""Resumo dos arquivos do arcos_carreira_probe.gd (--arq): idade e nível do top 15, promessas de fora, subidas e quedas.
python3 tools/arcos_carreira_resumo.py ARQ.json [ARQ2.json]"""
import json,sys,statistics as st
for p in sys.argv[1:]:
    d=json.load(open(p)); print('==',p)
    for s in d['shots'][::2]:
        t=[r for r in s['f'].values() if 0<=r[2]<=15 and not r[5]]
        ages=[r[0] for r in t]
        ros=[r for r in s['f'].values() if r[6] and not r[5]]
        print(s['w'],'top15 n',len(t),'idade',round(st.mean(ages),1),'<=26:',sum(a<=26 for a in ages),'>=36:',sum(a>=36 for a in ages),'nivel top15',round(st.mean(r[1] for r in t),1),'elenco',len(ros),round(st.mean(r[1] for r in ros),1),'idade el',round(st.mean(r[0] for r in ros),1),'<=24 no elenco',sum(r[0]<=24 for r in ros),'<=26 pot>=84 no elenco',sum(r[0]<=26 and r[8]>=84 for r in ros), 'fora', sum(r[0]<=26 and r[8]>=84 and not r[6] and not r[5] for r in s['f'].values()))
    # maiores subidas e descidas em 1 ano
    sh=d['shots']
    up=[];dn=[]
    for i in range(2,len(sh),2):
        for k,r in sh[i]['f'].items():
            q=sh[i-2]['f'].get(k)
            if q and r[6] and not r[5]:
                if r[1]-q[1]>=5: up.append((r[0],q[1],r[1]))
                if r[1]-q[1]<=-5: dn.append((r[0],q[1],r[1]))
    y=d['years']
    print('subiu 5+/ano',len(up)/y,'caiu 5+/ano',len(dn)/y, up[:6], dn[:6])
    # rank: fora do 15 -> top 10 em 1 ano
    j=sum(1 for i in range(2,len(sh),2) for k,r in sh[i]['f'].items() if 0<=r[2]<=10 and not r[5] and (lambda q: not q or q[2]<0 or q[2]>15)(sh[i-2]['f'].get(k)))
    f=sum(1 for i in range(2,len(sh),2) for k,r in sh[i-2]['f'].items() if 0<=r[2]<=5 and (lambda q: q and not q[5] and (q[2]<0 or q[2]>12))(sh[i]['f'].get(k)))
    print('fora do 15 ao top 10 em 1 ano:',j/y,' top5 -> fora do 12 em 1 ano:',f/y)
