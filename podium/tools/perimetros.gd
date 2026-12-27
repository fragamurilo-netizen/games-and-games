extends Node
## Perímetros da pele em repouso, em centímetros, na média do elenco de cada prova. Mede a malha que o jogo
## desenha, não a ficha. bash tools/run.sh perimetros [--provas=100m_f,solo] [--n=8]
## Para refazer os fatores depois de mudar um alvo: bash tools/perimetros.sh
const Silhouette := preload("res://scripts/core/silhouette.gd")
const COLS := ["alt", "peito", "cintura", "quadril", "gluteo", "coxa", "perna", "braco"]


## Contorno convexo da fatia em `y`: é o que uma fita métrica mede.
static func girth(V: PackedVector3Array, ids: PackedInt32Array, y: float, band: float, keep: Callable) -> float:
	var pts := PackedVector2Array()
	for i in ids:
		var v := V[i]
		if absf(v.y - y) < band and keep.call(i, v):
			pts.append(Vector2(v.x, v.z))
	if pts.size() < 6:
		return 0.0
	var hull := Geometry2D.convex_hull(pts)
	var s := 0.0
	for i in hull.size() - 1:
		s += hull[i].distance_to(hull[i + 1])
	return s * 100.0


static func measure(spec: Dictionary) -> Dictionary:
	var sh := AthleteBody._shape(spec)
	return tape(sh[0], sh[1], float(spec.altura))


static func tape(V: PackedVector3Array, J: Dictionary, H: float) -> Dictionary:
	var arm: PackedFloat32Array = AthleteBody._topo["arm"]
	var ids: PackedInt32Array = MhBase._parts["pele"]["v"]
	var hip: Vector3 = J["l-upper-leg"]
	var knee: Vector3 = J["l-knee"]
	var ankle: Vector3 = J["l-ankle"]
	var sh_y: float = (J["l-shoulder"] as Vector3).y
	var el: Vector3 = J["l-elbow"]
	var trunk := func(i: int, _v: Vector3) -> bool: return arm[i] < 0.35
	var left := func(i: int, v: Vector3) -> bool: return arm[i] < 0.35 and v.x > 0.002
	var limb := func(i: int, v: Vector3) -> bool: return arm[i] > 0.6 and v.x > 0.0
	var b := 0.009 * H
	var waist := INF
	var hips := 0.0
	for k in 9:
		waist = minf(waist, girth(V, ids, lerpf(hip.y + 0.045 * H, hip.y + 0.135 * H, k / 8.0), b, trunk))
		hips = maxf(hips, girth(V, ids, lerpf(hip.y - 0.045 * H, hip.y + 0.03 * H, k / 8.0), b, trunk))
	var calf := 0.0
	var arm_g := 0.0
	for k in 7:
		calf = maxf(calf, girth(V, ids, lerpf(knee.y, ankle.y, 0.18 + 0.04 * k), b, left))
		arm_g = maxf(arm_g, girth(V, ids, lerpf(sh_y, el.y, 0.42 + 0.05 * k), b, limb))
	# saliência do glúteo atrás do plano da lombar, no meio de cada lado
	var back := 0.0
	var lumbar := 0.0
	for i in ids:
		var v := V[i]
		if arm[i] > 0.35 or absf(v.x) > 0.075 * H or absf(v.x) < 0.02 * H:
			continue
		if absf(v.y - hip.y) < 0.05 * H:
			back = minf(back, v.z)
		if absf(v.y - (hip.y + 0.115 * H)) < 0.012 * H:
			lumbar = minf(lumbar, v.z)
	return {"alt": H * 100.0, "peito": girth(V, ids, sh_y - 0.065 * H, b, trunk), "cintura": waist, "quadril": hips, "gluteo": (lumbar - back) * 100.0,
		"coxa": girth(V, ids, lerpf(hip.y, knee.y, 0.30), b, left), "perna": calf, "braco": arm_g}


## Um evento da modalidade para sortear o elenco. Sem prova daquele sexo, usa a do outro com o sexo trocado.
static func event_for(key: String, sex: String) -> Dictionary:
	var other := {}
	for ev: Dictionary in DB.sports:
		if Person.Physique.discipline(ev.forte, ev.id) != key:
			continue
		if str(ev.sexo) == sex:
			return ev
		other = ev.duplicate()
		other["sexo"] = sex
	return other


