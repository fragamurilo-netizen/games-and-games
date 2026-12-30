"""Pose do molde na escultura: juntas e torções por mínimos quadrados sobre a superfície."""
from lugar import em, JOGO, REPO
from ajuste import *
nm=m.names; bid=h.bid
print('altura média por osso:', {b:(round(float((m.WM[:,bid[b]]*SRC[:,1]).sum()/m.WM[:,bid[b]].sum()),2)) for b in ('pelvis','waist','spine','chest','neck','head','clav_l','utw_l','uarm_l','thigh_l')})
s0=(TV[:,1].max()-TV[:,1].min())/(SRC[:,1].max()-SRC[:,1].min()); print('escala', round(s0,3))
Jm=J
CENTRAL=[('pelvis','pelvis','spine-4'),('waist','spine-4','spine-3'),('spine','spine-3','spine-1'),('chest','spine-1','neck'),('neck','neck','head'),('head','head','head-2')]
CJ=['pelvis','spine-4','spine-3','spine-1','neck','head','head-2']
LJ=['l-shoulder','l-elbow','l-hand','l-upper-leg','l-knee','l-ankle','l-foot-1','l-clavicle']
# palpite das juntas do centro: mesma fração da altura
y0=TV[:,1].min(); f=lambda y:(y-SRC[:,1].min())*s0+y0
cg={k:np.array([Jm[k][0]*s0,f(Jm[k][1])]) for k in CJ}
def pack(c,l,tw): return np.concatenate([np.concatenate([c[k] for k in CJ]),np.concatenate([l[k] for k in LJ]),tw])
FR={k:(Jm[k][1]-Jm['pelvis'][1])/(Jm['neck'][1]-Jm['pelvis'][1]) for k in ('spine-4','spine-3','spine-1')}
def unpack(p):
    c={k:p[2*i:2*i+2].copy() for i,k in enumerate(CJ)}; o=2*len(CJ)
    for k,q in FR.items(): c[k][1]=c['pelvis'][1]+q*(c['neck'][1]-c['pelvis'][1])
    l={k:p[o+3*i:o+3*i+3] for i,k in enumerate(LJ)}; return c,l,p[o+3*len(LJ):]
MIR=np.array([1,1,-1.])
def rot(axis,a):
    x,y,z=axis; c,s=np.cos(a),np.sin(a); C=1-c
    return np.array([[c+x*x*C,x*y*C-z*s,x*z*C+y*s],[y*x*C+z*s,c+y*y*C,y*z*C-x*s],[z*x*C-y*s,z*y*C+x*s,c+z*z*C]])
def seg(a,b,A,B,hint,HINT,tw=0.,rad=None):
    """Afim que leva o segmento a-b a A-B, com torção e escala no eixo."""
    r=s0 if rad is None else rad
    F0=frame(a,b,hint); F1=frame(A,B,HINT); 
    if tw: F1=rot(F1[:,1],tw)@F1
    k=np.linalg.norm(B-A)/np.linalg.norm(b-a)
    M=F1@np.diag([r,k,r])@F0.T; return M, A-M@a
