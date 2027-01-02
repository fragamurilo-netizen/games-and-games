"""calibra_passo.py MEDIDA.npz ENTRADA.npz SAIDA.npz [passo] : corrige o traço de todo rosto (T) e o ganho (G) e grava no arquivo do jogo"""
import sys; sys.path.insert(0,'/root/work/scripts')
import numpy as np, cv2
from traco import *
from bloco import muda
m=np.load(sys.argv[1]); a=np.load(sys.argv[2]); st=float(sys.argv[4]) if len(sys.argv)>4 else .8; T,G=a['T'].copy(),a['G'].copy()
_,_,z=medias(); yy,xx=np.mgrid[:H,:W]; side=np.abs((xx+.5)/W-.5); y=(yy+.5)/H
conf=sm(.55,.90,z['share'])*sm(20,90,z['n2'])*sm(.27,.20,side)*cv2.GaussianBlur(cv2.erode(m['M'].astype('f4'),np.ones((9,9))),(0,0),4)
# simétrico: o rosto médio não tem lado
d=m['mf']-m['mr']; d=(d+d[:,::-1])/2; T=np.clip(T+st*conf*d,-1.15,.9); T=(T+T[:,::-1])/2
g=np.clip(m['G'],.35,1.5); g=(g+g[:,::-1])/2; c=(m['C']+m['C'][:,::-1])/2; k=conf*sm(.30,.55,c); G=np.clip(G*np.exp(-.7*k*np.log(g)),.7,1.7); G=cv2.GaussianBlur(G.astype('f4'),(0,0),4,sigmaY=7)
np.savez(sys.argv[3],T=T.astype('f4'),G=G.astype('f4')); print(muda('/home/user/games-and-games/noite-de-luta/data/world/semelhanca3d.bin',{'traco':('u1',bloco(T,G))})//1024,'KB','passo médio %.3f'%np.abs(st*conf*d).mean())
q=lambda x,s,o=.5:(np.clip(x*s+o,0,1)*255).astype('u1'); cv2.imwrite(sys.argv[3][:-4]+'.png',np.hstack([q(a['T'],.8),q(T,.8),q(conf*d,1.),q(G,.5,0)]))
