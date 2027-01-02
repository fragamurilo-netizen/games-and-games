# plota.py caso atleta de ate saida.png : tempo x posição ao longo da linha e do lado (raiz, peso, pés)
import numpy as np, sys
import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
f,i,a,b,out=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4]),sys.argv[5]
raw=np.fromfile(f,dtype='<f4').reshape(-1,320)
p=raw[:,10+i*155:10+i*155+51].reshape(-1,17,3); ex=raw[:,10+i*155+147:10+i*155+155]
t=np.arange(len(p))/60.0
com=p[:,0]+(p[:,1]-p[:,0])*0.30
root=np.stack([ex[:,1],ex[:,2]+ex[:,5]],1)
fig,ax=plt.subplots(3,1,figsize=(16,11),sharex=True)
for k,(ax_,c) in enumerate(((0,0),(1,2))):
    A=ax[ax_]
    A.plot(t[a:b],root[a:b,0 if c==0 else 1],'k--',lw=1,label='raiz do palco')
    A.plot(t[a:b],com[a:b,c],'b',lw=2,label='peso')
    for s,col in ((0,'r'),(1,'g')):
        A.plot(t[a:b],p[a:b,15+s,c],col,lw=1.5,label='bola pé %d'%s)
    A.set_ylabel('x' if c==0 else 'z'); A.grid(alpha=.3)
ax[0].legend(loc='upper left',ncol=5)
ax[2].plot(t[a:b],p[a:b,15,1],'r',t[a:b],p[a:b,16,1],'g'); ax[2].plot(t[a:b],p[a:b,0,1]-2.5,'b'); ax[2].grid(alpha=.3); ax[2].set_ylabel('altura')
plt.tight_layout(); plt.savefig(out,dpi=70)
