"""Posa a mão fora do jogo: mede o que atravessa e mostra quatro vistas."""
from lugar import em, JOGO, REPO
import numpy as np, sys, json
from etapas import m
from foto import shot
from PIL import Image
from scipy.spatial.transform import Rotation as R
def maos(p):
    b=open(p,'rb').read(); n,nb=np.frombuffer(b,'<u4',2); o=8
    P=np.frombuffer(b,'<f4',n*3,o).reshape(-1,3).astype(float); o+=n*12
    T=np.frombuffer(b,'<f4',nb*12,o).reshape(-1,12).astype(float); o+=nb*48
    L=np.frombuffer(b,'<f4',nb,o).astype(float); o+=nb*4
    B=np.frombuffer(b,'<i4',n*4,o).reshape(-1,4); o+=n*16
    W=np.frombuffer(b,'<f4',n*4,o).reshape(-1,4).astype(float); o+=n*16
    k=np.frombuffer(b,'<f4',1,o)[0]
    M=np.tile(np.eye(4),(nb,1,1)); M[:,:3,0]=T[:,0:3]; M[:,:3,1]=T[:,3:6]; M[:,:3,2]=T[:,6:9]; M[:,:3,3]=T[:,9:12]
    return dict(P=P,M=M,L=L,B=B,W=W,k=float(k))
HAND,FING=20,24
FAN=[0,-.03,-.01,.02,.06]
CL=[[84.0,98.0,44.0],[88.0,98.0,46.0],[90.0,92.0,38.0],[94.0,90.0,38.0]]
TH=[[-3.0,2.5,.7],[-2.7,2.7,-1.9],[-.25,.30,-3.1]]
def arc(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); c=np.cross(a,b); d=a@b
    q=np.append(c,1+d); return R.from_quat(q/np.linalg.norm(q)).as_matrix()
def posa(H,cl=CL,th=TH,giro=(0,0,0)):
    M=H['M'].copy(); inv=np.linalg.inv(H['M'])
    Hn=H['M'][HAND].copy(); Hn[:3,:3]/=np.linalg.norm(Hn[:3,:3],axis=0); Hi=np.linalg.inv(Hn)
    for f in range(5):
        par=np.eye(3); ang=0; up=HAND
        for q in range(3):
            i=FING+f*3+q; loc=inv[up]@H['M'][i]; nat=loc[:3,:3]/np.linalg.norm(loc[:3,:3],axis=0)
            if f==0: v=np.array(th[q],float)
            else:
                ang+=np.radians(cl[f-1][q]); v=np.array([-np.sin(ang),np.cos(ang),FAN[f]*(.5 if q==2 else 1)])
            v/=np.linalg.norm(v)
            fist=arc(nat[:,1],par.T@v)@nat
            if f==0 and giro[q]:
                fist=fist@R.from_rotvec([0,np.radians(giro[q]),0]).as_matrix()
            par=par@fist
            Lm=np.eye(4); Lm[:3,:3]=fist; Lm[:3,3]=loc[:3,3]; M[i]=M[up]@Lm; up=i
    S=M@inv
    Ph=np.c_[H['P'],np.ones(len(H['P']))]
    out=np.zeros_like(H['P'])
    for c in range(4):
        out+=(np.einsum('nij,nj->ni',S[H['B'][:,c]],Ph)[:,:3])*H['W'][:,c:c+1]
    out=(np.c_[out,np.ones(len(out))]@Hi.T)[:,:3]*H['k']
    J=np.array([[(Hi@M[FING+f*3+q])[:3,3]*H['k'] for q in range(3)]+[((Hi@M[FING+f*3+2])[:3,3]+(Hi@M[FING+f*3+2])[:3,1]/np.linalg.norm((Hi@M[FING+f*3+2])[:3,1])*H['L'][FING+f*3+2])*H['k']] for f in range(5)])
    return out,J
def dono(H):
    return H['B'][np.arange(len(H['B'])),H['W'].argmax(1)]
VI=[('palma',(-1,.1,.25)),('dedao',(-.25,.1,1)),('ponta',(-.55,1,.35)),('meio',(-.8,-.25,.9))]
def ver(V,F,way,s=420,r=7.5):
    way=np.array(way,float); way/=np.linalg.norm(way); up=np.array([0,1.,0]) if abs(way[1])<.8 else np.array([1.,0,0])
    x=np.cross(up,way); x/=np.linalg.norm(x); y=np.cross(way,x); c=np.array([-2,7,0])
    Q=(V-c)@np.array([way,y,-x]).T
    return shot(Q,F,0,s,s,box=(np.array([0,-r,0]),np.array([0,r,0])),tint=(214,170,146))
def regiao(H):
    d=dono(H); return np.isin(d,[HAND]+list(range(FING,FING+15)))
def folha(out,H,casos):
    k=regiao(H)[m.used]; F=m.F[k[m.F].all(1)]; W=420; o=Image.new('RGB',(W*4,W*len(casos)))
    for r,(cl,th,g) in enumerate(casos):
        V,J=posa(H,cl,th,g)
        for c,(n,w) in enumerate(VI): o.paste(ver(V[m.used],F,w),(c*W,r*W))
        print(np.round(J[0],2).tolist(), 'pontas',np.round(J[1:,3],2).tolist())
    o.save(out); print(out,o.size)
if __name__=='__main__':
    H=maos(em('maoh.maos'))
    A=(CL,TH,(0,0,0))
    cl2=[[84,104,66],[88,104,68],[90,100,66],[94,98,64]]
    B=(cl2,[[-3.1,1.55,.5],[-3.0,2.3,-1.6],[.25,-.5,-3.0]],(0,0,0))
    folha(em('punho1.png'),H,[A,B])
