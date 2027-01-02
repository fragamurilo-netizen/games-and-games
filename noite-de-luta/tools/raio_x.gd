extends RefCounted
## Raio X das cenas: acompanha todo mundo que está no quadro, a 60 por segundo, e anota o que um corpo de verdade não faz.
## Corpo atravessando corpo, rosto colado, membro que pula de lugar, gesto mais rápido do que gente, pescoço esticado,
## braço de quem apagou parado no ar, gente feito estátua, rosto tapado e plano curto demais.
##
## Quem chama é `cenas_filme.gd --raio` (sem desenhar nada, com `--headless`). As distâncias saem em centímetros e as
## velocidades em metros por segundo.

const P := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const METER := ArenaBowl.METER
## Cápsulas do corpo: [de, até, raio em alturas de cabeça do atleta, nome].
const PARTS := [[P.HIP, P.NECK, 0.50, "tronco", 0.76], [P.NECK, P.HEAD, 0.20, "pescoço"],
	[P.SH, P.EL, 0.17, "braço"], [P.SH + 1, P.EL + 1, 0.17, "braço"], [P.EL, P.WR, 0.13, "antebraço"], [P.EL + 1, P.WR + 1, 0.13, "antebraço"],
	[P.HP, P.KN, 0.27, "coxa"], [P.HP + 1, P.KN + 1, 0.27, "coxa"], [P.KN, P.AN, 0.16, "canela"], [P.KN + 1, P.AN + 1, 0.16, "canela"]]
const HEAD_R := 0.40
## Quanto pode entrar antes de contar: roupa e carne cedem, rosto não.
const GIVE := {"cabeça": 0.07, "tronco": 0.20, "braço": 0.20, "antebraço": 0.17, "coxa": 0.20, "canela": 0.14, "pescoço": 0.14}
## Limites de velocidade (m/s) de quem comemora ou luta, e de quem trabalha em volta.
const FAST := {"cabeça": 5.5, "quadril": 5.5, "mão": 10.0, "pé": 10.0}
const CALM := {"cabeça": 1.6, "quadril": 1.5, "mão": 3.4, "pé": 4.2}
const NAMES := {P.HEAD: "cabeça", P.HIP: "quadril", P.WR: "mão", P.WR + 1: "mão", P.AN: "pé", P.AN + 1: "pé"}

## Quem seguir de perto, com o trecho: ["técnico", "18.3", "18.5"]. Escreve cabeça, quadril, mãos e pés quadro a quadro.
var watching: PackedStringArray = []
var fights := false
var _was := {}
var _speed := {}
var _cam := Transform3D()
var _fov := 0.0
var _shot_t := 0.0
var _shot := ""
var _events: Array = []
var _open := {}
var _shots: Array = []
var _still := {}
var _peak := {}
var _last := -1.0


static func seconds(x: float) -> String:
	return "%05.2f" % x


func _who(view: FightView3D, fig: Dictionary) -> String:
	if fig == view._figs[0]:
		return "vermelho"
	if fig == view._figs[1]:
		return "azul"
	if fig == view._ref_fig:
		return "árbitro"
	var r: Rig2D = fig.rig
	var st := view.brain
	for i in st.coaches.size():
		if st.coaches[i] == r:
			return "técnico %d" % i
	if r == st.doctor:
		return "médico"
	if r == st.girl:
		return "ring girl"
	if r.duty == "":
		return "gente %d" % absi(int(r.get_instance_id() % 1000))
	# Um de cada função por lado; o número só desempata.
	return "%s %d" % [r.duty, absi(int(r.get_instance_id() % 1000))]


func people(view: FightView3D) -> Array:
	var out: Array = []
	var list: Array = view._figs.duplicate()
	if not view._ref_fig.is_empty():
		list.append(view._ref_fig)
	for r: Variant in view._cast:
		list.append(view._cast[r])
	for fig: Dictionary in list:
		if fig.is_empty() or not (fig.root as Node3D).visible or not fig.get("body") is Human3D:
			continue
		var p := Steady.points(fig)
		if p.size() == P.COUNT:
			out.append([_who(view, fig), fig, p, float((fig.rig as Rig2D).height_k)])
	return out


