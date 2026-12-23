extends FieldEvent
## Arremesso de peso e lançamentos de disco, martelo e dardo.
## Giro (ou corrida) no ritmo, depois segurar e soltar no ângulo certo.

const C := {
	# giros, batidas, ângulo ideal, raio da mão, origem x, marcas do setor
	"peso": {"turns": 1.5, "beats": 6, "ang": 38.0, "x": -22.0, "marks": [10, 15, 20, 25], "f0": 1.9, "f1": 3.4},
	"disco": {"turns": 1.5, "beats": 6, "ang": 36.0, "x": -48.0, "marks": [40, 50, 60, 70], "f0": 1.9, "f1": 3.6},
	"martelo": {"turns": 4.0, "beats": 10, "ang": 42.0, "x": -48.0, "marks": [50, 60, 70, 80], "f0": 1.9, "f1": 4.0},
	"dardo": {"turns": 0.0, "beats": 12, "ang": 35.0, "x": -48.0, "marks": [60, 70, 80, 90], "f0": 2.4, "f1": 3.8},
}
var kind := "peso"
var c: Dictionary
var fem := false
var O := Vector3.ZERO
var st := ""
var q := 0.7
var beat := 0
var rh: Rhythm
var ang := 0.0
var charging := false
var st_t := 0.0
var dir_err := 0.0
var item: Node3D
var chain: MeshInstance3D
var fly := 0.0
var fly_len := 1.0
var vel := Vector3.ZERO
var from := Vector3.ZERO
var dist := 0.0
var turn := 0.0
var rx := 0.0                      # corrida do dardo
var rv := 0.0
var trail := Trail.new(0.09, Color(1, 1, 1, 0.7), 40)


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	c = C[kind]
	fem = ev["sexo"] == "f"
	span = ev["p"]["faixa"]
	Venues.athletics(self, str(ev["p"].get("ceu", "dia")))
	O = Vector3(float(c["x"]), 0, 0)
	var it: Array = []
	var L := float(c["marks"][-1]) + 8.0
	var half := deg_to_rad(17.46)
	for sg: float in [-1.0, 1.0]:
		it.append(["l", O.x, 0.0, O.x + cos(half) * L, sg * sin(half) * L])
	Stage.lines(self, it, 0.07, Color.WHITE, 0.03)
	for m: int in c["marks"]:
		Stage.lines(self, [["c", O.x, 0.0, float(m), -17.4, 17.4]], 0.08 if m < 30 else 0.14, Color(1, 1, 1), 0.03)
		Stage.label(self, str(m), O + Vector3(m * cos(half) + 0.2, 0.5 if m < 30 else 0.9, -m * sin(half) - 1.0), 0.8 if m < 30 else 1.8, Hud.GOLD, Vector3(0, -70, 0), "numero")
	if kind == "dardo":
		Stage.ground(self, "tartan", Vector2(26, 4), O + Vector3(-13, 0.02, 0))
		Stage.lines(self, [["l", O.x, -2, O.x, 2], ["l", O.x - 26, -2, O.x, -2], ["l", O.x - 26, 2, O.x, 2]], 0.07, Color.WHITE, 0.03)
	else:
		var r := 1.068 if kind != "disco" else 1.25
		var b := Build.new()
		b.color(Color("#b8b8b4"), 0.95)
		b.lathe(O + Vector3(0, 0.012, 0), [[r, 0.0], [0.0, 0.002]], 40)
		b.color(Color.WHITE, 0.6)
		b.ring(O + Vector3(0, 0.02, 0), r, 0.03, Vector3.UP, 44, 6)
		if kind == "peso":
			b.box(O + Vector3(r + 0.05, 0.05, 0), Vector3(0.11, 0.1, 1.2))
		add_child(b.node())
		if kind in ["disco", "martelo"]:
			_cage()
	_make_item()
	add_child(trail)
	for i in ath.size():
		if i != me:
			ath[i].position = O + Vector3(-4 - i * 0.9, 0, -8.5 - (i % 2))
			ath[i].rotation.y = 0.5
			ath[i].play(["parado", "falando", "parado"][i % 3])
	_stance(0.0)
	intro_len = 6.0


