extends Sport
## Escalada: dificuldade (guiada, uma tentativa, quanto mais alto melhor) e boulder (três blocos curtos).
## A cada lance: apontar para a próxima agarra, carregar o alcance e soltar na marca.

var kind := "guiada"
var C: Climber
var holds: Array = []              # {p, n, tipo, dir}
var k_hand := 0                    # última agarra dominada
var hand := "hr"
var st := "espera"                 # espera, parede, lance, queda, nota
var st_t := 0.0
var charge := -1.0
var fuel := 1.0
var clock := 100.0
var need := 0.5
var prob := 0
var tries := 1
var zone := 3
var sc := 0.0
var got := {}                      # boulder: problema -> pontos
var best_h := 0
var rivals: Array = []
var ropes: MeshInstance3D
var clips: Array = []
var clipped := 0
var clip_t := -1.0
var rest := 0.0
var vy := 0.0
var fall_p := Vector3.ZERO
var bad := 0
var stars: Array = []
var prof: PackedVector2Array       # perfil da parede: (z, y)
var root: Node3D                   # agarras do problema atual
var cz := 0.0


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	hype_base = 0.3
	intro_len = 6.0
	for i in ath.size():
		ath[i].visible = i == me
	if kind == "guiada":
		prof = PackedVector2Array([Vector2(0, 0), Vector2(0.35, 3.2), Vector2(3.6, 9.0), Vector2(4.3, 12.4), Vector2(4.7, 15.4)])
	else:
		prof = PackedVector2Array([Vector2(0, 0), Vector2(0.4, 1.2), Vector2(1.6, 3.2), Vector2(1.9, 4.7)])
	_venue()
	C = Climber.new(ath[me])
	C.lag = 9.0
	for i in people.size():
		var pw := power(i) + rng.randfn(0.0, 0.07) + byd(-0.07, 0.0, 0.05)
		if kind == "guiada":
			rivals.append(clampf(roundf(lerpf(9.0, 25.0, pw)), 4, 26) + (0.5 if rng.randf() < 0.5 else 0.0))
		else:
			var tot := 0.0
			for q in 3:
				var u := pw + rng.randfn(0.0, 0.18) - q * 0.06
				tot += (25.0 if u > 0.62 else (10.0 if u > 0.30 else 0.0)) - (0.1 * (rng.randi() % 4) if u > 0.30 else 0.0)
			rivals.append(snappedf(tot, 0.1))
	_problem(0)


## Ponto e normal da parede na altura h.
func _wall(x: float, h: float) -> Array:
	for i in range(1, prof.size()):
		if h <= prof[i].y or i == prof.size() - 1:
			var a := prof[i - 1]
			var b := prof[i]
			var u := (h - a.y) / (b.y - a.y)
			var d := (b - a).normalized()
			return [Vector3(x, h, lerpf(a.x, b.x, u)), Vector3(0, -d.x, d.y)]
	return []