## Um ponto do corpo dentro do quadro: [aparece, lugar na tela de 0 a 1].
static func seen(view: FightView3D, at: Vector3, margin := 0.0) -> Array:
	var cam := view._cam
	if cam.is_position_behind(at):
		return [false, Vector2(-1, -1)]
	var local := cam.global_transform.affine_inverse() * at
	var tall := tan(deg_to_rad(cam.fov) * 0.5) * -local.z
	var wide := tall * view.size.x / maxf(1.0, view.size.y)
	var q := Vector2(0.5 + 0.5 * local.x / wide, 0.5 - 0.5 * local.y / tall)
	return [q.x > -margin and q.x < 1.0 + margin and q.y > -margin and q.y < 1.0 + margin, q]


func note(kind: String, who: String, t: float, size: float, more := "") -> void:
	var key := kind + "|" + who
	if _open.has(key) and t - float(_open[key].b) < 0.25:
		_open[key].b = t
		if size > float(_open[key].size):
			_open[key].size = size
			_open[key].at = t
			_open[key].more = more
		return
	var e := {"kind": kind, "who": who, "a": t, "b": t, "at": t, "size": size, "more": more, "shot": _shot}
	_open[key] = e
	_events.append(e)


func step(view: FightView3D, t: float, dt: float) -> void:
	if _last >= 0.0 and t <= _last:
		return
	_last = t
	var cam := view._cam.global_transform
	var name := _shot_name(view)
	var cut := _was.is_empty() or cam.origin.distance_to(_cam.origin) > 1.3 or cam.basis.z.angle_to(_cam.basis.z) > 0.10 or absf(view._cam.fov - _fov) > 2.5
	_cam = cam
	_fov = view._cam.fov
	if cut:
		if _shot != "":
			_shots.append([_shot, _shot_t, t])
		_shot_t = t
		_still.clear()
	_shot = name
	var list := people(view)
	var now := {}
	for e: Array in list:
		if watching.size() > 2 and String(e[0]).begins_with(watching[0]) and t >= float(watching[1]) and t <= float(watching[2]):
			var line := "%.3f %s [%s]%s" % [t, e[0], name, " CORTE" if cut else ""]
			for n: Array in [["cab", P.HEAD], ["qua", P.HIP], ["mD", P.WR], ["mE", P.WR + 1], ["pD", P.AN], ["pE", P.AN + 1]]:
				line += "  %s %.2f %.2f %.2f" % [n[0], e[2][n[1]].x, e[2][n[1]].y, e[2][n[1]].z]
			print(line)
		now[e[0]] = e[2]
		_body(view, e, t, dt, cut)
	for i in list.size():
		for j in range(i + 1, list.size()):
			_pair(view, list[i], list[j], t)
	_faces(view, list, t)
	_was = now


func _shot_name(view: FightView3D) -> String:
	var tv: RefCounted = view._tv
	if view.brain.on_tape():
		return "reprise:" + view.brain.replay_shot()
	match String(tv.on):
		"":
			return tv.walk._now if view.brain._walk_on() and tv.walks() else view._scene
		"festa", "festa_final", "equipe":
			return "%s:%s" % [tv.on, tv.finish.shot()]
		"depois":
			return "depois"
		"veredito":
			return "veredito:" + tv.verdict._shot
		"canto":
			return "canto:" + String(tv.corner.get("_shot") if tv.corner.get("_shot") != null else "")
		"abertura":
			return "abertura:" + tv.opening._shot
	return tv.on


