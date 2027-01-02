extends SceneTree
## Corpo em centímetros, medido com fita na malha pronta, contra gente magra e forte de verdade do mesmo sexo.
## godot --headless --path . --script res://tools/corpo_mulher_probe.gd -- [--n=5] [--divs=F52,F57,F61,F66] [--semente=11] [--ring=6] [--ver]
##
## A tabela sai dos dados públicos da ANSUR II (openlab.psu.edu/ansur2, 1.986 mulheres). Entraram as 353 com menos de
## 40 anos, entre as 30% de menor gordura e com mais massa magra que um terço delas; média de 162,5 cm e 60,4 kg.
## Cada linha: medida em 165 cm e 60 kg, quanto muda por centímetro, quanto muda por quilo, desvio padrão.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const REAL := {
	"ombro a ombro": [43.0, -0.033, 0.249, 1.30], "peito (volta)": [87.9, -0.122, 0.554, 3.7],
	"cintura (volta)": [75.3, -0.227, 0.627, 3.0], "quadril (largura)": [32.9, -0.010, 0.201, 1.2],
	"quadril (volta)": [95.1, -0.113, 0.679, 2.1], "biceps": [28.2, -0.155, 0.325, 1.2],
	"antebraco": [25.4, -0.056, 0.192, 0.9], "punho": [15.3, 0.023, 0.052, 0.5], "mao (comprimento)": [18.3, 0.083, 0.028, 0.7],
	"mao (largura)": [7.8, 0.012, 0.020, 0.3], "coxa no alto": [56.6, -0.244, 0.600, 1.7],
	"coxa sobre o joelho": [37.8, -0.153, 0.394, 1.5], "panturrilha": [35.9, -0.103, 0.290, 1.5],
	"tornozelo": [21.1, -0.024, 0.124, 1.0], "tornozelo (largura)": [6.7, 0.011, 0.019, 0.24],
	"pe (comprimento)": [24.8, 0.103, 0.049, 0.8], "pe (largura)": [9.3, 0.012, 0.026, 0.4],
	"pescoco (volta)": [32.0, -0.032, 0.150, 0.9], "altura da virilha": [80.1, 0.587, 0.032, 2.3],
	"altura do joelho": [45.7, 0.319, 0.039, 1.5], "altura da axila": [125.9, 0.869, -0.033, 1.3],
	"altura do ombro": [135.1, 0.878, 0.007, 1.3], "cabeca (largura)": [14.7, -0.004, 0.026, 0.5],
	"cabeca (fundo)": [19.1, 0.020, 0.030, 0.7],
}


## O mesmo para 759 homens magros e fortes, em 178 cm e 78 kg.
const REAL_MEN := {
	"ombro a ombro": [49.4, -0.031, 0.216, 1.4], "peito (volta)": [99.8, -0.234, 0.597, 2.9],
	"cintura (volta)": [83.0, -0.160, 0.533, 2.6], "quadril (largura)": [33.0, 0.016, 0.127, 1.2],
	"quadril (volta)": [97.0, -0.139, 0.569, 2.2], "biceps": [34.6, -0.190, 0.325, 1.8],
	"antebraco": [30.5, -0.069, 0.192, 1.2], "punho": [17.5, 0.026, 0.040, 0.6], "mao (comprimento)": [19.6, 0.082, 0.018, 0.75],
	"mao (largura)": [8.9, 0.011, 0.021, 0.35], "coxa no alto": [59.1, -0.249, 0.510, 1.8],
	"coxa sobre o joelho": [39.5, -0.080, 0.239, 1.4], "panturrilha": [38.1, -0.083, 0.217, 1.5],
	"tornozelo": [22.7, 0.014, 0.073, 0.9], "tornozelo (largura)": [7.5, 0.020, 0.013, 0.32],
	"pe (comprimento)": [27.5, 0.105, 0.034, 0.9], "pe (largura)": [10.2, 0.010, 0.027, 0.4],
	"pescoco (volta)": [38.7, -0.086, 0.180, 1.2], "altura da virilha": [86.7, 0.576, 0.011, 2.4],
	"altura do joelho": [49.7, 0.329, 0.022, 1.6], "altura da axila": [135.0, 0.848, -0.002, 1.5],
	"altura do ombro": [145.6, 0.860, 0.042, 1.6], "cabeca (largura)": [15.4, -0.013, 0.020, 0.5],
	"cabeca (fundo)": [20.0, 0.031, 0.012, 0.6],
}


