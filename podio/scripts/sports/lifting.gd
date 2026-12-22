extends FieldEvent
## Levantamento de peso: dois arrancos e dois arremessos. Vale a soma das melhores marcas.
## Escolher o peso, puxar alternando, acertar a entrada e equilibrar até as luzes brancas.

const PLATES := [[25.0, "#d8303a", 0.225, 0.064], [20.0, "#2a5ad0", 0.225, 0.054], [15.0, "#f0c020", 0.225, 0.042], [10.0, "#2a9a4a", 0.225, 0.034], [5.0, "#f2f2f2", 0.115, 0.027], [2.5, "#d8303a", 0.095, 0.02], [1.0, "#2a9a4a", 0.07, 0.016]]
# largura da pegada: arranco 0.42, arremesso 0.27
const START := {"hip": Vector3(0, 0.50, -0.24), "spine": Vector3(44, 0, 0), "head": Vector3(-34, 0, 0), "h": Vector2(0.235, 0.12), "fl": Vector3(0.13, 0.085, 0), "fr": Vector3(-0.13, 0.085, 0), "flf": Vector3(0.35, 0, 1), "frf": Vector3(-0.35, 0, 1), "flp": Vector3(0.5, 0, 1), "frp": Vector3(-0.5, 0, 1)}
const KNEE := {"hip": Vector3(0, 0.72, -0.30), "spine": Vector3(50, 0, 0), "head": Vector3(-34, 0, 0), "h": Vector2(0.52, 0.10), "fl": Vector3(0.13, 0.085, 0), "fr": Vector3(-0.13, 0.085, 0), "flf": Vector3(0.35, 0, 1), "frf": Vector3(-0.35, 0, 1), "flp": Vector3(0.5, 0, 1), "frp": Vector3(-0.5, 0, 1)}
const POWER := {"hip": Vector3(0, 0.90, -0.04), "spine": Vector3(8, 0, 0), "head": Vector3(-10, 0, 0), "h": Vector2(0.84, 0.13), "fl": Vector3(0.13, 0.085, 0), "fr": Vector3(-0.13, 0.085, 0), "flf": Vector3(0.35, 0, 1), "frf": Vector3(-0.35, 0, 1), "flp": Vector3(0.5, 0, 1), "frp": Vector3(-0.5, 0, 1)}
const EXTEND := {"hip": Vector3(0, 1.04, 0.05), "spine": Vector3(-8, 0, 0), "head": Vector3(8, 0, 0), "h": Vector2(1.14, 0.17), "sh": Vector2(18, 18), "fl": Vector3(0.13, 0.17, -0.02), "fr": Vector3(-0.13, 0.17, -0.02), "flf": Vector3(0.3, -0.7, 0.8), "frf": Vector3(-0.3, -0.7, 0.8), "flp": Vector3(0.5, 0, 1), "frp": Vector3(-0.5, 0, 1)}
const SQUAT_OH := {"hip": Vector3(0, 0.40, -0.12), "spine": Vector3(22, 0, 0), "head": Vector3(-14, 0, 0), "h": Vector2(1.42, 0.0), "sh": Vector2(24, 24), "fl": Vector3(0.23, 0.085, 0), "fr": Vector3(-0.23, 0.085, 0), "flf": Vector3(0.6, 0, 1), "frf": Vector3(-0.6, 0, 1), "flp": Vector3(0.9, 0, 1), "frp": Vector3(-0.9, 0, 1)}
const STAND_OH := {"hip": Vector3(0, 0.95, 0), "spine": Vector3(2, 0, 0), "head": Vector3(0, 0, 0), "h": Vector2(1.96, 0.0), "sh": Vector2(24, 24), "fl": Vector3(0.19, 0.085, 0), "fr": Vector3(-0.19, 0.085, 0), "flf": Vector3(0.45, 0, 1), "frf": Vector3(-0.45, 0, 1), "flp": Vector3(0.5, 0, 1), "frp": Vector3(-0.5, 0, 1)}
const SQUAT_FR := {"hip": Vector3(0, 0.40, -0.10), "spine": Vector3(14, 0, 0), "head": Vector3(-8, 0, 0), "h": Vector2(0.93, 0.17), "hp": Vector3(0.35, -0.1, 1.0), "fl": Vector3(0.23, 0.085, 0), "fr": Vector3(-0.23, 0.085, 0), "flf": Vector3(0.6, 0, 1), "frf": Vector3(-0.6, 0, 1), "flp": Vector3(0.9, 0, 1), "frp": Vector3(-0.9, 0, 1)}
const STAND_FR := {"hip": Vector3(0, 0.95, 0), "spine": Vector3(0, 0, 0), "head": Vector3(-4, 0, 0), "h": Vector2(1.44, 0.15), "hp": Vector3(0.35, -0.3, 1.0), "fl": Vector3(0.17, 0.085, 0), "fr": Vector3(-0.17, 0.085, 0), "flf": Vector3(0.45, 0, 1), "frf": Vector3(-0.45, 0, 1), "flp": Vector3(0.5, 0, 1), "frp": Vector3(-0.5, 0, 1)}
const DIP := {"hip": Vector3(0, 0.80, 0), "spine": Vector3(0, 0, 0), "head": Vector3(-4, 0, 0), "h": Vector2(1.29, 0.15), "hp": Vector3(0.35, -0.3, 1.0), "fl": Vector3(0.17, 0.085, 0), "fr": Vector3(-0.17, 0.085, 0), "flf": Vector3(0.45, 0, 1), "frf": Vector3(-0.45, 0, 1), "flp": Vector3(0.6, 0, 1), "frp": Vector3(-0.6, 0, 1)}
const SPLIT := {"hip": Vector3(0, 0.74, 0.02), "spine": Vector3(0, 0, 0), "head": Vector3(0, 0, 0), "h": Vector2(1.77, 0.02), "sh": Vector2(24, 24), "fl": Vector3(0.14, 0.085, 0.42), "fr": Vector3(-0.14, 0.17, -0.48), "flf": Vector3(0.05, 0, 1), "frf": Vector3(-0.1, -0.7, 0.8), "flp": Vector3(0.2, 0, 1), "frp": Vector3(-0.2, -0.3, 1)}