func _cage() -> void:
	var b := Build.new()
	b.color(Color("#8f98a8"), 0.5)
	var pts: Array = []
	for i in 8:
		var a := deg_to_rad(65 + 230.0 * i / 7.0)
		pts.append(O + Vector3(cos(a) * 4.6, 0, sin(a) * 3.9))
	for p: Vector3 in pts:
		b.cyl(p, p + Vector3.UP * 6.0, 0.05, 6)
	add_child(b.node())
	for i in 7:
		Stage.net(self, pts[i], pts[i + 1], 6.0, 0.12, 0.0, Color(0.85, 0.88, 0.92, 0.55))


func _make_item() -> void:
	var b := Build.new()
	match kind:
		"peso":
			b.color(Color("#c8a23a"), 0.3)
			b.ball(Vector3.ZERO, 0.062, 16)
		"disco":
			b.color(Color("#d8b050"), 0.4)
			b.lathe(Vector3.ZERO, [[0.0, -0.022], [0.06, -0.022], [0.1, -0.006], [0.11, 0.0], [0.1, 0.006], [0.06, 0.022], [0.0, 0.022]], 24)
			b.color(Color("#8a8f9a"), 0.25)
			b.ring(Vector3.ZERO, 0.107, 0.006, Vector3.UP, 24, 6)
		"martelo":
			b.color(Color("#9aa0ac"), 0.25)
			b.ball(Vector3.ZERO, 0.065, 16)
		"dardo":
			b.color(Hud.CORAL, 0.4)
			b.tube([Vector3(0, 0, -1.3), Vector3(0, 0, -0.6), Vector3(0, 0, 0.6), Vector3(0, 0, 1.3)], [0.004, 0.013, 0.014, 0.003], 8)
			b.color(Color.WHITE, 0.8)
			b.cyl(Vector3(0, 0, -0.09), Vector3(0, 0, 0.09), 0.019, 8)
	item = b.node()
	add_child(item)
	if kind == "martelo":
		chain = MeshInstance3D.new()
		chain.material_override = Build.material()
		add_child(chain)


func _intro_cam(u: float) -> void:
	var p := A().position
	cam.to(p + Vector3(lerpf(4.0, 3.2, u), 1.6, lerpf(3.4, 1.6, u)), p + Vector3(0, 1.15, 0), 38, 3.0)


func _begin(_n: int) -> void:
	st = "gira"
	st_t = 0.0
	trail.clear()
	item.scale = Vector3.ONE
	beat = 0
	q = 0.65
	ang = 0.0
	charging = false
	dir_err = 0.0
	turn = 0.0
	rx = -23.0
	rv = 0.0
	slow = 1.0
	var n := int(c["beats"])
	rh = Rhythm.new(func(i: int) -> Dictionary: return {} if i >= n else {"b": 2.0 + i, "k": "left" if i % 2 == 0 else "right"}, _judge, float(c["f0"]))
	hype = 0.3
	_stance(0.0)


func _judge(_n: Dictionary, qq: float, g: String) -> void:
	beat += 1
	q = lerpf(q, qq, 0.3)
	if g in ["bom", "perfeito"]:
		Sfx.play("passo", 0.8)


## Avanço do giro de 0 a 1 pelas batidas.
func prog() -> float:
	return clampf((rh.pos - 1.0) / (float(c["beats"]) + 1.0), 0.0, 1.0) if rh != null else 0.0


