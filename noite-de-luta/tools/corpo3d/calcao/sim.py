# Blender: solta a bermuda no corpo do molde, em pé e com o quadril dobrado. Uso: blender -b -P sim.py -- entrada.npz saida.npz [quadros]
import bpy, sys, os, numpy as np, time, math
from mathutils import Matrix, Vector
arg=sys.argv[sys.argv.index('--')+1:]; d=np.load(arg[0],allow_pickle=False); OUT=arg[1]
N1=int(arg[2]) if len(arg)>2 else 60; N2=int(arg[3]) if len(arg)>3 else 45; N3=int(arg[4]) if len(arg)>4 else 45
FLEX=math.radians(float(arg[5]) if len(arg)>5 else 55)
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
k=.1
def mesh(name,V,F):
    m=bpy.data.meshes.new(name); m.from_pydata((V*k)[:, [0,2,1]]*np.array([1,-1,1]),[],F.tolist()); m.update(); o=bpy.data.objects.new(name,m); sc.collection.objects.link(o); return o
# Blender: z para cima. (x,y,z) do molde vira (x,-z,y).
B=d['B']; BF=d['BF']; used=np.unique(BF); keep=used[(B[used,1]<2.3)&(B[used,1]>-4.6)&(np.abs(B[used,2])<2.55)]
mask=np.zeros(len(B),bool); mask[keep]=True; f=BF[mask[BF].all(1)]; ids=np.unique(f); re=np.full(len(B),-1); re[ids]=np.arange(len(ids)); f=re[f]; BV=B[ids]
names=[str(n) for n in d['names']]; jn=[str(n) for n in d['jn']]; J=d['joints']; W=d['weights'][ids]; BO=d['bones'][ids]
print(len(ids) if 0 else 'corpo',BV.shape,f.shape,flush=True)
def posed(flex,knee,abd):
    out=np.zeros_like(BV)
    acc=np.zeros(len(BV))
    for s,sg in (('l-',1),('r-',-1)):
        hip=J[jn.index(s+'upper-leg')]; kn=J[jn.index(s+'knee')]
        # flexão: a coxa sobe para a frente (+x), girando em volta do eixo z do molde
        R1=np.array(Matrix.Rotation(flex,3,'Z')); Ra=np.array(Matrix.Rotation(-sg*abd,3,'X')); R1=Ra@R1
        R2=R1@np.array(Matrix.Rotation(-knee,3,'Z'))
        kn2=hip+R1@(kn-hip)
        up=hip+(BV-hip)@R1.T; lo=kn2+(BV-kn)@R2.T
        for b,nm in enumerate(names):
            m=PART.get(nm)
            if m is None or m[0]!=s: continue
            w=(W*(BO==b)).sum(1)
            out+=w[:,None]*(up if m[1]=='u' else lo); acc+=w
    return out+(1-acc)[:,None]*BV
PART={}
lado={'n':'l-','f':'r-'}
for nm in names:
    low=nm.lower()
    s=None
    if low.endswith('_n') or low.startswith('n_') or low.startswith('l-') or low.startswith('n') and low[1:2] in 'ktfshlu': s='l-'
    if low.endswith('_f') or low.startswith('f_') or low.startswith('r-') or low.startswith('f') and low[1:2] in 'ktfshlu': s='r-' if s is None else s
    PART[nm]=None
import json
if len(arg)>6: PART={k_:tuple(v) for k_,v in json.loads(arg[6]).items()}
body=mesh('corpo',BV,f[:,::-1])
body.shape_key_add(name='base'); sk=body.shape_key_add(name='flex')
P2=posed(FLEX,math.radians(70),math.radians(9)); print('flex move',np.abs(P2-BV).max())
co=((P2*k)[:, [0,2,1]]*np.array([1,-1,1])).astype('f4'); sk.data.foreach_set('co',co.ravel())
# o giro passa por uma pose do meio, para a coxa não encolher
sm=body.shape_key_add(name='meio'); P1=posed(FLEX*.5,math.radians(35),math.radians(4.5)); sm.data.foreach_set('co',((P1*k)[:, [0,2,1]]*np.array([1,-1,1])).astype('f4').ravel())
a,b=N1+1,N1+N2; mid=(a+b)//2
for key,vals in ((sm,((a,0),(mid,1),(b,0))),(sk,((a,0),(mid,0),(b,1)))):
    for fr,v in vals: key.value=v; key.keyframe_insert('value',frame=fr)
body.modifiers.new('col','COLLISION'); c=body.collision; c.thickness_outer=.003; c.thickness_inner=.02; c.damping=.4; c.cloth_friction=12
V=d['V']+np.random.default_rng(5).normal(0,.0015,d['V'].shape); cl=mesh('pano',V,d['F'])
vg=cl.vertex_groups.new(name='pino'); pin=d['pin']
for i in np.nonzero(pin>0)[0]: vg.add([int(i)],float(pin[i]),'REPLACE')
md=cl.modifiers.new('cloth','CLOTH'); st=md.settings
st.quality=int(os.environ.get('Q','6')); st.mass=.22; st.air_damping=1.2; st.tension_stiffness=22; st.compression_stiffness=22; st.shear_stiffness=6; st.bending_stiffness=float(arg[7]) if len(arg)>7 else .35
st.tension_damping=8; st.compression_damping=8; st.shear_damping=6; st.bending_damping=.6
st.vertex_group_mass='pino'; st.pin_stiffness=1.; st.shrink_min=float(arg[8]) if len(arg)>8 else -.045
cs=md.collision_settings; cs.collision_quality=int(os.environ.get('CQ','3')); cs.distance_min=.0025; cs.use_self_collision=os.environ.get('SELF','1')=='1'; cs.self_distance_min=.0022; cs.self_friction=4
sc.gravity=(.35,.55,-9.8); sc.frame_start=1; sc.frame_end=N1+N2+N3; md.point_cache.frame_end=sc.frame_end
t0=time.time(); res={}
def pega():
    dg=bpy.context.evaluated_depsgraph_get(); e=cl.evaluated_get(dg); m=e.to_mesh(); a_=np.empty(len(m.vertices)*3,'f4'); m.vertices.foreach_get('co',a_); e.to_mesh_clear(); a_=a_.reshape(-1,3)
    return np.c_[a_[:,0],a_[:,2],-a_[:,1]]/k
for fr in range(1,sc.frame_end+1):
    sc.frame_set(fr)
    if fr==N1: res['A']=pega(); np.savez(OUT,**res)
    if fr%(1 if fr<6 else 5)==0: print('quadro',fr,round(time.time()-t0,1),'s',flush=True)
res['B']=pega(); res['corpoB']=P2; res['corpoA']=BV; res['corpoF']=f; np.savez(OUT,**res); print('ok',time.time()-t0)
