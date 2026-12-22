extends FieldEvent
## Tiro com arco, pistola de ar, carabina e skeet.
## Alvo parado: mirar com o mouse ou a alavanca enquanto a mira balança, prender o fôlego e soltar.
## Skeet: acompanhar os pratos no ar e atirar um pouco à frente.

const RINGS := {
	"arco": [["#ffffff", 10], ["#ffffff", 9], ["#1a1c22", 8], ["#1a1c22", 7], ["#3a9ad8", 6], ["#3a9ad8", 5], ["#e0303a", 4], ["#e0303a", 3], ["#ffd23d", 2], ["#ffd23d", 1]],
	"pistola": [["#f4f2ea", 10], ["#f4f2ea", 9], ["#f4f2ea", 8], ["#f4f2ea", 7], ["#1a1c22", 6], ["#1a1c22", 5], ["#1a1c22", 4], ["#1a1c22", 3], ["#1a1c22", 2], ["#1a1c22", 1]],
}
var kind := "arco"
var aimp := Vector2.ZERO           # mira, em anéis (10 = borda do alvo)
var sway := Vector2.ZERO
var st := "espera"
var st_t := 0.0
var draw := 0.0
var breath := 1.0
var steady := 0.0
var wind := Vector2.ZERO
var hits: Array = []
var last_hit := Vector2.ZERO
var last_score := 0.0
var str_node: MeshInstance3D
var arrow: Node3D
var gun_node: Node3D
var target: Node3D
var TD := 70.0
var recoil := 0.0
var swt := 0.0
# skeet
var clays: Array = []
var yaw := 0.0
var pitch := 0.12
var shots := 0
var fx: GPUParticles3D
var station := 0


func _setup() -> void:
	cam.locked = true
	kind = str(ev["p"]["tipo"])
	tries = int(ev["p"]["tiros"])
	sum_mode = true
	unit = "pontos" if kind != "skeet" else "pratos"
	dec = 1 if kind in ["pistola", "carabina"] else 0
	span = ev["p"]["faixa"]
	foul_chance = 0.0
	quiet = true
	wait_len = 1.5 if kind != "arco" else 1.9
	hype_base = 0.12
	swt = rng.randf() * 100.0
	if kind == "arco":
		_range_arco()
	elif kind == "skeet":
		_range_skeet()
	else:
		_range_indoor()
	_pose()


func _range_arco() -> void:
	TD = 70.0
	Stage.sky(self, "dia", 70.0)
	Stage.ground(self, "grama", Vector2(260, 200), Vector3(35, 0, 0), {"scale": 0.8})
	Stage.stand(self, Vector3(75, 0, -16), Vector3(-5, 0, -16), 13)
	Stage.stand(self, Vector3(-5, 0, 22), Vector3(75, 0, 22), 13, {"seed": 8})
	Stage.boards(self, Vector3(-5, 0, -15.2), Vector3(80, 0, -15.2), 1.0, 0)
	Stage.hills(self, 420, 70)
	Stage.skyline(self, Vector3(330, 0, 0), 60, 24, 4)
	var b := Build.new()
	b.color(Color("#4a9a48"), 0.9)
	b.box(Vector3(80, 3, 0), Vector3(0.5, 6, 30))
	add_child(b.node())
	Stage.boards(self, Vector3(79.6, 1.5, -14), Vector3(79.6, 1.5, 14), 1.6, 0)
	Stage.lines(self, [["l", 0.35, -6, 0.35, 6], ["l", -2, -6, -2, 6]], 0.06, Color.WHITE, 0.012)
	target = _target(Vector3(TD, 1.3, 0), 0.61, "arco")
	target.rotation.y = -PI / 2
	_target(Vector3(TD, 1.3, 3.2), 0.61, "arco").rotation.y = -PI / 2
	A().rotation.y = 0.0
	if ath.size() > 1:
		for i in ath.size():
			if i != me:
				ath[i].position = Vector3(-6 - (i % 3) * 0.8, 0, -4 + i * 1.1)
				ath[i].rotation.y = PI / 2
				ath[i].play("parado")


