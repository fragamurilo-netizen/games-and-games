import struct, json, numpy as np
R='/home/user/games-and-games/noite-de-luta/'
def malha(f=R+'data/modelagem/malha478.bin'):
    b=open(f,'rb').read(); assert b[:4]==b'CPM1'
    n,nv,wide,kw,kf=struct.unpack('<5i',b[4:24]); at=28; out={'n':n,'nv':nv,'kw':kw,'kf':kf}
    def take(c,t,shape):
        nonlocal at
        a=np.frombuffer(b,t,c,at); at+=c*4; return a.reshape(shape)
    out['tri']=take(n*3,'<i4',(n,3)); out['bar']=take(n*3,'<f4',(n,3)); out['bias']=take(n*3,'<f4',(n,3)); out['at']=take(n*3,'<f4',(n,3))
    out['pick']=take(wide,'<i4',(wide,)); out['verts']=take(nv,'<i4',(nv,))
    for nm,c,t,s in [('pwi',n*kw,'<i4',(n,kw)),('pww',n*kw,'<f4',(n,kw)),('pfi',n*kf,'<i4',(n,kf)),('pfw',n*kf,'<f4',(n,kf)),('vwi',nv*kw,'<i4',(nv,kw)),('vww',nv*kw,'<f4',(nv,kw)),('vfi',nv*kf,'<i4',(nv,kf)),('vfw',nv*kf,'<f4',(nv,kf))]:
        out[nm]=take(c,t,s)
    return out
def rostos(f=R+'data/world/rostos3d.bin'):
    b=open(f,'rb').read(); assert b[:4]==b'CPR1'
    n,count,k,head=struct.unpack('<4i',b[4:20]); names=json.loads(b[20:20+head]); at=20+((head+3)&~3)
    mean=np.frombuffer(b,'<f4',n*3,at).reshape(n,3); at+=n*12
    span=np.frombuffer(b,'<f4',k,at); at+=k*4; top=np.frombuffer(b,'<f4',k,at); at+=k*4
    base=np.frombuffer(b,'<i2',k*n*3,at).reshape(k,n,3); at+=k*n*6
    code=np.frombuffer(b,'i1',count*k,at).reshape(count,k)
    B=base*(span*top)[:,None,None]
    return names,mean,B,code
CAM=20.0
RIGID=[33,133,263,362,168,6,197,195,5,4,1,2,98,327,9,8,127,356,234,454,93,323,116,345,50,280,61,291]
def rot(w):
    a=np.linalg.norm(w)
    if a<1e-9: return np.eye(3)
    k=w/a; K=np.array([[0,-k[2],k[1]],[k[2],0,-k[0]],[-k[1],k[0],0]])
    return np.eye(3)+np.sin(a)*K+(1-np.cos(a))*K@K
def vista(X,v,cam=CAM):
    q=X@rot(v[:3]).T
    return np.stack([-q[:,2],-q[:,1]],1)*(v[3]/(cam-q[:,0]))[:,None]+v[4:6]
def pose(X,goal,ids=RIGID,cam=CAM,lam=0.1,w=None,it=12):
    wide=abs(X[33,2]-X[263,2])/np.linalg.norm(goal[33]-goal[263]); v=np.array([0,0,0,cam/wide,0,0],float)
    for _ in range(it):
        h=vista(X[ids],v,cam); J=[]
        for c in range(6):
            d=1e-3 if c!=3 else .02; u=v.copy(); u[c]+=d; J.append(((vista(X[ids],u,cam)-h)/d).ravel())
        J=np.array(J).T; r=(goal[ids]-h).ravel(); A=J.T@J; b=J.T@r
        A[range(3),range(3)]+=lam; b[:3]-=lam*v[:3]
        v=v+np.linalg.solve(A,b)
    return v
