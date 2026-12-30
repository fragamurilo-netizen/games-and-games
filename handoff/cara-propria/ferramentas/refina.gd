extends SceneTree
const R := preload("res://scripts/ui/fight2d/human_refine.gd")
func _initialize() -> void:
	var d := HumanData.get_one()
	for key: String in ["head","body"]:
		var span: Array = d.info.parts[key]
		var a := int(span[0]); var n := int(span[1])-a
		var c0 := PackedFloat32Array(); c0.resize(n*4)
		var v := PackedVector3Array(); v.resize(n); var bs := PackedInt32Array(); var ws := PackedFloat32Array()
		var nn := PackedVector3Array(); nn.resize(n); nn.fill(Vector3.UP); var cs := PackedColorArray(); cs.resize(n)
		for i in n:
			var g := d.pos[d.rpos[a+i]]; v[i]=g; c0[i*4]=g.x; c0[i*4+1]=g.y; c0[i*4+2]=g.z
			var q := d.rpos[a+i]
			for k in 4: bs.append(d.bones[q*4+k]); ws.append(d.weights[q*4+k])
		var idx: PackedInt32Array = d.tris[key].duplicate()
		for i in idx.size(): idx[i]-=a
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX]=v; arr[Mesh.ARRAY_NORMAL]=nn; arr[Mesh.ARRAY_COLOR]=cs; arr[Mesh.ARRAY_TEX_UV]=d.uv.slice(a,a+n); arr[Mesh.ARRAY_CUSTOM0]=c0; arr[Mesh.ARRAY_BONES]=bs; arr[Mesh.ARRAY_WEIGHTS]=ws; arr[Mesh.ARRAY_INDEX]=idx
		for turn in 2:
			var t := Time.get_ticks_usec()
			var x := arr.duplicate(true)
			R.refine(x,1.0,key)
			print(key," ",idx.size()/3," -> ",x[Mesh.ARRAY_INDEX].size()/3," tris, verts ",n," -> ",x[0].size(), " em %.1f ms" % ((Time.get_ticks_usec()-t)/1000.0), " rim ", R._plans.values()[-1].rim.size())
			# Fresta: aresta aberta que não era aberta antes.
			var seen := {}
			var id: PackedInt32Array = x[Mesh.ARRAY_INDEX]; var p: PackedVector3Array = x[0]
			for i in range(0,id.size(),3):
				for k in 3:
					var w := R._weld(p[id[i+k]],p[id[i+(k+1)%3]]); seen[w]=int(seen.get(w,0))+1
			var open := 0
			for w in seen: open += int(seen[w]==1)
			print("  arestas abertas ", open)
	quit()
