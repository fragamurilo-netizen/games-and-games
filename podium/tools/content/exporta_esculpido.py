"""Exporta os corpos realistas do "Human Base Meshes" do Blender Studio (CC0, Dan Ulrich) para gerar_anatomia.py.
Uso: blender -b human_base_meshes_bundle.blend --python exporta_esculpido.py -- PASTA
Pacote: https://download.blender.org/demo/asset-bundles/human-base-meshes/ (v1.4.1)"""
import os
import sys

import bpy
import numpy as np

saida = sys.argv[sys.argv.index("--") + 1]
os.makedirs(saida, exist_ok=True)
for sexo in ("male", "female"):
    o = bpy.data.objects["GEO-body_%s_realistic" % sexo]
    for nivel in (2, 3):
        for m in o.modifiers:
            if m.type == "MULTIRES":
                m.levels = nivel
        dg = bpy.context.evaluated_depsgraph_get()
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        v = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", v)
        v = v.reshape(-1, 3)
        me.calc_loop_triangles()
        t = np.empty(len(me.loop_triangles) * 3, np.int32)
        me.loop_triangles.foreach_get("vertices", t)
        eye = bpy.data.objects["GEO-body_%s_realistic.eye.L" % sexo].location - bpy.data.objects["GEO-body_%s_realistic.eye.R" % sexo].location
        loc = bpy.data.objects["GEO-body_%s_realistic.eye.L" % sexo].location
        # do Blender (z para cima, frente em -y) para o jogo (y para cima, frente em +z)
        np.savez(os.path.join(saida, "%s_%d.npz" % (sexo, nivel)), V=np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1), T=t.reshape(-1, 3),
                 olho=np.array([eye.x / 2, loc.z, -loc.y]))
        ev.to_mesh_clear()
