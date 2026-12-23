class_name Climbing
extends FieldEvent
## Escalada guiada (uma subida, vale a altura) e boulder (três problemas, pontos por zona e topo).
## Aponte para a próxima agarra, segure {a} para carregar o impulso e solte dentro da faixa. Os braços cansam:
## agarrão bom deixa descansar com {b}; abaulada e reglete cobram caro.

const COST := [0.55, 1.5, 1.2, 0.95]
const NAMES := ["agarrão", "abaulada", "reglete", "pinça"]
const COLS := ["#ffc83d", "#17c3b2", "#ff5a4e", "#8f6bff"]

var lead := true
var walls: Array[ClimbWall] = []
var routes: Array = []             # por problema: [{p: Vector2, k: tipo}]
var wall: ClimbWall
var route: Array = []
var c: Climber
var root: Array[Node3D] = []
var at_i := 1                      # última agarra alcançada
var hand := 0
var force := 0.0
var load_on := false
var stam := 1.0
var clock := 90.0
var tries_n := 1
var zone_ok := false
var prob := 0
var mode := "sobe"                 # sobe, cai, chao, topo
var mt := 0.0
var rope: MeshInstance3D
var rope2: MeshInstance3D
var clip_i := 0
var chalk: GPUParticles3D
var mark: MeshInstance3D
var dyn := false
var fresh := true                  # soltou o botão desde o último alcance
var pts_now := 0.0
var _bt := 0.0


func _casting() -> Array:
	return [[P(), str(ev["kit"])]]


func A(_i := -1) -> Athlete:
	return ath[0]


func _setup() -> void:
	lead = str(ev["p"]["tipo"]) == "guiada"
	tries = 1 if lead else 3
	sum_mode = not lead
	unit = "pontos"
	dec = 1
	foul_chance = 0.0
	span = [48.0, 92.0] if lead else [11.0, 25.0]
	wait_len = 2.8
	hype_base = 0.3
	Stage.sky(self, "noite" if lead else "dia", 30.0)
	Stage.ground(self, "concreto", Vector2(240, 240), Vector3(0, -0.02, 30))
	var rg := RandomNumberGenerator.new()
	rg.seed = rng.randi() % 5000
	if lead:
		_wall(rg, [[2.6, 4.0], [4.2, 16.0], [4.8, 30.0], [3.4, 12.0]], 0.0, 34, 4.4, Color("#e6e8ee"), Color("#cfd4e0"))
	else:
		_wall(rg, [[4.6, -6.0]], -6.4, 8, 2.6, Color("#f0d9a8"), Color("#e4c47e"))
		_wall(rg, [[1.4, 6.0], [3.2, 24.0]], 0.0, 9, 2.6, Color("#bfe0e6"), Color("#9ccfd8"))
		_wall(rg, [[1.0, 20.0], [3.4, 40.0]], 6.4, 9, 2.6, Color("#e2c4dc"), Color("#cfa4c8"))
	var b := Build.new()
	b.color(Color("#2457b8"), 0.85)
	b.box(Vector3(0, 0.15, 3.0 if not lead else 2.0), Vector3(20.0 if not lead else 10.0, 0.30, 6.4))
	add_child(b.node())
	Stage.stand(self, Vector3(-20, 0, 17), Vector3(20, 0, 17), 16, {})
	Stage.stand(self, Vector3(-13.5, 0, 0), Vector3(-13.5, 0, 12), 12, {})
	Stage.stand(self, Vector3(13.5, 0, 12), Vector3(13.5, 0, 0), 12, {})
	Stage.skyline(self, Vector3(0, 0, -130), 320, 40, 7)
	if lead:
		rope = ClimbWall.rope(self, Color("#ff7a3a"))
		rope2 = ClimbWall.rope(self, Color("#ff7a3a"))
	chalk = Fx.burst(self, "magnesio", 26)
	var mb := Build.new()
	mb.color(Color.WHITE, 0.5)
	mb.glow = 2.0
	mb.ring(Vector3.ZERO, 0.19, 0.012, Vector3.BACK, 28, 6)
	mark = mb.node(null, false)
	add_child(mark)
	_load_prob(0)