func _stance(p: float) -> void:
	var a := A()
	a.layers = {}
	a.hip_offset = Vector3.ZERO
	var h := a.hip_h
	if kind == "dardo":
		a.position = O + Vector3(rx, 0, 0)
		a.rotation.y = PI / 2
		var back := smoothstep(0.45, 0.8, p)
		a.ik = {"mao_d": {"pos": Vector3(lerpf(-0.24, -0.42, back), lerpf(1.62, 1.55, back), lerpf(0.12, -0.52, back)), "polo": Vector3(-0.6, -0.5, 0)}}
		a.grip[1] = 0.9
		if back > 0.01:
			a.layers[2] = Vector3(-6, -38, 0) * back
		if rv > 0.3:
			a.run_at(rv)
			if a.clip == "corrida" or a.clip == "corrida_leve":
				a.speed = 0.0
				a.clip_t = fposmod(rh.pos * 0.5 + 0.18, 1.0) * Clips.length(a.clip)
		else:
			a.run_at(0.0)
		return
	# giro: começa de costas para o setor
	var turns := float(c["turns"])
	turn = PI * 1.5 + smoothstep(0.0, 1.0, p) * p * TAU * turns * 1.0
	a.rotation.y = turn + (0.0 if kind != "martelo" else 0.0)
	var r := {"martelo": 0.62, "disco": 0.72, "peso": 0.62}[kind] as float
	a.position = O + Vector3(lerpf(-r, r * 0.55, p), 0, 0)
	var sway := sin(rh.pos * PI) if rh != null else 0.0
	var lift := absf(sway)
	var rig := {"hip": Vector3(0.05 * sway, h * (0.8 + 0.05 * lift), 0), "fl": Vector3(0.24, 0.085 + 0.12 * maxf(0, sway) * float(p > 0.05), 0.12), "fr": Vector3(-0.24, 0.085 + 0.12 * maxf(0, -sway) * float(p > 0.05), -0.08), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.3, 0, 1)}
	match kind:
		"martelo":
			var up := 0.95 + 0.35 * sin(turn * 1.0)
			rig.merge({"rot": Vector3(-10, 0, 0), "spine": Vector3(-4, 0, 0), "hl": Vector3(0.04, up, 0.62), "hr": Vector3(-0.04, up, 0.62), "hlp": Vector3(1, -0.3, 0), "hrp": Vector3(-1, -0.3, 0)})
			a.grip = [1.0, 1.0]
		"disco":
			rig.merge({"rot": Vector3(12, 0, 0), "spine": Vector3(8, -50, 0), "hr": Vector3(-0.72, 1.05 + 0.15 * sway, -0.3), "hrp": Vector3(-0.3, -1, 0), "hrf": Vector3(-0.8, -0.3, -0.5), "hrn": Vector3(0, -1, 0), "al": Vector3(75, 40, 0), "el": 25.0})
			a.grip[1] = 0.25
		"peso":
			rig.merge({"rot": Vector3(18 - 14 * p, 0, 0), "spine": Vector3(16 - 12 * p, -30, 0), "hr": Vector3(-0.17, h * 0.8 + 0.5, 0.12), "hrp": Vector3(-1, -0.4, 0.1), "hrf": Vector3(0.3, 0.6, 0.6), "hrn": Vector3(0.3, 0.9, 0), "al": Vector3(70, 30, 0), "el": 40.0})
			a.grip[1] = 0.35
	a.set_rig(rig, 0.25)


func _tick(dt: float) -> void:
	st_t += dt
	match st:
		"gira":
			var p := prog()
			rh.freq = lerpf(float(c["f0"]), float(c["f1"]), p) * (1.0 + 0.1 * (q - 0.6))
			rh.step(dt)
			if kind == "dardo":
				rv = lerpf(rv, (5.0 + 2.2 * q) * (0.88 if fem else 1.0), 1.0 - exp(-dt * 1.4))
				rx += rv * dt
				if rx > -1.2:
					st = "voa"
					_foul("PASSOU DA LINHA")
					return
			_stance(p)
			_hold_item()
			if beat >= int(c["beats"]) or (kind == "dardo" and rx > -9.0 and Ctl.hit("a")):
				st = "angulo"
				st_t = 0.0
				if kind != "dardo":
					slow = 0.55
		"angulo":
			_angle(dt)
		"solta":
			_follow(dt)
		"voa":
			pass
	_cams()


func _angle(dt: float) -> void:
	if kind == "dardo":
		rx += rv * dt
		rh.step(dt)
		_stance(1.0)
		if rx > -0.6:
			_foul("PASSOU DA LINHA")
			return
	else:
		turn += dt * 7.0 * (1.0 if kind != "peso" else 0.4)
		A().rotation.y = turn if kind == "martelo" else A().rotation.y
	_hold_item()
	if not charging and Ctl.held("a"):
		charging = true
	if charging:
		ang += dt * (52.0 if kind == "dardo" else 95.0)
		if not Ctl.held("a") or ang > 68.0:
			_release()
	elif st_t > 1.4 and kind != "dardo":
		_release()


