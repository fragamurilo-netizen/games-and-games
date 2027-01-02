"""tom_face.py PREFIXO CELL PER : cor média da bochecha, testa e queixo, foto contra boneco (0-255)"""
import sys; sys.path.insert(0,'/root/work/scripts'); A=sys.argv[1:]; pre,cell,per=A[0],int(A[1]),int(A[2])
sys.argv=['x',pre,str(cell),'/dev/null',str(per)]
import calibra_mede as c, numpy as np, cv2, glob, mediapipe as mp
from mediapipe.tasks.python import vision, BaseOptions
det=vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(base_options=BaseOptions(model_asset_path=[f for f in glob.glob('/root/work/modelos/*') if 'landmark' in f.lower()][0]),num_faces=1,min_face_detection_confidence=.2,min_face_presence_confidence=.2))
T=[]
for i,k in enumerate(c.nomes):
    im=cv2.imread(f'{pre}_{i//per}.png'); y=(i%per)*cell; r=[]
    for q in (im[y:y+cell,:cell],im[y:y+cell,cell:2*cell]):
        d=det.detect(mp.Image(image_format=mp.ImageFormat.SRGB,data=np.ascontiguousarray(cv2.resize(q,(900,900),interpolation=cv2.INTER_CUBIC)[...,::-1])))
        if not d.face_landmarks: break
        p=np.array([[z.x*cell,z.y*cell] for z in d.face_landmarks[0]])
        r.append(np.median(np.concatenate([q[int(p[j][1])-3:int(p[j][1])+4,int(p[j][0])-3:int(p[j][0])+4].reshape(-1,3) for j in (50,280,101,330,118,347,151,108,337)]),0)[::-1])
    if len(r)==2: T.append(r); print('%-20s foto %s  boneco %s  g/r %.2f→%.2f b/r %.2f→%.2f'%(k[:20],r[0].astype(int),r[1].astype(int),r[0][1]/r[0][0],r[1][1]/r[1][0],r[0][2]/r[0][0],r[1][2]/r[1][0]))
T=np.array(T); print('MEDIA',T.mean(0).round())