func _wall(rg: RandomNumberGenerator, prof: Array, x: float, n: int, hw: float, c1: Color, c2: Color) -> void:
	var w := ClimbWall.new(prof, Vector3(x, 0, 0))
	var nd := Node3D.new()
	add_child(nd)
	root.append(nd)
	w.build(nd, -hw, hw, c1, c2, 1.6, Color(COLS[walls.size() % 4]))
	var r: Array = []
	var s := 1.55
	var px := 0.0
	r.append({"p": Vector2(-0.2, s), "k": 0})
	r.append({"p": Vector2(0.22, s + 0.05), "k": 0})
	var top := w.top - 0.45
	var gap := (top - s) / (n - 1)
	for i in n - 1:
		var last := i == n - 2
		s += gap * (rg.randf_range(0.80, 1.20) if not last else 1.0)
		var side := 1.0 if i % 2 else -1.0
		px = clampf(px * 0.75 + side * rg.randf_range(0.10, 0.55) + rg.randf_range(-0.25, 0.25), -hw + 0.8, hw - 0.8)
		var hard := i / float(n)
		var k := 0
		if not last and (i % 5 != 4 or not lead):
			k = [0, 3, 2, 1][mini(3, int(rg.randf() * (1.6 + 2.6 * hard)))]
		r.append({"p": Vector2(px, minf(s, top)), "k": k})
	var b := Build.new()
	var col := Color(COLS[walls.size() % 4]) if not lead else Color("#ff5a4e")
	for q: Dictionary in r:
		w.hold(b, q["p"].x, q["p"].y, q["k"], col, rg.randf_range(-0.4, 0.4), 1.15)
	# apoios de pé e agarras de outras vias
	for i in n * 2:
		var q := Vector2(rg.randf_range(-hw + 0.3, hw - 0.3), rg.randf_range(0.5, w.top - 0.6))
		w.hold(b, q.x, q.y, 2 if i % 3 else 3, Color("#5a6274") if i % 2 else Color("#7a8294"), rg.randf() * 6.0, 0.7)
	if lead:
		for i in range(3, r.size() - 1, 3):
			var t := w.at(clampf(r[i]["p"].x + 0.45, -hw + 0.3, hw - 0.3), r[i]["p"].y)
			b.color(Color("#d8dce6"), 0.3)
			b.tube([t.origin + t.basis.z * 0.02, t.origin + t.basis.z * 0.05 - Vector3(0, 0.10, 0), t.origin + t.basis.z * 0.05 - Vector3(0, 0.2, 0)], 0.014, 6)
			r[i]["fita"] = t.origin + t.basis.z * 0.06 - Vector3(0, 0.2, 0)
	nd.add_child(b.node())
	if not lead:
		var z: Dictionary = r[r.size() / 2 + 1]
		z["zona"] = true
		var zt := w.at(z["p"].x + 0.38, z["p"].y)
		Stage.label(nd, "ZONA", zt.origin + zt.basis.z * 0.02, 0.17, Color("#101426"), Vector3(0, 0, 0))
	var tt := w.at(r[-1]["p"].x + 0.4, r[-1]["p"].y)
	Stage.label(nd, "TOPO", tt.origin + tt.basis.z * 0.03, 0.2, Color("#101426"))
	walls.append(w)
	routes.append(r)


func _load_prob(i: int) -> void:
	prob = i
	wall = walls[i]
	route = routes[i]
	c = Climber.new(A(), func(x: float, s: float) -> Transform3D: return wall.at(x, s))
	for q: Dictionary in route:
		c.holds.append(q["p"])
	_grab_start()


func _grab_start() -> void:
	c.start(route[0]["p"], route[1]["p"])
	at_i = 1
	hand = 0
	stam = 1.0
	force = 0.0
	load_on = false
	clip_i = 0
	mode = "sobe"
	mt = 0.0


func _begin(i: int) -> void:
	_load_prob(i)
	clock = 100.0 if lead else 50.0
	tries_n = 1
	zone_ok = false
	pts_now = 0.0
	hud.say("GUIADA" if lead else "BOULDER %d DE 3" % (i + 1), "Suba o mais alto que puder" if lead else "Zona vale 10, topo vale 25. Cada queda tira 0,1.", Hud.GOLD, 1.8)