func _range_indoor() -> void:
	TD = 10.0 if kind == "pistola" else 30.0
	Stage.arena(self, 22, 11, 10, {"open": [3], "height": 12.0, "seat": Color("#2457c8"), "seat2": Color("#17c3b2")})
	Stage.sky(self, "interno", 60)
	Stage.ground(self, "concreto", Vector2(46, 24), Vector3.ZERO, {"col": Color("#5a6484"), "col2": Color("#515b7a")})
	var b := Build.new()
	b.color(Color("#e8eaf2"), 0.7)
	b.box(Vector3(12.4, 2.5, 0), Vector3(0.4, 5, 21))
	b.color(Stage.NAVY, 0.6)
	b.box(Vector3(12.15, 1.4, 0), Vector3(0.1, 1.1, 20))
	b.color(Color("#d8dce8"), 0.5)
	for i in 8:
		b.box(Vector3(1.0, 0.72, -7 + i * 2.0), Vector3(0.6, 0.06, 1.1))
		b.box(Vector3(1.0, 0.36, -7 + i * 2.0), Vector3(0.08, 0.7, 0.9))
	add_child(b.node())
	for i in 8:
		var t := _target(Vector3(12.05, 1.4, -7 + i * 2.0), 0.085 if kind == "pistola" else 0.08, "pistola")
		t.rotation.y = -PI / 2
		if i == 3:
			target = t
	A().position = Vector3(0, 0, -1.0)
	for i in ath.size():
		if i != me:
			var k: int = [0, 1, 2, 4, 5, 6, 7][(i - 1) % 7]
			ath[i].position = Vector3(0, 0, -7 + k * 2.0)


func _range_skeet() -> void:
	Stage.sky(self, "dia", 200.0)
	Stage.ground(self, "mato", Vector2(900, 900))
	Stage.hills(self, 330, 46)
	var t: Array = []
	for i in 90:
		var a := lerpf(-1.5, 1.5, i / 90.0)
		t.append(Vector3(sin(a) * (95 + (i * 7) % 40), 0, -cos(a) * (95 + (i * 7) % 40)))
	Stage.trees(self, t, "pinheiro", 2)
	Stage.stand(self, Vector3(-30, 0, 9), Vector3(30, 0, 9), 10)
	var b := Build.new()
	for s: float in [-1.0, 1.0]:
		b.color(Color("#e8e2d2"), 0.8)
		b.box(Vector3(21.0 * s, 1.7 if s < 0 else 1.0, 0), Vector3(2.4, 3.4 if s < 0 else 2.0, 2.4))
		b.color(Stage.CORAL if s < 0 else Stage.TEAL, 0.7)
		b.box(Vector3(21.0 * s, 3.6 if s < 0 else 2.2, 0), Vector3(3.0, 0.4, 3.0))
	b.color(Color("#c8c8c2"), 0.9)
	for i in 8:
		var p := _station(i)
		b.box(Vector3(p.x, 0.02, p.z), Vector3(0.92, 0.05, 0.92))
	add_child(b.node())
	fx = Fx.burst(self, "prato", 40)
	for i in ath.size():
		if i != me:
			ath[i].position = Vector3(-6 + i * 1.6, 0, 6.5)
			ath[i].rotation.y = PI
			ath[i].play("parado", {"from": i * 0.7})


func _station(i: int) -> Vector3:
	if i >= 7:
		return Vector3(0, 0, -0.5)
	var a := PI - PI * i / 6.0
	return Vector3(cos(a) * 14.0, 0, sin(a) * 4.0 + 0.4)


func _target(p: Vector3, R: float, k: String) -> Node3D:
	var b := Build.new()
	var bz := R * 1.12
	b.color(Color("#e8d8b0") if k == "arco" else Color("#ffffff"), 0.9)
	if k == "arco":
		b.box(Vector3(0, 0, -0.12), Vector3(bz * 2, bz * 2, 0.22))
		b.color(Color("#7a5a3a"), 0.9)
		b.cyl(Vector3(-0.5, -1.3, -0.2), Vector3(-0.35, 0.8, -0.24), 0.035, 6)
		b.cyl(Vector3(0.5, -1.3, -0.2), Vector3(0.35, 0.8, -0.24), 0.035, 6)
		b.cyl(Vector3(0, -1.3, -1.0), Vector3(0, 0.8, -0.26), 0.035, 6)
	else:
		b.box(Vector3(0, 0, -0.02), Vector3(bz * 2.2, bz * 2.2, 0.03))
	var z := 0.0
	for r: Array in RINGS[k]:
		z += 0.0012
		b.color(r[0], 0.8)
		var rr := R * float(r[1]) / 10.0
		var n := 40
		for i in n:
			var t0 := TAU * i / n
			var t1 := TAU * (i + 1) / n
			b.tri(Vector3(0, 0, z), Vector3(cos(t0) * rr, sin(t0) * rr, z), Vector3(cos(t1) * rr, sin(t1) * rr, z))
	var nd := b.node()
	nd.position = p
	add_child(nd)
	return nd