func _venue() -> void:
	Stage.sky(self, "tarde" if kind == "guiada" else "dia", 28.0)
	Stage.ground(self, "asfalto", Vector2(400, 400), Vector3(0, -0.02, 0))
	var W := 11.0 if kind == "guiada" else 15.0
	var b := Build.new()
	if kind == "boulder":
		b.color(Color("#2b3f8f"), 0.9)
		b.box(Vector3(0, 0.0, 4.3), Vector3(W + 2, 0.36, 8.6))
		b.color(Stage.CORAL, 0.8)
		b.box(Vector3(0, 0.185, 8.5), Vector3(W + 2, 0.02, 0.25))
	else:
		b.color(Color("#2b3f8f"), 0.9)
		b.box(Vector3(0, 0.0, 4.0), Vector3(W + 2, 0.12, 8.0))
	# painéis da parede com dobras e cores
	var pal := [Color("#eceff4"), Color("#dfe4ec"), Color("#6c4df0").lerp(Color.WHITE, 0.25), Color("#17c3b2").lerp(Color.WHITE, 0.35)]
	var nx := 8
	for i in prof.size() - 1:
		var rows := maxi(1, int(roundf((prof[i + 1].y - prof[i].y) / 1.5)))
		for r in rows:
			var p0 := prof[i].lerp(prof[i + 1], r / float(rows))
			var p1 := prof[i].lerp(prof[i + 1], (r + 1) / float(rows))
			for c in nx:
				var x0 := (c / float(nx) - 0.5) * W
				var x1 := ((c + 1) / float(nx) - 0.5) * W
				var stripe := absi(c * 2 - nx + 1 + (r + i * 3) % 3) == 3
				b.color((pal[2] if (i % 2) == 0 else pal[3]) if stripe else pal[(c + r + i) % 2], 0.8)
				b.quad(Vector3(x0, p0.y, p0.x), Vector3(x0, p1.y, p1.x), Vector3(x1, p1.y, p1.x), Vector3(x1, p0.y, p0.x))
			b.color(Color("#aab2c2"), 0.8)
			var d := (p1 - p0).normalized()
			var nn := Vector3(0, -d.x, d.y)
			b.box(Vector3(0, p0.y, p0.x) + nn * 0.001, Vector3(W, 0.012, 0.006), Basis(Vector3.RIGHT, atan2(d.x, d.y)))
	# costas e topo
	var top := prof[prof.size() - 1]
	b.color(Color("#262c3c"), 0.8)
	b.box(Vector3(0, top.y * 0.5, -1.3), Vector3(W, top.y, 0.4))
	b.box(Vector3(0, top.y + 0.25, top.x * 0.5 - 0.6), Vector3(W + 0.4, 0.5, top.x + 1.8))
	for sx: float in [-1.0, 1.0]:
		var poly := PackedVector2Array()
		for q in prof:
			poly.append(Vector2(-q.x, q.y))
		poly.append(Vector2(1.4, top.y))
		poly.append(Vector2(1.4, 0))
		b.at(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx * (W * 0.5 + 0.1), 0, 0)))
		b.color(Stage.NAVY, 0.6)
		b.prism(poly, -0.1, 0.1)
		b.at(Transform3D.IDENTITY)
	add_child(b.node())
	Stage.label(self, "JOGOS MUNDIAIS 2028", Vector3(0, top.y + 0.25, top.x + 0.33), 0.42 if kind == "guiada" else 0.32, Color.WHITE)
	var w2 := W * 0.5 + 2.6
	Stage.stand(self, Vector3(w2 + 7.0, 0, 15.0), Vector3(w2, 0, -1.0), 15, {"seed": 4})
	Stage.stand(self, Vector3(-w2, 0, -1.0), Vector3(-w2 - 7.0, 0, 15.0), 15, {"seed": 8})
	Stage.skyline(self, Vector3(0, 0, -200), 380, 42, 3, 90.0)
	Stage.hills(self, 520.0, 90.0, Color("#8a7f5a"), 5)


## Sorteia a via: agarras alternando as mãos, com lances mais longos no alto.
func _problem(n: int) -> void:
	prob = n
	if root != null:
		root.queue_free()
	root = Node3D.new()
	add_child(root)
	holds = []
	var lead := kind == "guiada"
	var cnt := 26 if lead else [6, 7, 7][n] as int
	var x := 0.0 if lead else (n - 1) * 3.6
	var cx := x
	var h := 1.75
	var hard := 0.0
	var b := Build.new()
	var cor: Color = [Color("#ffb01f"), Color("#ff4f8b"), Color("#2bd66f")][n % 3]
	var lim := 4.6 if lead else 1.5
	for i in cnt:
		hard = i / float(cnt)
		var tp := 0
		if i > 1:
			var u := rng.randf()
			tp = 0 if u < 0.38 - 0.22 * hard else (1 if u < 0.66 else (3 if u < 0.84 else 2))
		if lead and i % 7 == 6:
			tp = 0                          # descanso
		if i == cnt - 1:
			tp = 0
		var w := _wall(x, h)
		var nn: Vector3 = w[1]
		holds.append({"p": (w[0] as Vector3) + nn * 0.05, "n": nn, "tipo": tp, "g": [1.0, 0.62, 0.42, 0.72][tp]})
		Climber.hold_mesh(b, w[0], nn, tp, cor if i < cnt - 1 else Color("#ff3b30"), 1.0 if tp != 2 else 1.15)
		# volumes de apoio para os pés, espalhados perto
		for f in 1:
			var fx_ := x + rng.randf_range(-0.45, 0.45)
			var fh := maxf(h - rng.randf_range(0.7, 1.1), 0.45)
			var fw := _wall(fx_, fh)
			Climber.hold_mesh(b, fw[0], fw[1], 1, cor, 0.6)
		var s := 1.0 if i % 2 == 0 else -1.0
		var top := prof[prof.size() - 1].y - 0.45
		var left := cnt - 1 - i
		if left > 0:
			var rise := (top - h) / left
			var dh := clampf(rise * rng.randf_range(0.62, 1.38), 0.18, 1.02)
			var dx := s * rng.randf_range(0.10, 0.75) + (cx - x) * 0.35
			if not lead:
				dh = clampf(rise * rng.randf_range(0.8, 1.2), 0.3, 1.05)
				dx *= 1.15
			x = clampf(x + dx, cx - lim, cx + lim)
			h = minf(h + dh, top)
	root.add_child(b.node())
	for i in range(1, holds.size()):
		var a: Vector3 = holds[i - 1]["p"]
		var c: Vector3 = holds[i]["p"]
		var d := Vector2(c.x - a.x, (c - a).length() * signf(c.y - a.y + 0.001))
		d.y = Vector2(0, c.y - a.y).length()
		holds[i]["dir"] = d.normalized()
		holds[i]["dist"] = (c - a).length()
	zone = holds.size() / 2
	if kind == "guiada":
		_quickdraws()
	_begin()


