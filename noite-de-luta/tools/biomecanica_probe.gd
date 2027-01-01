extends SceneTree
## godot --headless --path . --script res://tools/biomecanica_probe.gd -- [--par=boxe:muay_thai] [--semente=11] [--secs=100] [--div=M77] [--div2=M77] [--solto] [--lista=12] [--csv=arq.csv]
## Mede o corpo que vai para a tela contra a mecânica de um corpo de verdade, quadro a quadro, em luta do motor:
##   base       distância entre os tornozelos, em pernas (guarda de MMA: 0,55 a 0,95)
##   peso       quanto o centro de massa sai do meio dos dois apoios, na linha da base e fora dela, em pernas
##   queda      quadros em que o centro de massa está fora do apoio sem que o corpo esteja andando para lá
##   joelho     flexão do joelho mais dobrado e do mais esticado, em graus
##   tronco     inclinação para a frente e para os lados, em graus
##   cotovelo   giro do úmero além do que o ombro deixa (cotovelo que dobra para o lado errado)
##   ombro      braço atrás das costas ou cruzado além do peito
##   pescoço    cabeça virada além do que o pescoço deixa em relação ao peito
##   olhar      ângulo entre a frente do rosto e a cabeça do rival
##   mao        no clinch, distância da mão até a pele do rival (solta no ar ou enterrada nele)
##   solavanco  aceleração da bacia, do peito, das mãos e dos pés apoiados
## Cada medida sai por situação. O teto de cada uma está em `TETO` e só pode descer. `--solto` só mostra.

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const Solid := preload("res://scripts/ui/fight2d/solid_bodies_3d.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const EL := LooseBody.EL
const WR := LooseBody.WR
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
const DT := 1.0 / 60.0

## Situação, medida e estatística -> teto. A porcentagem é de quadros daquela situação.
const TETO := {}

var _data := {}
var _worst: Array = []
## Em que lance o pé apoiado escorrega, e por quantos quadros.
var _slip := {}
var _shut := [false, false]
var _blinks := [0, 0]
var _seen := [0.0, 0.0]
var _csv: FileAccess = null


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	var pair := _arg("par", "boxe:muay_thai").split(":")
	var seed_v := int(_arg("semente", "11"))
	var secs := float(_arg("secs", "100"))
	Steady.on = "--sem" not in OS.get_cmdline_user_args()
	if _arg("csv", "") != "":
		_csv = FileAccess.open(_arg("csv", ""), FileAccess.WRITE)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	await _fight(pair[0], pair[1], seed_v, secs)
	_report()
	if _csv != null:
		_csv.close()
	quit(0)


## A prova que herda desta pode pôr a luta em outro lugar do octógono.
func _place(_e: FightEngine) -> void:
	pass


func _add(ctx: String, what: String, v: float) -> void:
	var key := ctx + "|" + what
	if not _data.has(key):
		_data[key] = []
	(_data[key] as Array).append(v)


func _bad(ctx: String, what: String, weight: float, real: float, i: int, text: String) -> void:
	_worst.append([weight, what, ctx, real, "AB"[i], text])


static func context(st: FightStage2D, view: FightView3D, i: int) -> String:
	if st.in_replay():
		return "reprise"
	var rig: Rig2D = st.rigs[i]
	var act: Dictionary = st._act
	var type := String(act.get("type", "-"))
	if rig.ko or view._loose[i] != null or type in ["kd", "fim"] or st._ended:
		return "nocaute"
	if type == "round" or st._between:
		return "intervalo"
	if view._rising[i] != null or type == "levanta":
		return "levantada"
	if type == "queda":
		return "queda"
	var pos := String(st.st.get("pos", "solto"))
	if pos == "chao":
		return "chao"
	if pos == "clinch" or type in ["clinch", "solta"]:
		return "clinch"
	if type == "golpe":
		return "bate" if int((act.get("b", {}) as Dictionary).get("side", -1)) == i else "recebe"
	return "guarda"


## Massa de cada parte do corpo (de Leva, 1996), em fração do peso, com o ponto em que ela pesa.
static func mass_center(p: PackedVector3Array) -> Vector3:
	var c := (p[HIP] * 0.55 + p[NECK] * 0.45) * 0.435 + p[HEAD] * 0.069
	for s in 2:
		c += p[SH + s].lerp(p[EL + s], 0.577) * 0.027
		c += p[EL + s].lerp(p[WR + s], 0.457) * 0.016 + p[WR + s] * 0.006
		c += p[HP + s].lerp(p[KN + s], 0.410) * 0.142
		c += p[KN + s].lerp(p[AN + s], 0.446) * 0.043
		c += p[AN + s].lerp(p[TO + s], 0.40) * 0.014
	return c


## Giro do úmero em volta dele mesmo, em graus, medido da dobra neutra (antebraço para a frente com o braço solto).
## Positivo: para dentro. Também devolve a direção do braço no peito: frente, cima, para fora.
static func humeral(chest: Basis, sh: Vector3, el: Vector3, wr: Vector3, s: int) -> Vector4:
	var side := 1.0 if s == 0 else -1.0
	var inv := chest.transposed()
	var a := (inv * (el - sh)).normalized()
	var f := (inv * (wr - el)).normalized()
	var out := Vector3(a.x, a.y, a.z * side)
	var flex := rad_to_deg(a.angle_to(f))
	if flex < 20.0:
		return Vector4(out.x, out.y, out.z, 0.0)
	var axis := Vector3.DOWN.cross(a)
	var neutral := Vector3.RIGHT
	if axis.length() > 0.001:
		neutral = Vector3.RIGHT.rotated(axis.normalized(), Vector3.DOWN.angle_to(a))
	var turn := rad_to_deg(neutral.slide(a).normalized().signed_angle_to(f.slide(a).normalized(), a))
	return Vector4(out.x, out.y, out.z, turn * side)


static func seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Distância da palma à pele do rival, em U, com as mesmas cápsulas que separam os dois corpos (`solid_bodies_3d.gd`).
static func skin(p: PackedVector3Array, s: int, q: PackedVector3Array, u: float, uq: float, girth: Array[Vector2]) -> float:
	var tip := p[WR + s] + p[EL + s].direction_to(p[WR + s]) * 0.26 * u
	var line := q[HIP].direction_to(q[NECK])
	var foe := Solid._full(q, uq, q[SH].direction_to(q[SH + 1]).cross(line) * -1.0, [line, line])
	var least := INF
	for n in Solid.PARTS:
		var c := Solid.CAPS[n]
		var near := Geometry3D.get_closest_points_between_segments(p[WR + s], tip, foe[c.x], foe[c.y])
		least = minf(least, near[0].distance_to(near[1]) - lerpf(girth[n].x, girth[n].y, Solid._along(near[1], foe[c.x], foe[c.y])) * uq - 0.19 * u)
	return least / u


func _fight(ba: String, bb: String, seed_v: int, secs: float) -> void:
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var fa := FighterGenerator.make(w, _arg("div", "M77"), 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, _arg("div2", _arg("div", "M77")), 74.0, 0, false, "USA")
	fa.base = ba
	fb.base = bb
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": true, "adjustments": true})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(480, 320)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(480, 320)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var real := 0.0
	var bi := 0
	var hist: Array = [[], []]
	var was := ["", ""]
	while not e.is_over() and real < secs:
		e.begin_round()
		var clock := 0.0
		var tail := 0.0
		while real < secs:
			if not st.holding():
				clock += DT
			while e.round_live and e.t <= clock:
				_place(e)
				e.step_round()
			while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(e.beats[bi])
				bi += 1
			st._process(DT)
			view._process(DT)
			real += DT
			var ps: Array = [Steady.points(view._figs[0]), Steady.points(view._figs[1])]
			for i in 2:
				var fig: Dictionary = view._figs[i]
				var p: PackedVector3Array = ps[i]
				var q: PackedVector3Array = ps[1 - i]
				var ctx := context(st, view, i)
				if p.size() < 17 or q.size() < 17 or bool(fig.walking) or ctx in ["intervalo", "reprise"] or float(view._shot_age) <= DT * 1.5:
					hist[i] = []
					was[i] = ctx
					continue
				_measure(st, view, i, ctx, p, q, hist[i], real)
				(hist[i] as Array).append(p)
				if (hist[i] as Array).size() > 3:
					(hist[i] as Array).pop_front()
				was[i] = ctx
			if not e.round_live and bi >= e.beats.size() and (clock >= FightEngine.ROUND_S or e.finished):
				tail += DT
				if st.idle() or tail > 40.0:
					break
		if not e.finished and e.round_no < e.rounds:
			e.between_rounds()
			while bi < e.beats.size():
				st.add_beat(e.beats[bi])
				bi += 1
			if not e.finished:
				for i in 2:
					e.apply_corner(i)
	view.queue_free()
	st.queue_free()
	await process_frame


func _measure(st: FightStage2D, view: FightView3D, i: int, ctx: String, p: PackedVector3Array, q: PackedVector3Array, hist: Array, real: float) -> void:
	var fig: Dictionary = view._figs[i]
	var rig: Rig2D = st.rigs[i]
	var body: Human3D = fig.body
	var u := float(fig.joints.U)
	var at: Transform3D = (fig.root as Node3D).transform
	var chest := (at.basis * (body._world[Body3D.B_CHEST] as Transform3D).basis).orthonormalized()
	var pel := (at.basis * (body._world[Body3D.B_PELVIS] as Transform3D).basis).orthonormalized()
	var legs := (rig.thigh_length + rig.shin_length) * u
	var act := String(st._act.get("type", "-")) + "/" + String((st._act.get("b", {}) as Dictionary).get("k", ""))
	var up := p[HIP].y > 2.2 * u and (p[NECK] - p[HIP]).normalized().y > 0.5
	if up and ctx in ["guarda", "bate", "recebe", "clinch"]:
		var a0 := p[AN] * Vector3(1, 0, 1)
		var a1 := p[AN + 1] * Vector3(1, 0, 1)
		var base := a0.distance_to(a1) / legs
		_add(ctx, "base", base)
		_add(ctx, "quadril", p[HP].lerp(p[HP + 1], 0.5).y / legs)
		var com := mass_center(p)
		var ground := com * Vector3(1, 0, 1)
		# Apoio: do calcanhar à ponta de cada pé que está na lona.
		var down := [p[AN].y < 0.62 * u and p[TO].y < 0.14 * u, p[AN + 1].y < 0.62 * u and p[TO + 1].y < 0.14 * u]
		if down[0] and down[1]:
			var m0 := p[AN].lerp(p[TO], 0.5) * Vector3(1, 0, 1)
			var m1 := p[AN + 1].lerp(p[TO + 1], 0.5) * Vector3(1, 0, 1)
			var line := (m1 - m0)
			var len := maxf(0.05 * u, line.length())
			var k := (ground - m0).dot(line / len) / len
			_add(ctx, "peso", absf(k - 0.5) * 2.0)
			var off := (ground - (m0 + line * clampf(k, 0.0, 1.0))).length() / legs
			_add(ctx, "fora", off)
			var tipping := maxf(0.0, maxf(-k, k - 1.0)) * len / legs
			_add(ctx, "tomba", 100.0 if tipping > 0.06 or off > 0.22 else 0.0)
			if ctx == "guarda" and (tipping > 0.12 or off > 0.30):
				_bad(ctx, "tomba", maxf(tipping, off), real, i, "peso %.2f da base %.2f, fora %.2f (%s)" % [k, base, off, act])
		else:
			_add(ctx, "um_pe", 1.0)
		var flex := [0.0, 0.0]
		for s in 2:
			flex[s] = rad_to_deg((p[KN + s] - p[HP + s]).angle_to(p[AN + s] - p[KN + s]))
		_add(ctx, "joelho_max", maxf(flex[0], flex[1]))
		_add(ctx, "joelho_min", minf(flex[0], flex[1]))
		if ctx == "guarda" and maxf(flex[0], flex[1]) > 95.0:
			_bad(ctx, "joelho", maxf(flex[0], flex[1]) / 95.0, real, i, "joelhos %.0f e %.0f graus (%s)" % [flex[0], flex[1], act])
		var spine := (p[NECK] - p[HIP]).normalized()
		var fwd := (q[HIP] - p[HIP]) * Vector3(1, 0, 1)
		fwd = fwd.normalized() if fwd.length() > 0.1 else pel.x
		_add(ctx, "tronco", rad_to_deg(atan2(spine.dot(fwd), spine.y)))
		_add(ctx, "tombo_lado", absf(rad_to_deg(atan2(spine.dot(fwd.cross(Vector3.UP)), spine.y))))
		var heels := 0.0
		for s in 2:
			if p[TO + s].y < 0.10 * u and p[AN + s].y > 0.75 * u:
				heels += 1.0
		_add(ctx, "ponta_do_pe", 100.0 * heels / 2.0)
	# Olhar
	var face: Vector3 = (at.basis * (body._world[Body3D.B_HEAD] as Transform3D).basis).orthonormalized().x
	var to_foe := p[HEAD].direction_to(q[HEAD])
	if ctx in ["guarda", "bate", "recebe"]:
		_add(ctx, "olhar", rad_to_deg(face.angle_to(to_foe)))
		var eye: Vector3 = (at.basis * body.skel.get_bone_global_pose(Human3D.B_EYE).basis).orthonormalized().x
		_add(ctx, "mira", rad_to_deg(eye.angle_to(to_foe)))
	# Piscada: pálpebra que fecha quase toda e abre de novo.
	var lid: Vector2 = body.surface.get_shader_parameter("lids")
	var shut := minf(lid.x, lid.y) > 0.72
	if shut and not _shut[i]:
		_blinks[i] = int(_blinks[i]) + 1
	_shut[i] = shut
	_seen[i] = float(_seen[i]) + DT
	var neck_turn := rad_to_deg(absf(chest.x.slide(chest.y).normalized().signed_angle_to(face.slide(chest.y).normalized(), chest.y)))
	_add(ctx, "pescoco", neck_turn)
	if neck_turn > 88.0:
		_bad(ctx, "pescoço", neck_turn / 88.0, real, i, "cabeça a %.0f graus do peito (%s)" % [neck_turn, act])
	# Braços
	for s in 2:
		var h := humeral(chest, p[SH + s], p[EL + s], p[WR + s], s)
		var over := maxf(0.0, maxf(h.w - 100.0, -h.w - 100.0))
		_add(ctx, "cotovelo", 100.0 if over > 0.0 else 0.0)
		if over > 0.0:
			_bad(ctx, "cotovelo", 1.0 + over / 50.0, real, i, "braço %d: úmero girado %.0f graus, braço em %.2f %.2f %.2f (%s p%.2f)" % [s, h.w, h.x, h.y, h.z, act, float(st._act.get("p", 0.0))])
		var odd := h.x < -0.86 or (h.x < -0.45 and h.y > 0.25) or h.z < -0.80
		_add(ctx, "ombro", 100.0 if odd else 0.0)
		if odd:
			_bad(ctx, "ombro", 1.0 + absf(h.x), real, i, "braço %d para trás/cruzado: %.2f %.2f %.2f (%s p%.2f)" % [s, h.x, h.y, h.z, act, float(st._act.get("p", 0.0))])
		if ctx in ["clinch", "chao"]:
			var hand := p[WR + s] + p[EL + s].direction_to(p[WR + s]) * 0.34 * u
			var d := skin(p, s, q, u, float((st.rigs[1 - i] as Rig2D).joints(0.0, 0.0, 1.0).U), view._floor._solid.girth[1 - i]) * 21.5
			_add(ctx, "mao", d)
			_add(ctx, "mao_solta", 100.0 if d > 12.0 and hand.y > 0.5 * u else 0.0)
			_add(ctx, "mao_enterrada", 100.0 if d < -6.0 else 0.0)
	# Solavanco
	if hist.size() >= 2:
		var b: PackedVector3Array = hist[hist.size() - 1]
		var a: PackedVector3Array = hist[hist.size() - 2]
		for n: Array in [["ac_bacia", HIP], ["ac_peito", NECK], ["ac_cabeca", HEAD]]:
			var acc := (p[int(n[1])] - 2.0 * b[int(n[1])] + a[int(n[1])]).length() / (DT * DT) * 0.215 / 9.81
			_add(ctx, String(n[0]), acc)
			if String(n[0]) != "ac_cabeca" and acc > 14.0:
				_bad(ctx, "solavanco", acc / 14.0, real, i, "%s %.0f g (%s p%.2f)" % [n[0], acc, act, float(st._act.get("p", 0.0))])
		for s in 2:
			if p[TO + s].y < 0.06 * u and b[TO + s].y < 0.06 * u and up:
				var v := ((p[TO + s] - b[TO + s]) * Vector3(1, 0, 1)).length() * 0.215 / DT
				_add(ctx, "desliza", v)
				_add(ctx, "desliza_q", 100.0 if v > 0.25 else 0.0)
				if v > 0.25:
					_slip["%s %s %s" % [ctx, act, "AB"[i]]] = float(_slip.get("%s %s %s" % [ctx, act, "AB"[i]], 0.0)) + 1.0
	if _csv != null:
		var line := "%.3f,%d,%s" % [real, i, ctx]
		for n in 17:
			line += ",%.3f,%.3f,%.3f" % [p[n].x, p[n].y, p[n].z]
		_csv.store_line(line)


func _report() -> void:
	var ctxs := ["guarda", "bate", "recebe", "clinch", "queda", "chao", "levantada", "nocaute"]
	var whats := ["base", "quadril", "peso", "fora", "tomba", "joelho_max", "joelho_min", "tronco", "tombo_lado", "ponta_do_pe", "olhar", "mira", "pescoco", "cotovelo", "ombro", "mao", "mao_solta", "mao_enterrada", "ac_bacia", "ac_peito", "ac_cabeca", "desliza", "desliza_q"]
	print("BIOMECÂNICA (p10 / mediana / p90 / pior; medidas em %% de quadros: média)")
	print("  piscadas por minuto %.0f e %.0f" % [60.0 * int(_blinks[0]) / maxf(1.0, _seen[0]), 60.0 * int(_blinks[1]) / maxf(1.0, _seen[1])])
	for what: String in whats:
		var line := "  %-13s" % what
		for c: String in ctxs:
			var v: Array = _data.get(c + "|" + what, [])
			if v.is_empty():
				continue
			if what in ["tomba", "cotovelo", "ombro", "mao_solta", "mao_enterrada", "ponta_do_pe", "desliza_q"]:
				var sum := 0.0
				for x: float in v:
					sum += x
				line += "  %s %.1f%%" % [c, sum / v.size()]
			else:
				var o := v.duplicate()
				o.sort()
				var n := o.size()
				line += "  %s %.2f/%.2f/%.2f/%.2f" % [c, o[int(n * 0.1)], o[n >> 1], o[mini(n - 1, int(n * 0.9))], o[n - 1]]
		print(line)
	_worst.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var acts := _slip.keys()
	acts.sort_custom(func(a: String, b: String) -> bool: return float(_slip[a]) > float(_slip[b]))
	print("ESCORREGA (quadros) ", "  ".join(acts.slice(0, 14).map(func(k: String) -> String: return "%s %d" % [k, _slip[k]])))
	var most := int(_arg("lista", "12"))
	var shown := {}
	print("PIORES")
	for ev: Array in _worst:
		# Um por segundo e por tipo.
		var key := "%s%s%d" % [ev[1], ev[4], int(ev[3])]
		if shown.has(key):
			continue
		shown[key] = true
		print("  %5.2f %-9s %-9s %7.2f %s  %s" % [ev[0], ev[1], ev[2], ev[3], ev[4], ev[5]])
		if shown.size() >= most:
			break