func _release() -> void:
	var a := A()
	if ang < 5.0:
		ang = 12.0
	var ideal := float(c["ang"])
	var e := absf(ang - ideal)
	var aq := clampf(1.0 - maxf(0.0, e - 2.0) / 26.0, 0.0, 1.0)
	aq = 1.0 - (1.0 - aq) * (1.0 - aq) * 0.9 if aq > 0.0 else 0.1
	var top := float(ev["p"]["max"])
	var lineq := 1.0 if kind != "dardo" else clampf(1.0 - maxf(0.0, -rx - 4.0) / 14.0, 0.5, 1.0)
	dist = top * (0.66 + 0.3 * q) * (0.45 + 0.55 * aq) * lineq * (0.985 + 0.05 * float(P()["forca"])) * byd(1.03, 1.0, 0.985)
	dir_err = rng.randfn(0.0, 0.05) + (1.0 - q) * rng.randf_range(-0.3, 0.3)
	hud.pop("%d° " % int(ang) + ("PERFEITO" if e < 2.5 else ("BOM" if e < 7.0 else ("ALTO DEMAIS" if ang > ideal else "BAIXO DEMAIS"))), Hud.TEAL if e < 2.5 else (Hud.GOLD if e < 7 else Hud.CORAL))
	st = "solta"
	st_t = 0.0
	slow = 0.5
	Sfx.play("vento_passa", 0.9)
	a.ik = {}
	a.grip = [0.3, 0.1]
	var yaw := PI / 2
	a.rotation.y = yaw
	var h := a.hip_h
	var K: Array
	if kind == "peso":
		K = [[0.0, {"hip": Vector3(0, h * 0.84, 0), "rot": Vector3(-4, -40, 0), "spine": Vector3(-6, -30, 0), "fl": Vector3(0.18, 0.085, 0.4), "fr": Vector3(-0.15, 0.1, -0.3), "ar": Vector3(80, 60, 0), "er": 130.0, "al": Vector3(80, 40, 0), "el": 20.0}],
			[0.16, {"hip": Vector3(0, h * 0.99, 0.18), "rot": Vector3(0, 25, 0), "spine": Vector3(-8, 20, 0), "fl": Vector3(0.18, 0.085, 0.4), "fr": Vector3(-0.15, 0.16, -0.22), "ar": Vector3(135, 12, 0), "er": 5.0, "al": Vector3(10, 40, 0), "el": 60.0}],
			[0.7, {"hip": Vector3(0, h * 0.93, 0.25), "rot": Vector3(18, 40, 0), "spine": Vector3(10, 20, 0), "tl": Vector3(-20, 5, 0), "kl": 40.0, "fr": Vector3(-0.1, 0.085, 0.42), "ar": Vector3(90, 5, 0), "er": 15.0, "al": Vector3(-20, 40, 0), "el": 30.0}]]
	elif kind == "dardo":
		K = [[0.0, {"hip": Vector3(0, h * 0.93, 0), "rot": Vector3(-14, -50, 0), "spine": Vector3(-14, -30, 0), "tl": Vector3(38, 4, 0), "kl": 5.0, "tr": Vector3(-25, 4, 0), "kr": 35.0, "ar": Vector3(70, 95, 0), "er": 15.0, "al": Vector3(95, 20, 0), "el": 10.0}],
			[0.15, {"hip": Vector3(0, h * 0.97, 0.15), "rot": Vector3(6, 10, 0), "spine": Vector3(-6, 15, 0), "tl": Vector3(24, 4, 0), "kl": 4.0, "tr": Vector3(-28, 4, 0), "kr": 50.0, "ar": Vector3(165, 15, 0), "er": 25.0, "al": Vector3(20, 40, 0), "el": 70.0}],
			[0.38, {"hip": Vector3(0, h * 0.88, 0.4), "rot": Vector3(38, 40, 0), "spine": Vector3(25, 20, 0), "tl": Vector3(5, 4, 0), "kl": 25.0, "tr": Vector3(55, 4, 0), "kr": 60.0, "ar": Vector3(60, -5, 0), "er": 10.0, "al": Vector3(-30, 40, 0), "el": 40.0}],
			[0.8, {"hip": Vector3(0, h * 0.95, 0.6), "rot": Vector3(15, 20, 0), "spine": Vector3(10, 0, 0), "tl": Vector3(-15, 5, 0), "kl": 40.0, "tr": Vector3(25, 4, 0), "kr": 20.0, "ar": Vector3(30, 5, 0), "er": 20.0, "al": Vector3(10, 20, 0), "el": 30.0}]]
	else:
		var two := kind == "martelo"
		K = [[0.0, {"hip": Vector3(0, h * 0.82, 0), "rot": Vector3(4, -80, 0), "spine": Vector3(8, -30, 0), "fl": Vector3(0.22, 0.085, 0.3), "fr": Vector3(-0.2, 0.1, -0.25), "ar": Vector3(20, 80, 0) if not two else Vector3(80, -10, 0), "er": 5.0, "al": Vector3(60, 50, 0) if not two else Vector3(80, -10, 0), "el": 20.0}],
			[0.17, {"hip": Vector3(0, h * 0.98, 0.1), "rot": Vector3(-8, 20, 0), "spine": Vector3(-14, 20, 0), "fl": Vector3(0.22, 0.085, 0.3), "fr": Vector3(-0.2, 0.18, -0.18), "ar": Vector3(100, 40, 0) if not two else Vector3(150, 0, 0), "er": 5.0, "al": Vector3(20, 70, 0) if not two else Vector3(150, 0, 0), "el": 50.0 if not two else 5.0}],
			[0.75, {"hip": Vector3(0, h * 0.92, 0.12), "rot": Vector3(6, 130, 0), "spine": Vector3(8, 30, 0), "tl": Vector3(5, 10, 0), "kl": 20.0, "tr": Vector3(-10, 10, 0), "kr": 30.0, "ar": Vector3(80, 10, 0), "er": 40.0, "al": Vector3(30, 60, 0), "el": 30.0}]]
	a.play_keys(K, {"blend": 0.08})
	from = a.position + Vector3(0.7, 2.15 if kind != "martelo" else 1.9, 0)
	var th := deg_to_rad(clampf(ang, 12, 60))
	fly_len = sqrt(2.0 * dist * tan(th) / 9.81) * 1.0
	fly_len = maxf(fly_len, 0.6)
	fly = -0.08
	item.reparent(self)
	if chain != null and is_instance_valid(chain):
		chain.visible = true