func _quickdraws() -> void:
	clips = []
	var b := Build.new()
	for i in range(3, holds.size(), 4):
		var p: Vector3 = holds[i]["p"]
		var w := _wall(clampf(p.x + 0.35, -5.2, 5.2), p.y + 0.15)
		var q: Vector3 = (w[0] as Vector3) + (w[1] as Vector3) * 0.05
		clips.append({"i": i, "p": q + Vector3(0, -0.17, 0.02), "ok": false})
		b.color(Color("#c8ccd8"), 0.25)
		b.ring(q, 0.035, 0.007, Vector3(1, 0, 0), 14, 5)
		b.ring(q + Vector3(0, -0.17, 0.02), 0.04, 0.007, Vector3(1, 0, 0), 14, 5)
		b.color(Hud.CORAL, 0.8)
		b.box(q + Vector3(0, -0.085, 0.01), Vector3(0.018, 0.11, 0.008))
	root.add_child(b.node())
	ropes = MeshInstance3D.new()
	ropes.mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#3fb8ff")
	m.roughness = 0.9
	ropes.material_override = m
	root.add_child(ropes)


## Volta para o começo do problema.
func _begin() -> void:
	k_hand = 1
	hand = "hr"
	fuel = 1.0
	charge = -1.0
	bad = 0
	clipped = 0
	clip_t = -1.0
	rest = 0.0
	st = "parede"
	st_t = 0.0
	if kind == "guiada":
		clock = 110.0
	else:
		clock = 60.0
	_hang()


func _hang() -> void:
	var h0: Vector3 = holds[0]["p"]
	var h1: Vector3 = holds[1]["p"]
	var l := h0 if h0.x < h1.x else h1
	var r := h1 if h0.x < h1.x else h0
	hand = "hl" if r == h1 else "hr"          # a próxima mão é a que está mais baixa
	var fx0 := (h0.x + h1.x) * 0.5
	C.set_all(l, r, _foot_at(fx0 - 0.25, 0.55), _foot_at(fx0 + 0.25, 0.70), holds[0]["n"])
	C.step(0.01, holds[0]["n"])
	C.pose(0.0)
	_need()


func _foot_at(x: float, h: float) -> Vector3:
	var w := _wall(x, maxf(h, 0.45))
	return (w[0] as Vector3) + (w[1] as Vector3) * 0.04


func _need() -> void:
	if k_hand + 1 >= holds.size():
		return
	need = clampf(remap(float(holds[k_hand + 1]["dist"]), 0.35, 1.25, 0.34, 0.92), 0.30, 0.94)


func _play() -> void:
	if kind == "guiada":
		hud.say("Uma tentativa", "Suba o mais alto que puder", Hud.GOLD, 2.0)
	else:
		hud.say("Bloco 1 de 3", "Chegue à agarra vermelha", Hud.GOLD, 2.0)


