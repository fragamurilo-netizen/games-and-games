"""Remonta as 165 pessoas do banco antigo (pele, cabelo e barba) para refotografar."""
import json, io, sys, numpy as np, cv2
from PIL import Image
R="/opt/w/antigo/"  # banco da 4.21.2, posto aqui por prepara.sh
d=json.load(open(R+"rostos.json")); b=open(R+"rostos_0.bin","rb").read(); mb=open(R+"molde.bin","rb").read()
def part(k,t): o=d["molde"][k]; return np.frombuffer(mb[o[0]:o[0]+o[1]],t)
canon=part("canon","<f4").reshape(-1,2); tri=part("tri","<i4").reshape(-1,3); forma=part("formas","<i2").reshape(len(d["pessoas"]),-1,2)/32+canon[None]
def im(r): return np.array(Image.open(io.BytesIO(b[r[1]:r[1]+r[2]])).convert("RGBA")).astype(np.float32)/255
S=768
def sobre(base,cam):
    x,y,w,h=cam[3:7]; t=im(cam); a=t[...,3:]; reg=base[y:y+h,x:x+w]
    reg[...,:3]=reg[...,:3]*(1-a)+t[...,:3]*a; reg[...,3:]=np.maximum(reg[...,3:],a)
ids=[int(x) for x in sys.argv[2:]] or range(len(d["pessoas"]))
for i in ids:
    p=d["pessoas"][i]; q=im(p["pele"]).copy()
    if sys.argv[1]=="todo":
        if "barba" in p: sobre(q,p["barba"])
        if "cabelo" in p: sobre(q,p["cabelo"])
    # desdobra de volta: triângulo a triângulo
    src=canon*S/1024; dst=(forma[i]*.80+np.array([102,40]))*S/1024
    out=np.zeros((S,S,4),np.float32); cobre=np.zeros((S,S),np.uint8)
    for t in tri:
        A=cv2.getAffineTransform(src[t].astype(np.float32),dst[t].astype(np.float32))
        x0,y0=np.floor(dst[t].min(0)).astype(int); x1,y1=np.ceil(dst[t].max(0)).astype(int)+1
        x0,y0=max(0,x0),max(0,y0); x1,y1=min(S,x1),min(S,y1)
        if x1<=x0 or y1<=y0: continue
        A[:,2]-=[x0,y0]; w=cv2.warpAffine(q,A,(x1-x0,y1-y0),flags=cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
        m=np.zeros((y1-y0,x1-x0),np.uint8); cv2.fillConvexPoly(m,(np.round((dst[t]-[x0,y0])*16)).astype(np.int32),1,cv2.LINE_8,4)
        o=out[y0:y1,x0:x1]; o[m>0]=w[m>0]
    g=np.array([.82,.83,.85]); a=out[...,3:]; r=out[...,:3]*a+g*(1-a)
    Image.fromarray((r*255).clip(0,255).astype(np.uint8)).resize((512,512),Image.LANCZOS).save(f"/opt/w/velhos/{sys.argv[1]}_{i:03d}.png")
