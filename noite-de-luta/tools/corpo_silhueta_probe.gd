extends SceneTree
## Silhueta do atleta em pé, em centímetros: ombro de fora a fora, peito, cintura e quadril, e quanto o
## ombro passa da cintura. Atletas gerados das doze categorias.
## godot --headless --path . --script res://tools/corpo_silhueta_probe.gd -- [--n=6] [--divs=M77,F57]
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "11"))
	var d := HumanData.get_one()
	var sum := {}
	print("div    cm    kg  gord musc | ombro peito cintura quadril | ombro/cint  perfil peito cintura | desvio da tabela do ombro")
	for div in _arg("divs", "F52,F57,M57,M66,M70,M77,M84,M93,M120").split(","):
		for n in int(_arg("n", "4")):
			var f := FighterGenerator.make(w, div, 76.0, 0, false, ["BRA", "USA", "RUS", "NGA"][n % 4])
			var r := Studio._studio_rig(w, f, 0)
			var holder := Node3D.new()
			var b := Human3D.make(r, holder)
			Studio._stand(b, r)
			var ids := {}
			for q in d.tris["body"]:
				ids[d.rpos[q]] = true
			var hi := -INF
			for q in d.tris["head"]:
				hi = maxf(hi, _skin(b, d, d.rpos[q]).y)
			var k := float(f.height_cm) / hi
			var row := {"ombro": Vector2(INF, -INF), "peito": Vector2(INF, -INF), "cintura": Vector2(INF, -INF), "quadril": Vector2(INF, -INF), "fpeito": Vector2(INF, -INF), "fcintura": Vector2(INF, -INF)}
			for v: int in ids:
				var q := d.pos[v]
				var at := _skin(b, d, v) * k
				if q.y > 4.2 and q.y < 5.6:
					row.ombro = _grow(row.ombro, at.z)
				if not HumanFit._torso(d, v):
					continue
				if absf(q.y - 3.75) < 0.12:
					row.peito = _grow(row.peito, at.z)
					row.fpeito = _grow(row.fpeito, at.x)
				if absf(q.y - 2.15) < 0.12:
					row.cintura = _grow(row.cintura, at.z)
					row.fcintura = _grow(row.fcintura, at.x)
				if absf(q.y - 0.35) < 0.15:
					row.quadril = _grow(row.quadril, at.z)
			var m := {}
			for key: String in row:
				m[key] = row[key].y - row[key].x
			var kg := float(r.face.get("weight_kg", 77.0))
			var ref: float = HumanFit.adult(r.fem, "shoulder", f.height_cm, kg)
			print("%-5s %4d %5.1f  %.2f %.2f |  %4.1f  %4.1f   %4.1f    %4.1f  |   %.2f      %4.1f    %4.1f    | %+.1f" % [div, f.height_cm, kg, float(r.face.get("body_fat", 0)), float(r.face.get("muscle", 0)),
				m.ombro, m.peito, m.cintura, m.quadril, m.ombro / m.cintura, m.fpeito, m.fcintura, m.ombro - ref])
			holder.free()
	quit()


func _grow(a: Vector2, v: float) -> Vector2:
	return Vector2(minf(a.x, v), maxf(a.y, v))


func _skin(b: Human3D, d: HumanData, v: int) -> Vector3:
	var out := Vector3.ZERO
	var sum := 0.0
	for i in 4:
		var w := Human3D._skin_weights[v * 4 + i]
		if w > 0.0:
			var bone := Human3D._skin_bones[v * 4 + i]
			out += (b.skel.get_bone_global_pose(bone) * b.skel.get_bone_global_rest(bone).affine_inverse() * b.shape_pos[v]) * w
			sum += w
	return out / maxf(sum, 0.0001)
