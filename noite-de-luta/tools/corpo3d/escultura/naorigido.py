from lugar import em, JOGO, REPO
from ajuste2 import *
from scipy.sparse import coo_matrix, diags, identity, kron
p=np.load(em('pose_%s.npy'%SEX)); X0=posed(p); M,t=blended(p); n=len(X0)
F=m.F
E=np.unique(np.sort(np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1),axis=0)
# diagonais dos quads contam menos
D=coo_matrix((np.concatenate([np.ones(len(E)),-np.ones(len(E))]),(np.tile(np.arange(len(E)),2),np.concatenate([E[:,0],E[:,1]]))),shape=(len(E),n)).tocsr()
G=(D.T@D).tocsr(); deg=diags(1/np.maximum(G.diagonal(),1)); LL=(deg@G); BI=(LL.T@LL).tocsr()
SM=lambda G: kron(G,identity(3),format='csr')
G3=SM(G); B3=SM(BI)
# simetria: par de cada vértice do molde
tr=cKDTree(m.V); dist,mir=tr.query(m.V*MIR); assert dist.max()<.02, dist.max()
# regiões: 1 = segue a escultura; 0 = fica com o molde
fing=sum(m.WM[:,bid['%s%d_%s'%(a,q,sd)]] for a in ('thumb','index','middle','ring','pinky') for q in (1,2,3) for sd in 'lr'); hand=m.g('hand_l','hand_r')+fing; ball=m.g('ball_l','ball_r'); head=m.g('head','eye_l','eye_r')
ss=lambda a,b,x: (lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
data=(1-ss(.25,.6,hand))*(1-ss(.35,.7,ball))*(1-ss(.35,.65,head))
# marcos: mamilos e umbigo
def near(q): return tr.query(np.array(q)*1.0)[1]
nip=(1.30,12.03,1.27) if SEX=='male' else (1.45,11.74,.95)
nav=(1.33,10.12,0) if SEX=='male' else (1.34,10.02,0)
i,j,k=igl.point_mesh_squared_distance(np.array([nip,np.array(nip)*MIR,nav]),TV,TF)[2],0,0
LM=[(near([1.585,3.79,.812]),i[0]),(near([1.585,3.79,-.812]),i[1]),(near([1.385,1.884,0]),i[2])]
def solve(X,lam,beta,alpha,it,gate,first=False):
    global Xc
    for q in range(it):
        N=vnormals(X,F); d2,fi,c=igl.point_mesh_squared_distance(X,TV,TF)
        fn=np.cross(TV[TF[fi,1]]-TV[TF[fi,0]],TV[TF[fi,2]]-TV[TF[fi,0]]); fn/=np.maximum(np.linalg.norm(fn,axis=1,keepdims=True),1e-12)
        w=data*(np.einsum('ij,ij->i',N,fn)>.35)*(np.sqrt(d2)<gate)
        # A = w (nn' + a I)
        blk=w[:,None,None]*(np.einsum('ij,ik->ijk',fn,fn)+alpha*np.eye(3)); r=np.einsum('ijk,ik->ij',blk,c-X0)
        for a,b in LM:
            blk[a]+=np.eye(3)*4; r[a]+=4*(b-X0[a])
        ii=np.repeat(np.arange(n)*3,9)+np.tile(np.repeat(np.arange(3),3),n); jj=np.repeat(np.arange(n)*3,9)+np.tile(np.arange(3),3*n)
        A=coo_matrix((blk.ravel(),(ii,jj)),shape=(3*n,3*n)).tocsc()+lam*G3+beta*B3+1e-6*identity(3*n)
        d=splu(A.tocsc(),permc_spec='MMD_AT_PLUS_A',options=dict(SymmetricMode=True)).solve(r.ravel()).reshape(-1,3)
        d=(d+d[mir]*MIR)*.5; X=X0+d
    print('lam %.3g beta %.3g: erro médio %.4f  p95 %.4f  usados %d  desloc máx %.2f'%(lam,beta,np.sqrt(d2)[data>.9].mean(),np.percentile(np.sqrt(d2)[data>.9],95),(w>0).sum(),np.linalg.norm(d,axis=1).max())); return X
if __name__=='__main__':
    t0=time.time(); X=X0.copy()
    for lam,beta,alpha,it,gate in ((3.,20.,.3,2,1.2),(1.,8.,.2,2,1.),(.3,3.,.1,2,.8),(.1,1.,.06,2,.6),(.03,.3,.04,2,.5),(.012,.1,.03,3,.4)): X=solve(X,lam,beta,alpha,it,gate)
    print(round(time.time()-t0,1),'s')
    # volta para a pose do molde
    Mi=np.linalg.inv(M); R=np.einsum('ijk,ik->ij',Mi,X-t)
    keep=data*1.0
    D0=R-BASE[m.used]            # contra a base caucasiana neutra do sexo
    np.savez(em('fit_%s.npz'%SEX),X=X,X0=X0,R=R,data=data,M=M,t=t,F=F,SRC=SRC)
    print('delta em repouso: média %.3f máx %.3f'%(np.linalg.norm(R-SRC,axis=1).mean(),np.linalg.norm(R-SRC,axis=1).max()))