func _pose() -> void:
	str_node = MeshInstance3D.new()
	str_node.material_override = Build.material()
	A().add_child(str_node)
	if kind == "arco":
		var b := Build.new()
		b.color(Hud.CORAL, 0.35)
		b.tube([Vector3(0, -0.3, 0.02), Vector3(0, -0.12, -0.03), Vector3(0, 0.12, -0.03), Vector3(0, 0.3, 0.02)], [0.018, 0.022, 0.022, 0.018], 8)
		b.color(Color("#f4f4f4"), 0.35)
		for s: float in [-1.0, 1.0]:
			b.tube([Vector3(0, 0.3 * s, 0.02), Vector3(0, 0.55 * s, 0.0), Vector3(0, 0.74 * s, -0.1), Vector3(0, 0.82 * s, -0.08)], [0.016, 0.013, 0.01, 0.008], 6)
		b.color(Color("#22252d"), 0.4)
		b.cyl(Vector3(0, -0.02, 0.0), Vector3(0, -0.02, 0.75), 0.008, 6)
		b.cyl(Vector3(0, 0.05, 0.0), Vector3(-0.02, 0.05, 0.14), 0.006, 6)
		gun_node = b.node()
		A().add_child(gun_node)
		var ar := Build.new()
		ar.color(Color("#22252d"), 0.4)
		ar.cyl(Vector3.ZERO, Vector3(0, 0, 0.74), 0.0035, 6)
		ar.color(Hud.GOLD, 0.6)
		for k in 3:
			var a := TAU * k / 3
			ar.quad(Vector3(0, 0, 0.02), Vector3(cos(a) * 0.016, sin(a) * 0.016, 0.02), Vector3(cos(a) * 0.012, sin(a) * 0.012, 0.09), Vector3(0, 0, 0.1))
		arrow = ar.node()
		A().add_child(arrow)
	else:
		var b := Build.new()
		if kind == "pistola":
			b.color(Color("#2a2d36"), 0.35)
			b.box(Vector3(0, 0.05, 0.1), Vector3(0.028, 0.032, 0.3))
			b.cyl(Vector3(0, 0.025, 0.02), Vector3(0, 0.025, 0.22), 0.013, 8)
			b.color(Color("#a8703c"), 0.6)
			b.box(Vector3(0, -0.015, -0.01), Vector3(0.036, 0.11, 0.05), Basis(Vector3.RIGHT, 0.25))
		else:
			var shot := kind == "skeet"
			b.color(Color("#2a2d36"), 0.3)
			b.cyl(Vector3(0, 0.05, 0.1), Vector3(0, 0.05, 0.86), 0.011, 8)
			b.cyl(Vector3(0, 0.028 if shot else 0.082, 0.1 if shot else -0.05), Vector3(0, 0.028 if shot else 0.082, 0.86 if shot else 0.16), 0.011, 8)
			b.box(Vector3(0, 0.03, 0.03), Vector3(0.035, 0.06, 0.2))
			b.color(Color("#9a5f30") if shot else Hud.CORAL, 0.45)
			b.box(Vector3(0, 0.005, 0.32), Vector3(0.042, 0.04, 0.3))
			b.tube([Vector3(0, 0.0, -0.03), Vector3(0, -0.025, -0.16), Vector3(0, -0.03, -0.36)], [0.022, 0.028, 0.04], 8)
		gun_node = b.node()
		A().add_child(gun_node)
	_rig()