HX=np.array([1.,0,0])
def bones(p):
    c,l,tw=unpack(p); T={}
    three=lambda v: np.array([v[0],v[1],0.])
    for b,a,bb in CENTRAL: T[b]=seg(Jm[a]*[1,1,0],Jm[bb]*[1,1,0],three(c[a]),three(c[bb]),HX,HX)
    T['eye_l']=T['eye_r']=T['head']
    g={**{k:v for k,v in tj.items()},**l}
    if 'l-foot-2' not in g: g['l-foot-2']=tj['l-foot-2']
    mh=((Jm['l-shoulder']+Jm['l-hand'])*.5-Jm['l-elbow'])*4+[.2,.1,0]; th=((g['l-shoulder']+g['l-hand'])*.5-g['l-elbow'])*4+[.2,.1,0]
    lt={}
    lt['clav']=seg(Jm['l-clavicle'],Jm['l-shoulder'],g['l-clavicle'],g['l-shoulder'],HX,HX)
    lt['utw']=seg(Jm['l-shoulder'],Jm['l-elbow'],g['l-shoulder'],g['l-elbow'],mh,HX,tw[0]*.35)
    lt['uarm']=seg(Jm['l-shoulder'],Jm['l-elbow'],g['l-shoulder'],g['l-elbow'],mh,HX,tw[0])
    lt['farm']=seg(Jm['l-elbow'],Jm['l-hand'],g['l-elbow'],g['l-hand'],mh,HX,tw[1])
    lt['ftw']=seg(Jm['l-elbow'],Jm['l-hand'],g['l-elbow'],g['l-hand'],mh,HX,tw[2])
    ac=Jm['l-finger-2-1']-Jm['l-finger-5-1']; AC=tj['l-finger-2-1']-tj['l-finger-5-1']
    bk=np.cross(Jm['l-finger-3-1']-Jm['l-hand'],ac); BK=np.cross(tj['l-finger-3-1']-g['l-hand'],AC)
    lt['hand']=seg(Jm['l-hand'],Jm['l-finger-3-1'],g['l-hand'],tj['l-finger-3-1'],bk,BK)
    for fi,n in enumerate(('thumb','index','middle','ring','pinky')):
        for q in (1,2,3):
            a,b='l-finger-%d-%d'%(fi+1,q),'l-finger-%d-%d'%(fi+1,q+1)
            u,U=(bk,BK) if fi else (bk*.35+ac/np.linalg.norm(ac)*np.linalg.norm(bk)*.95, BK*.35+AC/np.linalg.norm(AC)*np.linalg.norm(BK)*.95)
            lt['%s%d'%(n,q)]=seg(Jm[a],Jm[b],tj[a],tj[b],u,U)
    lt['thigh']=seg(Jm['l-upper-leg'],Jm['l-knee'],g['l-upper-leg'],g['l-knee'],HX,HX,tw[3])
    lt['shin']=seg(Jm['l-knee'],Jm['l-ankle'],g['l-knee'],g['l-ankle'],HX,HX,tw[4])
    lt['foot']=seg(Jm['l-ankle'],Jm['l-foot-1'],g['l-ankle'],g['l-foot-1'],np.array([0,1.,0]),np.array([0,1.,0]),tw[5])
    lt['ball']=seg(Jm['l-foot-1'],Jm['l-foot-2'],g['l-foot-1'],g['l-foot-2'],np.array([0,1.,0]),np.array([0,1.,0]),tw[5])
    for k,(M,t) in lt.items():
        a=k+'_l' if k[-1] not in '123' else k+'_l'; T[a]=(M,t); D=np.diag(MIR); T[a[:-1]+'r']=(D@M@D,D@t)
    return T
def blended(p,ids=slice(None)):
    T=bones(p); M=np.zeros((len(nm),3,3)); t=np.zeros((len(nm),3))
    for i,b in enumerate(nm): M[i],t[i]=T[b]
    W=m.WM[ids]; return np.einsum('ij,jkl->ikl',W,M), W@t
def posed(p,X=None,ids=slice(None)):
    M,t=blended(p,ids); X=SRC[ids] if X is None else X; return np.einsum('ijk,ik->ij',M,X)+t
if __name__=='__main__':
    rng=np.random.default_rng(1)
    half=np.where(m.V[:,2]>=-.01)[0]; hd=m.g('head','eye_l','eye_r')[half]; fin=sum(m.WM[half,bid['%s%d_l'%(n,q)]] for n in ('thumb','index','middle','ring','pinky') for q in (1,2,3))
    ok=half[(hd<.5)&(fin<.4)]; ids=rng.choice(ok,3200,replace=False); FF=m.F
    tree=cKDTree(TV)
    p0=pack(cg,{k:tj[k] for k in LJ},np.zeros(6))
    def res(p,ids=ids):
        X=posed(p,None,ids); 
        d,i=tree.query(X,k=1); n=TN[i]; r=np.einsum('ij,ij->i',X-TV[i],n)
        tang=np.linalg.norm((X-TV[i])-r[:,None]*n,axis=1)
        soft=.35*tang
        out=np.concatenate([np.clip(r,-.8,.8),np.clip(soft,0,.4)])
        cc=[np.linalg.norm(p[2*i+2:2*i+4]-p[2*i:2*i+2])/np.linalg.norm(p0[2*i+2:2*i+4]-p0[2*i:2*i+2])-1 for i in range(len(CJ)-1)]
        pri=np.concatenate([(p-p0)*.6,np.array(cc)*3.]); pri[len(p)-6:len(p)]*=2.; pri[:14]*=1.2
        return np.concatenate([out,pri])
    print('erro inicial', np.abs(res(p0)[:len(ids)]).mean().round(3))
    t0=time.time(); r=least_squares(res,p0,method='trf',loss='soft_l1',f_scale=.15,diff_step=2e-3,max_nfev=25); print('ajuste',round(time.time()-t0,1),'s', 'erro médio normal',np.abs(res(r.x)[:len(ids)]).mean().round(3), 'custo',round(r.cost,2))
    c,l,tw=unpack(r.x); print({k:v.round(2).tolist() for k,v in c.items()}); print({k:v.round(2).tolist() for k,v in l.items()}); print('torção',np.degrees(tw).round(1))
    np.save(em('pose_%s.npy'%SEX),r.x)
