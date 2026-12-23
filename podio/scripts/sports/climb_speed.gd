extends Duel
## Escalada de velocidade: parede de 15 m, dois atletas, melhor de três corridas.
## Cada agarra pede uma direção; a mão só solta quando a anterior chegou.

const N := 20
const TILT := 5.0
const KEYS := ["left", "right", "up", "down"]

var C: Array = []                  # escaladores: [eu, rival]
var st := "espera"
var st_t := 0.0
var gun := -9.0
var beep := 0
var seq: Array = []
var idx := [0, 0]
var fin := [-1.0, -1.0]
var free_at := 0.0                 # quando a próxima mão pode sair
var pend := ""
var slip := 0.0
var combo := 0
var rt := 0.0                      # tempo total previsto do rival
var rmarks: Array = []
var react := 0.0
var fem := false
var falls := [0.0, 0.0]
var best := 99.0
var lamp: Array = []
var fly := 0.0


func _setup() -> void:
	fem = ev["sexo"] == "f"
	hype_base = 0.35
	intro_len = 5.5
	_split()
	_wall()
	_equip()
	_stand()


func _pt(x: float, h: float) -> Vector3:
	return Vector3(x, h, h * tan(deg_to_rad(TILT)))


func _nor() -> Vector3:
	var t := deg_to_rad(TILT)
	return Vector3(0, -sin(t), cos(t))


func _lane(i: int) -> float:
	return -1.62 if i == 0 else 1.62


## Agarra k da via (a mão direita sai primeiro).
func _hold(i: int, k: int) -> Vector3:
	var s := 1.0 if k % 2 == 0 else -1.0
	var x := 0.42 * sin(k * 0.62 + 0.5) + 0.21 * s
	return _pt(_lane(i) + x, 2.05 + k * 0.655) + _nor() * 0.06


func _foot(i: int, k: int) -> Vector3:
	var h := _hold(i, maxi(k, 0))
	var y := maxf(0.42, 2.05 + k * 0.655 - 1.42)
	var s := -1.0 if k % 2 == 0 else 1.0
	return _pt(lerpf(_lane(i), h.x, 0.7) + 0.20 * s, y) + _nor() * 0.03


