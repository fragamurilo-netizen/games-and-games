import csv,numpy as np,sys
R=list(csv.DictReader(open(sys.argv[1])))
f=lambda r,k: float(r[k])
for fem in '01':
    S=[r for r in R if r['fem']==fem]
    h=np.array([f(r,'topo')-f(r,'sola') for r in S]); cm=np.array([f(r,'altura') for r in S]); H=np.array([f(r,'cresce') for r in S])
    alt=h*25.974
    print('fem',fem,len(S),'altura na malha - ficha: media %.2f cm dp %.2f pior %.1f'%((alt-cm).mean(),(alt-cm).std(),np.abs(alt-cm).max()))
    for k in ['ombro','sup','ant','mao','ob_y','pun_y','entreperna']:
        v=np.array([f(r,k) for r in S])/h
        print('   %-10s %.4f dp %.4f'%(k,v.mean(),v.std()))
    sa=np.array([f(r,'sup')+f(r,'ant') for r in S])/h; ape=np.array([f(r,'env')/f(r,'altura') for r in S]); vao=np.array([f(r,'vao') for r in S])/h
    print('   braco+ante %.4f'%sa.mean(),'inclinacao por ape %.2f'%np.polyfit(ape,sa,1)[0])
    print('   ape ficha %.3f soma na malha %.3f dif %.3f dp %.3f'%(ape.mean(),vao.mean(),(vao-ape).mean(),(vao-ape).std()))
    kg=np.array([f(r,'malha_kg')/(f(r,'kg')*.98) for r in S]); esc=(cm/h)/(np.array([f(r,'cm_u') for r in S])/H)
    print('   kg malha/ficha %.3f dp %.3f; escala real/usada %.4f'%(kg.mean(),kg.std(),esc.mean()))
    dedo=(np.array([f(r,'ob_y') for r in S])/h-sa-np.array([f(r,'mao') for r in S])/h)
    print('   ponta do dedo com o braço caido: %.3f da altura (gente .377)'%dedo.mean())
