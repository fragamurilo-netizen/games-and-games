# Folha de boneco de palito comparando duas gravações da mesma luta. Precisa de numpy e matplotlib.
# Uso: python3 tools/laboratorio/antes_depois.py ANTES.bin DEPOIS.bin SAIDA.png [colunas]
import os, sys, numpy as np
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','captura'))
import laboratorio as L
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
out=sys.argv[3]; n_cols=int(sys.argv[4]) if len(sys.argv)>4 else 6
A=L.Take(sys.argv[1]); B=L.Take(sys.argv[2])
CM=25.974
def fora(p):
    com=(p[0]+(p[1]-p[0])*.3)[[0,2]]
    pts=[]
    for s in (0,1):
        pts+= [p[13+s][[0,2]],p[15+s][[0,2]]]
    a=(pts[0]+pts[1])/2; b=(pts[2]+pts[3])/2
    d=b-a; L2=d@d
    t=np.clip(((com-a)@d)/max(L2,1e-6),0,1)
    return np.linalg.norm(com-(a+d*t))*CM
def solto(T,k): return T.pos[k]==0 and T.kind[k] in (0,1,2,3) and not T.replay[k] and not T.ended[k]
n=min(A.n,B.n); cand=[]
for k in range(90,n,3):
    if not solto(A,k): continue
    for i in (0,1):
        fa=fora(A.pts[k,i]); fb=fora(B.pts[k,i])
        cand.append((fa,k,i,fb))
cand.sort(reverse=True)
pick=[]
for c in cand:
    if all(abs(c[1]-q[1])>40 for q in pick): pick.append(c)
    if len(pick)==n_cols: break
pick.sort(key=lambda c:c[1])
LIMBS=[(9,11,13),(11,13,10),(13,15,8),(10,12,13),(12,14,10),(14,16,8),(3,5,9),(5,7,8),(4,6,9),(6,8,8)]
def draw(ax,p,d):
    x=(p[:,0]-p[0,0])*d*CM; y=p[:,1]*CM
    z=p[:,2]*d
    order=sorted(LIMBS,key=lambda l:(z[l[0]]+z[l[1]]))
    far='#8a93a6'; near='#e8b48c'
    ax.axhline(0,color='#555',lw=2)
    def limb(a,b,w,c): ax.plot([x[a],x[b]],[y[a],y[b]],color=c,lw=w,solid_capstyle='round',zorder=3)
    nearside=1 if z[10]>z[9] else 0
    for s in (1-nearside,nearside):
        c=near if s==nearside else far
        for a,b,w in ((9+s,11+s,13),(11+s,13+s,10),(13+s,15+s,8)): limb(a,b,w,c)
        for a,b,w in ((3+s,5+s,9),(5+s,7+s,8)): 
            if s!=nearside: limb(a,b,w,c)
        if s!=nearside:
            ax.plot([x[0],x[1]],[y[0],y[1]],color='#c98f66',lw=24,solid_capstyle='round',zorder=3)
            ax.plot([x[1],x[2]],[y[1],y[2]],color='#c98f66',lw=8,zorder=3)
            ax.scatter([x[2]],[y[2]],s=560,color='#e8b48c',zorder=4)
    s=nearside
    for a,b,w in ((3+s,5+s,9),(5+s,7+s,8)): ax.plot([x[a],x[b]],[y[a],y[b]],color=near,lw=w,solid_capstyle='round',zorder=5)
    com=(p[0]+(p[1]-p[0])*.3); cx=(com[0]-p[0,0])*d*CM; cy=com[1]*CM
    f=fora(p); col='#2ca25f' if f<6 else '#d7301f'
    ax.plot([cx,cx],[0,cy],color=col,lw=2.5,ls='--',zorder=6); ax.scatter([cx],[cy],s=60,color=col,zorder=7)
    ax.set_xlim(-75,75); ax.set_ylim(-8,200); ax.set_aspect('equal'); ax.axis('off')
fig,ax=plt.subplots(2,n_cols,figsize=(3.0*n_cols,8.6))
for c,(fa,k,i,fb) in enumerate(pick):
    for row,T,f in ((0,A,fa),(1,B,fb)):
        p=T.pts[k,i]; d=np.sign(T.pts[k,1-i,0,0]-p[0,0]) or 1
        draw(ax[row,c],p,d)
        ax[row,c].set_title(('peso %.0f cm fora dos pés'%f) if f>=6 else 'peso entre os pés',fontsize=11,color='#d7301f' if f>=6 else '#2ca25f')
fig.text(0.01,0.955,'ANTES (4.63)',fontsize=17,weight='bold'); fig.text(0.01,0.475,'CORPO NOVO, nos mesmos instantes da mesma luta',fontsize=17,weight='bold')
plt.subplots_adjust(left=0.01,right=0.99,top=0.90,bottom=0.01,hspace=0.22,wspace=0.02)
plt.savefig(out,dpi=100,facecolor='white'); print(pick)