var bar: Node3D
var st := "espera"
var st_t := 0.0
var weight := 100
var cap := Vector2(150, 185)       # limite do atleta: arranco e arremesso
var force := 0.0
var rise := 0.0
var last_side := 0
var ring := -1.0
var ring_q := 0.0
var lean := 0.0
var leanv := 0.0
var hold_t := 0.0
var seq: Array = []                # [tempo, pose]
var seq_t := 0.0
var drop := false
var dv := Vector3.ZERO
var lights: Array = []
var ok := false
var fx: GPUParticles3D
var shown := {}


func _setup() -> void:
	tries = 4
	unit = "kg"
	dec = 0
	quiet = true
	wait_len = 3.2
	hype_base = 0.2
	intro_len = 5.0
	var c: Array = ev["p"]["limites"]
	var f := float(P()["forca"])
	cap = Vector2(lerpf(c[0], c[1], f), lerpf(c[2], c[3], f))
	Stage.arena(self, 17, 12, 16, {"open": [2], "height": 14.0, "seat": Color("#7a4bd8"), "seat2": Color("#ff5a4f")})
	Stage.sky(self, "interno", 180)
	Stage.ground(self, "concreto", Vector2(36, 26), Vector3.ZERO, {"col": Color("#2c3558"), "col2": Color("#283050")})
	var b := Build.new()
	b.color(Stage.NAVY, 0.7)
	b.box(Vector3(0, -0.02, 0), Vector3(12, 1.0, 9), Basis())
	add_child(b.node())
	Stage.ground(self, "madeira", Vector2(4, 4), Vector3(0, 0.49, 0))
	b = Build.new()
	b.color(Stage.TEAL, 0.6)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(2.03 * s, 0.49, 0), Vector3(0.06, 0.04, 4.1))
		b.box(Vector3(0, 0.49, 2.03 * s), Vector3(4.1, 0.04, 0.06))
	b.color(Stage.NAVY, 0.7)
	b.box(Vector3(0, 3.2, -5.6), Vector3(13, 5.6, 0.3))
	b.color(Stage.CORAL, 0.6)
	b.box(Vector3(0, 0.55, -5.4), Vector3(13, 0.12, 0.12))
	add_child(b.node())
	Stage.label(self, "PÓDIO", Vector3(0, 4.3, -5.42), 1.5, Color.WHITE)
	Stage.label(self, "LEVANTAMENTO DE PESO", Vector3(0, 3.0, -5.42), 0.55, Stage.GOLD)
	Stage.boards(self, Vector3(-8, 0, 6.5), Vector3(8, 0, 6.5), 0.8, 0)
	for i in ath.size():
		if i != me:
			ath[i].visible = false
	A().position = Vector3(0, 0.49, 0)
	fx = Fx.burst(self, "magnesio", 30)
	add_to_group("x")