## Impulso certo para a próxima agarra (0..1) e meia largura da faixa.
func _need() -> Vector2:
	var q: Dictionary = route[at_i + 1]
	var d := (q["p"] as Vector2).distance_to(c.h[hand])
	var want := clampf(0.22 + (d - 0.35) * 0.50, 0.22, 0.9)
	var w: float = [0.17, 0.095, 0.105, 0.13][int(q["k"])]
	w *= lerpf(0.72, 1.0, clampf(stam * 1.6, 0, 1)) * byd(1.25, 1.0, 0.82) * ease_k()
	# a via aperta perto do topo; no boulder cada problema é mais fino que o anterior
	w *= lerpf(1.0, 0.60, float(at_i) / route.size()) if lead else 1.0 - 0.17 * attempt - (0.15 if at_i > route.size() - 5 else 0.0)
	return Vector2(want, w)


func _tick(dt: float) -> void:
	mt += dt
	if acting:
		clock -= dt
	match mode:
		"sobe": _climb(dt)
		"cai":
			c.step(dt)
			if lead:
				# a corda segura e balança
				if c.free.is_empty():
					pass
				elif (c.free["t"] as float) > 0.55:
					var v: Vector3 = c.free["v"]
					var anchor := _anchor()
					var d := (c.free["p"] as Vector3) - anchor
					if d.length() > _slack:
						var n := d.normalized()
						v -= n * maxf(v.dot(n), 0.0) * 1.15
						c.free["p"] = anchor + n * _slack
					c.free["v"] = v * (1.0 - 1.4 * dt)
			else:
				var y: float = (c.free["p"] as Vector3).y
				if y <= 0.30:
					(c.free["p"] as Vector3).y = 0.30
					c.free["p"] = Vector3((c.free["p"] as Vector3).x, 0.30, (c.free["p"] as Vector3).z)
					c.free["v"] = Vector3.ZERO
					if mode != "chao":
						mode = "chao"
						mt = 0.0
						Sfx.play("queda", 0.7)
						if draw_anim:
							A().play("queda" if tries_n % 2 else "agachado", {"blend": 0.12, "from": 0.6})
			c.place()
		"chao":
			if acting and mt > 1.3:
				if clock > 6.0 and tries_n < 6:
					tries_n += 1
					_grab_start()
					hud.pop("TENTATIVA %d" % tries_n, Hud.WHITE)
				else:
					_close()
		"topo":
			c.step(dt)
			c.place()
	if acting and clock <= 0.0 and mode in ["sobe", "chao"]:
		hud.pop("TEMPO!", Hud.CORAL)
		_close()
	_rope()
	_cams()


var _slack := 1.5


func _anchor() -> Vector3:
	for i in range(clip_i, 0, -1):
		if route[i].has("fita"):
			return route[i]["fita"]
	return wall.at(0, 3.0).origin


func _climb(dt: float) -> void:
	var held := maxi(int(route[at_i]["k"]), 0)
	var other := maxi(int(route[maxi(at_i - 1, 0)]["k"]), 0)
	var over := maxf(0.0, -wall.at(0, c.body.y).basis.z.y)      # quanto a parede avança
	var moving := c.busy(0) or c.busy(1)
	var drain := (0.012 + 0.030 * over) * (float(COST[held]) + float(COST[other])) * 0.5
	if lead:
		drain *= 1.05
	else:
		drain *= 1.35
	if Ctl.held("b") and not moving and not load_on:
		# descansa: braço solto e magnésio; só vale em agarra boa
		if held == 0 or held == 3:
			stam = minf(1.0, stam + dt * (0.085 if held == 0 else 0.02))
		drain = 0.0 if held == 0 else drain * 0.6
		if fmod(mt, 0.9) < dt and draw_anim:
			Fx.at(chalk, c.world(c.h[1 - hand], 0.2))
	stam = maxf(0.0, stam - drain * dt * (1.15 - 0.3 * float(P()["forca"])) * byd(0.75, 1.0, 1.2))
	c.shake = clampf((0.35 - stam) * 3.0, 0.0, 1.0)
	if at_i < route.size() - 1 and not moving:
		var need := _need()
		if Ctl.held("a") and not load_on and fresh:
			fresh = false
			load_on = true
			force = 0.0
		if load_on:
			force = minf(1.0, force + dt * 1.15)
			if Ctl.up("a") or force >= 1.0:
				load_on = false
				_reach(need)
	if not Ctl.held("a"):
		fresh = true
	c.reach_len = lerpf(c.reach_len, force if load_on else 0.0, 1.0 - exp(-dt * 10.0))
	if stam <= 0.0 and mode == "sobe":
		_fall("OS BRAÇOS CANSARAM")
		return
	c.step(dt)
	c.place()


