extends Sport
## Skate (street e park) e BMX freestyle. A pista tem uma parede em cada ponta e três linhas no meio.
## O atleta anda sobre o perfil da linha (x, altura) por comprimento de arco; saltos e corrimãos são trechos do perfil.

const G := 9.8
const LANES := [-5.0, 0.0, 5.0]
const RUN_T := 45.0

const FLIPS := {"": ["Kickflip", 1.5], "up": ["Heelflip", 1.7], "down": ["Pop shove-it", 1.3], "left": ["Varial flip", 1.9], "right": ["360 flip", 2.4]}
const GRABS := {"": ["Indy", 1.2], "up": ["Nosegrab", 1.3], "down": ["Tailgrab", 1.3], "left": ["Melon", 1.4], "right": ["Stalefish", 1.7]}
const GRINDS := {"": ["50-50", 1.3], "up": ["Nosegrind", 1.8], "down": ["5-0", 1.7], "left": ["Boardslide", 1.6], "right": ["Smith grind", 2.0]}
const WHIPS := {"": ["Tailwhip", 2.0], "up": ["Barspin", 1.6], "down": ["Tailwhip duplo", 3.0], "left": ["Bike flip", 3.2], "right": ["Bike flip", 3.2]}
const HOLDS := {"": ["Superman", 1.9], "up": ["No-hander", 1.5], "down": ["No-footer", 1.4], "left": ["Tabletop", 1.6], "right": ["Tabletop", 1.6]}

var kind := "park"
var bmx := false
var X := 14.0                      # borda das paredes
var H := 2.7
var prof: Array = []               # por linha: {pts, cum, len, ev: [sA, sB, tipo], y}
var a: Athlete
var bd: Node3D                     # skate ou bicicleta
var st := "espera"                 # espera, chao, ar, trilho, caiu, nota
var st_t := 0.0
var s := 0.0
var dirn := 1.0
var v := 0.0
var lane := 1
var next_lane := 1
var z := 0.0
var z_from := 0.0
var pos := Vector3.ZERO
var bas := Basis.IDENTITY
var crouch := 0.0
var rel_t := 9.0                   # tempo desde que soltou {a}
var hold_t := 0.0
var goofy := false
var air := {}
var grind := {}
var sum := 0.0
var used: Dictionary = {}
var falls := 0
var clock := RUN_T
var runs: Array = []
var over := false
var rivals: Array = []
var combo: Array = []
var last_txt := ""
var fall := {}
var roll := 0.0
var dust: GPUParticles3D
var side_cam := 0.0


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	bmx = kind == "bmx"
	hype_base = 0.3
	intro_len = 6.0
	match kind:
		"street":
			X = 16.0
			H = 1.7
		"bmx":
			X = 18.0
			H = 3.5
	a = ath[me]
	goofy = rng.randf() < 0.5
	for i in ath.size():
		ath[i].visible = i == me
	_course()
	var c := Person.col(P()["pais"], 0)
	bd = Gear.bike("bmx", c if c.get_luminance() < 0.8 else Person.col(P()["pais"], 1)) if bmx else Gear.skateboard(c)
	add_child(bd)
	if kind != "street":
		Gear.helmet(a, "skate", c)
	dust = Fx.burst(self, "poeira", 14)
	for i in people.size():
		rivals.append(0.0 if i == me else snappedf(clampf(rng.randfn(52.0 + 38.0 * power(i), 5.0) + byd(-5.0, 0.0, 4.0), 30.0, 97.5), 0.01))
	_drop(-1.0, 1)
	st = "espera"
	_pose(0.0)


# ------------------------------------------------------------------ pista

## Transição circular de (0,0) até a altura h, terminando em ang graus. Devolve pontos (x, y).
static func _arc(h: float, ang: float, n := 14) -> PackedVector2Array:
	var t1 := deg_to_rad(ang)
	var R := h / (1.0 - cos(t1))
	var out := PackedVector2Array()
	for i in n + 1:
		var t := t1 * i / n
		out.append(Vector2(R * sin(t), R * (1.0 - cos(t))))
	return out


## Meio da linha: metade direita do perfil, de x = 0 para fora, e o trecho especial [xA, xB, tipo, altura].
func _mid(k: int) -> Dictionary:
	var half := PackedVector2Array()
	match [kind, k]:
		["park", 0], ["bmx", 0]:                      # espinha
			var h := 1.9 if not bmx else 2.5
			var q := _arc(h, 66.0)
			var w := q[-1].x + 0.12
			half = PackedVector2Array([Vector2(0, h), Vector2(0.12, h)])
			for i in range(q.size() - 2, -1, -1):
				half.append(Vector2(w - q[i].x, q[i].y))
			return {"half": half, "ev": [0.12, "salto"], "nome": "espinha", "tr": 1.9}
		["park", 1], ["bmx", 1], ["bmx", 2]:         # mesa de salto
			var h := 1.35 if not bmx else (2.1 if k == 1 else 1.6)
			var tb := 2.2 if not bmx else (2.9 if k == 1 else 2.2)
			var q := _arc(h, 40.0)
			var w := q[-1].x + tb
			half = PackedVector2Array([Vector2(0, h), Vector2(tb, h)])
			for i in range(q.size() - 2, -1, -1):
				half.append(Vector2(w - q[i].x, q[i].y))
			return {"half": half, "ev": [tb, "salto"], "nome": "mesa"}
		["street", 0]:                                # escadaria dupla com vão
			half = PackedVector2Array([Vector2(0, 0), Vector2(0.9, 0), Vector2(1.9, 0.95), Vector2(4.4, 0.95), Vector2(5.4, 0.72), Vector2(7.4, 0.0)])
			return {"half": half, "ev": [1.95, "salto"], "nome": "escada"}
		["street", 1]:
			half = PackedVector2Array([Vector2(0, 0), Vector2(9.0, 0)])
			return {"half": half, "ev": [3.4, "trilho"], "nome": "borda", "h": 0.48}
		["street", 2]:                                # caixote com rampas e corrimão
			half = PackedVector2Array([Vector2(0, 0.8), Vector2(3.6, 0.8), Vector2(6.8, 0.0)])
			return {"half": half, "ev": [3.1, "trilho"], "nome": "corrimão", "h": 1.28}
	half = PackedVector2Array([Vector2(0, 0), Vector2(8.0, 0)])
	return {"half": half, "ev": [3.0, "trilho"], "nome": "borda", "h": 0.50}