func _make_bar(w: int) -> void:
	if bar != null:
		bar.queue_free()
	var b := Build.new()
	b.color(Color("#c8ccd6"), 0.25)
	b.cyl(Vector3(-0.66, 0, 0), Vector3(0.66, 0, 0), 0.014, 10)
	var left := (w - 25) / 2.0
	for s: float in [-1.0, 1.0]:
		b.color(Color("#b8bcc8"), 0.25)
		b.cyl(Vector3(0.655 * s, 0, 0), Vector3(1.09 * s, 0, 0), 0.025, 12)
		b.cyl(Vector3(0.65 * s, 0, 0), Vector3(0.68 * s, 0, 0), 0.04, 12)
		var x := 0.685
		var r := left
		for p: Array in PLATES:
			while r >= float(p[0]) - 0.01 and x < 1.03:
				r -= float(p[0])
				var th: float = p[3]
				b.color(Color(str(p[1])), 0.55)
				b.cyl(Vector3(x * s, 0, 0), Vector3((x + th) * s, 0, 0), p[2], 30)
				if float(p[2]) > 0.2:
					b.color(Color("#d0d4dc"), 0.3)
					b.cyl(Vector3((x - 0.001) * s, 0, 0), Vector3((x + th + 0.002) * s, 0, 0), 0.075, 20)
				x += th + 0.002
		b.color(Color("#e8e8ee"), 0.25)
		b.cyl(Vector3(x * s, 0, 0), Vector3((x + 0.05) * s, 0, 0), 0.05, 14)
	bar = b.node()
	A().add_child(bar)


func _jerk() -> bool:
	return attempt >= tries / 2


func _limit() -> float:
	return cap.y if _jerk() else cap.x


func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(-3.4, -1.9, u), 1.7, lerpf(4.6, 3.6, u)), Vector3(0, 1.4, 0), 40, 3.0)


func _begin(n: int) -> void:
	st = "escolha"
	st_t = 0.0
	drop = false
	lights = []
	force = 0.0
	rise = 0.0
	ring = -1.0
	lean = 0.0
	leanv = 0.0
	hold_t = 0.0
	var first := n % (tries / 2) == 0
	if first:
		weight = int(_limit() * 0.93)
	elif marks[me][-1] > 0:
		weight = int(marks[me][-1]) + 3
	else:
		weight = int(marks[me][-1]) if marks[me][-1] > 0 else weight
	_make_bar(weight)
	seq = [[0.0, START]]
	seq_t = 0.0
	if first:
		hud.say("ARREMESSO" if _jerk() else "ARRANCO", "Duas tentativas", Hud.GOLD, 2.0)
	Sfx.loop("", 0.0) if false else null
	_apply(START)
	cam.cut(Vector3(-2.6, 1.5, 4.0), Vector3(0, 1.2, 0), 40)


func _apply(r0: Dictionary) -> void:
	var a := A()
	var k := a.hip_h / 0.95
	var r := r0.duplicate()
	var h: Vector2 = r["h"]
	var w := 0.27 if _jerk() else 0.42
	var c := Vector3(lean * 0.12, h.y * k, h.x * 0.0)
	c = Vector3(lean * 0.10, h.x * k, h.y)
	for n: String in ["hip", "fl", "fr"]:
		r[n] = (r[n] as Vector3) * k
	r["hip"] = (r["hip"] as Vector3) + Vector3(lean * 0.05, 0, 0)
	r["spine"] = (r["spine"] as Vector3) + Vector3(0, 0, -lean * 8.0)
	var tilt := lean * 0.10
	r["hl"] = c + Vector3(w, tilt * w, 0)
	r["hr"] = c + Vector3(-w, -tilt * w, 0)
	r["hlp"] = r.get("hp", Vector3(0.8, 0.2, -0.3 if h.x > 1.3 else 0.2))
	var q: Vector3 = r["hlp"]
	r["hrp"] = Vector3(-q.x, q.y, q.z)
	if h.x > 1.3 * 1.0 and not r0.has("hp"):
		r["hlf"] = Vector3(0, 0.6, -0.6)
		r["hrf"] = Vector3(0, 0.6, -0.6)
		r["hln"] = Vector3(0, 0.6, 0.7)
		r["hrn"] = Vector3(0, 0.6, 0.7)
	elif r0.has("hp"):
		r["hlf"] = Vector3(0, 0.5, -1)
		r["hrf"] = Vector3(0, 0.5, -1)
		r["hln"] = Vector3(0, 1, 0.4)
		r["hrn"] = Vector3(0, 1, 0.4)
	else:
		r["hlf"] = Vector3(0, -1, 0.1)
		r["hrf"] = Vector3(0, -1, 0.1)
		r["hln"] = Vector3(0, 0, -1)
		r["hrn"] = Vector3(0, 0, -1)
	r.erase("h")
	r.erase("hp")
	a.set_rig(r, 0.1)
	a.grip = [1.0, 1.0]
	if not drop:
		bar.position = c
		bar.rotation = Vector3(0, 0, tilt)


