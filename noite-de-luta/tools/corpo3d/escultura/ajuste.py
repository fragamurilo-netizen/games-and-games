"""Ajuste do molde na escultura. Uso: ajuste.py male|female"""
import numpy as np, sys, time
from scipy import sparse
from scipy.sparse.linalg import splu
from scipy.optimize import least_squares
from scipy.spatial import cKDTree
import igl
from hm import HM
from juntas import Esc, load, game, FIN
from registro import Molde, tris, vnormals, frame
SEX=sys.argv[1] if len(sys.argv)>1 else 'male'
h=HM(); m=Molde(h)
dc,jc=h.delta('m:%s-caucasian'%SEX); dm_,jm=h.delta('m:%s-max-average'%SEX)
K=.5 if SEX=='male' else .3
BASE=h.pos+dc; JB=h.joints+jc
SRC=(BASE+K*dm_)[m.used]; J={k:(JB+K*jm)[i] for k,i in h.jid.items()}
z0=Esc(SEX); z1=load(SEX,1); TV=game(z1['v']); TF=tris(z1); TN=vnormals(TV,TF)
e=z0
# ---- juntas da escultura (lado +Z), pelo encontro das regiões
def mid(a,b,c=False): return e.loop(a,b)[1 if c else 2]
tip=lambda r:e.v[sorted(e.reg[r])].mean(0)
tj={'l-elbow':mid(20,11),'l-hand':mid(11,10),'l-knee':mid(23,16),'l-ankle':mid(16,13)+[0.12,0.25,0]}
tj['l-upper-leg']=np.array([0.05,8.35,.98]) if SEX=='male' else np.array([-.02,8.30,.93])
tj['l-shoulder']=np.array([-0.18,13.35,1.86]) if SEX=='male' else np.array([-.18,13.05,1.50])
tj['l-clavicle']=np.array([.35,13.55,.25]) if SEX=='male' else np.array([.3,13.2,.22])
for f,(a,b,c,d) in FIN.items():
    root=mid(10,a); one=mid(a,b); two=mid(b,c); t=tip(d)
    if f>1:
        # a junta da base fica dentro da palma, antes da prega do dedo
        tj['l-finger-%d-1'%f]=root-(one-root)*.62
    else: tj['l-finger-1-1']=root
    tj['l-finger-%d-2'%f]=one; tj['l-finger-%d-3'%f]=two; tj['l-finger-%d-4'%f]=t
foot=e.v[sorted(e.reg[13])]
tj['l-foot-1']=e.loop(13,26)[2]*[1,0,1]+[.1,.12,-.1]; tj['l-foot-2']=np.array([e.v[sorted(e.reg[95-0])].mean(0)*0+e.v[sorted(e.reg[39])].mean(0)])[0]*[1,0,1]+[.1,.1,0]
if __name__=='__main__':
    print('junta          molde               escultura')
    for k in tj: print('%-14s'%k, J[k].round(2), tj[k].round(2))
    for k in ('neck','head','spine-1','spine-2','spine-3','spine-4','pelvis'): print(k,J[k].round(2))
    L=lambda A,a,b: np.linalg.norm(A[a]-A[b])
    for a,b in (('l-shoulder','l-elbow'),('l-elbow','l-hand'),('l-upper-leg','l-knee'),('l-knee','l-ankle'),('l-hand','l-finger-3-1')): print(a,b,round(L(J,a,b),2),round(L(tj,a,b),2))
    print('molde caixa',SRC.min(0).round(2),SRC.max(0).round(2)); print('escultura',TV.min(0).round(2),TV.max(0).round(2))