func _wall() -> void:
	Stage.sky(self, "tarde", 28.0)
	Stage.ground(self, "asfalto", Vector2(400, 400), Vector3(0, -0.02, 0))
	Stage.ground(self, "lona", Vector2(16, 9), Vector3(0, 0.0, 4.2), {"col": Color("#23408e"), "col2": Color("#1f3a82")})
	var b := Build.new()
	var t := deg_to_rad(TILT)
	var bs := Basis(Vector3.RIGHT, t)
	b.color(Color("#262c3c"), 0.8)
	b.box(_pt(0, 8.2) + Vector3(0, 0, -0.55), Vector3(9.6, 16.8, 0.9), bs)
	for i in 2:
		for r in 10:
			for c in 2:
				b.color(Color("#dfe3ea") if (r + c) % 2 == 0 else Color("#d3d8e1"), 0.78)
				b.box(_pt(_lane(i) - 0.75 + c * 1.5, 0.75 + r * 1.5) - _nor() * 0.03, Vector3(1.485, 1.485, 0.06), bs)
		b.color(Hud.CORAL if i == 0 else Color("#2a5ad0"), 0.5)
		for sx: float in [-1.56, 1.56]:
			b.box(_pt(_lane(i) + sx, 7.5) - _nor() * 0.02, Vector3(0.09, 15.0, 0.09), bs)
		for k in N:
			Climber.hold_mesh(b, _hold(i, k) - _nor() * 0.03, _nor(), 4, Color("#d8242c"), 1.15)
			if k > 1:
				Climber.hold_mesh(b, _foot(i, k) - _nor() * 0.01, _nor(), 1, Color("#d8242c"), 0.55)
		# botão de chegada
		b.color(Color("#1b2244"), 0.4)
		b.box(_pt(_lane(i), 15.25), Vector3(0.95, 0.42, 0.10), bs)
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.80, 0.28, 0.06)
		m.mesh = bm
		m.transform = Transform3D(bs, _pt(_lane(i), 15.25) + _nor() * 0.06)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color("#8a93a8")
		sm.emission_enabled = true
		sm.emission = Color("#2aff5a")
		sm.emission_energy_multiplier = 0.0
		m.material_override = sm
		add_child(m)
		lamp.append(sm)
	b.color(Stage.NAVY, 0.6)
	b.box(_pt(0, 16.9) + Vector3(0, 0, -0.2), Vector3(9.6, 1.4, 1.2))
	# treliças laterais
	b.color(Color("#c8ccd8"), 0.35)
	for sx: float in [-1.0, 1.0]:
		for q: Array in [[4.95, 0.1], [4.95, -1.6], [6.2, -0.8]]:
			b.cyl(Vector3(sx * float(q[0]), 0, float(q[1])), Vector3(sx * float(q[0]), 17.6, float(q[1])), 0.06, 8)
		for r in 12:
			var y0 := r * 1.45
			b.cyl(Vector3(sx * 4.95, y0, 0.1), Vector3(sx * 6.2, y0 + 1.45, -0.8), 0.035, 6)
			b.cyl(Vector3(sx * 6.2, y0, -0.8), Vector3(sx * 4.95, y0 + 1.45, -1.6), 0.035, 6)
	add_child(b.node())
	Stage.label(self, "PÓDIO 2028", _pt(0, 16.9) + Vector3(0, 0, 0.42), 0.9, Color.WHITE)
	for h in [5, 10]:
		Stage.label(self, "%d m" % h, _pt(-3.45, float(h)) + _nor() * 0.10, 0.30, Color.WHITE)
	for sg: float in [-1.0, 1.0]:
		var p0 := Vector3(sg * 9.5, 0, -1.5)
		var p1 := Vector3(sg * 15.5, 0, 14.0)
		if sg < 0:
			Stage.stand(self, p1, p0, 16, {"seed": 4, "inv": true})
		else:
			Stage.stand(self, p0, p1, 16, {"seed": 6, "inv": true})
	Stage.skyline(self, Vector3(0, 0, -200), 380, 42, 3, 90.0)
	var pal: Array = []
	for i in 12:
		pal.append(Vector3((-1.0 if i % 2 else 1.0) * (14.0 + i * 3.0), 0, -14.0 - (i * 37) % 13))
	Stage.trees(self, pal, "palmeira", 2)


func _equip() -> void:
	C = []
	for i in 2:
		var c := Climber.new(home[0] if i == 0 else away[0])
		c.dist = 0.30
		c.lag = 15.0
		C.append(c)


func _swapped() -> void:
	_equip()
	_stand()


func _stand() -> void:
	for i in 2:
		var x := _lane(i)
		(C[i] as Climber).set_all(_hold(i, 1) + Vector3(0, -0.75, 0.0), _hold(i, 0) + Vector3(0, -0.35, 0), _pt(x + 0.16, 0.42) + _nor() * 0.03, _pt(x - 0.18, 0.10) + _nor() * 0.12, _nor())
		(C[i] as Climber).step(0.01, _nor())
		(C[i] as Climber).pose(0.0)
		idx[i] = 0
		fin[i] = -1.0


func _match() -> void:
	_start()


func _start() -> void:
	st = "marca"
	st_t = 0.0
	gun = -3.2
	beep = 0
	pend = ""
	slip = 0.0
	combo = 0
	free_at = 0.0
	react = 0.0
	fly = 0.0
	for m: StandardMaterial3D in lamp:
		m.emission_energy_multiplier = 0.0
	_stand()
	var n := [2, 3, 4][dif] as int
	seq = []
	var last := ""
	for k in N:
		var q: String = KEYS[rng.randi() % n]
		if q == last and rng.randf() < 0.65:
			q = KEYS[(KEYS.find(q) + 1 + rng.randi() % (n - 1)) % n]
		seq.append(q)
		last = q
	# rival: tempo da corrida e ritmo de cada agarra
	var lo := 6.1 if not fem else 7.7
	var hi := 4.95 if not fem else 6.25
	rt = lerpf(lo, hi, lv()) * byd(1.13, 1.0, 0.94) + absf(rng.randfn(0.0, 0.16))
	if rng.randf() < 0.10:
		rt += rng.randf_range(0.8, 1.8)
	rmarks = []
	for k in N + 1:
		rmarks.append(rt * pow((k + 1) / float(N + 1), 0.95))