func _hold_item() -> void:
	var a := A()
	a._apply()
	var p := a.palm(1)
	match kind:
		"peso":
			item.global_position = p + Vector3(0, 0.03, 0)
		"disco":
			item.global_position = p + Vector3(0, -0.03, 0)
			item.rotation = Vector3(0.2, turn, 0.2)
		"dardo":
			item.global_position = p + Vector3(0, 0.02, 0)
			item.rotation = Vector3(-0.32 - deg_to_rad(ang) * 0.3, PI / 2 + 0.12, 0)
		"martelo":
			var m := (a.palm(0) + p) * 0.5
			var d := (a.global_basis.z + Vector3(0, -0.12 + 0.42 * sin(turn), 0)).normalized()
			var sp := prog()
			d = d.lerp(Vector3(d.x, -0.9, d.z), (1.0 - smoothstep(0.0, 0.25, sp)) * 0.8).normalized()
			item.global_position = m + d * 1.15
			_chain(m, item.global_position)


func _chain(p: Vector3, e: Vector3) -> void:
	var b := Build.new()
	b.color(Color("#dfe3ea"), 0.3)
	b.tube([p, e], 0.006, 5)
	var x := (e - p).normalized().cross(Vector3.UP).normalized() * 0.055
	b.tube([p - x, p + x], 0.008, 5)
	chain.mesh = b.mesh()


