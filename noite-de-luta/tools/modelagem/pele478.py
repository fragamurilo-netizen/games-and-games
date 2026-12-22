#!/usr/bin/env python3
"""A pele do rosto medida na foto: cor, sobrancelha, barba, boca e linha do cabelo abertas em volta da cabeça 3D.

  pele478.py modelo MALHA.bin SAIDA.bin FOTOS.png...      mede as fotos (com o .npz de rosto478.py pontos ao lado)
                                                          e grava um modelo estatístico com uns 100 números por atleta
  pele478.py mapas  MALHA.bin PASTA FOTOS.png...          grava os mapas inteiros, só para conferir fora do projeto

O modelo não leva foto: cada atleta vira a combinação de rostos médios que mais se parece com ele, com a luz do
estúdio retirada. As fotos ficam fora do projeto. Precisa de mediapipe, numpy, scipy e opencv.
"""
import json, os, struct, sys
import cv2
import numpy as np
from scipy.interpolate import RBFInterpolator
import mediapipe as mp
from mediapipe.tasks.python import vision, BaseOptions
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rosto478 as R

SEG = os.environ.get("SELFIE_MULTICLASS", "/opt/mpmodels/selfie_multiclass_256x256.tflite")
# O mesmo desdobramento de `face_uv` em human_head.gdshaderinc.
AX, A0, V0, V1 = .45, 1.75, 8.45, 5.95
W, H = [int(x) for x in os.environ.get("MAPA", "80x112").split("x")]
KY, KC, KF = 80, 16, 40
seg = vision.ImageSegmenter.create_from_options(vision.ImageSegmenterOptions(
    base_options=BaseOptions(model_asset_path=SEG), output_category_mask=False, output_confidence_masks=True))
bias, anchor = R.read_mesh(sys.argv[2])