func _body(view: FightView3D, e: Array, t: float, dt: float, cut: bool) -> void:
	var who: String = e[0]
	var p: PackedVector3Array = e[2]
	var u: float = e[3]
	var mine := who in ["vermelho", "azul"]
	var visible_now: bool = seen(view, p[P.HEAD], 0.06)[0] or seen(view, p[P.HIP], 0.02)[0]
	if not visible_now:
		_speed.erase(who)
		_still.erase(who)
		return
	# Pescoço: comprimento e dobra.
	var r: Rig2D = (e[1] as Dictionary).rig
	var nape := p[P.HEAD] - p[P.NECK]
	var rest := (r.neck_length + Rig2D.R_HEAD) * u
	var spine := (p[P.NECK] - p[P.HIP]).normalized()
	var bend := rad_to_deg(nape.normalized().angle_to(spine))
	# O desenho do palco encolhe o pescoço de quem está de guarda; esticado é que aparece.
	if nape.length() / rest - 1.0 > 0.12:
		note("pescoço fora do tamanho", who, t, absf(nape.length() / rest - 1.0) * 100.0, "%% · %.2f de %.2f" % [nape.length(), rest])
	if bend > 62.0:
		note("pescoço dobrado", who, t, bend, "graus")
	# Quem está no chão não fica com o braço parado no ar. O corredor e o bastidor ficam abaixo da lona.
	var ground := minf(minf(p[P.AN].y, p[P.AN + 1].y), p[P.HIP].y) - 0.12 * u
	if p[P.HIP].y - ground < 1.0 * u and p[P.NECK].y - ground < 1.5 * u:
		for s in 2:
			if p[P.WR + s].y - ground > 1.35 * u and p[P.WR + s].y > p[P.EL + s].y + 0.15 * u:
				note("braço no ar no chão", who, t, (p[P.WR + s].y - ground) / METER * 100.0, "cm do chão")
	if cut or not _was.has(who):
		_speed[who] = {}
		_still[who] = [t, p]
		return
	var old: PackedVector3Array = _was[who]
	# O árbitro corre para separar e balança os braços no alto: nesses planos ele se mexe como atleta.
	var limits: Dictionary = FAST if mine or who == "árbitro" and _shot in ["luta", "espera", "festa:aberta"] else CALM
	var had: Dictionary = _speed.get(who, {})
	var v := {}
	for n: int in NAMES:
		var part: String = NAMES[n]
		var vel := (p[n] - old[n]) / dt / METER
		v[n] = vel
		var fast := vel.length()
		var key := "%s · %s · %s" % [_shot, who, part]
		_peak[key] = maxf(float(_peak.get(key, 0.0)), fast)
		if had.has(n):
			var snap := (vel - (had[n] as Vector3)).length()
			if snap > (4.2 if part in ["mão", "pé"] else 1.9):
				note("pulo", "%s, %s" % [who, part], t, snap, "m/s de um quadro para o outro")
		if fast > float(limits[part]):
			note("rápido demais", "%s, %s" % [who, part], t, fast, "m/s")
	_speed[who] = v
	# Estátua: nada se mexe um centímetro e meio em segundo e meio.
	if not _still.has(who):
		_still[who] = [t, p]
	var base: PackedVector3Array = _still[who][1]
	var moved := 0.0
	for n: int in NAMES:
		moved = maxf(moved, p[n].distance_to(base[n]))
	if moved > 0.015 * METER:
		_still[who] = [t, p]
	elif t - float(_still[who][0]) > 1.5:
		note("parado feito estátua", who, t, t - float(_still[who][0]), "s")


## O tronco afina antes do pescoço: é por ali que passa o braço de quem abraça.
static func _tip(p: PackedVector3Array, part: Array) -> Vector3:
	return p[part[1]] if part.size() < 5 else p[part[0]].lerp(p[part[1]], float(part[4]))


func _pair(view: FightView3D, a: Array, b: Array, t: float) -> void:
	if fights and a[0] in ["vermelho", "azul"] and b[0] in ["vermelho", "azul"]:
		return
	var p: PackedVector3Array = a[2]
	var q: PackedVector3Array = b[2]
	if p[P.HIP].distance_to(q[P.HIP]) > 9.0:
		return
	var u: float = a[3]
	var w: float = b[3]
	var pair := "%s e %s" % [a[0], b[0]]
	var face := HEAD_R * (u + w) - p[P.HEAD].distance_to(q[P.HEAD])
	if face > 0.07 * u and seen(view, p[P.HEAD])[0]:
		note("rosto dentro de rosto", pair, t, face / METER * 100.0, "cm")
	for both: Array in [[p, u, q, w, a[0], b[0]], [q, w, p, u, b[0], a[0]]]:
		var head: Vector3 = both[0][P.HEAD]
		for part: Array in PARTS:
			var x: Vector3 = Geometry3D.get_closest_point_to_segment(head, both[2][part[0]], _tip(both[2], part))
			var deep: float = HEAD_R * float(both[1]) + float(part[2]) * float(both[3]) - x.distance_to(head)
			if deep > float(GIVE[part[3]]) * u and seen(view, head)[0]:
				note("cabeça dentro do corpo", "%s no %s de %s" % [both[4], part[3], both[5]], t, deep / METER * 100.0, "cm")
	for m: Array in PARTS:
		for n: Array in PARTS:
			var near := Geometry3D.get_closest_points_between_segments(p[m[0]], _tip(p, m), q[n[0]], _tip(q, n))
			var deep := float(m[2]) * u + float(n[2]) * w - near[0].distance_to(near[1])
			if deep > maxf(float(GIVE[m[3]]), float(GIVE[n[3]])) * u and seen(view, near[0])[0]:
				note("corpo dentro de corpo", "%s (%s) e %s (%s)" % [a[0], m[3], b[0], n[3]], t, deep / METER * 100.0, "cm")
	# A mão parada no quadril de outra pessoa, por trás ou pela frente.
	for both: Array in [[p, q, w, a[0], b[0]], [q, p, u, b[0], a[0]]]:
		for s in 2:
			var hand: Vector3 = both[0][P.WR + s] + (both[0][P.WR + s] - both[0][P.EL + s]).normalized() * 0.32 * u
			var hip: Vector3 = both[1][P.HIP]
			var off := hand - hip
			if absf(off.y + 0.25 * u) < 0.45 * u and Vector2(off.x, off.z).length() < 0.80 * u and both[1][P.NECK].y > hip.y + 1.2 * u:
				note("mão no quadril de outra pessoa", "%s em %s" % [both[3], both[4]], t, off.length() / METER * 100.0, "cm")