func _course() -> void:
	var out := kind != "x"
	Stage.sky(self, str(ev["p"].get("hora", "tarde")), 30.0 if out else 0.0)
	Stage.ground(self, "asfalto", Vector2(400, 400), Vector3(0, -0.02, 0))
	Stage.ground(self, "concreto", Vector2(X * 2.0 + 18, 26), Vector3(0, 0.0, 0), {"col": Color("#c9ccd2"), "col2": Color("#b6bac2")})
	var wall := _arc(H, 80.0 if kind != "street" else 62.0, 18)
	var ww := wall[-1].x
	var b := Build.new()
	var con := Color("#cfd3da")
	var art := [Color("#ff5a4e"), Color("#17c3b2"), Color("#ffd23d"), Color("#6c4df0")]
	# paredes das pontas
	for sg: float in [-1.0, 1.0]:
		var poly := PackedVector2Array()
		for q in wall:
			poly.append(Vector2(sg * (X - ww + q.x), q.y))
		poly.append(Vector2(sg * (X + 3.2), H))
		poly.append(Vector2(sg * (X + 3.2), 0))
		for zi in 6:
			b.color(con if zi % 2 == 0 else Color("#bcd3df").lerp(art[(zi + (0 if sg < 0 else 2)) % 4], 0.55), 0.62)
			b.prism(poly, -9.0 + zi * 3.0, -6.0 + zi * 3.0)
		b.color(Color("#dfe4ea"), 0.15)
		b.cyl(Vector3(sg * (X - 0.02), H + 0.01, -9), Vector3(sg * (X - 0.02), H + 0.01, 9), 0.032, 8)
		b.color(Color("#2a3148"), 0.5)
		for zz: float in [-9.0, -6.0, -3.0, 0.0, 3.0, 6.0, 9.0]:
			b.cyl(Vector3(sg * (X + 3.1), H, zz), Vector3(sg * (X + 3.1), H + 1.1, zz), 0.025, 6)
		b.cyl(Vector3(sg * (X + 3.1), H + 1.1, -9), Vector3(sg * (X + 3.1), H + 1.1, 9), 0.03, 6)
	for k in 3:
		var m := _mid(k)
		var half: PackedVector2Array = m["half"]
		var zc: float = LANES[k]
		# perfil completo da esquerda para a direita
		var pts := PackedVector2Array()
		for i in range(wall.size() - 1, -1, -1):
			pts.append(Vector2(-(X - ww + wall[i].x), wall[i].y))
		for i in range(half.size() - 1, -1, -1):
			if half[i].x > 0.0 or i == 0:
				pts.append(Vector2(-half[i].x, half[i].y))
		for i in range(1, half.size()):
			pts.append(half[i])
		for i in wall.size():
			pts.append(Vector2(X - ww + wall[i].x, wall[i].y))
		var cum := PackedFloat32Array([0.0])
		for i in range(1, pts.size()):
			cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
		var e: Array = m["ev"]
		var d := {"pts": pts, "cum": cum, "len": cum[-1], "tipo": e[1], "nome": m["nome"], "h": m.get("h", 0.0)}
		d["sA"] = _s_at(d, -float(e[0]))
		d["sB"] = float(d["len"]) - float(d["sA"])
		prof.append(d)
		_build_mid(b, k, m, half, zc, con, art)
	# faixa pintada no chão
	b.color(Stage.CORAL, 0.75)
	b.box(Vector3(0, 0.004, 9.8), Vector3(X * 1.4, 0.006, 0.5))
	add_child(b.node())
	var gx := X + 6.0
	Stage.stand(self, Vector3(gx, 0, -13.5), Vector3(-gx, 0, -13.5), 16, {"seed": 4})
	Stage.stand(self, Vector3(-gx - 1.0, 0, -11), Vector3(-gx - 1.0, 0, 9), 12, {"seed": 5})
	Stage.stand(self, Vector3(gx + 1.0, 0, 9), Vector3(gx + 1.0, 0, -11), 12, {"seed": 6})
	Stage.boards(self, Vector3(-gx + 1, 0, -12.6), Vector3(gx - 1, 0, -12.6), 0.9, 1)
	var pal: Array = []
	for i in 16:
		pal.append(Vector3((i - 7.5) * 7.0 + rng.randf_range(-1.5, 1.5), 0, -31.0 - rng.randf_range(0, 6)))
	for i in 8:
		pal.append(Vector3((-1.0 if i % 2 else 1.0) * rng.randf_range(38, 46), 0, -26.0 + i * 5.0))
	Stage.trees(self, pal, "palmeira", 4)
	Stage.skyline(self, Vector3(0, 0, -260), 420, 46, 6, 80.0)
	Stage.hills(self, 520.0, 90.0, Color("#8a7f5a"), 5)
	# público de pé nas plataformas
	var seats: Array = []
	for sg: float in [-1.0, 1.0]:
		for i in 7:
			if absf(-8.0 + i * 2.6) > 6.6:
				seats.append(Transform3D(Basis(Vector3.UP, -sg * PI * 0.5), Vector3(sg * (X + 2.2), H, -8.0 + i * 2.6)))
	Stage.crowd(self, seats, 1.0, 3, true)


func _build_mid(b: Build, k: int, m: Dictionary, half: PackedVector2Array, zc: float, con: Color, art: Array) -> void:
	var w := 2.1
	var nome: String = m["nome"]
	if nome == "borda":
		var h: float = m["h"]
		b.color(Color("#e7e3da"), 0.35)
		b.box(Vector3(0, h * 0.5, zc - 0.55), Vector3(7.2, h, 0.95))
		b.color(art[1], 0.4)
		b.box(Vector3(0, h * 0.42, zc - 0.55), Vector3(7.24, h * 0.30, 0.97))
		b.color(Color("#aab0ba"), 0.15)
		b.box(Vector3(0, h - 0.02, zc - 0.08), Vector3(7.22, 0.05, 0.05))
		return
	var poly := PackedVector2Array()
	for i in range(half.size() - 1, -1, -1):
		if half[i].x > 0.0:
			poly.append(Vector2(-half[i].x, half[i].y))
	for i in half.size():
		if half[i].x > 0.0:
			poly.append(half[i])
	if nome == "escada":
		# dois blocos com degraus para o vão
		for sg: float in [-1.0, 1.0]:
			var q := PackedVector2Array([Vector2(sg * 7.4, 0.0), Vector2(sg * 5.4, 0.72), Vector2(sg * 4.4, 0.95), Vector2(sg * 1.95, 0.95)])
			for t in 5:
				q.append(Vector2(sg * (1.95 - 0.24 * t), 0.95 - 0.19 * (t + 1)))
				if t < 4:
					q.append(Vector2(sg * (1.95 - 0.24 * (t + 1)), 0.95 - 0.19 * (t + 1)))
			b.color(con if sg < 0 else Color("#d8c9b4"), 0.62)
			b.prism(q, zc - w, zc + w)
			b.color(art[0], 0.5)
			b.box(Vector3(sg * 1.98, 0.955, zc), Vector3(0.10, 0.012, w * 2.0))
		return
	var cor: Color = [art[3], art[2], art[0]][k]
	for zi in 3:
		b.color(con if zi == 1 else con.lerp(cor, 0.62), 0.60)
		b.prism(poly, zc - w + zi * w * 2.0 / 3.0, zc - w + (zi + 1) * w * 2.0 / 3.0)
	b.color(Color("#dfe4ea"), 0.15)
	var e: Array = m["ev"]
	if nome in ["espinha", "mesa"]:
		for sg: float in [-1.0, 1.0]:
			b.cyl(Vector3(sg * float(e[0]), half[0].y + 0.012, zc - w), Vector3(sg * float(e[0]), half[0].y + 0.012, zc + w), 0.03, 8)
	if nome == "corrimão":
		var h: float = m["h"]
		b.color(Color("#e8483c"), 0.2)
		b.tube([Vector3(-4.6, h - 0.42, zc), Vector3(-3.2, h, zc), Vector3(3.2, h, zc), Vector3(4.6, h - 0.42, zc)], 0.032, 9)
		for x: float in [-3.4, -1.2, 1.2, 3.4]:
			b.cyl(Vector3(x, 0.7 if absf(x) < 3.5 else 0.3, zc), Vector3(x, h - 0.03, zc), 0.024, 7)