func _tick(dt: float) -> void:
	st_t += dt
	match st:
		"marca":
			var g0 := gun
			gun += dt
			for q: Array in [[-2.0, 0], [-1.0, 1]]:
				if g0 < q[0] and gun >= q[0]:
					Sfx.play("bipe", 0.9)
			if g0 >= -3.0 and gun < -0.02 and _any() != "":
				_false_start()
				return
			if gun >= 0.0:
				st = "corrida"
				gun = 0.0
				Sfx.play("bipe_fino", 1.0)
				hud.say("JÁ!", "", Hud.GOLD, 0.5)
		"corrida":
			gun += dt
			_me_climb(dt)
			_foe_climb()
			if fin[0] > 0.0 and fin[1] > 0.0 or (fin[0] > 0.0 or fin[1] > 0.0) and gun > maxf(fin[0], fin[1]) + 2.4:
				_result()
		"queimou", "fim":
			if st_t > 2.6:
				if maxi(pts[0], pts[1]) >= 2:
					if live:
						over(pts[0] > pts[1], "%d x %d" % [pts[0], pts[1]])
						st = "acabou"
				else:
					_start()
					cam.cut(_cam_pos(), _look())
	for i in 2:
		var c: Climber = C[i]
		c.step(dt, _nor())
		c.pose(0.05)
	if st in ["corrida", "marca"]:
		hype_base = 0.35 + 0.045 * maxf(idx[0], idx[1])
	cam.to(_cam_pos(), _look(), 46 if st != "fim" else 40, 6.0)


func _any() -> String:
	for k: String in KEYS:
		if Ctl.hit(k):
			return k
	return ""


func _false_start() -> void:
	st = "queimou"
	st_t = 0.0
	pts[1] += 1
	Sfx.play("buzina", 0.7)
	Sfx.aww(0.7)
	hud.say("QUEIMOU A LARGADA", "Espere o terceiro sinal", Hud.CORAL, 2.2)
	note("queimou")


func _mt() -> float:
	return (0.272 if not fem else 0.338) * byd(0.94, 1.0, 1.0) * (1.0 - 0.012 * minf(combo, 8.0)) * (1.06 - 0.10 * float(P()["forca"]))


func _me_climb(dt: float) -> void:
	var c: Climber = C[0]
	slip = maxf(0.0, slip - dt)
	if fin[0] > 0.0:
		return
	var q := _any()
	if q != "" and pend == "" and slip <= 0.0:
		pend = q
	if pend != "" and gun >= free_at and slip <= 0.0:
		var k: int = idx[0]
		if k >= N:
			_buzz(0, c)
			pend = ""
			return
		if pend == seq[k]:
			if k == 0:
				react = gun
			var d := _mt()
			_go(0, k, d)
			free_at = maxf(free_at + d * 0.86, gun + d * 0.5)
			idx[0] = k + 1
			combo += 1
			Sfx.play("ui_move", 0.35, 1.0 + 0.03 * minf(combo, 12.0))
			if combo in [8, 14]:
				hud.pop("VOANDO!", Hud.GOLD)
		else:
			slip = 0.42
			combo = 0
			free_at = gun + slip
			hud.pop("ESCORREGOU", Hud.CORAL)
			Ctl.rumble(0.4, 0.2, 0.12)
			var h := "fl" if k % 2 == 0 else "fr"
			var p: Vector3 = c.L[h]
			c.move(h, p - Vector3(0, 0.22, 0), 0.12, 0.05)
			Sfx.play("passo", 0.5)
		pend = ""
	if idx[0] >= N and gun >= free_at:
		_buzz(0, c)


func _go(i: int, k: int, d: float) -> void:
	var c: Climber = C[i]
	c.move("hr" if k % 2 == 0 else "hl", _hold(i, k), d, 0.13)
	if k >= 1:
		c.move("fl" if k % 2 == 0 else "fr", _foot(i, k), d * 1.05, 0.16)