func _rig() -> void:
	var a := A()
	var h := a.hip_h / 0.95
	match kind:
		"arco":
			# lado esquerdo para o alvo (+X)
			var dv := smoothstep(0.0, 1.0, draw)
			var y := 1.47 * h
			var hl := Vector3(0.74 * h, y - 0.02, 0.06)
			var nock := Vector3(lerpf(0.52, -0.02, dv) * h, y + lerpf(0.0, 0.01, dv), 0.09)
			a.set_rig({"hip": Vector3(0, a.hip_h * 0.985, 0), "rot": Vector3(0, 0, 0), "spine": Vector3(0, 18, -3), "head": Vector3(2, 58, 0), "fl": Vector3(0.2, 0.085, 0.02), "fr": Vector3(-0.2, 0.085, -0.02), "flf": Vector3(0.4, 0, 1), "frf": Vector3(-0.1, 0, 1),
				"hl": hl, "hlp": Vector3(0, -0.4, -1), "hlf": Vector3(0.9, 0.35, 0), "hln": Vector3(0.3, -0.8, 0), "hr": nock + Vector3(-0.035, 0.0, -0.02), "hrp": Vector3(-1, 0.15, -0.6), "hrf": Vector3(1, 0, 0.1), "hrn": Vector3(0, 0, -1)}, 0.25)
			a.grip = [0.55, 0.75 if draw < 1.5 else 0.1]
			var fw := Vector3(1, 0, 0)
			gun_node.transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, fw), hl + Vector3(0.02, 0, 0.0))
			var b := Build.new()
			b.color(Color("#f4f4e8"), 0.6)
			var n2 := nock if arrow.visible else Vector3(hl.x - 0.06, y, 0.06)
			for s: float in [-1.0, 1.0]:
				b.tube([gun_node.transform * Vector3(0, 0.82 * s, -0.08), n2], 0.0022, 4)
			str_node.mesh = b.mesh()
			arrow.transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, fw), nock)
		"pistola":
			# lado direito para o alvo (+X): corpo virado para -Z
			a.rotation.y = PI
			var hr := Vector3(-0.72 * h, (1.44 - 0.45 * (1.0 - draw)) * h, 0.08)
			a.set_rig({"hip": Vector3(0, a.hip_h * 0.985, 0), "spine": Vector3(0, -8, -4), "head": Vector3(0, -66, 0), "fl": Vector3(0.17, 0.085, 0), "fr": Vector3(-0.17, 0.085, 0.03), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.4, 0, 1),
				"hr": hr, "hrp": Vector3(0, -1, 0), "hrf": Vector3(-1, -0.2, 0), "hrn": Vector3(0, -0.3, 1), "hl": Vector3(0.21, 0.93 * h, 0.1), "hlp": Vector3(1, 0, -0.5), "hlf": Vector3(-0.2, -0.8, 0.4), "hln": Vector3(-1, 0, 0)}, 0.25)
			a.grip = [0.4, 1.0]
			var d := Vector3(-1, -0.6 * (1.0 - draw), 0).normalized()
			var zb := Basis(Vector3.UP.cross(d).normalized(), d.cross(Vector3.UP.cross(d).normalized()), d)
			gun_node.transform = Transform3D(zb * Basis(Vector3.RIGHT, -recoil * 0.25), hr)
		_:
			var up := 1.36 * h
			var px := pitch if kind == "skeet" else 0.0
			if kind == "carabina":
				a.rotation.y = PI / 2
			var org := Vector3(-0.13, up, 0.2)
			var f := Vector3(0, sin(px), cos(px))
			var zb := Basis(Vector3.RIGHT, -px)
			gun_node.transform = Transform3D(zb, org + f * (-0.05 * recoil))
			var g := gun_node.transform
			var twist := 28.0
			a.set_rig({"hip": Vector3(0, a.hip_h * 0.97, 0), "rot": Vector3(0, -twist, 0), "spine": Vector3(6 - rad_to_deg(px) * 0.6, 0, 0), "head": Vector3(8, twist, 10), "fl": Vector3(0.12, 0.085, 0.24), "fr": Vector3(-0.16, 0.085, -0.16), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.6, 0, 1),
				"hl": g * Vector3(0.0, -0.035, 0.36), "hlp": Vector3(0.4, -1, 0), "hlf": Vector3(-0.3, 0.2, 1), "hln": Vector3(0, 1, 0), "hr": g * Vector3(-0.01, -0.03, -0.05), "hrp": Vector3(-1, -0.4, 0), "hrf": Vector3(0.4, 0.2, 1), "hrn": Vector3(1, 0.3, 0)}, 0.2)
			a.grip = [0.6, 0.8]