func _tick(dt: float) -> void:
	st_t += dt
	if st in ["parede", "lance"]:
		clock = maxf(0.0, clock - dt)
	match st:
		"parede": _hold_on(dt)
		"lance": _moving(dt)
		"queda": _falling(dt)
		"nota":
			if st_t > 2.8:
				if kind == "boulder" and prob < 2:
					tries = 1
					_problem(prob + 1)
					cam.cut(_cam_pos(), _look())
					hud.say("Bloco %d de 3" % (prob + 1), "", Hud.GOLD, 1.5)
				elif phase == "play":
					finish(_table(), 1.6)
	if st != "queda" and st != "nota" or (st == "nota" and vy == 0.0):
		C.step(dt, _wall(C.hip.x, clampf(C.hip.y + 0.3, 0.2, prof[-1].y))[1])
		C.pose(0.06)
	_rope()
	cam.to(_cam_pos(), _look(), 42, 3.0)


func _grip() -> float:
	return (float(holds[k_hand]["g"]) + float(holds[k_hand - 1]["g"])) * 0.5


func _hold_on(dt: float) -> void:
	var over_ := clampf(-(C.n.y), 0.0, 0.8)
	var cost := (0.022 + 0.066 * (1.0 - _grip()) + 0.030 * over_) * byd(0.72, 1.0, 1.22) * (1.2 - 0.35 * float(P()["forca"]))
	if kind == "boulder":
		cost *= 1.5
	# descanso: sacode a mão livre
	var jug := float(holds[k_hand]["g"]) > 0.9
	if Ctl.held("x") and charge < 0.0 and clip_t < 0.0:
		rest = minf(rest + dt * 3.0, 1.0)
		C.shake[hand] = rest
		fuel = minf(1.0, fuel + dt * (0.105 if jug else 0.012) * rest)
		if not jug:
			fuel -= cost * dt * 1.0
	else:
		rest = maxf(rest - dt * 4.0, 0.0)
		C.shake[hand] = rest
		fuel -= cost * dt * (1.35 if charge >= 0.0 else 1.0)
	if clip_t >= 0.0:
		clip_t += dt
		if clip_t > 0.75:
			clip_t = -1.0
			clips[clipped]["ok"] = true
			clipped += 1
			Sfx.play("ui_ok", 0.5, 1.6)
		return
	if fuel <= 0.0 or clock <= 0.0:
		_drop("SEM FORÇA NOS DEDOS" if fuel <= 0.0 else "TEMPO ESGOTADO")
		return
	if _must_clip():
		if Ctl.hit("b"):
			clip_t = 0.0
			charge = -1.0
			var c: Dictionary = clips[clipped]
			var from: Vector3 = C.L[hand]
			C.move(hand, c["p"], 0.34, 0.12)
			var hn := hand
			after(0.42, func() -> void:
				if st in ["parede", "lance"]:
					C.move(hn, from, 0.3, 0.10))
		return
	if Ctl.held("a"):
		if charge < 0.0:
			charge = 0.0
		charge = minf(charge + dt / byd(1.35, 1.10, 0.92), 1.05)
	elif charge >= 0.0:
		_release()


func _must_clip() -> bool:
	return kind == "guiada" and clipped < clips.size() and k_hand >= int(clips[clipped]["i"])


