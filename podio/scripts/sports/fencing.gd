extends Duel
## Esgrima (espada): distância, afundo, parada e resposta. Cinco toques.

const TO_WIN := 5
const BASE := {"hip": Vector3(0, 0.80, 0.0), "rot": Vector3(0, 48, 0), "spine": Vector3(4, 0, 0), "head": Vector3(0, -44, 0), "hr": Vector3(-0.06, 1.10, 0.52), "hrp": Vector3(-0.5, -1, 0), "hrf": Vector3(0.1, 0, 1), "hrn": Vector3(1, -0.3, 0), "al": Vector3(-35, 62, 0), "el": 100.0,
	"fr": Vector3(-0.02, 0.085, 0.30), "fl": Vector3(0.06, 0.085, -0.30), "frf": Vector3(0, 0, 1), "flf": Vector3(1, 0, 0.1), "frp": Vector3(0, 0, 1), "flp": Vector3(1, 0, 0.3), "bl": Vector3(0.06, 0.10, 1)}
const EXT := {"hip": Vector3(0, 0.78, 0.10), "rot": Vector3(0, 55, 0), "spine": Vector3(6, 0, 0), "head": Vector3(0, -50, 0), "hr": Vector3(-0.02, 1.32, 0.86), "hrp": Vector3(-0.5, -1, 0), "hrf": Vector3(0, 0, 1), "hrn": Vector3(1, -0.3, 0), "al": Vector3(-35, 62, 0), "el": 90.0,
	"fr": Vector3(-0.02, 0.18, 0.50), "fl": Vector3(0.06, 0.085, -0.30), "frf": Vector3(0, 0.4, 1), "flf": Vector3(1, 0, 0.1), "frp": Vector3(0, 0, 1), "flp": Vector3(1, 0, 0.3), "bl": Vector3(0, 0.0, 1)}
const LUNGE := {"hip": Vector3(0, 0.54, 0.46), "rot": Vector3(0, 62, 0), "spine": Vector3(10, 0, 0), "head": Vector3(0, -56, 0), "hr": Vector3(0.0, 1.16, 1.28), "hrp": Vector3(-0.5, -1, 0), "hrf": Vector3(0, 0, 1), "hrn": Vector3(1, -0.3, 0), "al": Vector3(-50, 40, 0), "el": 8.0,
	"fr": Vector3(-0.02, 0.085, 0.98), "fl": Vector3(0.06, 0.085, -0.30), "frf": Vector3(0, 0, 1), "flf": Vector3(1, 0, 0.1), "frp": Vector3(0, 0, 1), "flp": Vector3(1, 0, 0.3), "bl": Vector3(0, 0.0, 1)}
const PARRY := {"hip": Vector3(0, 0.80, -0.06), "rot": Vector3(0, 46, 0), "spine": Vector3(0, 0, 0), "head": Vector3(0, -42, 0), "hr": Vector3(0.12, 1.12, 0.40), "hrp": Vector3(-0.5, -1, 0), "hrf": Vector3(0.1, 0.3, 1), "hrn": Vector3(1, -0.3, 0), "al": Vector3(-35, 62, 0), "el": 100.0,
	"fr": Vector3(-0.02, 0.085, 0.24), "fl": Vector3(0.06, 0.085, -0.34), "frf": Vector3(0, 0, 1), "flf": Vector3(1, 0, 0.1), "frp": Vector3(0, 0, 1), "flp": Vector3(1, 0, 0.3), "bl": Vector3(0.35, 0.75, 1)}

var F: Array = []
var st := "espera"
var st_t := 0.0
var clock := 90.0
var lamps: Array = []
var fx: GPUParticles3D
var lit := [0.0, 0.0]