static func _s_at(d: Dictionary, x: float) -> float:
	var pts: PackedVector2Array = d["pts"]
	var cum: PackedFloat32Array = d["cum"]
	for i in range(1, pts.size()):
		if pts[i].x >= x and pts[i].x > pts[i - 1].x:
			return lerpf(cum[i - 1], cum[i], clampf((x - pts[i - 1].x) / (pts[i].x - pts[i - 1].x), 0, 1))
	return cum[-1]


## Ponto e direção (tangente para +x) no comprimento q da linha.
static func _at(d: Dictionary, q: float) -> Array:
	var pts: PackedVector2Array = d["pts"]
	var cum: PackedFloat32Array = d["cum"]
	q = clampf(q, 0.0, float(d["len"]))
	var i := clampi(cum.bsearch(q), 1, pts.size() - 1)
	var u := (q - cum[i - 1]) / maxf(cum[i] - cum[i - 1], 1e-5)
	var t := (pts[i] - pts[i - 1]).normalized()
	# suaviza a direção entre os trechos
	if u > 0.5 and i + 1 < pts.size():
		t = t.lerp((pts[i + 1] - pts[i]).normalized(), u - 0.5)
	elif u < 0.5 and i > 1:
		t = t.lerp((pts[i - 1] - pts[i - 2]).normalized(), 0.5 - u)
	return [pts[i - 1].lerp(pts[i], u), t.normalized()]


# ------------------------------------------------------------------ volta

func _play() -> void:
	hud.say("Volta 1 de 2", "45 segundos. Vale a melhor volta", Hud.GOLD, 2.0)
	_drop(-1.0, 1)
	st = "chao"


## Entra na pista descendo da borda.
func _drop(from: float, ln: int) -> void:
	dirn = -from
	lane = ln
	next_lane = ln
	z = LANES[ln]
	z_from = z
	s = 0.02 if from < 0.0 else float(prof[ln]["len"]) - 0.02
	v = 2.6
	st = "chao"
	st_t = 0.0
	crouch = 0.6
	rel_t = 9.0
	combo = []
	bd.visible = true
	bas = _ground_bas()


func _tick(dt: float) -> void:
	st_t += dt
	rel_t += dt
	if st in ["chao", "ar", "trilho", "caiu"] and not over:
		clock = maxf(0.0, clock - dt)
		if clock <= 0.0:
			over = true
			Sfx.play("buzina", 0.6)
	if Ctl.held("a"):
		hold_t += dt
	elif hold_t > 0.0:
		rel_t = 0.0 if hold_t > 0.08 else 9.0
		hold_t = 0.0
	match st:
		"chao": _ground(dt)
		"ar": _air(dt)
		"trilho": _rail(dt)
		"caiu": _fallen(dt)
		"nota":
			if st_t > 3.6:
				if runs.size() >= 2:
					if phase == "play":
						finish(_table(), 2.0)
				else:
					sum = 0.0
					used = {}
					falls = 0
					clock = RUN_T
					over = false
					_drop(-1.0, 1)
					cam.cut(_cam_pos(), pos)
					hud.say("Volta 2 de 2", "", Hud.GOLD, 1.6)
	if st in ["espera", "nota"]:
		_pose(dt)
	if st != "nota":
		cam.to(_cam_pos(), pos + Vector3(dirn * 0.8, 0.55, 0), 42, 5.5)
	else:
		cam.to(pos + Vector3(2.5, 1.5, 4.2), pos + Vector3(0, 1.0, 0), 38, 2.5)


func _cam_pos() -> Vector3:
	return Vector3(clampf(pos.x * 0.94, -X, X) - dirn * 1.0, maxf(1.5, pos.y * 0.75 + 1.1), pos.z + 8.6)


func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(10, -9, u), lerpf(7.0, 3.6, u), lerpf(15, 6.5, u)), Vector3(lerpf(0, -X, u), lerpf(0.5, H + 0.6, u), 0), 46, 3.0)
	_pose(1.0 / 60.0)


func _end_run() -> void:
	runs.append(score())
	st = "nota"
	st_t = 0.0
	pos = Vector3(pos.x, float(_at(prof[lane], s)[0].y), pos.z)
	hud.say(Sport.num(score()), "Nota da volta %d" % runs.size(), Hud.GOLD if score() > 80.0 else Hud.WHITE, 3.2)
	note("volta %d nota %.2f quedas %d" % [runs.size(), score(), falls])
	a.play("comemorar_pulo" if score() > 75.0 else "parado", {"blend": 0.3})
	cheer(0.95 if score() > 78.0 else 0.6)


func score() -> float:
	return snappedf(clampf(100.0 * (1.0 - exp(-sum / 22.0)) - 7.0 * falls, 0.0, 99.5), 0.01)


# ------------------------------------------------------------------ no chão

