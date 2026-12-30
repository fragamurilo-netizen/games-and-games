"""Desenha malhas por software (z-buffer simples via embree) para conferir a forma."""
from lugar import em, JOGO, REPO
import numpy as np, trimesh, sys
from PIL import Image
from registro import vnormals
def shot(V,F,ang,w=420,h=1000,box=None,N=None,tint=(200,176,160),L=(.35,.75,.55)):
    import trimesh.ray.ray_pyembree as rp
    a=np.radians(ang); R=np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]])
    P=V@R.T  # +X à frente da câmera
    N=vnormals(V,F) if N is None else N; N=N@R.T
    lo,hi=box if box is not None else (P.min(0),P.max(0)); cy=(lo[1]+hi[1])/2; sc=(hi[1]-lo[1])*1.03/h
    m=trimesh.Trimesh(P,F,process=False); it=rp.RayMeshIntersector(m)
    yy,xx=np.mgrid[0:h,0:w]; oz=-(xx-w/2+.5)*sc; oy=cy-(yy-h/2+.5)*sc
    O=np.stack([np.full(oz.size,30.),oy.ravel(),oz.ravel()],1); Dn=np.tile([-1.,0,0],(len(O),1))
    ti,ri,loc=it.intersects_id(O,Dn,multiple_hits=False,return_locations=True)
    im=np.full((h*w,3),24.); T=F[ti]; bc=trimesh.triangles.points_to_barycentric(P[T],loc); n=np.einsum('ij,ijk->ik',bc,N[T]); n/=np.linalg.norm(n,axis=1,keepdims=True)
    l=np.array(L); l=l/np.linalg.norm(l); d=np.clip(n@l,0,1); rim=np.clip(n@np.array([-.3,.3,-.9]),0,1)*.25; fill=np.clip(n[:,0],0,1)*.22; hv=l+np.array([1,0,0]); hv/=np.linalg.norm(hv); sp=np.clip(n@hv,0,1)**38*.28
    c=np.array(tint)*(d*.80+rim+fill+.05)[:,None]+255*sp[:,None]; im[ri]=np.clip(c,0,255)
    return Image.fromarray(im.reshape(h,w,3).astype(np.uint8))
def strip(ims,out,gap=8):
    W=sum(i.width for i in ims)+gap*(len(ims)-1); H=max(i.height for i in ims); o=Image.new('RGB',(W,H),'white'); x=0
    for i in ims: o.paste(i,(x,0)); x+=i.width+gap
    o.save(out,quality=92); print(out,o.size)
if __name__=='__main__':
    from juntas import load,game
    from registro import tris
    for sx in ('male','female'):
        f=np.load(em('fit_%s.npz'%sx)); z=load(sx,3); TV=game(z['v']); TF=tris(z); ims=[]
        for a in (0,140): ims+=[shot(f['X0'],f['F'],a),shot(f['X'],f['F'],a),shot(TV,TF,a)]
        strip(ims,em('fit_%s.jpg'%sx))
