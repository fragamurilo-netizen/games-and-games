"""Altura do cabelo no alto e nos lados, franja e corte final de cada atleta. Grava /root/work/cabelo.json"""
import json,numpy as np,cv2
R=json.load(open('/root/work/rotulos_final.json')); K=sorted(R); N=len(K)
fem=json.load(open('/root/work/fem.json')) if __import__('os').path.exists('/root/work/fem.json') else {}
ALT=(.45,.60,.72); ROSTO,FACE=11.8,7.1
M=np.zeros((N,5)); L=np.zeros((N,478,2))
for n,k in enumerate(K):
    a=cv2.imread(f'/root/work/std/{k}.png',cv2.IMREAD_UNCHANGED)[...,3]>128; p=np.load(f'/root/work/medidas/std/{k}.npz')['p'][:,:2]; L[n]=p
    o=(p[468]+p[473])/2; D=p[152,1]-o[1]; w=(p[454,0]-p[234,0])/2; cx=(p[454,0]+p[234,0])/2; c=a[:,max(0,int(cx-.35*w)):int(cx+.35*w)+1]
    top=np.where(c.mean(1)>.35)[0]; top=top[0] if len(top) else 0; M[n,0]=(o[1]-top)/D
    for j,h in enumerate(ALT):
        xs=np.where(a[max(0,int(o[1]-h*D))])[0]; M[n,1+j]=(xs[-1]-xs[0])/2/w if len(xs) else 0
    f=np.load(f'/root/work/lote/{k}.npz')['franja']; M[n,4]=np.median(f[16:24])
o=(L[:,468]+L[:,473])/2; D=L[:,152,1]-o[:,1]; w=(L[:,454,0]-L[:,234,0])/2; cx=(L[:,454,0]+L[:,234,0])/2; X=[]
for i in (10,338,297,332,284,251,389,356,454,109,67,103,54,21,162,127,234,9,151,172,397,136,365): X+=[(L[:,i,0]-cx)/w,(o[:,1]-L[:,i,1])/D]
X=np.array(X+[w/D]).T; cut=np.array([R[k][0] for k in K]); C=cut=='C'; B=np.isin(cut,['C'])
Z=(X-X[B].mean(0))/(X[B].std(0)+1e-6); P=Z@np.linalg.svd(Z[B],full_matrices=False)[2][:7].T; P=np.c_[np.ones(N),P]; REG=np.eye(8)*14.; REG[0,0]=0
osso=np.array([P@np.linalg.solve(P[B].T@P[B]+REG,P[B].T@M[B,c]) for c in range(4)]).T
# erro deixando um de fora
ib=np.where(B)[0]; e=[]
for i in ib:
    t=ib[ib!=i]; e.append([M[i,c]-P[i]@np.linalg.solve(P[t].T@P[t]+REG,P[t].T@M[t,c]) for c in range(4)])
print('calvos',B.sum(),'erro cm',np.std(np.array(e),0)*[ROSTO,FACE,FACE,FACE])
alto_s,lado,meio=(M[:,0]-osso[:,0])*ROSTO,(M[:,1]-osso[:,1])*FACE,(M[:,2]-osso[:,2])*FACE; alto=.62*alto_s+.38*1.12*meio
for c in 'CRSPTFXAKNDMLBU':
    q=cut==c
    if q.any(): print(c,q.sum(),'alto',np.percentile(alto[q],[10,50,90]).round(2),'lado',np.percentile(lado[q],[10,50,90]).round(2),'testa',np.percentile(M[q,4],[10,50,90]).round(2))
np.savez('/root/work/cabelo.npz',k=K,alto=alto,lado=lado,meio=meio,testa=M[:,4],cut=cut)
for k in open('/root/work/scripts/grupo.sh').read().split('"')[1].split():
    i=K.index(k); print(f'{k:22s}',R[k],'alto %.1f lado %.1f meio %.1f testa %.2f'%(alto[i],lado[i],meio[i],M[i,4]))
