"""calibra_mede.py PREFIXO CELL SAIDA.npz [PER=16] : diferença média e ganho do traço, no mapa do rosto"""
import sys; sys.path.insert(0,'/root/work/scripts')
import numpy as np, cv2, glob, json
from multiprocessing import Pool
pre,cell,sai=sys.argv[1],int(sys.argv[2]),sys.argv[3]; per=int(sys.argv[4]) if len(sys.argv)>4 else 16
H,W=640,448
import contextlib,io
from proto import malha, face_uv
from scipy.spatial import Delaunay
AT=malha()['at']; AUV=(face_uv(AT)*[W,H]).astype('f4')[:468]
nomes=[l.split(' leitura ')[0] for i in range(40) for l in (open(f'{pre}_{i}.log') if glob.glob(f'{pre}_{i}.log') else []) if ' leitura ' in l]
tri=Delaunay(AUV); yy,xx=np.mgrid[:H,:W]; P=np.stack([xx.ravel(),yy.ravel()],1).astype('f4'); t=tri.find_simplex(P); ok=t>=0
TT=tri.transform[t[ok],:2]; d=P[ok]-tri.transform[t[ok],2]; B=np.einsum('nij,nj->ni',TT,d); B=np.c_[B,1-B.sum(1)]; S=tri.simplices[t[ok]]; M=ok.reshape(H,W)
lw=np.array([.0722,.7152,.2126],'f4')
def leva(im,p):
    m=(p[S]*B[...,None]).sum(1); mx=np.zeros(H*W,'f4');my=mx.copy(); mx[ok]=m[:,0];my[ok]=m[:,1]
    o=cv2.remap(im,mx.reshape(H,W),my.reshape(H,W),cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE); return np.log(np.power(np.clip(o,0,255)/255,2.2)@lw+.01)
SX,SY=11.,19.3; import os; LX=float(os.environ.get('LX','2.2'))
def hp(l,m):
    a=cv2.GaussianBlur((l*m).astype('f4'),(0,0),SX,sigmaY=SY); b=cv2.GaussianBlur(m.astype('f4'),(0,0),SX,sigmaY=SY); s2=cv2.GaussianBlur((l*m).astype('f4'),(0,0),LX,sigmaY=LX*1.75)/np.maximum(cv2.GaussianBlur(m.astype('f4'),(0,0),LX,sigmaY=LX*1.75),1e-3) if LX>0 else l; return (s2-a/np.maximum(b,1e-3))*m
def um(a):
    import mediapipe as mp
    from mediapipe.tasks.python import vision, BaseOptions
    mod=[f for f in glob.glob('/root/work/modelos/*') if 'landmark' in f.lower()][0]
    det=vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(base_options=BaseOptions(model_asset_path=mod),num_faces=1,min_face_detection_confidence=.2,min_face_presence_confidence=.2)); o=[]
    for i in a:
        im=cv2.imread(f'{pre}_{i//per}.png'); y=(i%per)*cell
        if im is None or im.shape[0]<y+cell: continue
        r=[]
        for c in (im[y:y+cell,:cell],im[y:y+cell,cell:2*cell]):
            q=det.detect(mp.Image(image_format=mp.ImageFormat.SRGB,data=np.ascontiguousarray(cv2.resize(c,(900,900),interpolation=cv2.INTER_CUBIC)[...,::-1])))
            if not q.face_landmarks: break
            p=np.array([[z.x*cell,z.y*cell] for z in q.face_landmarks[0]],'f4')[:468]; r.append(hp(leva(c.astype('f4'),p),M).astype('f2'))
        if len(r)==2: o.append((nomes[i],r[0],r[1]))
    return o
if __name__=='__main__':
    n=len(nomes)
    with Pool(4) as po: X=sum(po.map(um,[list(range(i,n,4)) for i in range(4)]),[])
    k=[x[0] for x in X]; F=np.stack([x[1] for x in X]).astype('f4'); R=np.stack([x[2] for x in X]).astype('f4'); L=json.load(open('/root/work/rotulos_final.json')); liso=np.array([int(L[q][1])<=1 for q in k])
    y=(yy+.5)/H; baixo=np.clip((y-.56)/.06,0,1); med=lambda Z:(Z.mean(0)*(1-baixo)+Z[liso].mean(0)*baixo); mf,mr=med(F),med(R)
    f0,r0=F-mf,R-mr; g=lambda x,s:cv2.GaussianBlur(x.astype('f4'),(0,0),s,sigmaY=s*1.7)
    w=np.where(liso[:,None,None],1.,1.-baixo[None]); cov,var,vr=(f0*r0*w).sum(0),(f0*f0*w).sum(0),(r0*r0*w).sum(0); G=g(cov,7)/(g(var,7)+1e-3); C=g(cov,7)/np.sqrt(g(var,7)*g(vr,7)+1e-6)
    np.savez(sai,mf=mf,mr=mr,G=G,C=C,M=M,k=np.array(k)); m=cv2.erode(M.astype('u1'),np.ones((25,25)))>0
    print(len(k),'atletas; dif média |foto-boneco| %.3f (|foto| %.3f); ganho %.2f; correlação %.2f'%(np.abs(mf-mr)[m].mean(),np.abs(mf)[m].mean(),np.median(G[m]),np.median(C[m])))
    c=lambda x,s,o=.5:(np.clip(x*s+o,0,1)*255).astype('u1'); cv2.imwrite(sai[:-4]+'.png',np.hstack([c(mf,.9),c(mr,.9),c(mf-mr,.9),c(G,.5,0),c(C,1,0)]))