func _setup() -> void:
	hype_base = 0.25
	intro_len = 5.0
	_split()
	Stage.sky(self, "interno", 60)
	Stage.arena(self, 15, 9, 16, {"seat": Color("#3b2a8a"), "seat2": Color("#2457c8"), "fill": 0.85})
	Stage.ground(self, "liso", Vector2(32, 20), Vector3.ZERO, {"col": Color("#1b2244"), "col2": Color("#1b2244")})
	var b := Build.new()
	b.color(Stage.NAVY, 0.6)
	b.box(Vector3(0, 0.14, 0), Vector3(18.6, 0.28, 3.4))
	b.color(Stage.CORAL, 0.5)
	b.box(Vector3(0, 0.284, 0), Vector3(18.6, 0.01, 3.4))
	b.color(Color("#c9ced8"), 0.35)
	b.box(Vector3(0, 0.292, 0), Vector3(14.0, 0.012, 1.7))
	add_child(b.node())
	var L: Array = []
	for x: float in [-7.0, -5.0, -2.0, 0.0, 2.0, 5.0, 7.0]:
		L.append(["l", x, -0.85, x, 0.85])
	Stage.lines(self, L, 0.06, Color("#1b2244"), 0.302)
	Stage.label(self, "PÓDIO 2028", Vector3(0, 0.29, 1.3), 0.45, Color.WHITE, Vector3(-90, 0, 0))
	for i in 2:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.4, 0.55, 0.3)
		m.mesh = bm
		m.position = Vector3(-1.1 if i == 0 else 1.1, 0.75, -2.4)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color("#30343f")
		sm.emission_enabled = true
		sm.emission = Color("#ff2a2a") if i == 0 else Color("#2aff5a")
		sm.emission_energy_multiplier = 0.0
		m.material_override = sm
		add_child(m)
		lamps.append(sm)
	fx = Fx.burst(self, "faisca", 24)
	for i in 2:
		_equip(home[0] if i == 0 else away[0], i)
	_reset()


func _equip(a: Athlete, i: int) -> void:
	Gear.helmet(a, "esgrima")
	var b := Build.new()
	b.color(Color("#c8ccd6"), 0.2)
	b.tube([Vector3(0, 0, 0.0), Vector3(0, 0, 0.5), Vector3(0, 0, 0.90)], [0.006, 0.0045, 0.003], 6)
	b.lathe(Vector3.ZERO, [], 4) if false else null
	b.color(Color("#d8dce6"), 0.2)
	b.ball(Vector3(0, 0, 0.03), 0.06, 14, Vector3(1, 1, 0.45))
	b.color(Color("#d8303a") if i == 0 else Color("#2a9a4a"), 0.6)
	b.cyl(Vector3(0, 0, 0.0), Vector3(0, -0.01, -0.12), 0.014, 8)
	var n := b.node()
	a.add_child(n)
	a.set_meta("arma", n)
	a.grip = [0.2, 1.0]


func _swapped() -> void:
	_equip(away[0], 1)
	_reset()


func _reset() -> void:
	F = []
	for i in 2:
		F.append({"a": home[0] if i == 0 else away[0], "x": -2.0 if i == 0 else 2.0, "v": 0.0, "st": "livre", "t": 0.0, "ph": 0.0, "hit": false, "mv": 0.0, "k": 0.0, "par": 0.0, "think": 0.8, "resp": 0.0, "flecha": false})
	_pose()


func _match() -> void:
	clock = 90.0
	_reset()
	_engarde()


func _engarde() -> void:
	st = "guarda"
	st_t = 0.0
	for i in 2:
		F[i]["x"] = -2.0 if i == 0 else 2.0
		F[i]["st"] = "livre"
		F[i]["t"] = 0.0
		F[i]["v"] = 0.0
		F[i]["mv"] = 0.0
		F[i]["k"] = 0.0
	hud.pop("EM GUARDA", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.34), 1.3)


