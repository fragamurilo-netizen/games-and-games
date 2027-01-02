"""sujeira.py PREFIXO CELL PER [SAIDA.npz] : contraste da pele lisa, foto contra boneco, por faixa de tamanho e por região (mediana dos atletas)"""
import sys; sys.path.insert(0,'/root/work/scripts'); A=sys.argv[1:]; pre,cell,per=A[0],int(A[1]),int(A[2])
sys.argv=['x',pre,str(cell),'/dev/null',str(per)]
import calibra_mede as c, numpy as np, cv2, glob
from multiprocessing import Pool
def um(a):
    import mediapipe as mp
    from mediapipe.tasks.python import vision, BaseOptions
    det=vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(base_options=BaseOptions(model_asset_path=[f for f in glob.glob('/root/work/modelos/*') if 'landmark' in f.lower()][0]),num_faces=1,min_face_detection_confidence=.2,min_face_presence_confidence=.2)); O=[]
    for i in a:
        im=cv2.imread(f'{pre}_{i//per}.png'); y=(i%per)*cell
        if im is None or im.shape[0]<y+cell: continue
        r=[]
        for q in (im[y:y+cell,:cell],im[y:y+cell,cell:2*cell]):
            d=det.detect(mp.Image(image_format=mp.ImageFormat.SRGB,data=np.ascontiguousarray(cv2.resize(q,(900,900),interpolation=cv2.INTER_CUBIC)[...,::-1])))
            if not d.face_landmarks: break
            p=np.array([[z.x*cell,z.y*cell] for z in d.face_landmarks[0]],'f4')[:468]; l=c.leva(q.astype('f4'),p).astype('f4'); b=[l]+[cv2.GaussianBlur(l,(0,0),s,sigmaY=s*1.75) for s in (1.5,4,10)]
            r.append([(b[j]-b[j+1]).astype('f2') for j in range(3)])
        if len(r)==2: O.append((c.nomes[i],r))
    return O
R={'testa':(.29,.37,.40,.60),'bochecha e':(.52,.61,.33,.43),'bochecha d':(.52,.61,.57,.67),'maçã e':(.48,.54,.28,.36),'maçã d':(.48,.54,.64,.72),'queixo':(.74,.80,.44,.56)}
if __name__=='__main__':
    with Pool(4) as P: X=sum(P.map(um,[list(range(k,len(c.nomes),4)) for k in range(4)]),[])
    for n,(a,b,d,e) in R.items():
        s=(slice(int(a*c.H),int(b*c.H)),slice(int(d*c.W),int(e*c.W))); o=[]
        for j in range(3):
            f=np.array([[np.std(r[k][j][s].astype('f4')) for k in (0,1)] for _,r in X]); o.append('%.3f → %.3f (%.1fx)'%(np.median(f[:,0]),np.median(f[:,1]),np.median(f[:,1]/f[:,0])))
        print('%-11s fino %s | médio %s | mancha %s'%(n,*o))