## Mede o elenco sem ajuste e corrige os fatores até a média bater com o alvo. Grava /tmp/fit_<parte>.txt.
func calibrate(part: int, parts: int, n: int) -> void:
	var out := FileAccess.open("/tmp/fit_%d.txt" % part, FileAccess.WRITE)
	var keys: Array = Silhouette.GIRTHS.keys()
	var arm: PackedFloat32Array = AthleteBody._topo["arm"]
	for gi in range(part, keys.size(), parts):
		var group: String = keys[gi]
		var key := group.left(-2)
		var sex := group.right(1)
		var ev := event_for(key, sex)
		if ev.is_empty():
			print("sem prova ", group)
			continue
		var base := []
		var tall := 0.0
		for sd in n:
			var p := Roster.person(ev, ["BRA", "USA", "JPN", "GER", "AUS", "FRA", "KEN", "ITA"][sd % 8], 300 + sd)
			var spec: Dictionary = p.spec.duplicate(true)
			spec.porte.erase("silhueta")
			var sh := AthleteBody._shape(spec)
			base.append([sh[0], sh[1], float(spec.altura)])
			tall += float(spec.altura) / n
		var ref: Vector4 = Person.Physique.HEIGHTS[key]
		var size := tall * 100.0 / (ref.y if sex == "f" else ref.x)
		var k := {"peito": 1.0, "cintura": 1.0, "quadril": 1.0, "gluteo": 0.0, "coxa": 1.0, "perna": 1.0, "braco": 1.0}
		var goal: Array = Silhouette.GIRTHS[group]
		var names := ["peito", "cintura", "quadril", "gluteo", "coxa", "perna", "braco"]
		var worst := 0.0
		for pass_i in 5:
			var mean := {}
			for b: Array in base:
				var P: PackedVector3Array = b[0].duplicate()
				var J: Dictionary = b[1].duplicate()
				MhBase._silhouette(P, J, arm, k, b[2])
				var m := tape(P, J, b[2])
				for c: String in names:
					mean[c] = float(mean.get(c, 0.0)) + float(m[c]) / n
			worst = 0.0
			for i in 7:
				var c: String = names[i]
				var want := float(goal[i]) * size
				if c == "gluteo":
					worst = maxf(worst, absf(want - mean[c]) * 0.5)
					if pass_i < 4:
						k[c] = clampf(k[c] + 0.85 * (want - mean[c]) * 0.01 / tall, -0.012, 0.036)
				else:
					worst = maxf(worst, absf(want - mean[c]))
					if pass_i < 4:
						k[c] = clampf(k[c] * want / mean[c], 0.76, 1.28)
		out.store_line('\t"%s": [%s],' % [group, ", ".join(names.map(func(c: String) -> String: return "%.4f" % k[c]))])
		print("%-16s erro %.1f cm" % [group, worst])
	out.close()


func _ready() -> void:
	AthleteBody.warm_up()
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--calibra="):
			var v := q.substr(10).split_floats("/")
			calibrate(int(v[0]), int(v[1]), 8)
			get_tree().quit()
			return
	var ids := PackedStringArray(["100m", "100m_f", "800m_m", "800m", "maratona", "maratona_f", "altura_m", "altura", "peso_arr", "peso_arr_f", "50livre", "50livre_f",
		"solo_m", "solo", "fita", "keirin_m", "keirin", "estrada", "estrada_f", "basq_m", "basq_f", "volei_m", "volei_f", "praia_f", "fut_m", "fut_f", "rug_m", "rug_f",
		"tenis_m", "tenis_f", "remo", "remo_f", "peso_m", "peso_f", "esc_guia_m", "esc_guia_f", "skate_rua_m", "skate_rua_f", "bmx_race_m", "bmx_race_f"])
	var n := 6
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--provas="):
			ids = q.substr(9).split(",", false)
		if q.begins_with("--n="):
			n = int(q.substr(4))
	print("%-12s " % "prova", "  ".join(COLS.map(func(c: String) -> String: return "%7s" % c)), "    imc")
	for id in ids:
		var ev := Roster.event(id)
		var sum := {}
		for c: String in COLS:
			sum[c] = 0.0
		var imc := 0.0
		for sd in n:
			var p := Roster.person(ev, ["BRA", "USA", "JPN", "GER", "AUS", "FRA"][sd % 6], sd)
			var m := measure(p.spec)
			for c: String in COLS:
				sum[c] += float(m[c]) / n
			imc += Person.Physique.weight_kg(p.spec, p.sexo == "f") / pow(float(p.spec.altura), 2.0) / n
		print("%-12s " % id, "  ".join(COLS.map(func(c: String) -> String: return "%7.1f" % sum[c])), "  %5.1f" % imc)
	get_tree().quit()