func _reach(need: Vector2) -> void:
	var q: Dictionary = route[at_i + 1]
	var to: Vector2 = q["p"]
	var dv := (to - c.h[hand]).normalized()
	var aim := Ctl.dir
	var ok_aim: bool = aim.length() < 0.35 or aim.normalized().dot(dv) > 0.30 or Save.opt("alterna")
	var e := absf(force - need.x)
	stam = maxf(0.0, stam - 0.012 - 0.02 * maxf(0.0, force - need.x))
	note("impulso %.2f pedia %.2f folga %.2f mira %s" % [force, need.x, need.y, ok_aim])
	force = 0.0
	if not ok_aim or e > need.y:
		var bad: bool = not ok_aim or e > need.y * 2.3
		if bad and int(q["k"]) != 0 or e > need.y * 3.2 and ok_aim:
			_fall("ERROU A AGARRA")
			return
		stam = maxf(0.0, stam - 0.10)
		hud.pop("NÃO SEGUROU" if ok_aim else "OLHE A DIREÇÃO", Hud.CORAL, Vector2(-1, -1), 0.85)
		c.vel += Vector2(rng.randf_range(-1, 1), -1.8)
		Sfx.play("passo", 0.7, 0.8)
		cam.shake = 0.12
		return
	var far := to.distance_to(c.h[hand])
	dyn = far > 1.25
	c.grab(hand, to, 0.26 + 0.12 * far)
	at_i += 1
	hand = 1 - hand
	Sfx.play("passo", 0.6, 1.1)
	if e < need.y * 0.35:
		stam = minf(1.0, stam + 0.025)
		hud.pop("PERFEITO", Hud.TEAL, Vector2(-1, -1), 0.7)
	if draw_anim:
		Fx.at(chalk, c.world(to, 0.05))
	if q.has("fita"):
		clip_i = at_i
		Sfx.play("ferro", 0.25, 1.6)
	if q.has("zona") and not zone_ok:
		zone_ok = true
		hud.pop("ZONA  +10", Hud.GOLD)
		cheer(0.6)
	elif dyn:
		cheer(0.55)
	if lead:
		pts_now = 100.0 * (at_i - 1) / float(route.size() - 2)
		hype = maxf(hype, 0.3 + 0.6 * pts_now / 100.0)
	note("agarra %d de %d, energia %.2f" % [at_i, route.size() - 1, stam])
	if at_i >= route.size() - 1:
		mode = "topo"
		mt = 0.0
		c.grab(hand, to + Vector2(0.16 if hand == 1 else -0.16, 0.0), 0.35)
		cheer(1.0)
		after(0.8, _close)


func _fall(why: String) -> void:
	if mode != "sobe":
		return
	mode = "cai"
	mt = 0.0
	load_on = false
	var n: Vector3 = wall.at(0, c.body.y).basis.z
	_slack = maxf(1.2, ((c.a.position + Vector3(0, 1.0, 0)) - _anchor()).length() * 1.05) if lead else 0.0
	c.fall(n * 1.1 + Vector3(0, 0.3, 0))
	hud.pop(why, Hud.CORAL)
	Sfx.play("vento_passa", 0.6)
	Sfx.aww(0.7)
	cam.shake = 0.3
	if draw_anim:
		A().set_rig({"hip": Vector3(0, A().hip_h, 0), "rot": Vector3(-14, 0, 0), "spine": Vector3(16, 0, 0), "al": Vector3(110, 35, 0), "ar": Vector3(95, 40, 0), "el": 35.0, "er": 40.0, "tl": Vector3(55, 14, 0), "tr": Vector3(35, 12, 0), "kl": 60.0, "kr": 45.0}, 0.2)
	if lead:
		after(1.6, _close)


func score() -> float:
	if lead:
		return pts_now
	if mode == "topo":
		return 25.0 - 0.1 * (tries_n - 1)
	return 10.0 - 0.1 * (tries_n - 1) if zone_ok else 0.0


func _close() -> void:
	if not acting:
		return
	done(snappedf(score(), 0.1), "Topo!" if mode == "topo" else ("Agarra %d" % (at_i - 1) if lead else ("Zona" if zone_ok else "Sem pontos")))


func rival_mark(i: int) -> float:
	var u := clampf((power(i) - 0.35) / 0.65, 0.0, 1.05)
	if lead:
		return snappedf(clampf(lerpf(float(span[0]), float(span[1]), u) + rng.randfn(-4.0, 9.0), 14.0, 100.0), 0.1)
	var r := rng.randf()
	var k := rng.randi_range(0, 3)
	if r < 0.32 + 0.62 * u - 0.12 * attempt:
		return 25.0 - 0.1 * k
	return 10.0 - 0.1 * k if r < 0.93 else 0.0


