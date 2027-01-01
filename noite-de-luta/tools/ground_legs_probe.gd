extends SceneTree
## godot --headless --path . --script res://tools/ground_legs_probe.gd [-- --so=mata_leao --detalhe --rapido --parte=0/4 --semente=5]
## As pernas das finalizações no chão, medidas no encaixe e no aperto: o joelho dobra para trás da coxa
## (nunca para a frente, como o do curupira), o pé aponta para a frente da canela e as pernas de um não
## atravessam as do outro.

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
const THIGH := 0.25
const SHIN := 0.16
const CASES: Array = [["mata_leao", true, "costas"], ["neck_crank", true, "costas"], ["twister", true, "costas"], ["", true, "costas"],
	["chave_braco", true, "montada"], ["chave_braco", false, "guarda"], ["triangulo", true, "montada"], ["triangulo", false, "guarda"],
	["guilhotina", true, "guarda"], ["guilhotina", false, "guarda"], ["kimura", true, "lateral"], ["kimura", false, "guarda"],
	["americana", true, "montada"], ["katagatame", true, "lateral"], ["darce", true, "meia"], ["omoplata", false, "guarda"],
	["chave_calcanhar", true, "guarda"], ["chave_calcanhar", false, "guarda"], ["chave_joelho", true, "guarda"], ["chave_joelho", false, "guarda"],
	["botinha", true, "guarda"], ["botinha", false, "guarda"], ["norte_sul", true, "lateral"], ["ezekiel", true, "montada"]]

var _bad := 0


func _initialize() -> void:
	var only := ""
	var part := Vector2i(0, 1)
	var detail := false
	var quick := false
	var seed_v := 5
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			only = a.get_slice("=", 1)
		elif a.begins_with("--parte="):
			part = Vector2i(int(a.get_slice("=", 1).get_slice("/", 0)), int(a.get_slice("/", 1)))
		elif a.begins_with("--semente="):
			seed_v = int(a.get_slice("=", 1))
		quick = quick or a == "--rapido"
		detail = detail or a == "--detalhe"
	var w := GameWorld.new()
	var pairs := [["M57", "M57"], ["M77", "M77"], ["M120", "M120"]]
	for c: Array in CASES:
		if only != "" and c[0] != only or CASES.find(c) % part.y != part.x:
			continue
		var worst := {}
		# Os corpos de cada caso não dependem dos casos de antes: `--so` e `--parte` repetem a lista inteira.
		w.rng.seed = seed_v + 1000 * CASES.find(c)
		for n in pairs.size() * 2:
			if quick and n not in [1, 4]:
				continue
			var pr: Array = pairs[n / 2]
			var a := FighterGenerator.make(w, pr[0], 74.0, 0, false, "BRA")
			var b := FighterGenerator.make(w, pr[1], 74.0, 0, false, "USA")
			await _case(w, a, b, c, n, worst, detail)
		var line := "%-16s %s %-8s" % [c[0] if c[0] != "" else "(controle)", "cima " if c[1] else "baixo", c[2]]
		for k: String in worst:
			line += " %s=%.2f" % [k, worst[k]]
		print(line)
		for k: String in worst:
			if k.ends_with("dobra") and float(worst[k]) < -0.2:
				_fail("%s: joelho ao contrário em %s (%.2f)" % [line.left(32), k.left(2), worst[k]])
		if float(worst.get("vao", -9.0)) < (-0.12 if c[0] in ["", "mata_leao"] else -0.27):
			_fail("%s: pernas atravessando (%.2f)" % [line.left(32), worst.get("vao", -9.0)])
		if float(worst.get("troca", 0.0)) < -0.36:
			_fail("%s: pernas atravessando na troca (%.2f)" % [line.left(32), worst.troca])
	print("Pernas no chão · %d falhas" % _bad)
	quit(int(_bad > 0))


func _fail(text: String) -> void:
	_bad += 1
	push_error(text)


func _beat(type: String, side: int, g: String, top: int, data: Dictionary) -> Dictionary:
	var out := {"r": 1, "t": 1.0, "type": type, "side": side, "pos": "chao", "g": g, "top": top, "cage": false, "dist": 1}
	out.merge(data, true)
	return out


