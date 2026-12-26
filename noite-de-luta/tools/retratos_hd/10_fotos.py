"""Marcos 3D, recorte alinhado e segmentacao de cada foto de referencia. Tudo fica em SCAN,
fora do repositorio. SCAN/fotos/<atleta>.png|jpg e a entrada."""
import sys,os,glob,json
import cv2,numpy as np,torch
import mediapipe as mp
from mediapipe.tasks.python import vision,BaseOptions
from transformers import SegformerForSemanticSegmentation
import malha
SCAN=os.environ.get('SCAN','/opt/scan'); MODELOS=os.environ.get('MODELOS','/opt/m')
L=malha.LADO; torch.set_num_threads(2)
det=vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(base_options=BaseOptions(model_asset_path=MODELOS+'/face_landmarker.task'),num_faces=1,min_face_detection_confidence=.3,output_facial_transformation_matrixes=True,output_face_blendshapes=True))
net=SegformerForSemanticSegmentation.from_pretrained("jonathandinu/face-parsing").eval()
M_,S_=np.array([.485,.456,.406],np.float32),np.array([.229,.224,.225],np.float32)
os.makedirs(SCAN+'/m',exist_ok=True)
fs=sorted(f for f in glob.glob(SCAN+'/fotos/*.*') if os.path.getsize(f)>3000)
if len(sys.argv)>1: fs=[f for f in fs if os.path.basename(f)[:-4] in sys.argv[1].split(',')]
# varios processos: RESTO=0 PARTES=2 e RESTO=1 PARTES=2
fs=fs[int(os.environ.get('RESTO','0'))::int(os.environ.get('PARTES','1'))]; n=0
for f in fs:
    k=os.path.basename(f)[:-4]; o=SCAN+'/m/'+k
    if os.path.exists(o+'.npz'): continue
    im=cv2.imread(f,cv2.IMREAD_UNCHANGED)
    if im is None: continue
    if im.ndim==2: im=cv2.cvtColor(im,cv2.COLOR_GRAY2BGR)
    al=im[...,3] if im.shape[2]==4 else np.full(im.shape[:2],255,np.uint8)
    a=(al/255.)[...,None]; rgb=(im[...,:3]*a+150*(1-a)).astype(np.uint8)
    # margem para cabelo cortado na borda
    p=im.shape[0]//4; rgb=cv2.copyMakeBorder(rgb,p,p,p,p,cv2.BORDER_CONSTANT,value=(150,)*3); al=cv2.copyMakeBorder(al,p,p,p,p,cv2.BORDER_CONSTANT,value=0)
    k2=max(1.0,1400/rgb.shape[0]); rgb=cv2.resize(rgb,None,fx=k2,fy=k2,interpolation=cv2.INTER_CUBIC); al=cv2.resize(al,(rgb.shape[1],rgb.shape[0]))
    r=det.detect(mp.Image(image_format=mp.ImageFormat.SRGB,data=rgb[...,::-1].copy()))
    if not r.face_landmarks: print('sem rosto',k,flush=True); continue
    h,w=rgb.shape[:2]; P=np.array([(q.x*w,q.y*h,q.z*w) for q in r.face_landmarks[0]],np.float32)
    q,A=malha.alinha(P)
    al1=cv2.warpAffine(al,A,(L,L)); img=cv2.warpAffine(rgb,A,(L,L),flags=cv2.INTER_CUBIC,borderMode=cv2.BORDER_CONSTANT,borderValue=(150,)*3)
    x=cv2.resize(img,(384,384),interpolation=cv2.INTER_AREA)[...,::-1].astype(np.float32)/255
    with torch.inference_mode(),torch.autocast('cpu',torch.bfloat16): y=net(torch.from_numpy(((x-M_)/S_).transpose(2,0,1))[None].float()).logits
    seg=torch.nn.functional.interpolate(y.float(),(512,512),mode='bilinear')[0].argmax(0).numpy().astype(np.uint8)
    b={c.category_name:round(c.score,3) for c in r.face_blendshapes[0]}
    T=np.array(r.facial_transformation_matrixes[0])
    np.savez_compressed(o+'.npz',p=q,seg=seg,T=T,b=json.dumps(b),esc=np.hypot(*A[0,:2]))
    cv2.imwrite(o+'.jpg',cv2.resize(img,(512,512),interpolation=cv2.INTER_AREA),[1,92]); n+=1
print('feito',n)