func _buzz(i: int, c: Climber) -> void:
	fin[i] = gun + 0.12
	c.move("hr", _pt(_lane(i), 15.25) + _nor() * 0.10, 0.13, 0.1)
	(lamp[i] as StandardMaterial3D).emission_energy_multiplier = 4.0
	Sfx.play("buzina", 0.5, 1.4)
	if i == 0:
		best = minf(best, fin[0])
		note("subiu em %.2f, reação %.2f" % [fin[0], react])


func _foe_climb() -> void:
	if fin[1] > 0.0:
		return
	var k: int = idx[1]
	if k < N and gun >= float(rmarks[k]) - rt / float(N) * 0.9:
		_go(1, k, rt / float(N) * 0.98)
		idx[1] = k + 1
	elif k >= N and gun >= rt - 0.12:
		_buzz(1, C[1])


func _result() -> void:
	st = "fim"
	st_t = 0.0
	var win: bool = fin[0] > 0.0 and (fin[1] < 0.0 or fin[0] <= fin[1])
	pts[0 if win else 1] += 1
	cheer(0.95 if win else 0.6)
	hud.say(("%s s" % Sport.num(fin[0])) if fin[0] > 0.0 else "NÃO CHEGOU", ("Você venceu a corrida" if win else "O rival chegou antes") + ("" if fin[1] < 0.0 else ": %s s" % Sport.num(fin[1])), Hud.GOLD if win else Hud.CORAL, 2.4)


func _hy(i: int) -> float:
	return (C[i] as Climber).hip.y


func _cam_pos() -> Vector3:
	var h := lerpf(_hy(0), maxf(_hy(0), _hy(1)), 0.35)
	if st == "marca":
		return Vector3(-3.4, 1.0, 6.4)
	return Vector3(-1.9 + 0.12 * h, maxf(1.0, h - 0.7), 7.7 + h * 0.085)


func _look() -> Vector3:
	var h := lerpf(_hy(0), maxf(_hy(0), _hy(1)), 0.35)
	return Vector3(-0.35, h + (1.75 if st != "marca" else 1.0), h * 0.085)


func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(-6.5, -4.2, u), lerpf(1.2, 2.0, u), lerpf(9.5, 8.0, u)), Vector3(0, lerpf(14, 2.5, u), 0.4), 52, 3.0)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	h.score(P(), foe_p(), str(pts[0]), str(pts[1]), Sport.num(maxf(0.0, gun if fin[0] < 0.0 or st == "corrida" and fin[1] < 0.0 else fin[0])), "melhor de 3")
	if st == "marca":
		h.hint("Espere o terceiro sinal", -1, 34)
		return
	if st != "corrida" or fin[0] > 0.0:
		return
	# próximas agarras, em cima das agarras de verdade
	for q in range(3, -1, -1):
		var k: int = idx[0] + q
		if k >= N:
			continue
		var w := _hold(0, k)
		if cam.is_position_behind(w):
			continue
		var p := cam.unproject_position(w)
		var sz := (62.0 if q == 0 else 40.0)
		var sc := h.W / float(h.get_viewport().get_visible_rect().size.x)
		p *= sc
		if q == 0:
			h.draw_circle(p, 44.0, Color(0.03, 0.08, 0.2, 0.75))
			h.draw_arc(p, 44.0, 0, TAU, 40, Hud.GOLD if slip <= 0.0 else Hud.CORAL, 5.0, true)
		h.key(p - Vector2(sz * 0.5, 0), seq[k], sz, q == 0)
	h.hint("Aperte a direção de cada agarra", h.H - 50, 24)


var _bn := 0.0
func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if st == "corrida" and fin[0] < 0.0 and pend == "" and gun > _bn and int(gun * 60.0) % 2 == 0:
		var k: int = mini(idx[0], N - 1)
		var q: String = seq[k]
		if rng.randf() < 0.05:
			q = "left" if q != "left" else "right"
		Ctl.bot_dir = {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2(0, 1), "down": Vector2(0, -1)}[q]
		_bn = maxf(gun + 0.08, free_at - 0.04 + absf(rng.randfn(0, 0.05)))
	if st == "marca":
		_bn = 0.17