func _tick(dt: float) -> void:
	st_t += dt
	for i in 2:
		lit[i] = maxf(0.0, lit[i] - dt)
		(lamps[i] as StandardMaterial3D).emission_energy_multiplier = 5.0 if lit[i] > 0.0 else 0.0
	match st:
		"guarda":
			if st_t > 1.0:
				st = "luta"
				Sfx.play("apito", 0.3)
				hud.pop("ALLEZ!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.34), 1.3)
		"luta":
			clock -= dt
			_player()
			_ai(dt)
			for i in 2:
				_move(i, dt)
			_hits()
			if clock <= 0.0 and st == "luta":
				st = "fim"
				var win: bool = pts[0] > pts[1] or (pts[0] == pts[1] and rng.randf() < 0.5)
				_finish_m(win)
		"toque":
			for i in 2:
				_move(i, dt)
			if st_t > 0.35:
				slow = 1.0
			if st_t > 1.7:
				if maxi(pts[0], pts[1]) >= TO_WIN:
					st = "fim"
					_finish_m(pts[0] > pts[1])
				else:
					_engarde()
	_pose()
	_cams()


func _finish_m(win: bool) -> void:
	var a: Athlete = F[0 if win else 1]["a"]
	(a.get_meta("arma") as Node3D).visible = false
	a.play("comemorar_pulo", {"blend": 0.3})
	F[0 if win else 1]["st"] = "festa"
	over(win, "%d a %d" % [pts[0], pts[1]])
	after(3.0, func() -> void: (home[0].get_meta("arma") as Node3D).visible = true)


func _act(i: int, k: String) -> void:
	var f: Dictionary = F[i]
	if f["st"] != "livre":
		return
	f["st"] = k
	f["t"] = 0.0
	f["hit"] = false
	if k == "parada":
		Sfx.play("vento_passa", 0.3, 1.8)
	else:
		Sfx.play("passo", 0.5)


func _player() -> void:
	F[0]["mv"] = Ctl.dir.x
	if Ctl.hit("a"):
		_act(0, "afundo")
	if Ctl.hit("b"):
		_act(0, "parada")
	if Ctl.hit("x"):
		_act(0, "flecha")


func _gap() -> float:
	return float(F[1]["x"]) - float(F[0]["x"])


func _ai(dt: float) -> void:
	var f: Dictionary = F[1]
	var o: Dictionary = F[0]
	var L := lv()
	f["think"] = float(f["think"]) - dt
	var g := _gap()
	if o["st"] in ["afundo", "flecha"] and not o.has("visto"):
		o["visto"] = 1
		if g < 2.7 and rng.randf() < 0.18 + 0.5 * L * byd(0.6, 0.85, 1.05):
			f["reage"] = byd(0.22, 0.15, 0.10) + rng.randf() * 0.05
	if o["st"] == "livre":
		o.erase("visto")
	if f.has("reage"):
		f["reage"] = float(f["reage"]) - dt
		if float(f["reage"]) <= 0.0:
			f.erase("reage")
			if rng.randf() < 0.6:
				_act(1, "parada")
			else:
				f["mv"] = 1.0
				f["think"] = 0.3
	if float(f["resp"]) > 0.0 and f["st"] == "livre":
		_act(1, "afundo")
		f["resp"] = 0.0
	if float(f["think"]) > 0.0 or f["st"] != "livre":
		return
	f["think"] = rng.randf_range(0.12, 0.45) * lerpf(1.5, 0.8, L)
	var want := 2.55
	if o["st"] == "presa" and g < 2.5:
		_act(1, "afundo")
	elif g > want + 0.5:
		f["mv"] = -1.0
	elif g < 1.7:
		f["mv"] = 1.0
	else:
		f["mv"] = [-1.0, -0.6, 1.0, 0.0, 0.7][rng.randi() % 5]
	if g < 2.42 and rng.randf() < 0.24 + 0.34 * L:
		_act(1, "afundo")
	elif g < 3.1 and rng.randf() < 0.03 + 0.05 * L:
		_act(1, "flecha")
	elif g < 2.4 and rng.randf() < 0.08:
		_act(1, "parada")


func _move(i: int, dt: float) -> void:
	var f: Dictionary = F[i]
	var s := 1.0 if i == 0 else -1.0
	f["t"] = float(f["t"]) + dt
	f["resp"] = maxf(0.0, float(f["resp"]) - dt)
	var tt: float = f["t"]
	match f["st"]:
		"livre":
			var mv: float = f["mv"]
			var sp := 1.55 if mv * s > 0.0 else 1.35
			f["v"] = lerpf(float(f["v"]), mv * sp, 1.0 - exp(-dt * 10.0))
			f["k"] = move_toward(float(f["k"]), 0.0, dt * 6.0)
			f["ph"] = float(f["ph"]) + float(f["v"]) * s * dt * 1.9
		"afundo":
			f["v"] = lerpf(float(f["v"]), 0.0, dt * 8.0)
			f["k"] = smoothstep(0.0, 0.20, tt) if tt < 0.42 else 1.0 - smoothstep(0.42, 0.80, tt)
			if tt > 0.80:
				f["st"] = "livre"
		"flecha":
			f["v"] = s * (4.4 if tt > 0.16 and tt < 0.62 else 0.3)
			f["k"] = smoothstep(0.08, 0.26, tt) * 0.62 if tt < 0.7 else 0.62 * (1.0 - smoothstep(0.7, 1.15, tt))
			if tt > 1.15:
				f["st"] = "livre"
		"parada":
			f["v"] = lerpf(float(f["v"]), -s * 0.5, dt * 8.0)
			if tt > 0.42:
				f["st"] = "livre"
		"presa":
			f["v"] = lerpf(float(f["v"]), 0.0, dt * 8.0)
			f["k"] = maxf(0.0, 1.0 - tt / 0.75)
			if tt > 0.75:
				f["st"] = "livre"
	f["x"] = clampf(float(f["x"]) + float(f["v"]) * dt, -7.6, 7.6)
	if _gap() < 1.0:
		var c := (float(F[0]["x"]) + float(F[1]["x"])) * 0.5
		F[0]["x"] = c - 0.5
		F[1]["x"] = c + 0.5
	# recuou para fora da pista
	if st == "luta" and absf(float(f["x"])) > 7.2 and signf(float(f["x"])) == -s:
		_point(1 - i, "SAIU DA PISTA")


func _reach_k(f: Dictionary) -> float:
	return 0.62 + 0.90 + 1.05 * float(f["k"])


func _hits() -> void:
	if st != "luta":
		return
	var g := _gap()
	var got := [false, false]
	for i in 2:
		var f: Dictionary = F[i]
		var o: Dictionary = F[1 - i]
		if not f["st"] in ["afundo", "flecha"] or f["hit"]:
			continue
		var tt: float = f["t"]
		if tt < 0.12 or tt > (0.40 if f["st"] == "afundo" else 0.66):
			continue
		if _reach_k(f) - 0.10 >= g:
			f["hit"] = true
			if o["st"] == "parada" and float(o["t"]) < byd(0.36, 0.30, 0.26):
				f["st"] = "presa"
				f["t"] = 0.0
				o["st"] = "livre"
				o["resp"] = 0.55
				Sfx.play("esgrima", 0.8)
				Fx.at(fx, Vector3((float(F[0]["x"]) + float(F[1]["x"])) * 0.5, 1.5, 0))
				hud.pop("PAROU!" if 1 - i == 0 else "ELE PAROU!", Hud.TEAL if i == 1 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.34), 1.1)
			else:
				got[i] = true
	if got[0] or got[1]:
		# toque duplo se o outro também estava chegando
		for i in 2:
			if not got[i] and F[i]["st"] == "afundo" and not F[i]["hit"] and float(F[i]["t"]) > 0.08 and float(F[i]["t"]) < 0.30 and g < 2.5:
				got[i] = true
		if got[0] and got[1]:
			_point(2, "TOQUE DUPLO")
		else:
			_point(0 if got[0] else 1, "TOQUE!")