## Quem está em cena precisa de rosto livre; quem aparece do peito para cima não pode estar sem cabeça.
func _faces(view: FightView3D, list: Array, t: float) -> void:
	var eye := view._cam.global_position
	for e: Array in list:
		var p: PackedVector3Array = e[2]
		var u: float = e[3]
		var head := p[P.HEAD]
		var spot: Array = seen(view, head + Vector3.UP * 0.35 * u, 0.0)
		var chest: Array = seen(view, p[P.NECK] - Vector3.UP * 0.3 * u, 0.0)
		var near := eye.distance_to(head) < 26.0
		if near and chest[0] and not spot[0] and (spot[1] as Vector2).y < 0.0:
			note("sem cabeça no quadro", e[0], t, -(spot[1] as Vector2).y * 100.0, "% acima da tela")
		var star := false
		for fig: Dictionary in view._subjects:
			star = star or fig == e[1]
		if not star or not spot[0]:
			continue
		for other: Array in list:
			if other[0] == e[0]:
				continue
			var q: PackedVector3Array = other[2]
			var far := eye.distance_to(head)
			for part: Array in PARTS + [[P.HEAD, P.HEAD, HEAD_R, "cabeça"]]:
				var near2 := Geometry3D.get_closest_points_between_segments(eye, eye.lerp(head, 1.0 - 0.6 * u / far), q[part[0]], q[part[1]])
				var deep := (float(part[2]) + 0.12) * float(other[3]) - near2[0].distance_to(near2[1])
				if deep > 0.0:
					note("rosto tapado", "%s por %s" % [e[0], other[0]], t, deep / METER * 100.0, "cm")


func report(title: String, most := 60) -> void:
	if _shot != "":
		_shots.append([_shot, _shot_t, _last])
	print("== ", title)
	var cuts := ""
	for s: Array in _shots:
		cuts += "%s %.1f-%.1f (%.1f s) | " % [s[0], s[1], s[2], float(s[2]) - float(s[1])]
	print("PLANOS ", cuts)
	var order := ["cabeça dentro do corpo", "rosto dentro de rosto", "corpo dentro de corpo", "pulo", "rápido demais", "pescoço fora do tamanho", "pescoço dobrado",
		"braço no ar no chão", "mão no quadril de outra pessoa", "rosto tapado", "sem cabeça no quadro", "parado feito estátua"]
	var tally := {}
	for e: Dictionary in _events:
		tally[e.kind] = int(tally.get(e.kind, 0)) + 1
	var line := ""
	for k: String in order:
		if tally.has(k):
			line += "%s %d · " % [k, tally[k]]
	print("TOTAL %d · %s" % [_events.size(), line])
	_events.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var i := order.find(x.kind)
		var j := order.find(y.kind)
		return i < j if i != j else float(x.a) < float(y.a))
	var shown := {}
	for e: Dictionary in _events:
		shown[e.kind] = int(shown.get(e.kind, 0)) + 1
		if shown[e.kind] > most:
			continue
		print("%s a %s  %-28s %-44s %6.1f %s  [%s]" % [seconds(e.a), seconds(e.b), e.kind, e.who, e.size, e.more, e.shot])
	var keys := _peak.keys()
	keys.sort()
	var top := "VELOCIDADE "
	for k: String in keys:
		if k.ends_with("mão") or k.ends_with("cabeça"):
			top += "%s %.1f | " % [k, _peak[k]]
	print(top)