func _intro_cam(u: float) -> void:
	var p := A().position
	if kind == "skeet":
		cam.to(p + Vector3(lerpf(3, 1.6, u), 1.7, -3.0), p + Vector3(0, 1.3, 0), 42, 3.0)
	else:
		cam.to(p + Vector3(lerpf(3.4, 2.4, u), 1.7, lerpf(3.4, 1.9, u) * (1.0 if kind != "pistola" else -1.0)), p + Vector3(0.1, 1.3, 0), 38, 3.0)


func _begin(n: int) -> void:
	st = "mira"
	st_t = 0.0
	draw = 0.0
	steady = 0.0
	breath = 1.0
	if arrow != null:
		arrow.visible = true
	if kind == "skeet":
		_skeet_begin(n)
		return
	aimp = Vector2(rng.randf_range(-5, 5), rng.randf_range(-5, 5))
	if n % 3 == 0:
		wind = Vector2(rng.randf_range(-2.2, 2.2), 0) if kind == "arco" else Vector2.ZERO
	if n % 3 == 0 and kind == "arco":
		hits = []
	if kind != "arco" and n == 5:
		hits = []


func _skeet_begin(n: int) -> void:
	station = mini(n / 2, 7) if tries > 8 else n
	var p := _station(station)
	A().position = p
	shots = 0
	yaw = 0.0
	pitch = 0.14
	for c: Dictionary in clays:
		(c["n"] as Node3D).queue_free()
	clays = []
	st = "chama"
	set_meta("quebrou", 0)


func _tick(dt: float) -> void:
	st_t += dt
	swt += dt
	recoil = maxf(0.0, recoil - dt * 4.0)
	if kind == "skeet":
		_skeet(dt)
		return
	match st:
		"mira":
			var hold := Ctl.held("a")
			if kind == "arco":
				draw = move_toward(draw, 1.0 if hold else 0.0, dt * (1.7 if hold else 2.5))
			else:
				draw = move_toward(draw, 1.0, dt * 1.6)
			var fix := Ctl.held("b") and breath > 0.0
			breath = clampf(breath + dt * (-0.33 if fix else 0.16), 0, 1)
			steady = move_toward(steady, 1.0 if fix else 0.0, dt * 3.0)
			var tired := maxf(0.0, st_t - 7.0) * 0.12
			var amp := (1.0 - 0.72 * steady) * (1.9 if kind == "arco" else 1.65) * (1.0 + tired) * byd(0.8, 1.0, 1.2) * (1.25 - 0.4 * float(P()["forca"]))
			if kind == "arco":
				amp *= 2.0 - draw
			sway = Vector2(sin(swt * 1.31) + 0.6 * sin(swt * 2.73 + 1.0) + 0.25 * sin(swt * 6.1), sin(swt * 1.07 + 2.0) + 0.6 * sin(swt * 2.31) + 0.25 * sin(swt * 5.3 + 1.0)) * amp
			aimp += Vector2(Ctl.aim.x, -Ctl.aim.y) * (9.0 if not Ctl.bot_on else 1.0)
			aimp = aimp.limit_length(13.0)
			_rig()
			var fire := (Ctl.up("a") and draw > 0.95) if kind == "arco" else (Ctl.hit("a") and st_t > 0.6)
			if fire:
				_fire()
			elif st_t > 20.0:
				done(0.0, "TEMPO")
				st = "espera"
		"voo":
			if st_t > (0.55 if kind == "arco" else 0.12):
				_land()
		_:
			pass
	_cams()


func _fire() -> void:
	recoil = 1.0
	st = "voo"
	st_t = 0.0
	last_hit = aimp + sway + wind * 1.0 + Vector2(rng.randfn(0, 0.25), rng.randfn(0, 0.25))
	Sfx.play("arco" if kind == "arco" else "pistola", 0.9 if kind == "arco" else 0.6, 1.0 if kind != "carabina" else 0.9)
	if arrow != null:
		arrow.visible = false
		draw = 2.0
		_rig()


