"""Grava no jogo: formas m:<sexo>-studio e m:<sexo>-cut em humano.bin e o relevo assado em relevo_<sexo>.png."""
from lugar import em, JOGO, REPO
import numpy as np, gzip, json, struct, subprocess, sys, io
from scipy import sparse, ndimage
from scipy.spatial import cKDTree
from PIL import Image
from hm import HM
from registro import Molde, vnormals
ROOT=REPO; OUT=sys.argv[1] if len(sys.argv)>1 else ROOT+'/noite-de-luta'
SLOPE=.8
raw0=subprocess.run(['git','-C',ROOT,'show','05e30457:noite-de-luta/data/corpo3d/humano.bin'],capture_output=True,check=True).stdout
raw=gzip.decompress(raw0); n=struct.unpack('<I',raw[4:8])[0]; info=json.loads(raw[8:8+n]); blob=bytearray(raw[(8+n+3)&~3:])
h=HM(); m=Molde(h); V=m.V; F=m.F
def put(k,a):
    while len(blob)%4: blob.append(0)
    b=a.tobytes(); info['toc'][k]=[len(blob),len(b)]; blob.extend(b)
E=np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]); E=np.unique(np.sort(E,1),axis=0); nV=len(V)
A=sparse.coo_matrix((np.ones(2*len(E)),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),(nV,nV)).tocsr(); W=sparse.diags(1/np.asarray(A.sum(1)).ravel())@A
def low(X,it=14,l=.55,mu=-.58):
    X=X.copy()
    for _ in range(it): X=X+l*(W@X-X); X=X+mu*(W@X-X)
    return X
cl=np.unique(h.rpos[h.tri['cloth']]); body=np.array([i for i in range(nV)]); tr=cKDTree(V)
dist,near=tr.query(h.pos[cl],k=14)
for sx in ('male','female'):
    f=np.load(em('fit_%s.npz'%sx)); data=f['data'][:,None]; D=(f['R']-f['SRC'])*data
    # os encontros com cabeça, mão e pé morrem macios
    C=(f['R']-low(f['R']))*data; lim=.09; ln=np.linalg.norm(C,axis=1,keepdims=True); C*=np.minimum(1,lim/np.maximum(ln,1e-9))
    print(sx,'studio médio %.3f máx %.3f'%(np.linalg.norm(D,axis=1).mean(),np.linalg.norm(D,axis=1).max()),'cut médio %.4f p99 %.3f'%(ln.mean(),np.percentile(ln,99)))
    for tag,X in (('studio',D),('cut',C)):
        w=np.exp(-(dist/(dist[:,:1]+.10))**2); w/=w.sum(1,keepdims=True); Dc=np.einsum('ij,ijk->ik',w,X[near])*(1 if tag=='studio' else .35)
        ids=np.concatenate([m.used,cl]); d=np.concatenate([X,Dc]).astype('<f4'); keep=np.abs(d).max(1)>1e-4; k='m:%s-%s'%(sx,tag)
        put(k+'.i',ids[keep].astype('<i4')); put(k+'.d',d[keep]); put(k+'.j',np.zeros((len(h.joints),3),'<f4'))
        if k[2:] not in info['macros']: info['macros'].append(k[2:])
    # textura: inclinação da escultura, sulco e a veia que já existia
    M=np.load(em('mapa_%s.npz'%sx)); q=M['m']; ins=M['inside']; old=np.array(Image.open(io.BytesIO(subprocess.run(['git','-C',ROOT,'show','05e30457:noite-de-luta/assets/corpo3d/relevo_%s.png'%sx],capture_output=True,check=True).stdout)))
    s=q[...,:2].copy(); ao=q[...,2].copy(); w=q[...,4:5]
    med=np.stack([ndimage.median_filter(s[...,k],3) for k in (0,1)],2); bad=np.abs(s-med).max(2)>.18; s[bad]=med[bad]
    # rosto, mãos e pés ficam com o relevo que já tinham
    po=(old[...,:2].astype(np.float32)/255-.502)*2; s=s+po*(1-w); ao=ao*1.0; ao=1-(1-ao)-(1-old[...,2]/255.)*(1-w[...,0]); ao=np.clip(ao,0,1)
    di,ind=ndimage.distance_transform_edt(~ins,return_indices=True); g=di<24; s[g]=s[ind[0][g],ind[1][g]]; ao[g]=ao[ind[0][g],ind[1][g]]; s[~g]=0; ao[~g]=1
    s=np.stack([ndimage.gaussian_filter(s[...,k],.7) for k in (0,1)],2); ao=ndimage.gaussian_filter(ao,.8)
    rng=np.random.default_rng(3); enc=lambda x: np.clip(np.floor(x*255+rng.random(x.shape)),0,255).astype(np.uint8)
    out=np.dstack([enc(np.clip(s[...,0]/SLOPE,-1,1)*.49+128/255),enc(np.clip(s[...,1]/SLOPE,-1,1)*.49+128/255),enc(ao),old[...,3]])
    Image.fromarray(out,'RGBA').save(OUT+'/assets/corpo3d/relevo_%s.png'%sx,optimize=True)
js=json.dumps(info,separators=(',',':'),ensure_ascii=False).encode(); body_=b'NLH1'+struct.pack('<I',len(js))+js; body_+=b'\0'*((-len(body_))%4)+bytes(blob)
b=io.BytesIO(); g=gzip.GzipFile(fileobj=b,mode='wb',compresslevel=9,mtime=0); g.write(body_); g.close(); open(OUT+'/data/corpo3d/humano.bin','wb').write(b.getvalue()); print('humano.bin',len(raw0),'->',len(b.getvalue()))