func _release() -> void:
	var c := charge
	charge = -1.0
	if c < 0.08:
		return
	var tgt: Dictionary = holds[k_hand + 1]
	var d: Vector2 = tgt["dir"]
	var aim := Ctl.dir
	var ok_dir := aim.length() < 0.3 and dif == 0 or aim.length() >= 0.3 and rad_to_deg(absf(aim.angle_to(d))) < byd(75.0, 60.0, 48.0)
	var e := absf(c - need)
	var band := _band()
	if not ok_dir or e > band:
		bad += 1
		fuel -= 0.11 * byd(0.8, 1.0, 1.15)
		var from: Vector3 = C.L[hand]
		C.move(hand, from.lerp(tgt["p"], 0.55 if e > band else 0.35) + C.n * 0.05, 0.22, 0.06)
		var hn := hand
		after(0.24, func() -> void:
			if st == "parede":
				C.move(hn, from, 0.2, 0.05))
		hud.pop("DIREÇÃO ERRADA" if not ok_dir else ("CURTO" if c < need else "PASSOU"), Hud.CORAL)
		Ctl.rumble(0.35, 0.2, 0.12)
		Sfx.play("passo", 0.5)
		if kind == "boulder" and e > band * 2.2 or fuel <= 0.0:
			_drop("CAIU")
		return
	var perfect := e < band * 0.36
	fuel -= (0.020 if perfect else 0.045) * (0.7 + float(tgt["dist"]))
	if perfect:
		hud.pop("PERFEITO", Hud.GOLD)
		fuel = minf(1.0, fuel + 0.012)
	var dyn := float(tgt["dist"]) > 1.05
	st = "lance"
	st_t = 0.0
	C.move(hand, tgt["p"], 0.36 if not dyn else 0.30, 0.14)
	# pés acompanham
	var f := "fr" if hand == "hl" else "fl"
	var g := "fl" if f == "fr" else "fr"
	var tp: Vector3 = tgt["p"]
	var prev: Vector3 = holds[k_hand]["p"]
	var mid := (tp + prev) * 0.5
	C.move(f, _foot_at(mid.x + (-0.28 if f == "fl" else 0.28), mid.y - 1.18), 0.50, 0.18)
	after(0.30, func() -> void:
		if st in ["parede", "lance"]:
			C.move(g, _foot_at(mid.x + (-0.24 if g == "fl" else 0.24), mid.y - 1.38), 0.34, 0.15))
	Sfx.play("vento_passa", 0.3, 1.3)


func _band() -> float:
	return byd(0.13, 0.095, 0.072) * (0.80 + 0.35 * float(holds[k_hand + 1]["g"])) * (1.0 if kind == "guiada" else 0.76)


func _moving(_dt: float) -> void:
	if st_t < 0.42:
		return
	k_hand += 1
	hand = "hl" if hand == "hr" else "hr"
	st = "parede"
	st_t = 0.0
	Sfx.play("passo", 0.35, 1.5)
	best_h = maxi(best_h, k_hand)
	hype = maxf(hype, 0.35 + 0.5 * k_hand / float(holds.size()))
	if kind == "boulder" and k_hand == zone:
		hud.pop("ZONA!  +10", Hud.TEAL)
	if k_hand >= holds.size() - 1:
		_top()
		return
	_need()


func _top() -> void:
	st = "nota"
	st_t = 0.0
	vy = 0.0
	cheer(1.0)
	C.move("hl", (holds[-1]["p"] as Vector3) + Vector3(-0.07, 0, 0), 0.25)
	C.move("hr", (holds[-1]["p"] as Vector3) + Vector3(0.07, 0, 0), 0.25)
	if kind == "guiada":
		hud.say("TOPO!", "", Hud.GOLD, 2.4)
		note("topo, sobrou %.0f%% de força" % (fuel * 100.0))
	else:
		got[prob] = 25.0 - 0.1 * (tries - 1)
		hud.say("TOPO!", "%s pontos" % Sport.num(got[prob], 1), Hud.GOLD, 2.4)
		note("bloco %d: topo na tentativa %d" % [prob + 1, tries])


func _drop(why: String) -> void:
	note("%s na agarra %d de %d" % [why, k_hand, holds.size() - 1])
	hud.pop(why, Hud.CORAL)
	st = "queda"
	st_t = 0.0
	vy = 0.0
	charge = -1.0
	fall_p = C.hip
	Sfx.aww(0.8)
	C.shake = {}
	Ctl.rumble(0.5, 0.5, 0.2)


