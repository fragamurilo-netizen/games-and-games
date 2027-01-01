extends SceneTree
## Passo 1 das raízes dos fios (assar_raizes.py é o passo 2): grava o molde da cabeça num arquivo simples.
##   godot --headless --path . --script res://tools/corpo3d/raizes_molde.gd -- --out=/tmp/fios/molde.bin
func _initialize() -> void:
	var out := "/tmp/fios/molde.bin"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var d := HumanData.get_one()
	var span: Array = d.info.parts["head"]
	var a := int(span[0])
	var n := int(span[1]) - a
	var f := FileAccess.open(out, FileAccess.WRITE)
	var tri: PackedInt32Array = d.tris["head"]
	f.store_32(n)
	f.store_32(tri.size())
	var body := Human3D.new()
	var tags: PackedColorArray = body._tags(d)
	for i in n:
		var q := d.rpos[a + i]
		var p: Vector3 = d.pos[q]
		f.store_float(p.x)
		f.store_float(p.y)
		f.store_float(p.z)
		f.store_float(tags[q].b)
		f.store_32(q)
	for t in tri:
		f.store_32(t - a)
	print("molde ", n, " vértices ", tri.size() / 3, " faces")
	f.close()
	quit()
