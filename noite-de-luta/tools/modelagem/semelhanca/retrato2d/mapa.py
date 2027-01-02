"""mapa.py MOLDE.npz ... : log(foto/retrato) no molde -> PCA -> data/world/feicoes2d.bin
Com mais de um molde, o segundo foi desenhado já com o mapa: a sobra dele entra somada."""
import numpy as np,cv2,json,sys,zlib,struct,os
KL,KC=int(os.environ.get('KL',72)),12
def le(f):
    z=np.load(f); F=z['foto'][:,32:128,40:120].astype('f4')/255; R=z['ret'][:,32:128,40:120].astype('f4')/255; ok=z['ok'][32:128,40:120].astype('f4')*z['livre'][:,32:128,40:120].astype('f4')
    L=np.log((F+.025)/(R+.025)); return [str(x) for x in z['k']],L,ok
k,L,ok=le(sys.argv[1]); W=np.array([.3,.59,.11],'f4')
if len(sys.argv)>2:
    ant=np.load('feito.npz')['M']; k2,L2,_=le(sys.argv[2]); assert k2==k; L=ant+.8*L2
def borra(a,mm,s):
    return np.stack([cv2.GaussianBlur(x*m[...,None],(0,0),s)/np.maximum(cv2.GaussianBlur(m,(0,0),s),1e-3)[...,None] for x,m in zip(a,mm)])
cheio=cv2.morphologyEx(np.load(sys.argv[1])['ok'][32:128,40:120].astype('f4'),cv2.MORPH_CLOSE,np.ones((17,17),'u1'))
fino=borra(L,ok,.75); largo=borra(L,ok,5.); L=fino*ok[...,None]+largo*(1-ok[...,None])*.6
borda=np.clip((cv2.distanceTransform(cheio.astype('u1'),cv2.DIST_L2,5)-1.5)/9,0,1); borda=borda*borda*(3-2*borda)
y=(L*W).sum(-1); c=L-y[...,None]
# brilho do contraluz na beirada do rosto não é dele
y=np.where(y>0,.5*np.tanh(y/.5),.85*np.tanh(y/.85)); M=(y[...,None]+.9*np.clip(c,-.35,.35))*borda[None,:,:,None]
Y=(M*W).sum(-1).reshape(len(k),-1); Cc=M-(M*W).sum(-1)[...,None]; Cs=np.stack([cv2.resize(x[...,[0,2]],(20,24),interpolation=cv2.INTER_AREA) for x in Cc]).reshape(len(k),-1)
def pca(X,K):
    m=X.mean(0); U,S,V=np.linalg.svd(X-m,full_matrices=False); B=V[:K]; c=(X-m)@B.T; e=np.abs(B).max(1); q=np.abs(c).max(0)/127
    Bi=np.round(B/e[:,None]*127).astype('i1'); ci=np.round(c/q).astype('i1'); un=(e/127*q).astype('f4'); rec=m+(ci*un)@Bi.astype('f4')
    print('K',K,'sobra',np.sqrt(((rec-X)**2).mean()),'de',np.sqrt(((X-m)**2).mean())); return m.astype('f4'),Bi,ci,un,rec
a=pca(Y,KL); b=pca(Cs,KC)
blob=a[0].tobytes()+b[0].tobytes()+a[3].tobytes()+b[3].tobytes()+a[1].tobytes()+b[1].tobytes()+a[2].tobytes()+b[2].tobytes()
head=json.dumps({'nomes':k,'kl':KL,'kc':KC},separators=(',',':')).encode()
out=b'CPF1'+struct.pack('<iii',len(head),len(blob),0)+head+zlib.compress(blob,9)
open('/home/user/games-and-games/noite-de-luta/data/world/feicoes2d.bin','wb').write(out); print(len(out)//1024,'KB')
rc=np.stack([cv2.resize(x.reshape(24,20,2),(80,96),interpolation=cv2.INTER_CUBIC) for x in b[4]]); g=-(rc[...,0]*.3+rc[...,1]*.11)/.59
M=a[4].reshape(-1,96,80)[...,None]+np.stack([rc[...,0],g,rc[...,1]],-1); np.savez('feito.npz',M=M.astype('f4'))