# ------------------------------------------------------------------ corda, câmera, placar e robô

func _rope() -> void:
	if not lead or not draw_anim:
		return
	var hip := A().global_transform * Vector3(0, A().hip_h, 0.12)
	var an := _anchor()
	ClimbWall.span(rope, hip, an)
	ClimbWall.span(rope2, an, Vector3(1.6, 0.9, 3.0))


func _cams() -> void:
	var p := c.world(c.body, 0.0)
	mark.visible = phase == "play" and acting and mode == "sobe" and at_i < route.size() - 1
	if mark.visible:
		var tt: Transform3D = wall.at(route[at_i + 1]["p"].x, route[at_i + 1]["p"].y)
		mark.transform = Transform3D(tt.basis.scaled(Vector3.ONE * (1.0 + 0.08 * sin(t * 6.0))), tt.origin + tt.basis.z * 0.10)
	if mode in ["cai", "chao"]:
		var q := A().global_position + Vector3(0, 0.9, 0)
		cam.to(Vector3(q.x + 1.2, maxf(1.6, q.y + 0.2), q.z + (6.0 if lead else 5.0)), q, 44, 3.0)
		return
	var side := 1.6 * sin(t * 0.12 + prob)
	if lead:
		cam.to(Vector3(p.x * 0.6 + side + 1.6, maxf(1.7, p.y - 0.5), p.z + 5.0), p + Vector3(0, 0.75, 0), 46, 3.0)
	else:
		cam.to(Vector3(p.x + side + 0.8, maxf(1.6, p.y * 0.6 + 0.8), p.z * 0.4 + 5.4), Vector3(p.x, p.y + 0.55, p.z), 46, 3.0)


func _chase() -> Array:
	return []


func _intro_cam(u: float) -> void:
	if lead:
		cam.to(Vector3(lerpf(7, 2.5, u), lerpf(13, 2.0, u), lerpf(14, 7, u)), Vector3(0, lerpf(10, 2.2, u), 1), 46, 2.4)
	else:
		cam.to(Vector3(lerpf(8, -6, u), lerpf(4.5, 2.0, u), lerpf(12, 6.5, u)), Vector3(lerpf(3, -6.4, u), 2.0, 0), 46, 2.4)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	draw_board(h)
	if phase != "play" or not acting:
		return
	h.clock(Sport.fmt_time(maxf(clock, 0.0), 0), ("Agarra %d de %d" % [maxi(at_i - 1, 0), route.size() - 2]) if lead else "Tentativa %d" % tries_n, h.W * 0.5)
	if mode != "sobe":
		return
	var x := h.W * 0.5
	h.bar(Rect2(x - 160, h.H - 112, 320, 16), stam, Hud.TEAL if stam > 0.35 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Força nos braços")
	if at_i < route.size() - 1:
		var need := _need()
		h.bar(Rect2(x - 160, h.H - 168, 320, 20), force, Hud.GOLD, Vector2(need.x - need.y, need.x + need.y), Vector2(need.x - need.y * 0.35, need.x + need.y * 0.35), "Impulso para %s" % NAMES[int(route[at_i + 1]["k"])])
	h.hint("{dir} aponta para a agarra  ·  segure {a} e solte na faixa  ·  {b} descansa no agarrão", h.H - 50, 23)


func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	_bt += dt
	if mode != "sobe" or at_i >= route.size() - 1 or not acting:
		return
	var q: Vector2 = route[at_i + 1]["p"]
	Ctl.bot_dir = (q - c.h[hand]).normalized()
	var good: bool = int(route[at_i]["k"]) == 0
	if good and stam < 0.8 and not load_on and lead and clock > 25.0:
		Ctl.bot_btn["b"] = true
		return
	var need := _need()
	if load_on or Ctl.held("a") and fresh:
		Ctl.bot_btn["a"] = force < need.x + rng.randfn(0.0, 0.052 + need.y * 0.14 * (1.3 - float(P()["forca"])))
	else:
		Ctl.bot_btn["a"] = _bt > 0.35 and not c.busy(0) and not c.busy(1)
		if Ctl.bot_btn["a"]:
			_bt = 0.0