func _go(list: Array) -> void:
	seq = list
	seq_t = 0.0


func _seq_pose() -> Dictionary:
	return Athlete.sample_keys(seq, seq_t)


func _tick(dt: float) -> void:
	st_t += dt
	seq_t += dt
	var hard := float(weight) / _limit()
	match st:
		"escolha":
			var ch := 0
			if Ctl.hit("right"):
				ch = 1
			elif Ctl.hit("left"):
				ch = -1
			elif Ctl.hit("up"):
				ch = 5
			elif Ctl.hit("down"):
				ch = -5
			if ch != 0:
				weight = clampi(weight + ch, int(_limit() * 0.6), int(_limit() * 1.15))
				_make_bar(weight)
				Sfx.play("ferro", 0.3)
			_apply(START)
			if (Ctl.hit("a") and st_t > 0.4) or st_t > 25.0:
				st = "puxa"
				st_t = 0.0
				Fx.at(fx, A().position + Vector3(0, 0.3, 0.3))
				Sfx.play("apito", 0.4)
		"puxa":
			var side := 0
			if Ctl.hit("left"):
				side = -1
			elif Ctl.hit("right"):
				side = 1
			if side != 0 and side != last_side:
				last_side = side
				force += 0.115 * pow(1.0 / hard, 3.0) * byd(1.25, 1.0, 0.88)
			force = maxf(0.0, force - dt * 0.34 * hard)
			rise = move_toward(rise, clampf((force - 0.35) / 0.65, 0, 1), dt * 2.0)
			_apply(Athlete.sample_keys([[0.0, START], [1.0, KNEE]], rise))
			A().layers = {1: Vector3(sin(t * 50) * 0.6 * force, 0, 0)}
			if force >= 1.0:
				st = "entra"
				st_t = 0.0
				ring = 0.0
				_go([[0.0, KNEE], [0.30, POWER], [0.46, EXTEND]])
			elif st_t > 9.0:
				_fail("NÃO SAIU")
		"entra":
			ring += dt / byd(0.62, 0.52, 0.45)
			_apply(_seq_pose())
			if Ctl.hit("a") or ring > 1.25:
				ring_q = absf(ring - 1.0)
				var lim := lerpf(0.26, 0.12, clampf((hard - 0.8) / 0.3, 0, 1)) * byd(1.3, 1.0, 0.85)
				ring = -1.0
				A().layers = {}
				if ring_q > lim:
					var low := SQUAT_FR if _jerk() else SQUAT_OH
					_go([[0.0, EXTEND], [0.28, low]])
					st = "cai"
					st_t = 0.0
				else:
					Sfx.play("ferro", 0.5)
					hud.pop("PERFEITO!" if ring_q < 0.06 else "BOA!", Hud.GOLD if ring_q < 0.06 else Hud.TEAL)
					if _jerk():
						_go([[0.0, EXTEND], [0.30, SQUAT_FR], [0.75, SQUAT_FR], [1.7, STAND_FR], [2.5, STAND_FR]])
						st = "frente"
					else:
						_go([[0.0, EXTEND], [0.32, SQUAT_OH], [1.0, SQUAT_OH], [2.1, STAND_OH], [9.0, STAND_OH]])
						st = "equilibra"
						hold_t = 0.0
					st_t = 0.0
					lean = rng.randf_range(-0.12, 0.12)
		"frente":
			_apply(_seq_pose())
			if st_t > 2.4:
				st = "jerk"
				st_t = 0.0
				ring = 0.0
				_go([[0.0, STAND_FR], [0.5, DIP], [0.8, DIP]])
		"jerk":
			ring += dt / byd(0.8, 0.66, 0.56)
			_apply(_seq_pose())
			if Ctl.hit("a") or ring > 1.25:
				ring_q = absf(ring - 1.0)
				var lim := lerpf(0.24, 0.11, clampf((hard - 0.8) / 0.3, 0, 1)) * byd(1.3, 1.0, 0.85)
				ring = -1.0
				st_t = 0.0
				if ring_q > lim:
					_go([[0.0, DIP], [0.25, SPLIT]])
					st = "cai"
				else:
					Sfx.play("ferro", 0.5)
					_go([[0.0, DIP], [0.10, STAND_FR], [0.26, SPLIT], [0.9, SPLIT], [1.7, STAND_OH], [9.0, STAND_OH]])
					st = "equilibra"
					hold_t = 0.0
					lean = rng.randf_range(-0.12, 0.12)
		"equilibra":
			var push := lean * (1.5 + 1.3 * hard) + sin(t * 2.1) * 0.35 + rng.randfn(0, 0.35)
			leanv += (push + Ctl.dir.x * byd(5.2, 4.6, 4.2)) * dt
			leanv *= 1.0 - dt * 1.6
			lean += leanv * dt
			_apply(_seq_pose())
			if absf(lean) > 1.0:
				_fail("PERDEU O EQUILÍBRIO")
				return
			if st_t > 1.9:
				hold_t += dt
			if hold_t > 1.6:
				_good()
		"cai":
			_apply(_seq_pose())
			if st_t > 0.26:
				_fail("FALTOU TEMPO")
		"valeu":
			_apply(_seq_pose())
			if st_t > 0.9 and not drop:
				_release()
				A().play("comemorar_pulo", {"blend": 0.3})
		"falhou":
			pass
	if drop:
		dv.y -= 9.8 * dt
		bar.position += dv * dt
		if bar.position.y < 0.225:
			bar.position.y = 0.225
			if dv.y < -1.0:
				Sfx.play("queda", 0.8, 0.8)
				Sfx.play("ferro", 0.7)
				cam.shake = 0.5
			dv.y = -dv.y * 0.22
			dv.z *= 0.6
		bar.rotation.z = move_toward(bar.rotation.z, 0, dt * 2)
	_cams()