func _ground(dt: float) -> void:
	var d: Dictionary = prof[lane]
	var q := _at(d, s)
	var t: Vector2 = q[1]
	var up := t.y * dirn                  # subindo é positivo
	v += -G * up * dt - 0.30 * dt
	var hold := Ctl.held("a")
	crouch = move_toward(crouch, 1.0 if hold else 0.12, dt * (4.0 if hold else 9.0))
	# embalar: agachar na descida e no fundo ganha velocidade
	if hold and up < 0.25 and v < 11.5:
		v += dt * 2.6
	elif absf(t.y) < 0.1 and v < _cruise():
		v += dt * 3.0
	v = clampf(v, 2.2, 12.5)
	var s0 := s
	s += dirn * v * dt
	roll += v * dt
	_z_move(q[0].x)
	# escolhe a próxima linha
	if absf(Ctl.dir.y) > 0.5:
		var w := -1 if Ctl.dir.y > 0 else 1
		next_lane = clampi(1 + w if lane == 1 else (lane if signi(lane - 1) == w else 1), 0, 2)
	Sfx.loop("rola_skate", 0.10 + 0.035 * v, 0.8 + v * 0.03)
	var sA := float(d["sA"]) if dirn > 0 else float(d["sB"])
	var sB := float(d["sB"]) if dirn > 0 else float(d["sA"])
	if (s0 - sA) * dirn < 0.0 and (s - sA) * dirn >= 0.0:
		if d["tipo"] == "salto":
			s = sA
			_jump(sA, sB)
			return
		elif rel_t < 0.26 or (hold and hold_t > 0.15 and dif == 0):
			s = sA
			_grind_on(sA, sB)
			return
	var ended := s <= 0.0 if dirn < 0 else s >= float(d["len"])
	if ended:
		s = clampf(s, 0.0, float(d["len"]))
		if over:
			_end_run()
			return
		_wall_air()
		return
	_place_ground(dt)


func _cruise() -> float:
	return sqrt(2.0 * G * H) * (1.12 if kind != "street" else 1.35)


## Ao cruzar a pista, vai da linha de saída até a linha escolhida.
func _z_move(x: float) -> void:
	var u := clampf((x * dirn + X) / (X * 0.62), 0, 1)
	z = lerpf(z_from, LANES[lane] + (0.35 if prof[lane]["nome"] == "borda" else 0.0), u * u * (3.0 - 2.0 * u))


func _pop() -> float:
	if hold_t > 0.0:
		return 0.35
	return clampf(1.0 - maxf(0.0, rel_t - 0.05) / 0.26, 0.0, 1.0)


func _dir_key() -> String:
	var q := Ctl.dir
	if q.length() < 0.45:
		return ""
	if absf(q.x) > absf(q.y):
		return "left" if q.x < 0 else "right"
	return "up" if q.y > 0 else "down"


func _wall_air() -> void:
	var q := _pop()
	var vy := clampf(v, 3.2, 9.5) * (0.88 + 0.22 * q) + (0.9 * q if kind == "street" else 0.0)
	var T := maxf(2.0 * vy / G, 0.62)
	air = {"wall": true, "T": T, "h": G * T * T / 8.0, "q": q, "x0": dirn * X, "y0": H, "z0": z, "z1": clampf(z + clampf(float(LANES[next_lane]) - z, -1.6, 1.6), -6.6, 6.6), "v": v}
	_air_begin()


func _jump(sA: float, sB: float) -> void:
	var q := _pop()
	var p0: Vector2 = _at(prof[lane], sA)[0]
	var p1: Vector2 = _at(prof[lane], sB)[0]
	var D := absf(p1.x - p0.x)
	var tr: bool = prof[lane]["nome"] == "espinha"
	var T := clampf(D / maxf(v * 0.74, 1.0), 0.62, 1.15) + 0.28 * q + (0.35 if tr else 0.0) + (0.12 if bmx else 0.0)
	air = {"wall": false, "T": T, "h": G * T * T / 8.0, "q": q, "x0": p0.x, "x1": p1.x, "y0": p0.y, "z0": z, "z1": z, "s1": sB, "v": maxf(v, 6.0), "tr": tr}
	_air_begin()


func _air_begin() -> void:
	st = "ar"
	st_t = 0.0
	air.merge({"spin": 0.0, "sv": 0.0, "grab": "", "gt": 0.0, "flip": "", "ft": 0.0, "flips": [], "grabs": [], "pitch": 0.0, "pv": 0.0, "b0": bas, "side": 1.0 if rng.randf() < 0.5 else -1.0}, true)
	Sfx.play("skate_bate", 0.7, 1.05)
	if float(air["q"]) > 0.75:
		hud.pop("POP PERFEITO", Hud.TEAL)
	hype = maxf(hype, 0.55)


# ------------------------------------------------------------------ no ar

func _air(dt: float) -> void:
	var T: float = air["T"]
	var u := clampf(st_t / T, 0, 1)
	# giro com o direcional; solto, encaixa no meio giro mais próximo
	var ix := Ctl.dir.x
	var sp: float = air["spin"]
	if absf(ix) > 0.3 and absf(Ctl.dir.y) < 0.75:
		air["sv"] = move_toward(float(air["sv"]), ix * (430.0 if not bmx else 390.0), dt * 2600.0)
	else:
		var near := roundf(sp / 180.0) * 180.0
		air["sv"] = move_toward(float(air["sv"]), clampf((near - sp) * 7.0, -260, 260) * byd(1.0, 0.75, 0.45), dt * 2600.0)
	air["spin"] = sp + float(air["sv"]) * dt
	if bmx and absf(Ctl.dir.y) > 0.6 and absf(ix) < 0.5 and air["grab"] == "" and air["flip"] == "" and not Ctl.held("x") and not Ctl.held("b"):
		air["pv"] = move_toward(float(air["pv"]), signf(Ctl.dir.y) * 400.0, dt * 2600.0)
	else:
		var pp: float = air["pitch"]
		var near := roundf(pp / 360.0) * 360.0
		air["pv"] = move_toward(float(air["pv"]), clampf((near - pp) * 6.0, -340, 340), dt * 2600.0)
	air["pitch"] = float(air["pitch"]) + float(air["pv"]) * dt
	# manobras de skate/bike e agarradas
	if air["flip"] != "":
		air["ft"] = float(air["ft"]) + dt / (0.44 if not bmx else 0.52)
		if float(air["ft"]) >= 1.0:
			air["flips"].append(air["flip"])
			air["flip"] = ""
	elif Ctl.hit("b") and air["grab"] == "":
		air["flip"] = _dir_key() if _dir_key() != "" else "neutro"
		air["ft"] = 0.0
		Sfx.play("vento_passa", 0.4, 1.4)
	if air["flip"] == "" and Ctl.held("x"):
		if air["grab"] == "":
			air["grab"] = _dir_key() if _dir_key() != "" else "neutro"
			air["gt"] = 0.0
		air["gt"] = float(air["gt"]) + dt
	elif air["grab"] != "":
		if float(air["gt"]) > 0.22:
			air["grabs"].append([air["grab"], air["gt"]])
		air["grab"] = ""
	# posição
	var arc := 4.0 * u * (1.0 - u) * float(air["h"])
	if air["wall"]:
		z = lerpf(air["z0"], air["z1"], u)
		pos = Vector3(float(air["x0"]) - dirn * 0.22 * sin(PI * u), H + arc, z)
	else:
		pos = Vector3(lerpf(air["x0"], air["x1"], u), lerpf(air["y0"], air["y0"], u) + arc, z)
	bas = _air_bas(u)
	_pose(dt)
	if u >= 1.0:
		_land()