func _falling(dt: float) -> void:
	vy -= 9.8 * dt
	var a := ath[me]
	var out := C.n
	out.y = 0.0
	if kind == "guiada":
		# a corda segura abaixo da última costura
		var anchor: Vector3 = (clips[clipped - 1]["p"] as Vector3) if clipped > 0 else Vector3(fall_p.x, 2.2, fall_p.z)
		var low := maxf(anchor.y - 2.0, 1.2)
		if fall_p.y > low:
			fall_p.y = maxf(fall_p.y + vy * dt, low)
			if fall_p.y <= low:
				Sfx.play("queda", 0.4)
		var sw := minf(st_t, 3.0)
		var z: float = (_wall(fall_p.x, clampf(fall_p.y, 0.2, 15.0))[0] as Vector3).z
		fall_p.z = lerpf(fall_p.z, maxf(anchor.z, z) + 0.75 + 0.35 * cos(sw * 2.6) * exp(-sw * 0.6), 1.0 - exp(-dt * 5.0))
		a.transform = Transform3D(Basis(Vector3.UP, PI + 0.35 * sin(sw * 1.7)), fall_p - Vector3.UP * a.hip_h)
		a.set_rig({"hip": Vector3(0, a.hip_h, 0), "rot": Vector3(-18, 0, 0), "spine": Vector3(14, 0, 0), "head": Vector3(10, 0, 0), "hl": Vector3(0.07, a.hip_h + 0.40, 0.32), "hr": Vector3(-0.05, a.hip_h + 0.55, 0.30),
			"tl": Vector3(62, 10, 0), "tr": Vector3(48, 10, 0), "kl": 52.0, "kr": 64.0}, 0.2)
		if st_t > 2.2:
			st = "nota"
			st_t = 0.0
			vy = -1.0
			hud.say("Agarra %d" % k_hand, "Altura %s m" % Sport.num((holds[k_hand]["p"] as Vector3).y, 1), Hud.WHITE, 2.6)
		return
	fall_p += out * dt * 1.5 * exp(-st_t) + Vector3(0, vy * dt, 0)
	var gy := 0.18
	if fall_p.y - a.hip_h * 0.5 <= gy + 0.05 and vy < 0.0:
		fall_p.y = gy + a.hip_h * 0.5 + 0.05
	var u := clampf(st_t / 0.6, 0, 1)
	a.transform = Transform3D(Basis(Vector3.UP, PI), fall_p - Vector3.UP * a.hip_h)
	var crouched := fall_p.y < gy + a.hip_h * 0.6
	a.set_rig({"hip": Vector3(0, a.hip_h, 0), "rot": Vector3(-22.0 * u, 0, 0), "spine": Vector3(26, 0, 0), "head": Vector3(6, 0, 0), "al": Vector3(70, 30, 0), "ar": Vector3(70, 30, 0), "el": 40.0, "er": 40.0,
		"tl": Vector3(105 if crouched else 40, 12, 0), "tr": Vector3(100 if crouched else 30, 12, 0), "kl": 120.0 if crouched else 50.0, "kr": 116.0 if crouched else 40.0}, 0.15)
	if st_t > 1.7:
		if best_zone():
			got[prob] = maxf(float(got.get(prob, 0.0)), 10.0 - 0.1 * (tries - 1))
		if tries < 4 and clock > 6.0:
			var c := clock
			tries += 1
			_begin()
			clock = c
			hud.say("Tentativa %d" % tries, "", Hud.WHITE, 1.2)
			cam.cut(_cam_pos(), _look())
		else:
			st = "nota"
			st_t = 0.0
			vy = -1.0
			note("bloco %d: %.1f pontos" % [prob + 1, float(got.get(prob, 0.0))])
			hud.say("%s pontos" % Sport.num(float(got.get(prob, 0.0)), 1), "Bloco %d" % (prob + 1), Hud.WHITE, 2.4)


func best_zone() -> bool:
	return k_hand >= zone


func _rope() -> void:
	if ropes == null or not visible_anim():
		return
	var im := ropes.mesh as ImmediateMesh
	im.clear_surfaces()
	var pts: Array[Vector3] = [Vector3(1.2, 0.3, 5.5)]
	for i in clipped:
		pts.append(clips[i]["p"])
	pts.append((C.hip if st != "queda" and not (st == "nota" and vy != 0.0) else fall_p) + C.n * 0.10)
	if pts.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size() - 1:
		for q in 9:
			var u := q / 8.0
			var p := pts[i].lerp(pts[i + 1], u) + Vector3(0, -0.10 * sin(PI * u), 0.03 * sin(PI * u))
			for s: float in [-1.0, 1.0]:
				im.surface_set_normal(Vector3(0, 0, 1))
				im.surface_add_vertex(p + Vector3(0.009 * s, 0, 0))
	im.surface_end()


func _cam_pos() -> Vector3:
	var p := C.hip if st != "queda" else fall_p
	if kind == "boulder":
		return Vector3(p.x * 0.8 + 2.2, maxf(1.4, p.y * 0.7 + 0.8), p.z + 6.2)
	return Vector3(p.x * 0.7 + 3.0, maxf(1.2, p.y - 0.4), p.z + 6.4)


