"""Mede os 478 pontos do rosto em cada foto padronizada. medir.py PASTA SAIDA"""
import sys,os,glob,json
import numpy as np, cv2, mediapipe as mp
from mediapipe.tasks.python import vision, BaseOptions
src,out=sys.argv[1:3]; os.makedirs(out,exist_ok=True)
det=vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(base_options=BaseOptions(model_asset_path='/root/work/modelos/face_landmarker.task'),output_facial_transformation_matrixes=True,output_face_blendshapes=True,min_face_detection_confidence=0.2))
n=0
for f in sorted(glob.glob(src+'/*.png')):
    k=os.path.basename(f)[:-4]; o=f'{out}/{k}.npz'
    if os.path.exists(o): continue
    a=cv2.imread(f,cv2.IMREAD_UNCHANGED)
    if a.shape[2]==4:
        al=a[...,3:]/255.; a=(a[...,:3]*al+140*(1-al)).astype('uint8')
    h,w=a.shape[:2]
    def run(img):
        r=det.detect(mp.Image(image_format=mp.ImageFormat.SRGB,data=np.ascontiguousarray(img[...,::-1])))
        if not r.face_landmarks: return None
        return np.array([[l.x*img.shape[1],l.y*img.shape[0],l.z*img.shape[1]] for l in r.face_landmarks[0]],'f8'),r.facial_transformation_matrixes[0],np.array([b.score for b in r.face_blendshapes[0]])
    # média de leituras com pequenos deslocamentos, giros e espelho: menos tremor do detector
    ps=[];ms=[];bs=[]
    for ang,dx,sc in [(0,0,1),(2,3,1.02),(-2,-3,.98),(1,5,1.05),(-1,-5,.95)]:
        M=cv2.getRotationMatrix2D((w/2,h*.45),ang,sc); M[0,2]+=dx
        r=run(cv2.warpAffine(a,M,(w,h),borderValue=(140,140,140)))
        if r is None: continue
        Mi=cv2.invertAffineTransform(M); p=r[0].copy(); p[:,:2]=p[:,:2]@Mi[:,:2].T+Mi[:,2]; p[:,2]/=sc
        ps.append(p); ms.append(r[1]); bs.append(r[2])
    if not ps: print('sem rosto',k); continue
    P=np.mean(ps,0); n+=1
    np.savez(o,p=P,sd=np.std(ps,0),m=ms[0],bs=np.mean(bs,0),size=(w,h))
print('medidos',n)