func _point(i: int, txt: String) -> void:
	st = "toque"
	st_t = 0.0
	slow = 0.35
	for k in 2:
		if i == 2 or i == k:
			pts[k] += 1
			lit[k] = 1.6
	if i == 2 and pts[0] == TO_WIN and pts[1] == TO_WIN:
		pts[0] -= 1
		pts[1] -= 1
	Sfx.play("buzina", 0.6)
	Sfx.play("esgrima", 0.6)
	hud.pop(txt, Hud.GOLD if i != 1 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.32), 1.7)
	cheer(0.6 if i != 1 else 0.35)


func _pose() -> void:
	for i in 2:
		var f: Dictionary = F[i]
		var a: Athlete = f["a"]
		var s := 1.0 if i == 0 else -1.0
		a.position = Vector3(f["x"], 0.30, 0)
		a.rotation.y = PI / 2 * s
		if f["st"] == "festa":
			continue
		var k: float = f["k"]
		var r := Athlete.sample_keys([[0.0, BASE], [0.4, EXT], [1.0, LUNGE]], k)
		if f["st"] == "parada":
			r = Moves.mix(r, PARRY, sin(clampf(float(f["t"]) / 0.42, 0, 1) * PI) ** 0.5)
		elif f["st"] == "flecha":
			var w := sin(clampf(float(f["t"]) / 1.0, 0, 1) * PI)
			r["spine"] = Vector3(26.0 * w, 0, 0)
			f["ph"] = float(f["ph"]) + absf(float(f["v"])) * 0.02
		# passos: cada pé avança em metade do ciclo
		var ph := fposmod(float(f["ph"]), 1.0)
		var amp := clampf(absf(float(f["v"])) / 1.5, 0, 1) * 0.16 * (1.0 - k)
		var fr: Vector3 = r["fr"]
		var fl: Vector3 = r["fl"]
		var pa := fposmod(ph, 1.0)
		var pb := fposmod(ph + 0.55, 1.0)
		fr += Vector3(0, maxf(0, sin(pa * TAU)) * amp * 0.45, -cos(pa * TAU) * amp)
		fl += Vector3(0, maxf(0, sin(pb * TAU)) * amp * 0.45, -cos(pb * TAU) * amp)
		r["fr"] = fr
		r["fl"] = fl
		r["hip"] = (r["hip"] as Vector3) + Vector3(0, sin(t * 5.0 + i * 2) * 0.008, 0)
		var hs := a.hip_h / 0.95
		for n: String in ["hip", "hr", "fl", "fr"]:
			r[n] = (r[n] as Vector3) * hs
		a.set_rig(r, 0.05)
		var w3: Node3D = a.get_meta("arma")
		var d := (r["bl"] as Vector3).normalized()
		if f["st"] == "presa":
			d = Vector3(-0.5, 0.6, 1).normalized()
		var x := Vector3.UP.cross(d).normalized()
		w3.transform = Transform3D(Basis(x, d.cross(x), d), r["hr"])


