import bpy, os, sys, numpy as np
bpy.ops.wm.open_mainfile(filepath=os.environ['BASES_BLEND'], load_ui=False, use_scripts=False)
sc=bpy.data.scenes.new('ver'); bpy.context.window.scene=sc
def grab(name, level, out):
    src=bpy.data.objects[name]; o=src.copy(); o.data=src.data.copy(); sc.collection.objects.link(o)
    o.hide_render=False; o.hide_viewport=False; o.hide_set(False); o.parent=None; o.location=(0,0,0); o.rotation_euler=(0,0,0)
    for m in o.modifiers:
        if m.type=='MULTIRES': m.levels=level; m.sculpt_levels=level; m.render_levels=level
    bpy.context.view_layer.update()
    ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me=ev.to_mesh()
    v=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',v); v=v.reshape(-1,3)
    lt=np.empty(len(me.polygons),np.int32); me.polygons.foreach_get('loop_total',lt)
    li=np.empty(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',li)
    d=dict(v=v, lt=lt, li=li)
    if level==0:
        uv=np.empty(len(me.loops)*2,np.float32); me.uv_layers[0].data.foreach_get('uv',uv); d['uv']=uv.reshape(-1,2)
        a=me.attributes.get('.sculpt_face_set')
        if a: f=np.empty(len(me.polygons),np.int32); a.data.foreach_get('value',f); d['fs']=f
    np.savez(out, **d); print(name, level, v.shape, set(lt.tolist()), v.min(0), v.max(0))
    ev.to_mesh_clear(); bpy.data.objects.remove(o)
for s in ('male','female'):
    for l in (0,1,3): grab('GEO-body_%s_realistic'%s, l, os.path.join(os.environ['CORPO3D_DIR'],'%s_%d.npz'%(s,l)))