def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def uv(p): return np.stack([np.arctan2(-p[:,2],p[:,0]-AX)/A0, (V0-p[:,1])/(V0-V1)*2-1],1)   # -1..1
A=uv(anchor)
gx,gy=np.meshgrid((np.arange(W)+.5)/W*2-1,(np.arange(H)+.5)/H*2-1)
G=np.stack([gx.ravel(),gy.ravel()],1)
sub=cv2.resize
OVAL=[10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109]
g2=np.stack(np.meshgrid(np.linspace(-1,1,49),np.linspace(-1,1,65)),-1).reshape(-1,2)
def warp(img,p):
    f=RBFInterpolator(A,p[:,:2],kernel='thin_plate_spline',smoothing=1e-4)
    m=f(g2).reshape(65,49,2).astype('f4')
    # amostra bilinear da grade
    mx=((np.arange(W)+.5)/W*48).astype('f4'); my=((np.arange(H)+.5)/H*64).astype('f4')
    mm=cv2.remap(m,*np.meshgrid(mx,my),cv2.INTER_LINEAR)
    return cv2.remap(img,mm[...,0],mm[...,1],cv2.INTER_AREA if 0 else cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
def lin(c): return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def srgb(c): c=np.clip(c,0,1); return np.where(c<=.0031308,c*12.92,1.055*c**(1/2.4)-.055)
poly=np.zeros((H,W),'u1'); cv2.fillPoly(poly,[np.round((A[OVAL]+1)/2*[W,H]).astype('i4')],1)
dist=cv2.distanceTransform(poly,cv2.DIST_L2,5)/W
B=np.stack([np.ones(W*H),G[:,0],G[:,1],G[:,0]**2,G[:,1]**2,G[:,0]*G[:,1]],1)
def spot(ids,r):
    c=A[ids].mean(0); return np.exp(-(((G-c)/r)**2).sum(1)).reshape(H,W)
feat=np.maximum.reduce([spot([159,145],(.17,.07)),spot([386,374],(.17,.07)),spot([13,14],(.17,.09)),spot([105,66],(.17,.06)),spot([334,296],(.17,.06))])
def skin(photo,p):
    a=cv2.imread(photo,cv2.IMREAD_UNCHANGED); al=a[...,3:]/255. if a.shape[2]==4 else np.ones(a.shape[:2]+(1,))
    rgb=(a[...,:3]*al+120*(1-al)).astype('u1')[...,::-1]
    r=seg.segment(mp.Image(image_format=mp.ImageFormat.SRGB,data=np.ascontiguousarray(rgb)))
    c=np.stack([m.numpy_view().squeeze() for m in r.confidence_masks],-1)
    im=np.dstack([lin(rgb/255.).astype('f4'),al.astype('f4'),c[...,1].astype('f4'),c[...,3].astype('f4')])
    # reduz antes de amostrar, se a foto for maior
    s=np.linalg.norm(p[33,:2]-p[263,:2])/ (W*.30)
    if s>1.2: im=cv2.GaussianBlur(im,(0,0),.45*s)
    q=np.dstack([warp(im[...,:4],p),warp(im[...,4:],p)])
    col,alpha,hair,face=q[...,:3],q[...,3],q[...,4],q[...,5]
    ok=(poly>0)&(hair<.25)&(alpha>.9)&(feat<.3)
    lum=col@[.25,.6,.15]
    core=ok&(np.abs(gy-A[4,1])<.45)
    med=np.median(lum[core]) ; ok&=(lum>.35*med)
    tone=np.array([np.median(col[...,k][core&ok]) for k in range(3)])
    ll=np.log(np.maximum(lum,1e-3)/med)
    w=ok.ravel().astype('f8')
    for _ in range(4):
        co=np.linalg.solve((B*w[:,None]).T@B+np.eye(6)*20*np.array([0,1,1,1,1,1]),(B*w[:,None]).T@ll.ravel())
        res=ll.ravel()-B@co; w=ok.ravel()*np.exp(-(res/.25)**2)
    fit=(B@co).reshape(H,W)-co[0]*0
    ratio=col*np.exp(-.85*np.clip(fit,-1.,.8))[...,None]/tone
    # brilho de estúdio
    l=ratio@[.25,.6,.15]; hi=np.where(l>1.12,(1.12+(l-1.12)*.35)/np.maximum(l,1e-3),1.); ratio*=hi[...,None]
    return ratio,tone,alpha,hair,face
def cor_do_cabelo(px,t):
    """Cabelo claro ou tingido fica com a cor do meio; no raspado a foto mistura couro e fio, e vale o fio."""
    mid=np.median(px,0); lum=mid@[.25,.6,.15]
    chroma=lambda c: (c.max()-c.min())/max(c.max(),1e-4)
    light=lum>.75*(t@[.25,.6,.15]) and chroma(mid)<.82*chroma(t)
    dyed=chroma(mid)>.6 and (mid[2]>mid[1]*1.15 or mid[1]>mid[0])
    return mid if light or dyed else np.percentile(px,8,axis=0)*np.array([.95,1.,1.05])
def mapa(photo,p):
    r,t,al,h,f=skin(photo,p)
    S=W/192
    lum=r@[.25,.6,.15]
    au=np.abs(gx)
    cheek=(poly>0)&(feat<.25)&(h<.2)&(au<.42)&(gy<A[2,1])&(gy>A[9,1]-.35)
    k=np.median(r[cheek],0); r=r/k; t=t*k; lum=r@[.25,.6,.15]
    shine=smooth(.92,1.12,lum)*.85; r=r+(lum[...,None]-r)*shine[...,None]; lum=r@[.25,.6,.15]
    # Contraluz de estúdio nas laterais: volta para o tom da pele.
    edge=smooth(.26,.46,au)
    over=np.maximum(lum-1.0,0); r=r*((1.0+over*(1-.85*edge))/np.maximum(lum,1e-3))[...,None]*(lum>1)[...,None]+r*(lum<=1)[...,None]
    r=r+(lum.clip(0,1)[...,None]-r)*(edge*.92)[...,None]
    hh=cv2.GaussianBlur(h,(0,0),2*S)
    # Barba: escuro abaixo do nariz, fora da boca e da sombra embaixo do lábio.
    lb=cv2.GaussianBlur(np.minimum(lum,1.3).astype('f4'),(0,0),1.6*S)
    dark=np.log(1/np.maximum(lb,.02))
    zone=smooth(A[2,1]-.02,A[2,1]+.05,gy)*(1-smooth(A[152,1]+.10,A[152,1]+.22,gy))
    q=G; m=A[13]*.5+A[14]*.5; w=abs(A[61,0]-A[291,0])/2
    lip=np.exp(-((((G-m)/[w*.95,.075])**2).sum(1)**2)).reshape(H,W)
    beard=smooth(.28,.85,dark)*zone*(1-lip)
    kk=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(int(9*S)|1,)*2)
    beard=cv2.morphologyEx(cv2.morphologyEx(beard.astype('f4'),cv2.MORPH_CLOSE,kk),cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(int(7*S)|1,)*2))
    beard=cv2.GaussianBlur(beard,(0,0),1.5*S)*(1-lip)
    # Filete de luz e sombra rente à mandíbula: é do estúdio, não da pele.
    rim=(1-smooth(.02,.11,dist))*smooth(A[4,1],A[61,1],gy)*(1-smooth(.1,.5,beard))
    lum=r@[.25,.6,.15]; r=r+(lum[...,None]-r)*(rim*.9)[...,None]
    r=r*(1+(np.clip(lum,.82,1.02)/np.maximum(lum,.05)-1)*rim)[...,None]
    # Sombra de contraluz na lateral sem barba: também volta ao tom.
    lum=r@[.25,.6,.15]; soft=np.maximum(lum,.55+.45*lum)
    r=r*(1+(soft/np.maximum(lum,.05)-1)*edge*(1-smooth(.1,.5,beard)))[...,None]
    a=al*(1-smooth(.36,.52,au))*(1-smooth(A[152,1]-.03,A[152,1]+.05,gy))
    a=a*(1-smooth(.15,.45,hh))*smooth(0,.035,dist+(gy<A[61,1]))
    bz=beard>.6
    bc=np.percentile((r*t)[bz],22,axis=0) if bz.sum()>60*S*S else np.array([-1.,-1,-1])
    hz=(hh>.8)&(gy<A[10,1]+.1)&(au<.5)&(al>.95)
    hc=cor_do_cabelo((r*t)[hz],t) if hz.sum()>150*S*S else np.array([-1.,-1,-1])
    return r*t,t,a,beard,hh,bc,hc,float((beard*zone).sum()/zone.sum())


