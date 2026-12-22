"""Base do ajuste aos lutadores reais: molde, alinhamento 3D, malha em baixa
resolucao e a rede de reconhecimento usada como juiz da semelhanca."""
import sys,os,json,glob
import numpy as np,cv2,fontes,malha
AQUI=os.path.dirname(os.path.abspath(__file__))
W=os.environ.get('OBRA','/opt/w'); SCAN=os.environ.get('SCAN','/opt/scan'); MODELOS=os.environ.get('MODELOS','/opt/m')
JOGO=os.path.normpath(AQUI+'/../..')
D=np.load(W+'/molde.npz'); C=D['canon'].astype(np.float64); MOD=D['modos']; NOM=[str(x) for x in D['nomes']]; PES=D['pesos']; TRI=D['tri']; PROF=D['prof']
F=np.load(W+'/formas.npz'); IDS=[str(i) for i in F['ids']]; FO=F['f']; Z=F['z']
FICHA=json.load(open(W+'/fichas.json'))
FEM=np.array([FICHA[i]['fem'] for i in IDS]); TOM=np.array([FICHA[i]['cor'] for i in IDS])
M3=np.concatenate([FO[:,:478].mean(0),Z.mean(0)[:,None]],1)
RIG=[i for i in range(478)]
def rigido(P,Q):
    """Semelhanca 3D que leva P em Q (minimos quadrados)."""
    a,b=P.mean(0),Q.mean(0); U,S,Vt=np.linalg.svd((P-a).T@(Q-b)); d=np.sign(np.linalg.det(Vt.T@U.T)); E=np.diag([1,1,d])
    R=Vt.T@E@U.T; s=(S*np.diag(E)).sum()/((P-a)**2).sum(); return s,R,b-s*R@a
EST=[33,133,362,263,168,6,197,195,5,4,98,327,10,151,9,8,234,454,127,356,93,323,1,2,70,300,21,251]
def frontal(p):
    s,R,t=rigido(p[EST],M3[EST]); q=(s*(R@p.T)).T+t
    e=(q[468,:2]+q[473,:2])/2; m=(M3[468,:2]+M3[473,:2])/2
    k=np.hypot(*(M3[468,:2]-M3[473,:2]))/np.hypot(*(q[468,:2]-q[473,:2]))
    q[:,:2]=(q[:,:2]-e)*k+m; return q,R
import pickle,importlib
from scipy.interpolate import RBFInterpolator
cam=importlib.import_module('3_camadas'); mar=None
def _malha():
    f=SCAN+'/malha.pkl'
    if os.path.exists(f): return pickle.load(open(f,'rb'))
    ids,D2,P,E=cam.carrega(); b=sorted(i for i in ids if i.isdigit()); k=[ids.index(i) for i in b]
    M=malha.Malha(P[k],E[k]); assert np.allclose(M.canon,C,atol=.1)
    pickle.dump(M,open(f,'wb'),4); return M
M=_malha()
N=256; Q=1024//N
# mapa de baixa resolucao: triangulo e baricentricas por pixel
_pt=M.px_t.reshape(1024,1024,3)[Q//2::Q,Q//2::Q].reshape(-1,3); _pb=M.px_b.reshape(1024,1024,3)[Q//2::Q,Q//2::Q].reshape(-1,3)
def denso(v): return (v[_pt]*_pb[...,None]).sum(1).reshape(N,N,-1).astype(np.float32)
def desdobra(img,forma,interp=cv2.INTER_AREA):
    """img 1024 (ou menor, escala) -> quadro medio N"""
    k=img.shape[0]/1024; m=denso(forma)*k-.5
    if interp!=cv2.INTER_NEAREST and k*Q>1.5: img=cv2.blur(img,(int(round(k*Q)),)*2)
    return cv2.remap(img,m[...,0],m[...,1],cv2.INTER_NEAREST if interp==cv2.INTER_NEAREST else cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
_yx=np.stack(np.mgrid[0:N,0:N][::-1],-1).astype(np.float32)*Q+Q/2
def dobra(imgs,forma):
    """imagens no quadro medio -> forma da pessoa (inversa por ponto fixo)"""
    d=denso(forma-C); p=_yx.copy()
    for _ in range(4):
        m=p/Q-.5; p=_yx-cv2.remap(d,m[...,0],m[...,1],cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
    m=p/Q-.5
    return [cv2.remap(i,m[...,0],m[...,1],cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE) for i in imgs]
import onnxruntime as ort
_o=ort.SessionOptions(); _o.log_severity_level=3; _o.intra_op_num_threads=int(os.environ.get('NT','2'))
ARC=ort.InferenceSession(MODELOS+'/mbf.onnx',_o)
REF=np.array([[38.2946,51.6963],[73.5318,51.5014],[56.0252,71.7366],[41.5493,92.3655],[70.7299,92.2041]])
CINCO=[468,473,4,61,291]
def embute(imgs,pts):
    """imgs BGR u8/float, pts 5x2 em pixels de cada imagem"""
    X=[]
    for im,p in zip(imgs,pts):
        p=np.asarray(p,np.float64)
        if p[0,0]>p[1,0]: p=p[[1,0,2,4,3]]
        A=cv2.estimateAffinePartial2D(p,REF,method=cv2.LMEDS)[0]
        a,b=p-p.mean(0),REF-REF.mean(0); s=((a[:,0]*b[:,0]+a[:,1]*b[:,1]).sum()+1j*(a[:,0]*b[:,1]-a[:,1]*b[:,0]).sum())/(a**2).sum()
        R=np.array([[s.real,-s.imag],[s.imag,s.real]]); A=np.hstack([R,(REF.mean(0)-R@p.mean(0))[:,None]])
        X.append(cv2.warpAffine(im,A,(112,112),flags=cv2.INTER_LINEAR if s.real.__abs__()>.6 else cv2.INTER_AREA))
    x=(np.stack(X).astype(np.float32)[...,::-1]-127.5)/127.5
    e=ARC.run(None,{ARC.get_inputs()[0].name:x.transpose(0,3,1,2)})[0]; return e/np.linalg.norm(e,axis=1,keepdims=True)