func _case(w: GameWorld, a: Fighter, b: Fighter, c: Array, n: int, worst: Dictionary, detail: bool) -> void:
	var top := n % 2
	var st := FightStage2D.new()
	st.setup(w, a, b)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(640, 440)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view._floor.pinned = 2 if c[0] == "" else -1
	view.size = st.size
	root.add_child(view)
	# Antes do primeiro quadro: senão ele corre com o tempo real da máquina e a medida muda a cada execução.
	st.set_process(false)
	view.set_process(false)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	for k in n / 2:
		st._act_n += 1
	st.add_beat(_beat("queda", top, c[2], top, {"td": "duas_pernas", "ok": true}))
	var landed := -1.0
	var was: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var sent: bool = c[0] == ""
	var clock := 0.0
	var next := 1.2
	while clock < 14.0:
		st._process(1.0 / 60.0)
		view._process(1.0 / 60.0)
		clock += 1.0 / 60.0
		if landed < 0.0:
			if st._act.is_empty() and clock > 0.5:
				landed = clock
			continue
		if not sent and clock - landed > 1.0:
			sent = true
			landed = clock
			st.add_beat(_beat("fin", top if c[1] else 1 - top, c[2], top, {"sub": c[0], "lock": true}))
		if sent:
			for i in 2:
				var now: PackedVector3Array = view._floor.shown[i]
				if was[i].size() == now.size() and not now.is_empty():
					for k in range(KN, AN + 2):
						if detail and now[k].distance_to(was[i][k]) > 0.5 * float(view._floor._build[i].u):
							print("  salta n%d %s t%.2f %s:%s u%.2f limbo %d: %.2f %s>%s" % [n, "T" if i == top else "B", clock - landed, view._floor._key, view._floor._stage, view._floor._u, k, now[k].distance_to(was[i][k]), _loc(view._floor, was[i][k]), _loc(view._floor, now[k])])
						_low(worst, "salto", -now[k].distance_to(was[i][k]) / float(view._floor._build[i].u))
				was[i] = now.duplicate()
		if not sent or clock - landed < next:
			continue
		next += 0.4
		if next > 3.3:
			break
		_measure(view._floor, worst, detail, n)
	view.queue_free()


func _low(worst: Dictionary, k: String, v: float) -> void:
	worst[k] = minf(float(worst.get(k, 9.0)), v)


func _measure(mat: RefCounted, worst: Dictionary, detail: bool, n: int) -> void:
	for i in 2:
		var p: PackedVector3Array = mat.shown[i]
		if p.is_empty():
			continue
		var who := "T" if i == mat._top else "B"
		var u: float = mat._build[i].u
		var pel := Basis((mat._last[i] as RefCounted).pel)
		for s in 2:
			var side := (1 - s) if mat._mirror() < 0.0 else s
			var got := knee(p, s, pel)
			_low(worst, who + str(side) + "dobra", got.x)
			_low(worst, who + str(side) + "pe", got.y)
			if detail:
				print("  n%d %s%d dobra=%.2f lado=%.2f pe=%.2f flex=%.0f quadril=%s joelho=%s torn=%s" % [n, who, side, got.x, got.z, got.y, got.w, _loc(mat, p[HP + s]), _loc(mat, p[KN + s]), _loc(mat, p[AN + s])])
			if i == 0:
				continue
			var q: PackedVector3Array = mat.shown[0]
			for r in 2:
				for mine: int in [HP, KN]:
					for his: int in [HP, KN]:
						var near := Geometry3D.get_closest_points_between_segments(p[mine + s], p[mine + s + 2], q[his + r], q[his + r + 2])
						var need := (THIGH if mine == HP else SHIN) + (THIGH if his == HP else SHIN)
						var gap := near[0].distance_to(near[1]) / u - need
						_low(worst, "vao" if mat._key != "" and mat._stage == "lock" and mat._u >= 1.0 or mat._key == "" and mat._u >= 1.0 else "troca", gap)
						if detail and gap < -0.08:
							print("    " + mat._key + ":" + mat._stage + (" postura %d %.1f" % [mat._pick, mat._u]) + " atravessa %s%d %s com %s%d %s: %.2f" % [who, side, "coxa" if mine == HP else "canela", "B" if who == "T" else "T", (1 - r) if mat._mirror() < 0.0 else r, "coxa" if his == HP else "canela", gap])


func _loc(mat: RefCounted, v: Vector3) -> String:
	var l: Vector3 = Basis(Vector3.UP, mat._yaw).inverse() * (v - mat._at) / ((mat._build[0].u + mat._build[1].u) * 0.5)
	l.z *= mat._mirror()
	return "(%.2f %.2f %.2f)" % [l.x, l.y, l.z]


## x: a canela dobra para trás da coxa (1) ou para a frente (-1). y: o pé aponta para a frente da canela.
## z: quanto a dobra vai para dentro (+) ou para fora (-). w: graus de flexão.
static func knee(p: PackedVector3Array, s: int, pel: Basis) -> Vector4:
	var thigh := p[HP + s].direction_to(p[KN + s])
	var shin := p[KN + s].direction_to(p[AN + s])
	var hinge := pel.z.slide(thigh).normalized()
	var front := hinge.cross(thigh)
	var inward := hinge * (-1.0 if s == 0 else 1.0)
	var flex := rad_to_deg(thigh.angle_to(shin))
	var back := shin.slide(thigh)
	# Coxa quase no eixo dos quadris (perna aberta de todo): a frente dela não tem lado certo.
	var bend := 1.0 if flex < 12.0 or absf(thigh.dot(pel.z)) > 0.85 else -back.normalized().dot(front)
	var swing := 0.0 if flex < 12.0 else back.normalized().dot(inward)
	var face := (-back.normalized() if flex >= 12.0 else front)
	face = (Quaternion(thigh, shin) * face).slide(shin).normalized()
	return Vector4(bend, p[AN + s].direction_to(p[TO + s]).dot(face), swing, flex)
