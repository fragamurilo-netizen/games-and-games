"""desvio_todos.py PASTA SAIDA.npz [parte n] : os pontos do boneco contra os da foto em todas as pranchas de PASTA"""
import sys; sys.path.insert(0,'/root/work/scripts')
import numpy as np, cv2, os, glob, re
import mediapipe as mp
from mediapipe.tasks.python import vision, BaseOptions
pasta,sai=sys.argv[1],sys.argv[2]; parte,n=(int(sys.argv[3]),int(sys.argv[4])) if len(sys.argv)>4 else (0,1)
CELL=300
mod=[f for f in glob.glob('/root/work/modelos/*') if 'landmark' in f.lower()][0]
det=vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(base_options=BaseOptions(model_asset_path=mod),num_faces=1,min_face_detection_confidence=.2,min_face_presence_confidence=.2))
def acha(im):
    im=cv2.resize(im,None,fx=900/im.shape[0],fy=900/im.shape[0],interpolation=cv2.INTER_CUBIC)
    r=det.detect(mp.Image(image_format=mp.ImageFormat.SRGB,data=np.ascontiguousarray(im[...,::-1])))
    if not r.face_landmarks: return None
    return np.array([[q.x,q.y,q.z] for q in r.face_landmarks[0]])
def regua(p):
    a,b=p[468],p[473]; d=np.linalg.norm((b-a)[:2]); q=(p-(a+b)/2)/d; return q
K=[];F=[];R=[];falta=[]
blocos=sorted(glob.glob(pasta+'/b_[0-9][0-9].png'))[parte::n]
for b in blocos:
    nomes=[l.split(' leitura ')[0] for l in open(b[:-4]+'.log') if ' leitura ' in l]
    a=cv2.imread(b); assert a.shape[0]==CELL*len(nomes),(b,a.shape,len(nomes))
    for i,k in enumerate(nomes):
        y=i*CELL; f,r=acha(a[y:y+CELL,:CELL]),acha(a[y:y+CELL,CELL:2*CELL])
        if f is None or r is None: falta.append((k,f is None,r is None)); continue
        K.append(k);F.append(regua(f));R.append(regua(r))
np.savez(sai,k=np.array(K),f=np.array(F),r=np.array(R)); print(parte,len(K),'falta',falta)