func _air_bas(u: float) -> Basis:
	var spin := deg_to_rad(float(air["spin"]))
	var f: Vector3
	var n: Vector3
	if air["wall"]:
		# sobe de costas para a pista e volta de frente: meio giro em torno do eixo que sai da parede
		n = Vector3(-dirn, 0.28 * sin(PI * u), 0).normalized()
		f = Vector3(0, 1, 0)
		f = (f - n * f.dot(n)).normalized()
		var e := smoothstep(0.05, 0.92, u)
		f = f.rotated(n, PI * e * float(air["side"]))
		f = f.rotated(n, spin)
	else:
		var ang := (deg_to_rad(38.0) if not air.get("tr", false) else deg_to_rad(58.0)) * (1.0 if prof[lane]["nome"] != "escada" else 0.30)
		var pt := lerpf(ang, -ang, u)
		f = Vector3(dirn * cos(pt), sin(pt), 0)
		n = Vector3(-dirn * sin(pt), cos(pt), 0)
		f = f.rotated(n, spin)
	var x := n.cross(f).normalized()
	var b := Basis(x, n, f)
	if absf(float(air["pitch"])) > 0.1:
		b = b * Basis(Vector3.RIGHT, deg_to_rad(-float(air["pitch"])))
	return b


func _land() -> void:
	var sp: float = air["spin"]
	var off := absf(wrapf(sp, -90.0, 90.0))
	var poff := absf(wrapf(float(air["pitch"]), -180.0, 180.0))
	var bad := ""
	if air["flip"] != "" and float(air["ft"]) < 0.90:
		bad = "NÃO COMPLETOU"
	elif off > byd(62.0, 50.0, 38.0) or poff > byd(75.0, 58.0, 44.0):
		bad = "GIRO INCOMPLETO"
	elif air["grab"] != "" and float(air["gt"]) > 0.12 and dif > 0 and Ctl.held("x"):
		bad = "SOLTE ANTES DE POUSAR"
	if bad != "":
		hud.pop(bad, Hud.CORAL)
		_fall()
		return
	_score_air(sp, off + poff * 0.5)
	bas = _ground_after()
	if air["wall"]:
		dirn = -dirn
		lane = next_lane
		z_from = z
		s = 0.02 if dirn > 0.0 else float(prof[lane]["len"]) - 0.02
		v = clampf(float(air["v"]) * 0.96, 3.0, 9.5)
	else:
		s = float(air["s1"])
		v = float(air["v"]) * 0.97
	st = "chao"
	st_t = 0.0
	crouch = 1.0
	Sfx.play("skate_bate", 0.9, 0.85)
	Ctl.rumble(0.25, 0.35, 0.09)
	Fx.at(dust, pos, Vector3.UP)
	_place_ground(1.0 / 60.0)


func _ground_after() -> Basis:
	return bas


func _score_air(sp: float, off: float) -> void:
	var hgt: float = air["h"]
	var n := int(roundf(absf(sp) / 180.0)) * 180
	var parts: Array = []
	var val := 0.30 + 0.42 * hgt + 0.4 * float(air["q"])
	var fl := int(roundf(absf(float(air["pitch"])) / 360.0))
	if fl > 0:
		parts.append(("Duplo " if fl > 1 else "") + ("backflip" if float(air["pitch"]) > 0.0 else "frontflip"))
		val += 2.0 * fl + (0.5 if float(air["pitch"]) < 0.0 else 0.0)
	if n > 0:
		parts.append(str(n + (180 if air["wall"] and n % 360 == 180 and false else 0)))
		val += n / 180.0 * 0.95
	var tb: Dictionary = FLIPS if not bmx else WHIPS
	for k: String in air["flips"]:
		var q: Array = tb["" if k == "neutro" else k]
		parts.append(q[0])
		val += float(q[1])
	tb = GRABS if not bmx else HOLDS
	for g: Array in air["grabs"]:
		var q: Array = tb["" if g[0] == "neutro" else g[0]]
		parts.append(q[0])
		val += float(q[1]) * clampf(0.6 + float(g[1]) * 0.7, 0.6, 1.25)
	if parts.is_empty():
		parts.append("Aéreo" if air["wall"] else "Ollie" if not bmx else "Salto")
		val *= 0.6
	elif parts.size() > 1:
		val *= 1.0 + 0.10 * (parts.size() - 1)
	var clean := 1.0 - smoothstep(12.0, 60.0, off) * 0.5
	_add(" + ".join(PackedStringArray(parts)), val * clean, clean < 0.8)


func _add(nm: String, val: float, sketchy := false) -> void:
	var rep := int(used.get(nm, 0))
	used[nm] = rep + 1
	val *= pow(0.5, rep)
	sum += val
	note("%s %.2f (nota %.1f)" % [nm, val, score()])
	hud.pop(nm.to_upper() + ("  (quase)" if sketchy else ""), Hud.GOLD if val > 3.2 else Hud.WHITE)
	last_txt = nm
	if val > 3.0:
		cheer(clampf(0.45 + val * 0.09, 0, 1))


# ------------------------------------------------------------------ corrimão e borda

func _grind_on(sA: float, sB: float) -> void:
	var d: Dictionary = prof[lane]
	var p0: Vector2 = _at(d, sA)[0]
	var p1: Vector2 = _at(d, sB)[0]
	var k := _dir_key()
	grind = {"k": k, "x0": p0.x, "x1": p1.x, "y": float(d["h"]), "yg": p0.y, "sB": sB, "u": 0.0, "bal": 0.0, "bv": (0.5 if rng.randf() < 0.5 else -0.5) * byd(0.5, 0.8, 1.0), "q": _pop(), "L": absf(p1.x - p0.x), "z": float(LANES[lane]) - (0.08 if d["nome"] == "borda" else 0.0), "on": 0.0}
	st = "trilho"
	st_t = 0.0
	Sfx.play("skate_bate", 0.8, 1.15)
	hud.pop(str(GRINDS[k][0]).to_upper(), Hud.WHITE)