func _release() -> void:
	drop = true
	dv = Vector3(0, 0.2, 0.75)


func _fail(note: String) -> void:
	st = "falhou"
	st_t = 0.0
	ok = false
	ring = -1.0
	A().layers = {}
	if bar.position.y > 0.3:
		_release()
		A().play_keys([[0.0, {"hip": Vector3(0, 0.55, -0.35), "spine": Vector3(20, 0, 0), "al": Vector3(110, 25, 0), "ar": Vector3(110, 25, 0), "el": 10.0, "er": 10.0, "fl": Vector3(0.2, 0.085, -0.05), "fr": Vector3(-0.2, 0.085, -0.15)}],
			[0.5, {"hip": Vector3(0, 0.88, -0.75), "spine": Vector3(16, 0, 0), "al": Vector3(30, 22, 0), "ar": Vector3(30, 22, 0), "el": 25.0, "er": 25.0, "fl": Vector3(0.16, 0.085, -0.62), "fr": Vector3(-0.16, 0.085, -0.80)}],
			[1.6, {"hip": Vector3(0, 0.93, -0.75), "spine": Vector3(26, 0, 0), "head": Vector3(22, 0, 0), "al": Vector3(8, 26, 0), "ar": Vector3(8, 26, 0), "el": 60.0, "er": 60.0, "fl": Vector3(0.14, 0.085, -0.70), "fr": Vector3(-0.14, 0.085, -0.80)}]], {"blend": 0.15})
	_lights(0)
	done(-1.0, note)


func _good() -> void:
	st = "valeu"
	st_t = 0.0
	ok = true
	Sfx.play("buzina", 0.5)
	_lights(3 if absf(lean) < 0.6 or rng.randf() < 0.7 else 2)
	cheer(clampf(0.4 + (float(weight) / _limit() - 0.8) * 2.5, 0.4, 1.0))
	hud.say("%d KG" % weight, "VALEU", Hud.GOLD, 2.2)
	done(weight)


func _lights(n: int) -> void:
	lights = [n > 0, n > 2, n > 1]


func rival_mark(i: int) -> float:
	var c: Array = ev["p"]["limites"]
	var j := _jerk()
	var u := power(i)
	var top := lerpf(c[2] if j else c[0], c[3] if j else c[1], u)
	if attempt % (tries / 2) == 0:
		return float(int(top * rng.randf_range(0.93, 0.97)))
	return -1.0 if rng.randf() < 0.38 else float(int(top * rng.randf_range(0.97, 1.02)))


