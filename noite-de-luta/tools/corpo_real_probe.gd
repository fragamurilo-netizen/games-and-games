extends SceneTree
## godot --headless --path . --script res://tools/corpo_real_probe.gd -- [--n=24] [--nomes=a,b]
## Corpo da malha em centímetros por categoria: cabeça, ombro de fora a fora, braço, antebraço, coxa,
## panturrilha e mão, contra a tabela de adultos do mesmo sexo, altura e peso.
const DIVS := ["F52", "F57", "M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120"]
const KEYS := ["cabeca", "rosto", "larg_cab", "ombros", "braco", "antebraco", "coxa", "panturrilha", "pescoco", "bracokm", "perna"]


## Médias e inclinações por centímetro e por quilo do adulto da pesquisa antropométrica ANSUR II.
static func table(fem: bool, cm: float, kg: float) -> Array:
	var h := cm - (162.9 if fem else 175.6)
	var m := kg - (67.8 if fem else 85.5)
	if fem:
		return [21.9 + 0.045 * h + 0.010 * m, 11.3 + 0.017 * h + 0.013 * m, 14.8 + 0.004 * h + 0.010 * m, 45.0 - 0.063 * h + 0.244 * m, 30.6 - 0.140 * h + 0.283 * m, 26.4 - 0.032 * h + 0.148 * m, 61.6 - 0.194 * h + 0.514 * m, 37.3 - 0.051 * h + 0.223 * m, 33.0 - 0.047 * h + 0.148 * m, 0.0, 0.0]
	return [23.2 + 0.045 * h + 0.012 * m, 12.3 + 0.021 * h + 0.009 * m, 15.4 - 0.009 * h + 0.015 * m, 51.0 - 0.061 * h + 0.215 * m, 35.8 - 0.122 * h + 0.225 * m, 31.0 - 0.032 * h + 0.132 * m, 62.5 - 0.184 * h + 0.413 * m, 39.2 - 0.068 * h + 0.189 * m, 39.8 - 0.085 * h + 0.163 * m, 0.0, 0.0]


static func girth(d: HumanData, p: PackedVector3Array, j: PackedVector3Array, from: String, to: String, ids: PackedInt32Array) -> float:
	var a := j[d.joint_id[from]]
	var axis := (j[d.joint_id[to]] - a).normalized()
	var u := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.8 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	var pts := PackedVector2Array()
	for i: int in ids:
		pts.append(Vector2(p[i].dot(u), p[i].dot(v)))
	var hull := Geometry2D.convex_hull(pts)
	var sum := 0.0
	for i in range(1, hull.size()):
		sum += hull[i].distance_to(hull[i - 1])
	return sum


func _initialize() -> void:
	var n := 6
	var names := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="): n = int(a.substr(4))
		if a.begins_with("--nomes="): names = a.substr(8).split(",")
	var kept := OS.get_environment("MUNDO")
	var w: GameWorld = GameWorld.from_dict(bytes_to_var(FileAccess.get_file_as_bytes(kept))) if kept != "" else WorldGenerator.generate(2027)
	var d := HumanData.get_one()
	var b := HumanFit.bands(d)
	var count := {}
	var rows := {}
	for f: Fighter in w.fighters.values():
		var key := RealPhotos.slug(f.first, f.last)
		if names.is_empty() and (int(count.get(f.division, 0)) >= n or not RealPhotos.eligible(f, w)):
			continue
		if not names.is_empty() and key not in names:
			continue
		count[f.division] = int(count.get(f.division, 0)) + 1
		var r := Rig2D.from_fighter(w, f, 1.0)
		var holder := Node3D.new()
		var man := Human3D.make(r, holder)
		var p := man.shape_pos
		var j := man.shape_joints
		var lo := INF
		var hi := -INF
		for q in d.tris["body"]: lo = minf(lo, p[d.rpos[q]].y)
		var side := 0.0
		for q in d.tris["head"]:
			var v := p[d.rpos[q]]
			hi = maxf(hi, v.y)
		var k := float(f.height_cm) / (hi - lo)
		var head := AthleteAnatomy.cranial_scale(r.face)
		var marks := HumanFit._mark_ids(d)
		var chin := INF
		for i in marks:
			chin = minf(chin, p[i].y)
			side = maxf(side, absf(p[i].z))
		# Ombro de fora a fora com o braço caído: a junta mais o deltoide por fora dela.
		var sh := j[d.joint_id["l-shoulder"]]
		var el := j[d.joint_id["l-elbow"]]
		var out := 0.0
		var axis := (el - sh).normalized()
		for v: int in b.arm:
			var q := p[v] - sh
			out = maxf(out, (q - axis * q.dot(axis)).length())
		var got := [(hi - chin) * k * head, 0.0, side * 2.0 * k * head, (absf(sh.z) + out) * 2.0 * k]
		for row: Array in [["arm", "l-shoulder", "l-elbow"], ["forearm", "l-elbow", "l-hand"], ["thigh", "l-upper-leg", "l-knee"], ["calf", "l-knee", "l-ankle"], ["neck", "neck", "head"]]:
			got.append(girth(d, p, j, row[1], row[2], b[row[0]]) * k)
		got.append((r.upper_arm + r.forearm) * r.reach_k / 7.25 * 100.0)
		got.append((r.thigh_length + r.shin_length) / 7.25 * 100.0)
		var want := table(r.fem, f.height_cm, float(r.face.weight_kg))
		var tag := key if not names.is_empty() else String(f.division)
		if not rows.has(tag): rows[tag] = []
		rows[tag].append([f.height_cm, float(r.face.weight_kg), got, want])
		holder.free()
	print("%-20s  n  cm   kg " % "" , "  ".join(KEYS))
	var tags := rows.keys()
	if names.is_empty(): tags = DIVS.filter(func(t): return rows.has(t))
	for tag: String in tags:
		var list: Array = rows[tag]
		var h := 0.0
		var m := 0.0
		var sum := []
		var aim := []
		sum.resize(KEYS.size()); sum.fill(0.0)
		aim.resize(KEYS.size()); aim.fill(0.0)
		for row: Array in list:
			h += float(row[0]) / list.size()
			m += float(row[1]) / list.size()
			for i in KEYS.size():
				sum[i] += float(row[2][i]) / list.size()
				aim[i] += float(row[3][i]) / list.size()
		var line := "%-20s %2d %.0f %.0f " % [tag, list.size(), h, m]
		for i in KEYS.size():
			line += "  %.1f/%.1f" % [sum[i], aim[i]]
		print(line)
	quit()