func _rail(dt: float) -> void:
	var sp := clampf(v, 4.2, 6.6) * 0.86
	grind["u"] = float(grind["u"]) + sp * dt / float(grind["L"])
	var u: float = grind["u"]
	var on := smoothstep(0.0, 0.13, u) * (1.0 - smoothstep(0.93, 1.0, u))
	grind["on"] = on
	# equilíbrio: foge do centro, o direcional corrige
	var b: float = grind["bal"]
	var bv: float = grind["bv"]
	bv += (b * byd(3.0, 4.4, 5.6) + rng.randfn(0.0, 2.2) * byd(0.6, 1.0, 1.25)) * dt + Ctl.dir.x * 7.5 * dt * float(u > 0.12)
	bv *= exp(-dt * 0.8)
	b += bv * dt * float(u > 0.10)
	grind["bal"] = b
	grind["bv"] = bv
	var h := lerpf(float(grind["yg"]), float(grind["y"]), clampf(u / 0.13, 0, 1)) + 0.28 * sin(PI * clampf(u / 0.13, 0, 1))
	if u > 0.93:
		h = lerpf(float(grind["y"]), float(grind["yg"]), (u - 0.93) / 0.07) + 0.10 * sin(PI * (u - 0.93) / 0.07)
	pos = Vector3(lerpf(grind["x0"], grind["x1"], u), h, lerpf(z, grind["z"], on))
	var f := Vector3(dirn, 0, 0)
	var yaw := {"": 0.0, "up": 0.0, "down": 0.0, "left": 88.0, "right": 24.0}[grind["k"]] as float
	var pit := {"": 0.0, "up": 15.0, "down": -15.0, "left": 0.0, "right": 8.0}[grind["k"]] as float
	bas = Basis(Vector3.UP.cross(f), Vector3.UP, f) * Basis(Vector3.UP, deg_to_rad(yaw * on)) * Basis(Vector3.RIGHT, deg_to_rad(pit * on)) * Basis(Vector3.BACK, b * 0.35)
	crouch = 0.55
	if on > 0.9:
		Sfx.loop("corrimao", 0.5)
		if int(st_t * 60.0) % 5 == 0:
			Fx.at(dust, pos, Vector3(-dirn, 0.4, 0))
	_pose(dt)
	if absf(b) > 1.0:
		Sfx.loop("corrimao", 0.0)
		hud.pop("PERDEU O EQUILÍBRIO", Hud.CORAL)
		_fall()
		return
	if u >= 1.0:
		Sfx.loop("corrimao", 0.0)
		var q: Array = GRINDS[grind["k"]]
		_add(str(q[0]) + (" no corrimão" if prof[lane]["nome"] == "corrimão" else " na borda"), float(q[1]) * 1.5 + 0.7 * float(grind["q"]) + (0.6 if prof[lane]["nome"] == "corrimão" else 0.0) - absf(b) * 0.6)
		s = float(grind["sB"])
		v = maxf(v * 0.96, 5.0)
		st = "chao"
		st_t = 0.0
		z_from = pos.z
		Sfx.play("skate_bate", 0.8, 0.9)
		_place_ground(dt)


# ------------------------------------------------------------------ queda

func _fall() -> void:
	falls += 1
	note("queda")
	st = "caiu"
	st_t = 0.0
	var tx := clampf(pos.x, -X + 4.5, X - 4.5) if absf(pos.x) > X * 0.5 else pos.x + dirn * 2.2
	fall = {"p": pos, "to": Vector3(tx, 0.0, pos.z), "bp": bd.position, "sp": rng.randf_range(3, 6)}
	var d: Dictionary = prof[lane]
	fall["to"].y = float(_at(d, _s_at(d, tx))[0].y)
	a.play("queda", {"blend": 0.12, "loop": false, "speed": 1.25})
	cam.shake = 0.35
	Sfx.play("queda", 0.9)
	Sfx.aww(0.7)
	Ctl.rumble(0.6, 0.6, 0.25)
	Sfx.loop("rola_skate", 0.0)


func _fallen(dt: float) -> void:
	var u := clampf(st_t / 0.55, 0, 1)
	var p: Vector3 = fall["p"]
	var q: Vector3 = fall["to"]
	pos = p.lerp(q, u)
	pos.y = maxf(q.y, lerpf(p.y, q.y, u * u))
	var f := Vector3(dirn, 0, 0.3).normalized()
	a.transform = Transform3D(Basis(Vector3.UP.cross(f), Vector3.UP, f), pos)
	var bp := bd.position
	bp += Vector3(-dirn * float(fall["sp"]) * dt * exp(-st_t), 0, dt * 1.2 * exp(-st_t))
	bp.x = clampf(bp.x, -X + 3.0, X - 3.0)
	bp.y = lerpf(bp.y, 0.13 if not bmx else 0.25, 1.0 - exp(-dt * 6.0))
	bd.position = bp
	if bmx:
		bd.basis = bd.basis.slerp(Basis(Vector3.BACK, 1.45), 1.0 - exp(-dt * 6.0)).orthonormalized()
	else:
		bd.rotate(Vector3(0.6, 1, 0.2).normalized(), dt * 9.0 * exp(-st_t * 2.0))
	if st_t > 2.3:
		if over:
			_end_run()
			a.play("cansado", {"blend": 0.3})
			return
		_drop(signf(pos.x) if pos.x != 0.0 else -1.0, 1)
		cam.cut(_cam_pos(), pos)


# ------------------------------------------------------------------ corpo

func _ground_bas() -> Basis:
	var q := _at(prof[lane], s)
	var t: Vector2 = q[1]
	var f := Vector3(t.x * dirn, t.y * dirn, 0)
	var n := Vector3(-t.y, t.x, 0)
	return Basis(n.cross(f).normalized(), n, f)


func _place_ground(dt: float) -> void:
	var q := _at(prof[lane], s)
	var p: Vector2 = q[0]
	pos = Vector3(p.x, p.y, z)
	var b := _ground_bas()
	var fakie := bas.z.dot(b.z) < -0.2
	if fakie:
		b = b * Basis(Vector3.UP, PI)
	bas = bas.slerp(b, 1.0 - exp(-dt * 22.0)).orthonormalized()
	_pose(dt)


func _pose(dt: float) -> void:
	if st == "nota":
		return
	if st == "espera":
		var q := _at(prof[lane], s)
		pos = Vector3(-dirn * (X + 0.35), H, z)
		bas = Basis(Vector3.UP.cross(Vector3(dirn, 0, 0)), Vector3.UP, Vector3(dirn, 0, 0))
		crouch = 0.1
		if q.is_empty():
			return
	if bmx:
		_pose_bmx(dt)
	else:
		_pose_skate(dt)


