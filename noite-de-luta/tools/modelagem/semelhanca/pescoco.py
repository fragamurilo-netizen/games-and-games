"""Meia largura do pescoço (dm do molde) pelas fotos oficiais recortadas."""
import numpy as np, cv2, json, glob, os
from concurrent.futures import ProcessPoolExecutor
def um(f):
    k=os.path.basename(f)[:-4]
    try:
        im=cv2.imread(f,cv2.IMREAD_UNCHANGED); p=np.load(f'/root/work/medidas/std/{k}.npz')['p'][:,:2].astype(float)
    except Exception as e: return k,None
    if im is None or im.shape[2]<4 or im[1,1,3]>127: return k,None
    a=im[:,:,3]; e0,e1=p[468],p[473]
    if e0[0]>e1[0]: e0,e1=e1,e0
    d=e1-e0; iod=np.hypot(*d); ang=np.arctan2(d[1],d[0]); u=iod/.616
    side=np.array([np.cos(ang),np.sin(ang)]); down=np.array([-np.sin(ang),np.cos(ang)])
    chin=p[152]; out=[]
    for row in range(-12,22):
        c=chin+down*u*.03*row; half=[]
        for s in (1,-1):
            n=0
            while n<240:
                q=c+side*(n*.01*u*s); x,y=int(q[0]),int(q[1])
                if x<1 or y<1 or x>=510 or y>=510 or a[y,x]<128: break
                n+=1
            half.append(n*.01)
        out.append((row*.03,half[0],half[1]))
    return k,[list(map(float,o)) for o in out]
if __name__=='__main__':
    fs=sorted(glob.glob('/root/work/std/*.png'))
    with ProcessPoolExecutor(4) as ex: r=dict(ex.map(um,fs,chunksize=16))
    json.dump(r,open('/root/work/pescoco.json','w'))
    ok={k:v for k,v in r.items() if v}
    print(len(ok),'de',len(fs))
    for k in "alex-pereira conor-mcgregor jon-jones islam-makhachev paddy-pimblett valentina-shevchenko kamaru-usman israel-adesanya".split():
        v=np.array(ok[k]); m=v[:,1:].mean(1); print(k,' '.join(f'{x:.2f}' for x in m[::3]))