def block(X, k, weight):
    """Média, base e códigos de `k` componentes, com 8 bits por número."""
    mu = X.mean(0)
    D = (X - mu) * weight
    w, u = np.linalg.eigh(D @ D.T)
    u, w = u[:, ::-1][:, :k], np.sqrt(np.maximum(w[::-1][:k], 1e-9))
    V = (u.T @ D) / w[:, None]
    code = D @ V.T
    V = V / np.maximum(weight, .08)
    span, top = np.abs(code).max(0) + 1e-9, np.abs(V).max(1) + 1e-9
    data = struct.pack("<2i", X.shape[1], k) + mu.astype("<f4").tobytes() + (span / 127).astype("<f4").tobytes() + (top / 127).astype("<f4").tobytes()
    vq, cq = np.round(V / top[:, None] * 127).astype("i1"), np.round(code / span * 127).astype("i1")
    back = mu + (cq / 127 * span) @ (vq / 127 * top[:, None])
    print("  %d componentes, erro médio %.4f" % (k, (np.abs(back - X) * weight).mean() / weight.mean()))
    return data + vq.tobytes(), cq


def modelo(out, photos):
    names, maps, tones = [], [], []
    for f in photos:
        try:
            p = np.load(f[:-4] + ".npz")["p"][:R.N].astype("f8")
            if np.linalg.norm(p[33, :2] - p[263, :2]) < 42:
                continue
            c, t, a, b, h, bc, hc, much = mapa(f, p)
        except Exception as e:
            print("fora", f, e); continue
        if not (np.isfinite(c).all() and np.isfinite(t).all()):
            continue
        names.append(os.path.splitext(os.path.basename(f))[0])
        maps.append(np.dstack([srgb(c), a, b, h]).astype("f4"))
        tones.append([srgb(t), srgb(bc) if bc[0] >= 0 else [-1] * 3, srgb(hc) if hc[0] >= 0 else [-1] * 3])
    m, t = np.array(maps), np.array(tones)
    x0, x1 = int(W * .22), W - int(W * .22)
    m = m[:, :, x0:x1]
    a = m[..., 3:4]
    x = np.log(np.clip(m[..., :3], .02, 1) / t[:, 0][:, None, None].astype("f4")) * a
    y = x @ np.array([.3, .6, .1], "f4")
    c = (x - y[..., None])[:, ::2, ::2]
    fur = m[:, ::2, ::2, 4:6]
    w = np.sqrt(a.mean(0)[..., 0])
    n = len(names)
    blocks = [block(y.reshape(n, -1), min(KY, n), w.ravel()), block(c.reshape(n, -1), min(KC, n), np.repeat(w[::2, ::2].ravel(), 3)),
              block(fur.reshape(n, -1), min(KF, n), np.ones(fur[0].size, "f4"))]
    head = json.dumps(names, separators=(",", ":")).encode()
    with open(out, "wb") as f:
        f.write(b"CPS1" + struct.pack("<6i", n, W, H, x0, x1, len(head)) + head + b" " * (-len(head) % 4))
        for data, code in blocks:
            f.write(data)
            f.write(code.tobytes() + b"\0" * (-(code.size + len(data)) % 4))
        f.write(np.round(np.clip(t, 0, 1) * 255).astype("u1").tobytes() + (t[:, 1:, 0] >= 0).astype("u1").tobytes())
    print("gravado", out, os.path.getsize(out), "bytes,", n, "atletas")


def mapas(folder, photos):
    os.makedirs(folder, exist_ok=True)
    for f in photos:
        c, t, a, b, h, bc, hc, much = mapa(f, np.load(f[:-4] + ".npz")["p"][:R.N].astype("f8"))
        cv2.imwrite(os.path.join(folder, os.path.basename(f)), np.round(np.clip(np.dstack([srgb(c)[..., ::-1], a]), 0, 1) * 255).astype("u1"))


if __name__ == "__main__":
    if len(sys.argv) < 5 or sys.argv[1] not in ("modelo", "mapas"):
        sys.exit(__doc__)
    (modelo if sys.argv[1] == "modelo" else mapas)(sys.argv[3], sys.argv[4:])