func _pose_skate(_dt: float) -> void:
	var lift := 0.118
	var up := bas.y
	var tuck := 0.0
	var bpos := pos + up * lift
	var bb := bas
	var g := -1.0 if goofy else 1.0
	var feet_off := 0.0
	var grab := ""
	if st == "ar":
		var u := clampf(st_t / float(air["T"]), 0, 1)
		tuck = sin(PI * u)
		if air["flip"] != "":
			var w := smoothstep(0.0, 1.0, float(air["ft"]))
			var k: String = air["flip"]
			feet_off = sin(PI * w) * 0.22
			var rl := 0.0
			var yw := 0.0
			match k:
				"neutro": rl = 360.0
				"up": rl = -360.0
				"down": yw = 180.0
				"left":
					rl = 360.0
					yw = 180.0
				"right":
					rl = 360.0
					yw = 360.0
			bb = bas * Basis(Vector3.UP, deg_to_rad(yw * w * g)) * Basis(Vector3.BACK, deg_to_rad(rl * w * g))
		grab = air["grab"]
	bd.transform = Transform3D(bb, bpos)
	# corpo de lado, joelhos conforme o agachamento
	var low := clampf(0.12 + 0.62 * crouch * (1.0 if st != "ar" else 0.3) + 0.55 * tuck * (1.0 if grab == "" else 1.45), 0.0, 1.0)
	if st == "chao" and st_t < 0.35 and rel_t < 0.3:
		low = 0.05
	var body_up := (up * (0.80 if st in ["chao", "trilho"] else 0.92) + Vector3.UP * (0.20 if st in ["chao", "trilho"] else 0.08))
	if body_up.length() < 0.2:
		body_up = up
	body_up = body_up.normalized()
	var f := bas.z
	var x := f * g
	x = (x - body_up * x.dot(body_up)).normalized()
	var zz := x.cross(body_up)
	a.transform = Transform3D(Basis(x, body_up, zz).orthonormalized(), bpos)
	var inv := a.transform.affine_inverse()
	var fr := bpos + up * (0.075 + feet_off) + f * 0.23
	var bk := bpos + up * (0.075 + feet_off) - f * 0.29
	var hk := a.hip_h / 0.95
	var w0 := sin(t * 2.6) * 0.03
	var hf := Vector3(0.58 * g, 1.18 - 0.42 * low + w0, 0.24)
	var hb := Vector3(-0.60 * g, 1.24 - 0.42 * low - w0, 0.10)
	if st == "trilho":
		var b := float(grind["bal"])
		hf += Vector3(0.05 * g, 0.22 + 0.30 * b, 0)
		hb += Vector3(-0.05 * g, 0.22 - 0.30 * b, 0)
	if grab != "":
		match grab:
			"neutro": hb = inv * (bpos + zz * 0.13 - f * 0.02)
			"up": hf = inv * (bpos + f * 0.40 + up * 0.04)
			"down": hb = inv * (bpos - f * 0.40 + up * 0.04)
			"left": hf = inv * (bpos - zz * 0.13 + f * 0.05)
			_: hb = inv * (bpos - zz * 0.13 - f * 0.12)
	var lean := lerpf(12.0, 44.0, low)
	var fl := fr if not goofy else bk
	var frr := bk if not goofy else fr
	a.set_rig({"hip": Vector3(-0.02 * g, lerpf(0.90, 0.44, low) * hk, -0.03 - 0.06 * low), "spine": Vector3(lean, 10.0 * g, 0), "head": Vector3(-lean * 0.45, 62.0 * g, 0),
		"hl": hf if not goofy else hb, "hr": hb if not goofy else hf, "fl": inv * fl, "fr": inv * frr,
		"flf": Vector3(0.30 * g, 0, 1), "frf": Vector3(0.12 * g, 0, 1), "flp": Vector3(0.40, 0.2, 1), "frp": Vector3(-0.40, 0.2, 1)}, 0.08)


func _pose_bmx(dt: float) -> void:
	var bb := bas
	var off := Vector3.ZERO
	var b: Dictionary = Gear.BIKES["bmx"]
	var bar: Vector3 = b["bar"]
	var rig := Moves.bike(a, 0.25, b, 1.0)
	var air_k := sin(PI * clampf(st_t / float(air["T"]), 0, 1)) if st == "ar" else 0.0
	# em pé nos pedais, quadril atrás do selim, cotovelos abertos
	var hk := a.hip_h / 0.95
	var low := clampf(0.25 + 0.55 * crouch + 0.35 * air_k, 0, 1)
	rig["hip"] = Vector3(0, lerpf(1.02, 0.80, low) * hk, lerpf(-0.10, -0.30, low))
	rig["rot"] = Vector3(lerpf(34, 50, low), 0, 0)
	rig["hlp"] = Vector3(1.0, 0.1, -0.5)
	rig["hrp"] = Vector3(-1.0, 0.1, -0.5)
	var up := bas.y
	var tuck := 0.0
	if st == "ar":
		tuck = sin(PI * clampf(st_t / float(air["T"]), 0, 1))
		if air["flip"] != "":
			var w := smoothstep(0.0, 1.0, float(air["ft"]))
			var k: String = air["flip"]
			var piv := Vector3(0, 0.6, bar.z - 0.02)
			var r := Basis.IDENTITY
			match k:
				"neutro": r = Basis(Vector3.UP, TAU * w)
				"down": r = Basis(Vector3.UP, TAU * 2.0 * w)
				"up": r = Basis(Vector3.UP, 0.0)
				_: r = Basis(Vector3.BACK, TAU * w)
			bb = bas * r
			off = bas * (piv - r * piv)
			if k != "up":
				var lift := sin(PI * w)
				for q: String in ["fl", "fr"]:
					rig[q] = (rig[q] as Vector3) + Vector3((0.10 if q == "fl" else -0.10) * lift, 0.34 * lift, 0.10 * lift)
				rig["hip"] = (rig["hip"] as Vector3) + Vector3(0, 0.12 * lift, 0)
			else:
				var hh := sin(PI * w) * 0.22
				rig["hl"] = bar + Vector3(0.05 + hh * 0.5, hh, 0)
				rig["hr"] = Vector3(-bar.x - 0.05 - hh * 0.5, bar.y + hh, bar.z)
		if air["grab"] != "":
			var w := smoothstep(0.0, 0.28, float(air["gt"]))
			match str(air["grab"]):
				"neutro":        # superman: corpo esticado atrás da bicicleta
					rig["hip"] = (rig["hip"] as Vector3).lerp(Vector3(0, 1.10, -0.62), w)
					rig["rot"] = (rig["rot"] as Vector3).lerp(Vector3(82, 0, 0), w)
					rig["fl"] = (rig["fl"] as Vector3).lerp(Vector3(0.14, 1.16, -1.50), w)
					rig["fr"] = (rig["fr"] as Vector3).lerp(Vector3(-0.14, 1.10, -1.50), w)
					rig["flf"] = Vector3(0, -1, -0.3)
					rig["frf"] = Vector3(0, -1, -0.3)
				"up":
					rig["hl"] = (rig["hl"] as Vector3).lerp(Vector3(0.80, 1.50, 0.05), w)
					rig["hr"] = (rig["hr"] as Vector3).lerp(Vector3(-0.80, 1.50, 0.05), w)
				"down":
					rig["fl"] = (rig["fl"] as Vector3).lerp(Vector3(0.62, 0.62, 0.10), w)
					rig["fr"] = (rig["fr"] as Vector3).lerp(Vector3(-0.62, 0.62, 0.10), w)
				_:
					bb = bas * Basis(Vector3.BACK, deg_to_rad(78.0) * w)
					off = bas * Vector3(-0.35 * w, 0.28 * w, 0)
	var p := pos + up * (0.045 if st == "chao" else 0.0)
	bd.transform = Transform3D(bb, p + off)
	Gear.spin(bd, "bmx", roll * (1.0 if bas.z.x * dirn > 0 or st == "ar" else -1.0), 0.25)
	if st == "ar" and str(air["grab"]) in ["left", "right"]:
		a.transform = Transform3D(bas, pos)
	else:
		a.transform = Transform3D(bas, p)
	rig["spine"] = (rig["spine"] as Vector3) + Vector3(10.0 * tuck, 0, 0)
	a.set_rig(rig, 0.10 if dt > 0.0 else 0.0)


