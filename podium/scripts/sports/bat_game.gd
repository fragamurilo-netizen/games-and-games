class_name BatGame
extends Duel
## Base de beisebol, softbol e críquete: voo da bola com arrasto e efeito, quique e rolagem,
## defensores que correm para onde a bola vai estar, mergulho, erro e arremesso entre eles.
## O filho decide o que cada chegada significa: _edge(), _choose(), _arrived(), _picked().

## Bote rasteiro e pegada alta, com o ponto de contato puxando as mãos (contato em t = 0.35).
const CATCH := [
	[0.0, {"hip": Vector3(0, 0.80, -0.04), "spine": Vector3(24, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.24, 0.96, 0.36), "hr": Vector3(-0.24, 0.96, 0.36), "fl": Vector3(0.26, 0.085, 0.10), "fr": Vector3(-0.26, 0.085, -0.06), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.35, {"hip": Vector3(0, 0.80, 0.0), "spine": Vector3(20, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.14, 1.20, 0.46), "hr": Vector3(-0.04, 1.14, 0.44), "fl": Vector3(0.26, 0.085, 0.16), "fr": Vector3(-0.26, 0.085, -0.10), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.62, {"hip": Vector3(0, 0.84, 0.0), "spine": Vector3(14, -10, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.10, 1.16, 0.34), "hr": Vector3(-0.02, 1.14, 0.32), "fl": Vector3(0.24, 0.085, 0.14), "fr": Vector3(-0.24, 0.085, -0.08), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
const SCOOP := [
	[0.0, {"hip": Vector3(0, 0.66, -0.08), "spine": Vector3(44, 0, 0), "head": Vector3(-24, 0, 0), "hl": Vector3(0.20, 0.52, 0.44), "hr": Vector3(-0.20, 0.56, 0.42), "fl": Vector3(0.32, 0.085, 0.14), "fr": Vector3(-0.32, 0.085, -0.04), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
	[0.35, {"hip": Vector3(0, 0.50, -0.08), "spine": Vector3(58, 0, 0), "head": Vector3(-34, 0, 0), "hl": Vector3(0.08, 0.14, 0.56), "hr": Vector3(-0.08, 0.24, 0.54), "fl": Vector3(0.36, 0.085, 0.16), "fr": Vector3(-0.36, 0.085, -0.04), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
	[0.62, {"hip": Vector3(0, 0.78, 0.0), "spine": Vector3(24, -10, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.12, 1.02, 0.36), "hr": Vector3(-0.04, 1.02, 0.34), "fl": Vector3(0.28, 0.085, 0.16), "fr": Vector3(-0.28, 0.085, -0.06), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
## Agachado atrás do batedor, luva aberta para a bola.
const CROUCH := {"hip": Vector3(0, 0.36, -0.10), "spine": Vector3(26, 0, 0), "head": Vector3(-18, 0, 0), "hl": Vector3(0.10, 0.66, 0.50), "hr": Vector3(-0.26, 0.44, 0.10), "hlf": Vector3(0.1, 1, 0.2), "hln": Vector3(0, 0, 1),
	"fl": Vector3(0.30, 0.10, 0.08), "fr": Vector3(-0.30, 0.10, 0.08), "flp": Vector3(1.0, 0.2, 1), "frp": Vector3(-1.0, 0.2, 1), "flf": Vector3(0.7, 0, 1), "frf": Vector3(-0.7, 0, 1)}
## Escorregada de pé na base.
const SLIDE := {"hip": Vector3(0, 0.17, -0.25), "rot": Vector3(-52, 0, 12), "spine": Vector3(10, 0, 0), "head": Vector3(38, 0, 0), "hl": Vector3(0.52, 0.72, -0.42), "hr": Vector3(-0.46, 0.18, -0.62),
	"fl": Vector3(0.10, 0.20, 0.66), "fr": Vector3(-0.14, 0.16, 0.10), "flp": Vector3(0.2, 1, 0.2), "frp": Vector3(-0.8, 0.5, 0.4), "flf": Vector3(0, 0.8, 0.6), "frf": Vector3(0.6, 0.2, 0.7)}

var ball: MeshInstance3D
var trail: Trail
var fx: GPUParticles3D
var bp := Vector3.ZERO
var ball_kind := "beisebol"
var vthrow := 32.0
var vrun := 7.0
var st := "pronto"
var st_t := 0.0
var bat_side := 0                   # 0 nós rebatemos, 1 eles
var D: Array = []                   # defensores (Mover)
var lt := 0.0                       # tempo desde a rebatida
var path := PackedVector3Array()
var land := 99.0                    # primeiro quique
var edge := 99.0                    # passou do limite do campo
var edge_air := false
var take := {}                      # quem vai pegar: {m, t, p, air, dive}
var holder: Mover = null
var hold_t := 0.0
var thr := {}                       # arremesso no ar: {a, b, t, T, key, m, carry}
var press := -9.0                   # último toque do jogador na defesa
var barred := {}                    # defensor que errou -> até quando não tenta
var pend := {}                      # arremesso saindo da mão
var last_msg := ""
var _new_delivery := false
var _camera_side := 1.0


## A defesa muda de formação com a bola morta. Troca de câmera no
## mesmo quadro da reposição, até quando o lado que rebate não muda.
func _delivery_camera(eye: Vector3, look: Vector3, lens: float) -> void:
	if _new_delivery:
		_camera_side *= -1.0
		var side := (look - eye).cross(Vector3.UP).normalized()
		cam.cut(eye + side * _camera_side * 1.30 + Vector3.UP * 0.60, look, lens + 4.0)
		_new_delivery = false
	elif cam.pos.distance_to(eye) > 3.0:
		cam.cut(eye, look, lens)
	cam.to(eye, look, lens, 6.0)


## A apresentação já mostra cada defensor no posto da partida.
func _show_field() -> void:
	for m: Mover in D:
		m.a.position = m.p
		m.a.rotation.y = m.yaw
	_put_ball(hand(D[0]))
	_new_delivery = live


## O time em campo reage junto: quem lançou primeiro, os outros um a um, cada um do seu jeito.
func _reage_defesa(nota: float, resto := 0.6) -> void:
	if not draw_anim:
		return
	for m: Mover in D:
		var i := int(m.data["i"])
		var a := m.a
		if i == 0:
			Reage.lance(a, nota)
		else:
			after(0.12 * i, func() -> void: Reage.lance(a, nota * resto))


func ours() -> bool:
	return bat_side == 0


func team(side: int) -> Array:
	return home if side == 0 else away


func _ball_setup(kind: String) -> void:
	ball_kind = "criquete" if kind == "cricket" else kind
	ball = Gear.ball(kind, 1.25)
	add_child(ball)
	trail = Trail.new(0.07, Color(1, 1, 1, 0.6), 22)
	add_child(trail)
	fx = Fx.burst(self, "poeira", 26)


func _put_ball(p: Vector3, spin := 0.0) -> void:
	var d := p - bp
	bp = p
	ball.position = p
	if d.length() > 0.001 and spin > 0.0:
		ball.rotate(Vector3.UP.cross(d.normalized()).normalized() if absf(d.normalized().y) < 0.99 else Vector3.RIGHT, d.length() * spin)


func hand(m: Mover, s := 1) -> Vector3:
	return m.a.palm(s) if draw_anim else m.p + Vector3(0, 1.1 + m.y, 0)


func spt(p: Vector3) -> Vector2:
	return cam.unproject_position(p) * Vector2(hud.W, hud.H) / Vector2(cam.get_viewport().get_visible_rect().size)


# ------------------------------------------------------------------ voo

## O que há no caminho entre dois pontos: "" nada, "muro" bate e volta, "fora" passou do limite.
func _edge(_a: Vector3, _b: Vector3) -> String:
	return ""


## Integra a bola rebatida até parar ou sair. A defesa, os limites do campo
## e a câmera leem a mesma trajetória a 60 Hz. Giro para trás em rotações por minuto.
func _launch(p: Vector3, v: Vector3, rpm := 0.0) -> void:
	path = PackedVector3Array([p])
	land = 99.0
	edge = 99.0
	edge_air = false
	var q := p
	var h := 1.0 / 60.0
	var ground := false
	var r := float(Bola.K[ball_kind]["r"])
	var w := v.cross(Vector3.UP).normalized() * (rpm * TAU / 60.0)
	var turf := Piso.de("grama", rain)
	for i in 720:
		var n: Vector3
		if not ground:
			var flight := Bola.passo(ball_kind, q, v, w, Ar.vento(q, t + i * h), h)
			n = flight[0]
			v = flight[1]
			w = flight[2]
			if n.y < r:
				var u := clampf((q.y - r) / maxf(q.y - n.y, 0.00001), 0.0, 1.0)
				if land > 90.0:
					land = (i + u) * h
				var hit := Bola.quica(ball_kind, v, w, Vector3.UP, turf)
				v = hit[0]
				w = hit[1]
				if v.y < 0.50:
					ground = true
					v.y = 0.0
				n = q.lerp(n, u)
				n.y = r
				n += v * ((1.0 - u) * h)
		else:
			var next := Bola.rola(v, turf, h)
			n = q + (next + v) * (0.5 * h)
			v = next
		var e := _edge(q, n) if edge > 90.0 else ""
		if e == "fora":
			edge = (i + 1) * h
			edge_air = land > 90.0
		elif e == "muro":
			var out := Vector3(n.x, 0, n.z).normalized()
			v -= out * v.dot(out) * 1.35
			v *= 0.6
			w *= 0.5
			n = q
		q = n
		path.append(q)
		# Um pouco além da cerca ou da corda, para a câmera acompanhar a saída.
		if (ground and v.length() < 0.2) or (i + 1) * h > edge + 1.15:
			break


func at(t0: float) -> Vector3:
	var f := clampf(t0 * 60.0, 0.0, path.size() - 1.0)
	var i := int(f)
	return path[i].lerp(path[mini(i + 1, path.size() - 1)], f - i)


# ------------------------------------------------------------------ defesa

## Escolhe quem chega primeiro na bola e em que ponto.
func _plan(react := 0.28) -> void:
	take = {}
	var best := 99.0
	var bdive := {}
	var i0 := maxi(int(lt * 60.0), 1)
	for m: Mover in D:
		if float(barred.get(m, -1.0)) > lt:
			continue
		var spd := float(m.data.get("vel", vrun))
		var i := i0
		while i < path.size():
			var tt := i / 60.0
			if tt >= edge:
				break
			var q := path[i]
			var d := m.dist(q)
			var can := maxf(0.0, tt - lt - react) * spd
			var hi := 2.35
			if q.y < hi and d - 0.75 <= can:
				if tt < best:
					best = tt
					take = {"m": m, "t": tt, "p": q, "air": tt < land, "dive": false}
				break
			if q.y < 0.9 and d - 2.3 <= can and (bdive.is_empty() or tt < float(bdive["t"])) and tt > 0.4:
				bdive = {"m": m, "t": tt, "p": q, "air": tt < land, "dive": true}
			i += 2
	# parou sem ninguém perto: o mais próximo vai buscar
	if take.is_empty() and edge > 90.0:
		var q := path[-1]
		var bm: Mover = D[0]
		for m: Mover in D:
			if m.dist(q) < bm.dist(q):
				bm = m
		take = {"m": bm, "t": maxf(path.size() / 60.0, lt + react + bm.dist(q) / vrun), "p": q, "air": false, "dive": false}
	if not bdive.is_empty() and (take.is_empty() or float(bdive["t"]) < float(take["t"]) - 0.7 or (bdive["air"] and not take["air"])):
		take = bdive


## Um quadro da defesa com a bola viva. Devolve verdadeiro quando ninguém mais tem o que fazer.
func _defend(dt: float) -> void:
	lt += dt
	if not ours() and Ctl.hit("a"):
		press = lt
	if holder == null and thr.is_empty():
		_put_ball(at(lt), 9.0)
		trail.push(bp, cam.global_position)
		if absf(lt - land) < dt * 0.6:
			Sfx.play("quique", 0.5, 0.8)
			Fx.at(fx, Vector3(bp.x, 0.03, bp.z))
		if not take.is_empty():
			var m: Mover = take["m"]
			var p: Vector3 = take["p"]
			if lt > 0.22:
				var back := (Vector3(p.x, 0, p.z) - Vector3(path[0].x, 0, path[0].z)).normalized() * 0.42
				m.go(p + back, float(m.data.get("vel", vrun)) + 0.6)
				m.face = bp
			var rem := float(take["t"]) - lt
			if rem < 0.35 and not m.busy():
				if take["dive"]:
					m.act(Plays.DIVE, 0.35 - rem, 1.6, p, 0.35, 1.0)
				else:
					m.act(CATCH if p.y > 0.75 else SCOOP, 0.35 - rem, 0.62, p, 0.35, 1.0)
			if rem <= 0.0:
				_try(m)
		return
	if holder != null:
		hold_t -= dt
		_put_ball(hand(holder))
		if hold_t <= 0.0 and pend.is_empty():
			var c := _choose()
			if not c.is_empty():
				_throw(c)
	if not pend.is_empty():
		pend["w"] = float(pend["w"]) - dt
		if float(pend["w"]) <= 0.0:
			thr = pend
			pend = {}
			thr["a"] = hand(holder)
			holder = null
			trail.clear()
	elif not thr.is_empty():
		thr["t"] = float(thr["t"]) + dt
		var T: float = thr["T"]
		var u := clampf(float(thr["t"]) / T, 0, 1)
		var a: Vector3 = thr["a"]
		var b: Vector3 = thr["b"]
		if thr["carry"]:
			_put_ball(hand(thr["m"]))
		else:
			var hgt := 9.81 * T * T / 8.0 * 0.85
			_put_ball(a.lerp(b, u) + Vector3.UP * hgt * 4.0 * u * (1.0 - u), 9.0)
			trail.push(bp, cam.global_position)
			var cm: Mover = thr["m"]
			if T - float(thr["t"]) < 0.35 and not cm.busy():
				cm.face = a
				cm.act(CATCH, 0.35 - (T - float(thr["t"])), 0.62, b, 0.35)
		if u >= 1.0:
			var key: Variant = thr["key"]
			holder = thr["m"]
			hold_t = 0.42
			if not thr["carry"]:
				Sfx.play("soco", 0.35, 1.7)
			thr = {}
			_arrived(key)


## Chance de a pegada falhar. O toque na hora certa do jogador quase elimina o erro.
func _try(m: Mover) -> void:
	var good := false
	var fail := 0.0
	if ours():
		fail = lerpf(0.10, 0.02, lv()) + (0.55 - 0.3 * lv() if take["dive"] else 0.0)
	else:
		good = absf(press - float(take["t"])) < 0.17 * ease_k()
		fail = (0.12 if good else 0.80) if take["dive"] else (0.0 if good else byd(0.04, 0.08, 0.12))
		if good:
			hud.pop("NO TEMPO!", Hud.TEAL)
	if rng.randf() < fail:
		barred[m] = lt + 0.9
		if take["dive"]:
			m.freeze = true
			_plan(0.2)
			return
		# bateu na luva e caiu
		var v := (bp - m.p).normalized() * 1.0 + Vector3(rng.randf_range(-2.0, 2.0), 2.4, rng.randf_range(-2.0, 2.0))
		var t0 := lt
		_launch(Vector3(bp.x, maxf(bp.y, 0.3), bp.z), v)
		var pad := PackedVector3Array()
		pad.resize(int(t0 * 60.0))
		pad.fill(bp)
		pad.append_array(path)
		path = pad
		land = 0.0
		note("erro de pegada")
		hud.pop("ERRO NA PEGADA", Hud.CORAL)
		_dropped()
		_plan(0.35)
		return
	holder = m
	hold_t = (0.55 if good else 0.78) + (0.75 if take["dive"] else 0.0)
	if ours():
		hold_t = lerpf(0.95, 0.6, lv()) + (0.75 if take["dive"] else 0.0)
	Sfx.play("soco", 0.4, 1.5)
	trail.clear()
	if take["dive"]:
		cheer(0.7)
		hud.pop("MERGULHO!", Hud.GOLD)
	_picked(bool(take["air"]), m)


func _throw(c: Dictionary) -> void:
	var to: Vector3 = c["p"]
	var m: Mover = c["m"]
	var h := holder
	if m == h or h.dist(to) < 3.0:
		thr = {"a": bp, "b": to, "t": 0.0, "T": maxf(0.05, h.dist(to) / 6.0), "key": c["key"], "m": h, "carry": true}
		h.go(to, 6.8)
		holder = null
		return
	var tgt := to + Vector3(0, 1.15, 0)
	h.face = tgt
	h.freeze = true
	h.clip("arremesso_mao", {"from": 0.72, "speed": 1.6, "blend": 0.08}, 0.6)
	pend = {"a": bp, "b": tgt, "t": 0.0, "T": h.dist(to) / vthrow + 0.05, "key": c["key"], "m": m, "carry": false, "w": 0.19}
	m.go(to, 7.0)


## Segundos até a bola poder chegar num ponto, do jeito que o lance está agora.
func eta(p: Vector3) -> float:
	var far := func(d: float) -> float: return d / vthrow + (0.55 if d > 62.0 else 0.0)
	if holder != null:
		return maxf(hold_t, 0.0) + 0.24 + far.call(holder.dist(p))
	if not thr.is_empty() or not pend.is_empty():
		var q: Dictionary = thr if not thr.is_empty() else pend
		var b: Vector3 = q["b"]
		return float(q["T"]) - float(q["t"]) + 0.66 + far.call(Vector2(b.x - p.x, b.z - p.z).length())
	if take.is_empty():
		return 9.0
	var tp: Vector3 = take["p"]
	return maxf(float(take["t"]) - lt, 0.0) + 0.95 + far.call(Vector2(tp.x - p.x, tp.z - p.z).length())


## Próximo arremesso: {p, m, key} ou vazio para segurar a bola.
func _choose() -> Dictionary:
	return {}


func _arrived(_key: Variant) -> void:
	pass


func _picked(_air: bool, _m: Mover) -> void:
	pass


func _dropped() -> void:
	pass


# ------------------------------------------------------------------ taco

## Batedor na pose do golpe no tempo tk; pt é onde a bola encontra o taco (mundo), se houver.
func _bat_pose(a: Athlete, club: Node3D, keys: Array, tk: float, tc: float, hit_y: float, base_y: float, lefty := false) -> void:
	var r := Athlete.sample_keys(keys, tk).duplicate()
	var w := 1.0 - smoothstep(0.0, 0.20, absf(tk - tc))
	var dy := clampf(hit_y - base_y, -0.5, 0.45) * w
	r["hl"] = (r["hl"] as Vector3) + Vector3(0, dy * 0.62, 0)
	r["club"] = (r["club"] as Vector3) + Vector3(0, dy * 0.45, 0)
	r["hip"] = (r["hip"] as Vector3) + Vector3(0, minf(dy, 0.0) * 0.30, 0)
	if tk < 0.05:
		r["club"] = (r["club"] as Vector3) + Vector3(sin(t * 3.1) * 0.10, 0, cos(t * 2.7) * 0.08)
		r["hip"] = (r["hip"] as Vector3) + Vector3(sin(t * 1.6) * 0.012, 0, 0)
	Strokes.fix(a, r)
	if lefty:
		var m := Strokes.mirror(r)
		a.set_rig(m, 0.10)
		Strokes.place(club, {"club": m["club"], "hl": m["hr"]})
		return
	a.set_rig(r, 0.10)
	Strokes.place(club, r)


func _club_down(club: Node3D, p: Vector3, yaw := 0.6) -> void:
	if club.get_parent() != self:
		club.reparent(self)
	club.transform = Transform3D(Basis(Vector3.UP, yaw), p)