func _look() -> Vector3:
	var p := C.hip if st != "queda" else fall_p
	return p + Vector3(-0.2, 0.55, 0)


func _intro_cam(u: float) -> void:
	var top := prof[-1].y
	cam.to(Vector3(lerpf(8, 4, u), lerpf(top * 0.4, 1.8, u), lerpf(top * 1.1 + 6, 8.5, u)), Vector3(0, lerpf(top * 0.6, 1.8, u), 0.8), 50, 3.0)


func _val() -> float:
	if kind == "guiada":
		return float(k_hand if k_hand < holds.size() - 1 else 26)
	var s := 0.0
	for k: int in got:
		s += float(got[k])
	return s


func _txt(v: float) -> String:
	if kind == "boulder":
		return Sport.num(v, 1)
	return "TOPO" if v >= 25.9 else str(int(v)) + ("+" if v - floorf(v) > 0.2 else "")


func _table() -> Array:
	var rows: Array = []
	for i in people.size():
		var v: float = _val() if i == me else float(rivals[i])
		if kind == "guiada" and i != me:
			v = minf(v, 26.0)
		rows.append({"p": people[i], "valor": v + (0.0 if i == me else 0.001 * i), "txt": _txt(v)})
	return rank(rows)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	h.clock("%d" % int(ceilf(clock)), "SEGUNDOS")
	if kind == "guiada":
		h.name_card(P(), _txt(_val()), "%s m de altura" % Sport.num(C.hip.y, 1))
	else:
		h.name_card(P(), Sport.num(_val(), 1), "Bloco %d  ·  tentativa %d" % [prob + 1, tries])
	if st == "nota":
		if kind == "guiada" or prob == 2:
			var rows := _table()
			for i in rows.size():
				rows[i]["pos"] = i + 1
			h.board("Classificação", rows, h.W - 440, 150)
		return
	h.bar(Rect2(h.W - 348, 180, 300, 18), fuel, Hud.TEAL if fuel > 0.35 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Força nos dedos")
	if not st in ["parede", "lance"] or k_hand + 1 >= holds.size():
		return
	var tgt: Dictionary = holds[k_hand + 1]
	var w: Vector3 = tgt["p"]
	if not cam.is_position_behind(w):
		var p := cam.unproject_position(w) * h.W / float(h.get_viewport().get_visible_rect().size.x)
		h.draw_arc(p, 34.0 + 3.0 * sin(t * 6.0), 0, TAU, 40, Hud.GOLD, 4.0, true)
		var c0 := cam.unproject_position(C.L[hand]) * h.W / float(h.get_viewport().get_visible_rect().size.x)
		if p.distance_to(c0) > 60.0:
			var d := (p - c0).normalized()
			h.draw_line(c0 + d * 26.0, p - d * 42.0, Color(1, 0.82, 0.24, 0.6), 4.0, true)
	if _must_clip() and clip_t < 0.0:
		h.hint("{b} costura a corda", h.H - 130, 32)
		return
	var bn := _band()
	h.bar(Rect2(h.W * 0.5 - 220, h.H - 118, 440, 22), clampf(maxf(charge, 0.0), 0, 1), Hud.WHITE, Vector2(need - bn, need + bn), Vector2(need - bn * 0.36, need + bn * 0.36), "Alcance")
	var jug := float(holds[k_hand]["g"]) > 0.9
	h.hint("{dir} aponta  ·  segure {a} e solte na marca" + ("  ·  {x} descansa" if jug else ""), h.H - 50, 22)


var _be := 0.0
func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if st != "parede" or k_hand + 1 >= holds.size() or clip_t >= 0.0:
		return
	if _must_clip():
		Ctl.bot_btn["b"] = st_t > 0.2
		return
	if float(holds[k_hand]["g"]) > 0.9 and fuel < 0.72 and clock > 25.0 and kind == "guiada" and charge < 0.0 and st_t < 5.0:
		Ctl.bot_btn["x"] = true
		return
	Ctl.bot_dir = holds[k_hand + 1]["dir"]
	if charge < 0.0:
		_be = rng.randfn(0.0, 0.055)
	Ctl.bot_btn["a"] = charge < need + _be and st_t > 0.1