# ------------------------------------------------------------------ tela, placar e robô

func _table() -> Array:
	var rows: Array = []
	var best := 0.0
	for q: float in runs:
		best = maxf(best, q)
	for i in people.size():
		var val: float = best if i == me else float(rivals[i]) * (0.94 if runs.size() < 2 else 1.0)
		rows.append({"p": people[i], "valor": snappedf(val, 0.01), "txt": Sport.num(val)})
	return rank(rows)


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	h.name_card(P(), Sport.num(score() if st != "nota" else float(runs[-1])), "Volta %d de 2" % mini(runs.size() + (0 if st == "nota" else 1), 2))
	if st == "nota":
		var rows := _table()
		for i in rows.size():
			rows[i]["pos"] = i + 1
		h.board("Classificação", rows, h.W - 440, 150)
		return
	h.clock("%d" % int(ceilf(clock)) if clock > 0.0 else "0", "ÚLTIMA MANOBRA" if over else "SEGUNDOS")
	if st == "chao":
		var d: Dictionary = prof[lane]
		var sA := float(d["sA"]) if dirn > 0 else float(d["sB"])
		var end := float(d["len"]) if dirn > 0 else 0.0
		var goal := sA if (sA - s) * dirn > 0.0 else end
		var eta := absf(goal - s) / maxf(v, 1.0)
		if goal == end:
			eta = _eta_wall()
		if eta < 0.85:
			h.ring(1.0 - eta / 0.85, eta < 0.20, "a", "Solte")
		var txt := "segure {a}, solte na borda"
		if goal == sA and d["tipo"] == "trilho":
			txt = "solte {a} para deslizar " + ("no corrimão" if d["nome"] == "corrimão" else "na borda")
		h.hint(txt + "  ·  {up}{down} próxima linha", h.H - 50, 22)
	elif st == "ar":
		h.hint(("{left}{right} gira  ·  {b} flip  ·  {x} agarra  ·  {dir} muda a manobra" if not bmx else "{left}{right} gira  ·  {up}{down} mortal  ·  {b} tailwhip  ·  {x} superman"), h.H - 50, 22)
	elif st == "trilho":
		h.bar(Rect2(h.W * 0.5 - 170, h.H - 150, 340, 18), clampf(float(grind["bal"]) * 0.5 + 0.5, 0, 1), Hud.TEAL if absf(float(grind["bal"])) < 0.55 else Hud.CORAL, Vector2(0.28, 0.72), Vector2(-1, -1), "Equilíbrio")
		h.hint("{left}{right} equilibra", h.H - 50, 26)


## Tempo até a borda contando que a subida freia.
func _eta_wall() -> float:
	var d: Dictionary = prof[lane]
	var q := s
	var w := v
	var tt := 0.0
	for i in 40:
		var p := _at(d, q)
		w = maxf(2.2, w - G * (p[1] as Vector2).y * dirn * 0.03)
		q += dirn * w * 0.03
		tt += 0.03
		if q <= 0.0 or q >= float(d["len"]):
			return tt
	return 9.0


var _plan := 0
var _bdir := Vector2.ZERO
var _err := 0.0
func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	match st:
		"chao":
			var d: Dictionary = prof[lane]
			var sA := float(d["sA"]) if dirn > 0 else float(d["sB"])
			var eta := absf(sA - s) / maxf(v, 1.0) if (sA - s) * dirn > 0.0 else _eta_wall()
			Ctl.bot_btn["a"] = eta > 0.07 + _err
			if eta < 0.10:
				_plan = rng.randi() % 6
				_bdir = [Vector2.ZERO, Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT][rng.randi() % 5]
				_err = maxf(0.0, rng.randfn(0.0, 0.05))
			if st_t < 0.3:
				Ctl.bot_dir = Vector2(0, [1.0, -1.0, 0.0][int(st_t * 1000.0) % 3])
			if eta < 0.09 and (sA - s) * dirn > 0.0 and d["tipo"] == "trilho":
				Ctl.bot_dir = _bdir
		"ar":
			var T: float = air["T"]
			var left := T - st_t
			var sp := absf(float(air["spin"]))
			var goal := 360.0 if T > 1.15 else (180.0 if T > 0.8 else 0.0)
			if _plan in [0, 1] and sp < goal - 22.0:
				Ctl.bot_dir.x = 1.0
			elif bmx and _plan == 2 and absf(float(air["pitch"])) < 325.0 and T > 1.0:
				Ctl.bot_dir.y = 1.0
			elif _plan in [2, 3, 5] and left > 0.60 and st_t > 0.10 and air["flips"].is_empty() and air["flip"] == "":
				Ctl.bot_dir = _bdir
				Ctl.bot_btn["b"] = int(st_t * 60.0) % 2 == 0
			elif _plan in [1, 4, 5] and left > 0.28 and st_t > 0.12:
				Ctl.bot_dir = _bdir if air["grab"] == "" else Vector2.ZERO
				Ctl.bot_btn["x"] = true
		"trilho":
			var q := float(grind["bal"]) + float(grind["bv"]) * 0.35
			Ctl.bot_dir = Vector2(-signf(q) if absf(q) > 0.08 else 0.0, 0)