func _follow(dt: float) -> void:
	fly += dt
	if fly < 0.0:
		_hold_item() if kind != "martelo" else null
		return
	if slow < 1.0 and fly > 0.12:
		slow = 1.0
	var spd := 1.0 if kind in ["peso"] else 1.35
	fly += dt * (spd - 1.0)
	var u := clampf(fly / fly_len, 0, 1)
	var end := O + Vector3(cos(dir_err) * dist, 0.03, sin(dir_err) * dist)
	if kind == "dardo":
		end.x = O.x + cos(dir_err) * dist
	var top := dist * tan(deg_to_rad(clampf(ang, 12, 60))) / 4.0
	var p := from.lerp(end, u)
	p.y += 4.0 * top * u * (1.0 - u)
	var prev := item.global_position
	item.global_position = p
	trail.push(p, cam.position)
	var d := (p - prev)
	if kind == "disco":
		item.rotation = Vector3(-0.25, fly * 30.0, 0.2)
	elif kind == "dardo" and d.length() > 0.01:
		item.look_at(p - d, Vector3.UP)
	if kind != "dardo":
		item.scale = Vector3.ONE * (1.0 + minf(fly, 1.0) * 1.2)
	if kind == "martelo":
		var back := -d.normalized() if d.length() > 0.01 else Vector3.LEFT
		_chain(p + (back + Vector3(sin(fly * 9), cos(fly * 9), 0) * 0.3).normalized() * 1.1, p)
	if u >= 1.0:
		st = "voa"
		Sfx.play("queda", 0.6, 1.3)
		cam.shake = 0.2
		if absf(dir_err) > deg_to_rad(17.46):
			_foul("FORA DO SETOR")
		else:
			after(0.35, func() -> void:
				done(dist)
				A().play("comemorar_pulo" if dist > float(span[0]) else "parado", {"blend": 0.3}))


func _foul(n: String) -> void:
	st = "voa"
	slow = 1.0
	A().ik = {}
	A().layers = {}
	A().play("parado", {"blend": 0.4})
	done(-1.0, n)


func _cams() -> void:
	var a := A()
	var p := a.position
	if st == "gira" or st == "angulo":
		if kind == "dardo":
			var u := smoothstep(-14.0, -5.0, rx)
			cam.to(p + Vector3(lerpf(-4.6, -3.2, u), lerpf(2.3, 1.8, u), lerpf(2.0, 3.6, u)), p + Vector3(3.0, 1.25, 0), 48, 4.0)
		else:
			cam.to(O + Vector3(-4.3, 2.1, 2.3), O + Vector3(0.6, 1.05, 0), 44, 3.0)
	elif st == "solta":
		var ip := item.global_position
		if fly < 0.25:
			cam.to(O + Vector3(-3.6, 1.9, 2.6), p + Vector3(1.0, 1.5, 0), 46, 4.0)
		else:
			var back := clampf(dist * 0.16, 5.0, 10.0)
			cam.to(Vector3(ip.x - back, maxf(2.2, ip.y * 0.75 + 1.2), ip.z + back * 0.45), ip + Vector3(1.5, -0.4, 0), 48, 5.0)
	elif st == "voa" and not acting and marks[me].size() > 0 and pt > 0:
		cam.to(p + Vector3(3.4, 1.7, 2.0), p + Vector3(0, 1.25, 0), 38, 1.6)


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results)
	if phase != "play":
		return
	draw_board(h)
	if st == "gira":
		rh.draw(h, h.H - 128)
		h.hint("Alterne {left} {right} no ritmo" + ("  ·  segure {a} antes da linha e solte no ângulo" if kind == "dardo" else "  ·  depois segure {a} e solte no ângulo"), h.H - 50, 24)
		if kind == "dardo":
			h.bar(Rect2(h.W * 0.5 - 200, h.H - 200, 400, 14), clampf(1.0 + rx / 23.0, 0, 1), Hud.CORAL, Vector2(0.62, 0.96), Vector2(0.8, 0.96), "Linha")
	elif st == "angulo":
		var ideal := float(c["ang"])
		h.dial(Vector2(h.W * 0.5, h.H - 90), 150, ang / 70.0, Vector2((ideal - 4) / 70.0, (ideal + 4) / 70.0), "%d°" % int(ang))
		h.hint("Segure {a} e solte na faixa verde", h.H - 50, 26)
	elif st == "solta" and fly > 0:
		var d := Vector2(item.global_position.x - O.x, item.global_position.z).length()
		h.text(Vector2(h.W * 0.5, h.H - 120), Sport.num(d, 1) + " m", 76, Hud.WHITE, "numero", 0, 10)


func _bot(_dt: float) -> void:
	Ctl.bot_btn["a"] = false
	if st == "gira":
		rh.bot(0.8, rng)
		if kind == "dardo" and rx > -6.5:
			Ctl.bot_btn["a"] = true
	elif st == "angulo":
		Ctl.bot_btn["a"] = ang < float(c["ang"]) - 1.5