func best(i: int, upto := 99) -> float:
	var s := 0.0
	var e := 0.0
	var m: Array = marks[i]
	for k in mini(m.size(), upto):
		if k < tries / 2:
			s = maxf(s, m[k])
		else:
			e = maxf(e, m[k])
	return s + e if s + e > 0.0 else -1.0


func _cams() -> void:
	var o := Vector3(0, 0.49, 0)
	match st:
		"escolha":
			cam.to(o + Vector3(-1.9, 0.95, 3.0), o + Vector3(0.35, 0.65, 0), 40, 3.0)
		"puxa":
			cam.to(o + Vector3(-1.5, 0.8, 2.5), o + Vector3(0.3, 0.6, 0), 40, 3.0)
		"entra", "jerk", "frente":
			cam.to(o + Vector3(-1.4, 1.0, 3.5), o + Vector3(0.2, 1.0, 0), 44, 5.0)
		"equilibra":
			cam.to(o + Vector3(0.4, 0.7, 4.2), o + Vector3(0, 1.15, 0), 42, 2.0)
		_:
			cam.to(o + Vector3(1.6, 1.3, 3.6), o + Vector3(0, 1.05, 0), 40, 2.5)


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results)
	if phase != "play":
		return
	h.board("TOTAL", standings())
	h.clock("%d kg" % weight, "ARREMESSO" if _jerk() else "ARRANCO")
	for i in lights.size():
		h.draw_circle(Vector2(h.W * 0.5 - 70 + i * 70, 200), 27, Hud.NAVY, true, -1, true)
		h.draw_circle(Vector2(h.W * 0.5 - 70 + i * 70, 200), 21, Color.WHITE if lights[i] else Color("#e8202c"), true, -1, true)
	match st:
		"escolha":
			h.rect(Rect2(h.W * 0.5 - 210, h.H - 190, 420, 100), Color(Hud.NAVY, 0.9), 14)
			h.text(Vector2(h.W * 0.5, h.H - 122), "◀  %d KG  ▶" % weight, 54, Hud.GOLD, "destaque", 0, 0)
			var hard := float(weight) / _limit()
			h.text(Vector2(h.W * 0.5, h.H - 200), "LEVE" if hard < 0.88 else ("NO LIMITE" if hard < 1.0 else "ACIMA DO SEU MELHOR"), 26, Hud.TEAL if hard < 0.88 else (Hud.WHITE if hard < 1.0 else Hud.CORAL), "destaque", 0, 6)
			h.hint("{left}{right} muda 1 kg  ·  {up}{down} muda 5 kg  ·  {a} confirma", h.H - 50, 24)
		"puxa":
			h.bar(Rect2(h.W * 0.5 - 260, h.H - 130, 520, 26), force, Hud.CORAL if force < 0.6 else Hud.GOLD, Vector2(-1, -1), Vector2(-1, -1), "FORÇA")
			h.hint("Alterne {left} e {right} bem rápido", h.H - 50, 26)
		"entra", "jerk":
			h.ring(ring, false, "a", "ENTRA!" if st == "entra" else "EMPURRA!", Vector2(h.W * 0.68, h.H * 0.45))
		"equilibra":
			var r := Rect2(h.W * 0.5 - 260, h.H - 130, 520, 22)
			h.rect(r.grow(5), Color(Hud.NAVY, 0.9), 10)
			h.rect(Rect2(r.position.x + 170, r.position.y, 180, 22), Color(Hud.TEAL, 0.6), 5)
			h.draw_circle(Vector2(h.W * 0.5 + clampf(lean, -1, 1) * 255, r.position.y + 11), 17, Hud.WHITE if absf(lean) < 0.6 else Hud.CORAL, true, -1, true)
			h.hint("{left}{right} segura o equilíbrio até a buzina", h.H - 50, 26)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	match st:
		"escolha":
			Ctl.bot_btn["a"] = st_t > 1.0
		"puxa":
			var k := int(t * 14.0)
			Ctl.bot_dir.x = 0.0 if k % 2 == 0 else (1.0 if k % 4 == 1 else -1.0)
		"entra", "jerk":
			Ctl.bot_btn["a"] = ring > 0.97 + rng.randf() * 0.1
		"equilibra":
			Ctl.bot_dir.x = -clampf(lean * 3.0 + leanv * 1.2, -1, 1)