static var show_head := false


static func _arg(k: String, base: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return base


static func want(key: String, cm: float, kg: float, fem := true) -> float:
	var row: Array = (REAL if fem else REAL_MEN)[key]
	return float(row[0]) + float(row[1]) * (cm - (165.0 if fem else 178.0)) + float(row[2]) * (kg - (60.0 if fem else 78.0))


## Os pontos em que a pele cruza um plano, perto do centro dado. `free` tira os braços do tronco.
static func cut(d: HumanData, p: PackedVector3Array, at: Vector3, n: Vector3, far: float, arms: PackedByteArray) -> PackedVector3Array:
	var out := PackedVector3Array()
	for part: String in ["body", "head"]:
		var t: PackedInt32Array = d.tris[part]
		for i in range(0, t.size(), 3):
			var a := d.rpos[t[i]]
			var b := d.rpos[t[i + 1]]
			var c := d.rpos[t[i + 2]]
			if not arms.is_empty() and (arms[a] + arms[b] + arms[c]) > 0:
				continue
			var da := (p[a] - at).dot(n)
			var db := (p[b] - at).dot(n)
			var dc := (p[c] - at).dot(n)
			if (da > 0.0) == (db > 0.0) and (db > 0.0) == (dc > 0.0):
				continue
			for e: Array in [[a, b, da, db], [b, c, db, dc], [c, a, dc, da]]:
				if (float(e[2]) > 0.0) != (float(e[3]) > 0.0):
					var q := p[e[0]].lerp(p[e[1]], float(e[2]) / (float(e[2]) - float(e[3])))
					if q.distance_to(at) < far:
						out.append(q)
	return out


## Volta da fita: o contorno convexo dos pontos no plano.
static func tape(pts: PackedVector3Array, n: Vector3) -> float:
	var u := n.cross(Vector3.FORWARD if absf(n.z) < 0.8 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	var flat := PackedVector2Array()
	for q in pts:
		flat.append(Vector2(q.dot(u), q.dot(v)))
	var hull := Geometry2D.convex_hull(flat)
	var sum := 0.0
	for i in range(1, hull.size()):
		sum += hull[i].distance_to(hull[i - 1])
	return sum


static func wide(pts: PackedVector3Array, axis: Vector3) -> float:
	var lo := INF
	var hi := -INF
	for q in pts:
		lo = minf(lo, q.dot(axis))
		hi = maxf(hi, q.dot(axis))
	return maxf(0.0, hi - lo)


## A pele de quem está em pé com os calcanhares juntos, como na pesquisa, na unidade do palco.
static func standing(r: Rig2D, man: Human3D, heels := 0.17) -> PackedVector3Array:
	Studio._stand(man, r, null)
	if heels > 0.0:
		var high := 0.0
		for s in 2:
			var side := 1.0 if s == 0 else -1.0
			var foot := Body3D.side_bone(s, Body3D.P_FOOT)
			var heel := Vector3(0.0, 0.0, side * heels)
			man.pose_limb(foot, heel, heel + Vector3(1.0, 0.0, side * 0.2).normalized() * float(man.rest_len[foot]), Vector3.UP)
			var ankle := man.at(foot, man.joint_pos[("l-" if s == 0 else "r-") + "ankle"])
			var leg := r.thigh_length + man.shank(s) - 0.004
			if s == 0:
				high = ankle.y + sqrt(leg * leg - pow(man.hw - ankle.z, 2))
			var hip := Vector3(ankle.x, high, side * man.hw)
			var knee := hip.lerp(ankle, r.thigh_length / (r.thigh_length + man.shank(s))) + Vector3(0.04, 0, 0)
			man.pose_limb(Body3D.side_bone(s, 2), hip, knee, Vector3.RIGHT)
			man.pose_limb(Body3D.side_bone(s, 3), knee, ankle, Vector3.RIGHT)
			man.pose_block(Body3D.B_PELVIS, Vector3(ankle.x, high, 0.0), Basis())
		man.settle(Vector3.INF, Vector3(40.0, high + r.torso_length + 0.9, 0.0))
	var pose: Array[Transform3D] = []
	for i in man.skel.get_bone_count():
		pose.append(man.skel.get_bone_global_pose(i) * man._inv[i])
	var out := man.shape_pos.duplicate()
	for v in out.size():
		var q := Vector3.ZERO
		for n in 4:
			var w := Human3D._skin_weights[v * 4 + n]
			if w > 0.0:
				q += pose[Human3D._skin_bones[v * 4 + n]] * man.shape_pos[v] * w
		out[v] = q
	return out


static func read(r: Rig2D, man: Human3D) -> Dictionary:
	var d := HumanData.get_one()
	var k := HumanFrame.centimeters(r) / man.H
	var p := PackedVector3Array()
	for q in man.shape_pos:
		p.append(q * k)
	var at := func(name: String) -> Vector3: return man.shape_joints[d.joint_id[name]] * k
	var arms := PackedByteArray()
	arms.resize(p.size())
	var hand := PackedByteArray()
	hand.resize(p.size())
	var thumb := PackedByteArray()
	thumb.resize(p.size())
	var foot := PackedByteArray()
	foot.resize(p.size())
	var neckish := PackedByteArray()
	neckish.resize(p.size())
	for i in p.size():
		for n in 4:
			var b := d.bones[i * 4 + n]
			var g := HumanFrame._group_of(b)
			var w := d.weights[i * 4 + n]
			if g >= HumanFrame.ARM and g < HumanFrame.LEG and w > 0.35:
				arms[i] = 1
			if g == HumanFrame.ARM + 2 and w > 0.5:
				hand[i] = 1
			if b >= Human3D.B_FING and b < Human3D.B_FING + 3 and w > 0.10:
				thumb[i] = 1
			if g == HumanFrame.LEG + 2 and w > 0.5:
				foot[i] = 1
	var skin := {}
	for part: String in ["body", "head"]:
		for q in d.tris[part]:
			skin[d.rpos[q]] = true
	var low := INF
	var top := -INF
	for v: int in skin:
		low = minf(low, p[v].y)
		top = maxf(top, p[v].y)
	var none := PackedByteArray()
	var sh: Vector3 = at.call("l-shoulder")
	var el: Vector3 = at.call("l-elbow")
	var wr: Vector3 = at.call("l-hand")
	var hip: Vector3 = at.call("l-upper-leg")
	var kn: Vector3 = at.call("l-knee")
	var an: Vector3 = at.call("l-ankle")
	var neck: Vector3 = at.call("neck")
	var head: Vector3 = at.call("head")
	var out := {"altura": top - low}
	var best := func(a: Vector3, c: Vector3, from: float, to: float, far: float, most: bool) -> float:
		var n := (c - a).normalized()
		var got := 0.0 if most else INF
		for s in 7:
			var x: float = tape(cut(d, p, a.lerp(c, lerpf(from, to, s / 6.0)), n, far, none), n)
			got = maxf(got, x) if most else minf(got, x)
		return got
	out["biceps"] = best.call(sh, el, 0.42, 0.66, 9.0, true)
	out["antebraco"] = best.call(el, wr, 0.10, 0.34, 8.0, true)
	out["punho"] = best.call(el, wr, 0.90, 1.0, 6.0, false)
	out["panturrilha"] = best.call(kn, an, 0.16, 0.46, 10.0, true)
	out["tornozelo"] = best.call(kn, an, 0.74, 0.94, 8.0, false)
	var down := (an - hip).normalized()
	out["coxa sobre o joelho"] = tape(cut(d, p, kn - down * 4.6, down, 12.0, none), down)
	out["joelho"] = tape(cut(d, p, kn, down, 12.0, none), down)
	out["joelho (largura)"] = wide(cut(d, p, kn, down, 12.0, none), Vector3.BACK)
	out["tornozelo (largura)"] = wide(cut(d, p, an, Vector3.UP, 7.0, none), Vector3.BACK)
	# Virilha: o ponto mais baixo da pele no meio das pernas.
	var crotch := INF
	for v: int in skin:
		if absf(p[v].z) < 0.8 and p[v].y > kn.y:
			crotch = minf(crotch, p[v].y)
	out["altura da virilha"] = crotch - low
	out["altura do joelho"] = kn.y - low
	out["coxa no alto"] = tape(cut(d, p, Vector3(hip.x, crotch - 1.5, lerpf(hip.z, kn.z, 0.2)), Vector3.UP, 13.0, none), Vector3.UP)
	var waist := INF
	var high := 0.0
	for s in 16:
		var y := lerpf(hip.y + 6.0, sh.y - 20.0, s / 15.0)
		var x := tape(cut(d, p, Vector3(0, y, 0), Vector3.UP, 40.0, arms), Vector3.UP)
		if x < waist:
			waist = x
			high = y - low
	out["cintura fina"] = waist
	out["altura da cintura fina"] = high
	var navel := low + 0.609 * float(out.altura)
	out["cintura (volta)"] = tape(cut(d, p, Vector3(0, navel, 0), Vector3.UP, 40.0, arms), Vector3.UP)
	out["cintura (largura)"] = wide(cut(d, p, Vector3(0, navel, 0), Vector3.UP, 40.0, arms), Vector3.BACK)
	# Bacia, virilha e alto da coxa com a atleta em pé, como a fita mede.
	var still := standing(r, man)
	for v in still.size():
		still[v] *= k
	var ground := INF
	var seat := Vector2(INF, 0.0)
	crotch = INF
	for v: int in skin:
		ground = minf(ground, still[v].y)
	for v: int in skin:
		if absf(p[v].z) < 0.25 and p[v].y > kn.y + 18.0 and arms[v] == 0:
			crotch = minf(crotch, still[v].y)
	out["altura da virilha"] = crotch - ground
	var thigh_top := INF
	for side: float in [1.0, -1.0]:
		var mid := Vector3.ZERO
		var many := 0
		for v: int in skin:
			if absf(still[v].y - crotch + 1.0) < 1.2 and still[v].z * side > 0.0 and arms[v] == 0:
				mid += still[v]
				many += 1
		var ring := PackedVector3Array()
		for q in cut(d, still, Vector3(mid.x / many, crotch - 1.0, mid.z / many), Vector3.UP, 15.0, arms):
			if q.z * side > -0.3:
				ring.append(q)
		thigh_top = minf(thigh_top, tape(ring, Vector3.UP))
		out["coxa no alto (fundo)"] = wide(ring, Vector3.RIGHT)
	out["coxa no alto"] = thigh_top
	for v: int in skin:
		if arms[v] == 0 and still[v].y > crotch - 6.0 and still[v].y < crotch + 14.0 and still[v].x < seat.x:
			seat = Vector2(still[v].x, still[v].y - ground)
	out["altura do gluteo"] = seat.y
	out["junta do quadril"] = hip.z
	var round_ := 0.0
	var broad := 0.0
	for s in 10:
		var pts := cut(d, still, Vector3(0, crotch + 1.0 + 1.3 * s, 0), Vector3.UP, 40.0, arms)
		round_ = maxf(round_, tape(pts, Vector3.UP))
		broad = maxf(broad, wide(pts, Vector3.BACK))
	out["quadril (volta)"] = round_
	out["quadril (largura)"] = broad
	var bust := cut(d, p, Vector3(0, low + 0.725 * float(out.altura), 0), Vector3.UP, 40.0, arms)
	out["peito (volta)"] = tape(bust, Vector3.UP)
	out["peito (fundo)"] = wide(bust, Vector3.RIGHT)
	var up := (head - neck).normalized()
	out["pescoco (volta)"] = INF
	for s in 5:
		out["pescoco (volta)"] = minf(out["pescoco (volta)"], tape(cut(d, p, neck.lerp(head, 0.15 + 0.12 * s), up, 14.0, none), up))
	out["altura do ombro"] = sh.y - low
	var pit := INF
	for v: int in skin:
		if arms[v] == 1 and hand[v] == 0 and (p[v] - sh).dot((el - sh).normalized()) > 1.0 and (p[v] - sh).dot((el - sh).normalized()) < 9.0 and p[v].z > 0.0:
			pit = minf(pit, p[v].y + (p[v] - sh).dot((el - sh).normalized()) * 0.6)
	out["altura da axila"] = pit - low
	var arm := (el - sh).normalized()
	var far := 0.0
	for v: int in skin:
		var q := p[v] - sh
		var t := q.dot(arm)
		if p[v].z > 0.0 and t > 0.0 and t < 14.0:
			far = maxf(far, q.dot(Vector3.BACK.slide(arm).normalized()))
	out["ombro a ombro"] = 2.0 * (sh.z + far)
	# Mão: do punho à ponta do dedo médio, e a palma do indicador ao mínimo.
	var tip: Vector3 = at.call("l-finger-3-1")
	var along := (tip - wr).normalized()
	var reach := 0.0
	var across := ((at.call("l-finger-2-1") as Vector3) - (at.call("l-finger-5-1") as Vector3)).slide(along).normalized()
	var palm := PackedVector3Array()
	var shoe := PackedVector3Array()
	for v: int in skin:
		if hand[v] == 1 and p[v].z > 0.0:
			var t := (p[v] - wr).dot(along)
			reach = maxf(reach, t)
			if absf(t - (tip - wr).length()) < 1.2 and thumb[v] == 0:
				palm.append(p[v])
		if foot[v] == 1 and p[v].z > 0.0:
			shoe.append(p[v])
	out["mao (comprimento)"] = reach
	out["mao (largura)"] = wide(palm, across)
	var toe: Vector3 = (at.call("l-foot-1") if d.joint_id.has("l-foot-1") else an + Vector3.RIGHT * 10.0) as Vector3
	var ahead := Vector3(toe.x - an.x, 0.0, toe.z - an.z).normalized()
	out["pe (comprimento)"] = wide(shoe, ahead)
	out["pe (largura)"] = wide(shoe, Vector3.UP.cross(ahead))
	# Crânio acima das orelhas, e do queixo ao alto da cabeça.
	var eye: Vector3 = at.call("l-eye")
	var skull := 0.0
	for s in 8:
		skull = maxf(skull, wide(cut(d, p, Vector3(eye.x - 8.0, eye.y + 2.2 + 0.6 * s, 0), Vector3.UP, 20.0, none), Vector3.BACK))
	out["cabeca (largura)"] = skull
	var deep := 0.0
	for s in 8:
		deep = maxf(deep, wide(cut(d, p, Vector3(eye.x - 8.0, eye.y + 0.6 * s, 0), Vector3.UP, 20.0, none), Vector3.RIGHT))
	out["cabeca (fundo)"] = deep
	if show_head:
		for s in 16:
			var y := eye.y - 6.0 + 1.2 * s
			print("   olho %+.1f  largura %.1f" % [y - eye.y, wide(cut(d, p, Vector3(eye.x - 8.0, y, 0), Vector3.UP, 20.0, none), Vector3.BACK)])
	return out


func _initialize() -> void:
	var show := "--ver" in OS.get_cmdline_user_args()
	show_head = "--cranio" in OS.get_cmdline_user_args()
	var groups := []
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "11"))
	var rings := int(_arg("ring", "0"))
	if rings > 0:
		var list := []
		for i in rings:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([int(_arg("semente", "1")), i, "ring_girl"])
			list.append(Rig2D.ring_girl(rng))
		groups.append(["ring", list])
	else:
		for div in _arg("divs", "F52,F57,F61,F66").split(","):
			var list := []
			for n in int(_arg("n", "4")):
				var f := FighterGenerator.make(w, div, 74.0, 0, false, ["BRA", "USA", "RUS", "NGA", "CHN"][n % 5])
				list.append(Rig2D.from_fighter(w, f, 1.0))
			groups.append([div, list])
	var all := {}
	var count := 0
	for group: Array in groups:
		var sum := {}
		var aim := {}
		var tall := 0.0
		var mass := 0.0
		for r: Rig2D in group[1]:
			r.height_k = 1.0
			var holder := Node3D.new()
			var got := read(r, Human3D.make(r, holder))
			holder.free()
			var cm := float(r.face.get("stature_cm", 165.0))
			var kg := float(r.face.get("weight_kg", 60.0))
			tall += cm
			mass += kg
			count += 1
			for key: String in got:
				sum[key] = float(sum.get(key, 0.0)) + float(got[key])
				if REAL.has(key):
					aim[key] = float(aim.get(key, 0.0)) + want(key, cm, kg, r.fem)
					all[key] = float(all.get(key, 0.0)) + (float(got[key]) - want(key, cm, kg, r.fem)) / float((REAL if r.fem else REAL_MEN)[key][3])
			if show:
				var line := ""
				for key: String in REAL:
					line += " %s %.1f/%.1f" % [key, got[key], want(key, cm, kg, r.fem)]
				print("%d cm %.0f kg |%s" % [cm, kg, line])
		var n: float = group[1].size()
		print("== %s · %d pessoas · %.0f cm %.1f kg" % [group[0], n, tall / n, mass / n])
		for key: String in sum:
			var tail := ""
			if aim.has(key):
				tail = " real %6.1f  (%+.1f%%)" % [aim[key] / n, 100.0 * (float(sum[key]) / float(aim[key]) - 1.0)]
			print("   %-24s %6.1f%s" % [key, float(sum[key]) / n, tail])
	print("-- desvio médio, em desvios padrão das pessoas de verdade")
	for key: String in all:
		print("   %-24s %+.2f" % [key, float(all[key]) / count])
	quit()
