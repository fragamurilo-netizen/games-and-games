import json,numpy as np,cv2,io
from PIL import Image
J='/home/user/games-and-games/noite-de-luta/data/retratos/'
R=json.load(open(J+'rostos.json')); P=R['pessoas']; B=open(J+'rostos_0.bin','rb').read(); M=open(J+'molde.bin','rb').read()
def part(k): a,n=R['molde'][k]; return M[a:a+n]
canon=np.frombuffer(part('canon'),'<f4').reshape(-1,2); tri=np.frombuffer(part('tri'),'<i4').reshape(-1,3)
masks=[np.array(Image.open(io.BytesIO(part('mascara%d'%i))).convert('RGBA')) for i in (1,2,3)]
def img(rec): return np.array(Image.open(io.BytesIO(B[rec[1]:rec[1]+rec[2]])).convert('RGBA'))
def full(rec,S=256):
    a=img(rec); o=np.zeros((768,768,4),'u1'); x,y,w,h=rec[3:7]; o[y:y+h,x:x+w]=cv2.resize(a,(w,h)); return cv2.resize(o,(S,S),interpolation=cv2.INTER_AREA)