func _intro_cam(u: float) -> void:
	cam.to(Vector3(-3.0 + u, 1.9, 4.4), Vector3(0, 1.2, 0), 42, 3.0)
	_pose()


func _cams() -> void:
	var c := (float(F[0]["x"]) + float(F[1]["x"])) * 0.5
	var g := _gap()
	if st == "toque" and st_t < 1.2:
		cam.to(Vector3(c + 1.1, 1.65, 3.4 + g * 0.4), Vector3(c, 1.25, 0), 38, 5.0)
	else:
		cam.to(Vector3(c, 1.95, 4.9 + maxf(0, g - 3.0) * 0.9), Vector3(c, 1.12, 0), 36, 4.0)


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	var m := maxf(0.0, clock) * 2.0
	h.score(P(), foe_p(), str(pts[0]), str(pts[1]), "%d:%02d" % [int(m) / 60, int(m) % 60], NAMES[stage])
	for i in 2:
		if lit[i] > 0.0:
			h.rect(Rect2(h.W * 0.5 - 500 if i == 0 else h.W * 0.5 + 60, 130, 440, 18), Color("#ff3a3a") if i == 0 else Color("#3aff6a"), 9)
	if st == "luta" and float(F[0]["resp"]) > 0.0:
		h.hint("RESPONDA AGORA: {a}", h.H - 120, 32)
	h.hint("{left}{right} distância  ·  {a} afundo  ·  {b} parada  ·  {x} flecha", h.H - 46, 24)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if st != "luta":
		return
	var g := _gap()
	Ctl.bot_dir.x = 1.0 if g > 2.7 else (-1.0 if g < 2.1 else sin(t * 3.0))
	if float(F[0]["resp"]) > 0.0 or F[1]["st"] == "presa":
		Ctl.bot_btn["a"] = true
	elif F[1]["st"] == "afundo" and float(F[1]["t"]) > 0.08 and int(t * 5) % 2 == 0:
		Ctl.bot_btn["b"] = true
	elif g < 2.35 and int(t * 60) % 40 == 0:
		Ctl.bot_btn["a"] = true