func _land() -> void:
	st = "espera"
	st_t = 0.0
	var d := last_hit.length()
	var s := 0.0
	if kind == "arco":
		s = clampf(10.0 - floorf(d), 0, 10)
	else:
		s = snappedf(clampf(10.9 - d * 0.98, 0.0, 10.9), 0.1)
		if s < 1.0:
			s = 0.0
	last_score = s
	hits.append([last_hit, s])
	Sfx.play("alvo", 0.8)
	var R := {"arco": 0.61, "pistola": 0.085, "carabina": 0.08}[kind] as float
	var b := Build.new()
	if kind == "arco":
		b.color(Color("#22252d"), 0.4)
		b.cyl(Vector3.ZERO, Vector3(0, 0, 0.6), 0.004, 6)
		b.color(Hud.GOLD, 0.6)
		b.cyl(Vector3(0, 0, 0.5), Vector3(0, 0, 0.6), 0.012, 6)
	else:
		b.color(Hud.CORAL, 0.6)
		b.ball(Vector3.ZERO, 0.0035, 8)
	var nd := b.node()
	target.add_child(nd)
	nd.position = Vector3(last_hit.x, last_hit.y, 0) * R / 10.0 + Vector3(0, 0, 0.014)
	var good := s >= (9.0 if kind == "arco" else 10.2)
	hud.pop(("X! 10" if d < 0.5 else str(int(s))) if kind == "arco" else Sport.num(s, 1), Hud.GOLD if good else Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.4), 1.8)
	if good:
		cheer(0.45)
		Sfx.play("ok", 0.5)
	done(s)


func rival_mark(i: int) -> float:
	var u := clampf((power(i) - 0.35) / 0.65, 0.0, 1.05)
	var m := lerpf(float(span[0]), float(span[1]), u)
	if kind == "arco":
		return clampf(roundf(m + rng.randfn(0.0, 0.75)), 5, 10)
	if kind == "skeet":
		var c := 0.0
		for k in 2:
			c += 1.0 if rng.randf() < m else 0.0
		return c
	return snappedf(clampf(m + rng.randfn(0.0, 0.32), 7.0, 10.9), 0.1)


# ------------------------------------------------------------------ skeet

func _launch(from_left: bool, delay: float) -> void:
	var b := Build.new()
	b.color(Color("#ff7a2a"), 0.6)
	b.lathe(Vector3.ZERO, [[0.0, 0.03], [0.05, 0.028], [0.075, 0.0], [0.08, -0.012], [0.0, -0.012]], 18)
	var n := b.node()
	n.scale = Vector3.ONE * 1.9
	add_child(n)
	var s := -1.0 if from_left else 1.0
	var p := Vector3(19.8 * s, 3.05 if from_left else 1.2, -0.6)
	var v := Vector3(-19.5 * s, 9.2 if from_left else 11.4, -7.5 + rng.randf_range(-0.6, 0.6))
	clays.append({"n": n, "p": p, "v": v, "d": delay, "ok": 0})
	n.position = p
	n.visible = false


func _skeet(dt: float) -> void:
	var a := A()
	yaw = clampf(yaw - Ctl.aim.x * (0.9 if not Ctl.bot_on else 1.0), -1.5, 1.5)
	pitch = clampf(pitch - Ctl.aim.y * (0.9 if not Ctl.bot_on else 1.0), -0.05, 0.9)
	a.rotation.y = PI + yaw
	_rig()
	match st:
		"chama":
			if Ctl.hit("a") or st_t > 4.0:
				st = "voa"
				st_t = 0.0
				Sfx.play("bipe", 0.5)
				var L := attempt % 2 == 0
				_launch(L, 0.35)
				_launch(not L, 0.35 if attempt % 3 == 2 else 1.5)
				slow = byd(0.6, 0.72, 0.85)
		"voa":
			var live := 0
			for c: Dictionary in clays:
				if c["ok"] != 0:
					continue
				c["d"] = float(c["d"]) - dt
				if float(c["d"]) > 0.0:
					live += 1
					continue
				var n: Node3D = c["n"]
				if not n.visible:
					n.visible = true
					Sfx.play("vento_passa", 0.5, 1.4)
				c["v"] = (c["v"] as Vector3) + Vector3(0, -9.8 * 0.72, 0) * dt
				c["v"] = (c["v"] as Vector3) * (1.0 - 0.12 * dt)
				c["p"] = (c["p"] as Vector3) + (c["v"] as Vector3) * dt
				n.position = c["p"]
				n.rotation.y += dt * 22.0
				if (c["p"] as Vector3).y < 0.1:
					c["ok"] = -1
					n.visible = false
				else:
					live += 1
			if Ctl.hit("a") and st_t > 0.15 and shots < 2 and recoil < 0.5:
				_blast()
			if live == 0:
				st = "espera"
				slow = 1.0
				var q := int(get_meta("quebrou"))
				if q == 2:
					cheer(0.5)
				hud.pop(["NENHUM", "UM PRATO", "DOIS PRATOS!"][q], [Hud.CORAL, Hud.WHITE, Hud.GOLD][q], Vector2(hud.W * 0.5, hud.H * 0.35), 1.4)
				done(float(q))
	var e := a.position + Vector3(0, 1.62, 0)
	var f := _aim_dir()
	var r := f.cross(Vector3.UP).normalized()
	cam.to(e - f * 2.3 + r * 0.75 + Vector3(0, 0.42, 0), e + f * 30.0, 52, 14.0)


func _aim_dir() -> Vector3:
	var y := PI + yaw
	return Vector3(sin(y) * cos(pitch), sin(pitch), cos(y) * cos(pitch))


func _blast() -> void:
	shots += 1
	recoil = 1.0
	cam.shake = 0.35
	Sfx.play("espingarda", 0.8)
	var e := A().position + Vector3(0, 1.62, 0)
	var f := _aim_dir()
	for c: Dictionary in clays:
		if c["ok"] != 0 or float(c["d"]) > 0.0:
			continue
		var to := (c["p"] as Vector3) - e
		var lead := to + (c["v"] as Vector3) * (to.length() / 380.0)
		if f.angle_to(lead.normalized()) < deg_to_rad(byd(3.6, 2.7, 2.1)):
			c["ok"] = 1
			(c["n"] as Node3D).visible = false
			Fx.at(fx, c["p"])
			Sfx.play("prato", 0.8)
			set_meta("quebrou", int(get_meta("quebrou")) + 1)
			break


# ------------------------------------------------------------------ câmera e grafismo

func _cams() -> void:
	var p := A().position
	var sz := -1.0 if kind == "pistola" else 1.0
	if kind == "arco" and (st == "voo" or (st == "espera" and st_t < 1.1)):
		if st == "voo":
			cam.to(p + Vector3(6, 1.7, 1.6), Vector3(TD, 1.3, 0), 30, 14.0)
		else:
			cam.cut(target.position + Vector3(-2.2, 0.25, 0.75), target.position, 38)
	elif st == "espera" and st_t < 1.2:
		cam.to(p + Vector3(1.5, 1.6, 1.0 * sz), p + Vector3(0.0, 1.5, 0), 34, 5.0)
	elif kind == "carabina":
		cam.to(p + Vector3(1.9, 1.62, 1.5), p + Vector3(0.2, 1.3, -0.1), 40, 4.0)
	else:
		if kind == "arco" and st == "mira" and st_t < 0.1:
			cam.cut(p + Vector3(2.2, 1.65, 2.0), p + Vector3(0.2, 1.35, 0), 40)
		cam.to(p + Vector3(2.2, 1.65, 2.0 * sz), p + Vector3(0.25, 1.35, 0), 40, 4.0)


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results)
	if phase != "play":
		return
	h.board(str(ev["prova"]), standings())
	h.clock("%d/%d" % [mini(attempt + 1, tries), tries], "TIRO" if kind != "skeet" else "DUPLA")
	if kind == "skeet":
		var c := h.size * 0.5
		h.draw_arc(c, 34, 0, TAU, 40, Color.WHITE, 3, true)
		h.draw_circle(c, 4, Hud.CORAL, true, -1, true)
		h.hint("{a} chama os pratos" if st == "chama" else "{mouse} mira um pouco à frente  ·  {a} atira (2 tiros)", h.H - 50, 24)
		for i in 2:
			h.draw_circle(Vector2(h.W - 90 - i * 40, 180), 13, Hud.GOLD if i < 2 - shots else Color(1, 1, 1, 0.2), true, -1, true)
		return
	# luneta
	var R := 190.0
	var c := Vector2(h.W - 290, h.H * 0.5 + 20)
	h.draw_circle(c, R + 44, Color(Hud.NAVY, 0.92), true, -1, true)
	h.draw_circle(c, R + 34, Color("#9fc48a") if kind == "arco" else Color("#e8eaf2"), true, -1, true)
	for r: Array in RINGS["arco" if kind == "arco" else "pistola"]:
		var rr := R * float(r[1]) / 10.0
		h.draw_circle(c, rr, Color(str(r[0])), true, -1, true)
		var dark := Color(str(r[0])).get_luminance() < 0.3
		h.draw_arc(c, rr, 0, TAU, 64, Color(1, 1, 1, 0.35) if dark else Color(0, 0, 0, 0.35), 1.2, true)
	for k in hits.size():
		var p: Vector2 = c + Vector2(hits[k][0].x, -hits[k][0].y) * R / 10.0
		if p.distance_to(c) < R + 30:
			h.draw_circle(p, 7, Hud.NAVY, true, -1, true)
			h.draw_circle(p, 5, Hud.TEAL if k < hits.size() - 1 else Hud.CORAL, true, -1, true)
	if st == "mira" and acting:
		var a := aimp + sway
		var p := c + Vector2(a.x, -a.y) * R / 10.0
		p = c + (p - c).limit_length(R + 26)
		h.draw_arc(p, 17, 0, TAU, 32, Color.BLACK, 5, true)
		h.draw_arc(p, 17, 0, TAU, 32, Hud.TEAL if steady > 0.5 else Color.WHITE, 3, true)
		h.draw_circle(p, 3.0, Hud.CORAL, true, -1, true)
	h.bar(Rect2(c.x - 150, c.y + R + 74, 300, 14), breath, Hud.TEAL if breath > 0.3 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "")
	h.text(Vector2(c.x, c.y + R + 104), "FÔLEGO", 20, Hud.WHITE, "destaque", 0, 5)
	if kind == "arco":
		h.text(Vector2(c.x, c.y - R - 84), "VENTO %s %s" % ["◀" if wind.x < 0 else "▶", Sport.num(absf(wind.x) * 1.5, 1)], 26, Hud.GOLD, "destaque", 0, 6)
		if st == "mira":
			h.bar(Rect2(h.W * 0.5 - 150, h.H - 120, 300, 14), clampf(draw, 0, 1), Hud.GOLD, Vector2(-1, -1), Vector2(-1, -1), "")
		h.hint("Segure {a} para puxar, {mouse} mira, {b} prende o fôlego, solte {a}", h.H - 50, 24)
	else:
		h.hint("{mouse} mira  ·  segure {b} para prender o fôlego  ·  {a} atira", h.H - 50, 24)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_aim = Vector2.ZERO
	if kind == "skeet":
		if st == "chama":
			Ctl.bot_btn["a"] = st_t > 0.3
			return
		for c: Dictionary in clays:
			if c["ok"] == 0 and float(c["d"]) <= 0.0:
				var to: Vector3 = (c["p"] as Vector3) + (c["v"] as Vector3) * 0.06 - A().position - Vector3(0, 1.62, 0)
				var y := wrapf(atan2(to.x, to.z) - PI, -PI, PI)
				var pi2 := atan2(to.y, Vector2(to.x, to.z).length())
				var e := Vector2(y - yaw, pi2 - pitch)
				Ctl.bot_aim = Vector2(-clampf(e.x, -0.05, 0.05), -clampf(e.y, -0.05, 0.05))
				Ctl.bot_btn["a"] = e.length() < 0.03 and int(t * 60) % 9 == 0
				return
		return
	if st != "mira":
		return
	var want := -wind * (0.85)
	var e := want - aimp - sway * 0.35
	Ctl.bot_aim = Vector2(clampf(e.x, -0.12, 0.12), -clampf(e.y, -0.12, 0.12))
	Ctl.bot_btn["b"] = st_t > 1.6
	var good := (aimp + sway + wind).length() < 0.8 + maxf(0, st_t - 3.0) * 0.4
	if kind == "arco":
		Ctl.bot_btn["a"] = not (st_t > 2.0 and good and draw > 0.97)
	else:
		Ctl.bot_btn["a"] = st_t > 2.0 and good
