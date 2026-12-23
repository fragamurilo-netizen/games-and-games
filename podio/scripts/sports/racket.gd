extends Duel
## Tênis, tênis de mesa, badminton e squash.
## A trajetória da bola é calculada inteira na batida; quem recebe corre até o ponto de encontro
## e acerta o tempo do golpe (o anel em volta da bola fecha na hora certa).

const D := {
	# meia largura, meio comprimento, rede, recuo do jogador, alcance, velocidade do jogador, tempos (normal, forte, curto, alto)
	"tenis": {"hw": 4.115, "hl": 11.885, "net": 1.0, "back": 12.6, "reach": 1.15, "run": 4.7, "T": [0.98, 0.66, 1.05, 1.75], "L": 0.52, "win": 4, "slow": 0.86, "hy": 1.0, "bola": 0.05, "som": "raquete"},
	"mesa": {"hw": 0.7625, "hl": 1.37, "net": 0.1525, "back": 1.95, "reach": 0.75, "run": 2.3, "T": [0.48, 0.30, 0.54, 0.95], "L": 0.13, "win": 7, "slow": 0.60, "hy": 1.02, "bola": 0.02, "som": "mesa"},
	"badminton": {"hw": 2.59, "hl": 6.7, "net": 1.55, "back": 3.5, "reach": 1.25, "run": 6.0, "T": [1.05, 0.50, 0.85, 1.55], "L": 0.52, "win": 7, "slow": 0.80, "hy": 1.75, "bola": 0.03, "som": "peteca"},
	"squash": {"hw": 3.2, "hl": 9.75, "net": 0.48, "back": 0.0, "reach": 1.15, "run": 4.0, "T": [0.86, 0.62, 0.95, 1.45], "L": 0.5, "win": 6, "slow": 0.80, "hy": 0.9, "bola": 0.03, "som": "raquete"},
}
const DT := 1.0 / 120.0

var kind := "tenis"
var c: Dictionary
var ball: Node3D
var trail: Trail
var F: Array = []                  # 0 eu, 1 adversário
var tr := PackedVector3Array()     # amostras da bola
var bn: Array = []                 # índices dos quiques
var tb := 0.0                      # tempo desde a batida
var hitter := 0
var ih := 0                        # amostra em que o recebedor bate
var out := ""                      # "", "rede", "fora"
var st := "espera"
var st_t := 0.0
var server := 0
var rally := 0
var serve_u := -1.0
var games := [0, 0]
var press_t := -9.0
var press_k := ""
var press_d := Vector2.ZERO
var ring_u := -1.0
var nb := 0
var TY := 0.0                      # altura da superfície do quique
var missed := false
var max_rally := 0
var spot: MeshInstance3D
var bot_r := -1
var _bp0 := Vector3.ZERO            # bola no quadro anterior, para a rede sentir a batida
const BALL_R := {"tenis": 0.033, "mesa": 0.02, "badminton": 0.034}
var bot_e := 0.0


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	c = D[kind]
	TY = 0.76 if kind == "mesa" else 0.0
	hype_base = 0.2
	intro_len = 5.0
	_split()
	match kind:
		"tenis": _court_tenis()
		"mesa": _court_mesa()
		"badminton": _court_badminton()
		"squash": _court_squash()
	ball = Gear.ball({"tenis": "tenis", "mesa": "mesa", "squash": "squash"}[kind], {"tenis": 1.6, "mesa": 1.5, "squash": 1.7}[kind]) if kind != "badminton" else Gear.shuttle()
	if kind == "badminton":
		ball.scale = Vector3.ONE * 1.8
	add_child(ball)
	trail = Trail.new(float(c["bola"]) * 0.7, Color(1, 1, 0.8, 0.5), 18)
	add_child(trail)
	spot = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	spot.mesh = tm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(Hud.GOLD, 0.8)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spot.material_override = sm
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spot)
	spot.visible = false
	for i in 2:
		_arm(home[0] if i == 0 else away[0], i)
	_reset()


func _arm(a: Athlete, i: int) -> void:
	var n := Gear.racket(kind, Hud.CORAL if i == 0 else Color("#2a5ad0"))
	Gear.to_hand(a, 1, n)
	a.grip = [0.4, 1.0]


func _swapped() -> void:
	_arm(away[0], 1)
	_reset()


# ------------------------------------------------------------------ quadras

func _court_tenis() -> void:
	Stage.sky(self, "tarde" if ev["sexo"] == "f" else "dia", 60.0)
	Stage.ground(self, "quadra_verde", Vector2(60, 70), Vector3.ZERO, {"col": Color("#2f8a6a"), "col2": Color("#2b8063")})
	Stage.ground(self, "quadra_azul", Vector2(10.97, 23.77), Vector3(0, 0.006, 0), {"col": Color("#2f62c0"), "col2": Color("#2b5ab2")})
	Stage.lines(self, [["r", -5.485, -11.885, 5.485, 11.885], ["l", -4.115, -11.885, -4.115, 11.885], ["l", 4.115, -11.885, 4.115, 11.885], ["l", -4.115, -6.4, 4.115, -6.4], ["l", -4.115, 6.4, 4.115, 6.4], ["l", 0, -6.4, 0, 6.4]], 0.06, Color.WHITE, 0.012)
	Stage.net(self, Vector3(-6.4, 0, 0), Vector3(6.4, 0, 0), 1.0, 0.05, 0.06)
	_posts(6.4, 1.07)
	Stage.stand(self, Vector3(12, 0, -19), Vector3(-12, 0, -19), 20)
	Stage.stand(self, Vector3(-11, 0, -18), Vector3(-11, 0, 18), 18, {"seed": 4})
	Stage.stand(self, Vector3(11, 0, 18), Vector3(11, 0, -18), 18, {"seed": 5})
	Stage.boards(self, Vector3(-10.9, 0, -18.9), Vector3(10.9, 0, -18.9), 1.0, 0)
	Stage.boards(self, Vector3(-10.9, 0, 18), Vector3(-10.9, 0, -18), 1.0, 1)
	Stage.boards(self, Vector3(10.9, 0, -18), Vector3(10.9, 0, 18), 1.0, 2)


func _court_mesa() -> void:
	Stage.arena(self, 9, 10, 15, {"seat": Color("#c8342c"), "seat2": Color("#2a2f55")})
	Stage.sky(self, "interno", 60)
	Stage.ground(self, "lona", Vector2(20, 22), Vector3.ZERO, {"col": Color("#7a2438"), "col2": Color("#742236")})
	var b := Build.new()
	b.color(Color("#1f4fa8"), 0.5)
	b.box(Vector3(0, 0.745, 0), Vector3(1.525, 0.03, 2.74))
	b.color(Color.WHITE, 0.6)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0.7525 * s, 0.7605, 0), Vector3(0.02, 0.002, 2.74))
		b.box(Vector3(0, 0.7605, 1.36 * s), Vector3(1.525, 0.002, 0.02))
	b.box(Vector3(0, 0.7605, 0), Vector3(0.005, 0.002, 2.74))
	b.color(Color("#22252d"), 0.5)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, 0.38, 0.75 * s), Vector3(1.1, 0.06, 0.08))
		for x: float in [-0.5, 0.5]:
			b.box(Vector3(x, 0.37, 0.75 * s), Vector3(0.06, 0.74, 0.06))
	b.color(Stage.NAVY, 0.7)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, 0.38, 7.0 * s), Vector3(9.0, 0.76, 0.05))
		b.box(Vector3(4.5 * s, 0.38, 0), Vector3(0.05, 0.76, 14.0))
	add_child(b.node())
	var n := Node3D.new()
	n.position.y = 0.76
	add_child(n)
	Stage.net(n, Vector3(-0.915, 0, 0), Vector3(0.915, 0, 0), 0.1525, 0.015, 0.012)


func _court_badminton() -> void:
	Stage.arena(self, 9, 12, 16, {"seat": Color("#17c3b2"), "seat2": Color("#7a4bd8")})
	Stage.sky(self, "interno", 60)
	Stage.ground(self, "madeira", Vector2(20, 26), Vector3.ZERO)
	Stage.ground(self, "lona", Vector2(8.2, 15.8), Vector3(0, 0.006, 0), {"col": Color("#1f8a5a"), "col2": Color("#1d8256")})
	Stage.lines(self, [["r", -3.05, -6.7, 3.05, 6.7], ["l", -2.59, -6.7, -2.59, 6.7], ["l", 2.59, -6.7, 2.59, 6.7], ["l", -3.05, -1.98, 3.05, -1.98], ["l", -3.05, 1.98, 3.05, 1.98], ["l", -3.05, -5.94, 3.05, -5.94], ["l", -3.05, 5.94, 3.05, 5.94], ["l", 0, -6.7, 0, -1.98], ["l", 0, 1.98, 0, 6.7]], 0.04, Color.WHITE, 0.012)
	var n := Node3D.new()
	n.position.y = 0.79
	add_child(n)
	Stage.net(n, Vector3(-3.05, 0, 0), Vector3(3.05, 0, 0), 0.76, 0.03, 0.05)
	_posts(3.05, 1.55)


func _court_squash() -> void:
	Stage.sky(self, "interno", 60)
	Stage.arena(self, 9, 14, 15, {"seat": Color("#2457c8"), "seat2": Color("#ffb52e")})
	Stage.ground(self, "concreto", Vector2(20, 30), Vector3.ZERO, {"col": Color("#20284a"), "col2": Color("#1c2444")})
	Stage.ground(self, "madeira", Vector2(6.4, 9.75), Vector3(0, 0.006, -4.875), {"col": Color("#3a78c8"), "col2": Color("#356fba")})
	Stage.lines(self, [["l", -3.2, -4.26, 3.2, -4.26], ["l", 0, -4.26, 0, 0], ["l", -3.2, -2.66, -1.6, -2.66], ["l", 1.6, -2.66, 3.2, -2.66], ["l", -1.6, -4.26, -1.6, -2.66], ["l", 1.6, -4.26, 1.6, -2.66]], 0.05, Color("#ffd23d"), 0.012)
	var b := Build.new()
	b.color(Color("#e8edf6"), 0.4)
	b.box(Vector3(0, 2.45, -9.85), Vector3(6.6, 4.9, 0.2))
	b.color(Hud.CORAL, 0.5)
	b.box(Vector3(0, 0.45, -9.73), Vector3(6.4, 0.05, 0.03))
	b.box(Vector3(0, 1.8, -9.74), Vector3(6.4, 0.05, 0.02))
	b.box(Vector3(0, 4.57, -9.74), Vector3(6.4, 0.05, 0.02))
	b.color(Color("#c8ccd8"), 0.3)
	for z: float in [-9.75, -6.5, -3.25, 0.0]:
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(3.24 * s, 1.5, z), Vector3(0.05, 3.0, 0.05))
	add_child(b.node())
	Stage.label(self, "PÓDIO", Vector3(0, 3.1, -9.73), 0.9, Color("#c9d2e6"))
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.7, 0.85, 1.0, 0.10)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	for s: float in [-1.0, 1.0]:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.02, 3.0, 9.75)
		m.mesh = bm
		m.material_override = gm
		m.position = Vector3(3.22 * s, 1.5, -4.875)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)


func _posts(x: float, h: float) -> void:
	var b := Build.new()
	b.color(Color("#d8dce6"), 0.4)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(x * s, 0, 0), Vector3(x * s, h, 0), 0.04, 10)
	add_child(b.node())


# ------------------------------------------------------------------ jogadores

func _sgn(i: int) -> float:
	return 1.0 if i == 0 else -1.0


func _home_z(i: int) -> float:
	if kind == "squash":
		return -3.2
	return float(c["back"]) * _sgn(i)


func _reset() -> void:
	F = []
	for i in 2:
		F.append({"a": home[0] if i == 0 else away[0], "p": Vector3(0 if kind != "squash" else -1.0 * _sgn(i), 0, _home_z(i)), "v": Vector3.ZERO, "stroke": "", "k": -1.0, "ph": 0.0, "side": 1.0, "yaw": 0.0, "sta": 100.0, "ct": null})
	_pose(0.0)


func _match() -> void:
	server = rng.randi() % 2
	games = [0, 0]
	pts = [0, 0]
	_new_point()


func _new_point() -> void:
	st = "saque"
	st_t = 0.0
	rally = 0
	out = ""
	tr = PackedVector3Array()
	missed = false
	press_t = -9.0
	serve_u = 0.0
	trail.clear()
	spot.visible = false
	slow = 1.0
	for i in 2:
		var f: Dictionary = F[i]
		f["stroke"] = ""
		f["k"] = -1.0
		var sx := 0.0
		if kind == "tenis":
			sx = 1.0 if (pts[0] + pts[1]) % 2 == 0 else -1.0
			f["p"] = Vector3(sx * _sgn(i) * (0.7 if i == server else 2.6), 0, _sgn(i) * (12.1 if i == server else 12.6))
		elif kind == "badminton":
			sx = 1.0 if (pts[server]) % 2 == 0 else -1.0
			f["p"] = Vector3(sx * _sgn(i) * 0.9, 0, _sgn(i) * 3.4)
		elif kind == "squash":
			f["p"] = Vector3((-1.6 if i == server else 1.6), 0, -3.2 if i == server else -2.2)
		else:
			f["p"] = Vector3(_sgn(i) * 0.25, 0, _sgn(i) * float(c["back"]))
		f["v"] = Vector3.ZERO


func _score_txt(i: int) -> String:
	if kind != "tenis":
		return str(pts[i])
	return str(games[i])


# ------------------------------------------------------------------ bola

## Monta a trajetória de p0 até o quique em L, passando a rede, e o que vem depois.
func _shoot(i: int, p0: Vector3, L: Vector3, T: float, typ: String) -> void:
	hitter = i
	tb = 0.0
	tr = PackedVector3Array()
	bn = []
	nb = 0
	var r := float(c["bola"])
	if kind == "badminton":
		_shoot_shuttle(p0, L, T, typ)
	elif kind == "squash":
		_shoot_squash(p0, L, T, typ)
	else:
		var y1 := TY + r
		var nt := TY + float(c["net"]) + (0.12 if kind == "tenis" else 0.03)
		var g := 9.8 if kind == "tenis" else 7.5
		var spin := 1.0
		for k in 30:
			var vy := (y1 - p0.y + 0.5 * g * T * T) / T
			var un := (0.0 - p0.z) / (L.z - p0.z)
			var tn := un * T
			var yn := p0.y + vy * tn - 0.5 * g * tn * tn
			if yn >= nt or out == "rede":
				break
			# mais efeito desce mais: aumenta a gravidade aparente antes de deixar mais lenta
			if g < (17.0 if kind == "tenis" else 14.0) and typ != "alto":
				g *= 1.06
			else:
				T *= 1.05
		if out == "rede":
			T *= 0.85
			g = 9.8
		var v := Vector3((L.x - p0.x) / T, (y1 - p0.y + 0.5 * g * T * T) / T, (L.z - p0.z) / T)
		if out == "rede":
			var un := (0.0 - p0.z) / v.z
			v.y = (TY + float(c["net"]) * 0.62 - p0.y + 0.5 * g * un * un) / un
		_fly(p0, v, g, 3.2, {"curto": 0.42, "alto": 0.7}.get(typ, 0.78), {"curto": 0.62, "forte": 0.86}.get(typ, 0.80))
	_plan()
	trail.clear()
	Sfx.play(str(c["som"]), {"forte": 1.0, "curto": 0.5}.get(typ, 0.75), rng.randf_range(0.94, 1.06))


func _fly(p0: Vector3, v: Vector3, g: float, dur: float, e: float, h: float) -> void:
	var p := p0
	var r := float(c["bola"])
	var hitnet := false
	for k in int(dur / DT):
		tr.append(p)
		var pz := p.z
		v.y -= g * DT
		p += v * DT
		var on_table := kind != "mesa" or (absf(p.x) <= 0.78 and absf(p.z) <= 1.39)
		var floor_y := (TY if on_table and p.y > 0.6 else 0.0) + r
		if p.y < floor_y and v.y < 0.0:
			p.y = floor_y
			bn.append(tr.size())
			v.y *= -e if floor_y > 0.5 or kind != "mesa" else -0.6
			v.x *= h
			v.z *= h
			g = 9.8
		if not hitnet and pz * p.z < 0.0 and p.y < TY + float(c["net"]) and out == "rede":
			hitnet = true
			v = Vector3(v.x * 0.1, -0.3, -v.z * 0.06)
			g = 9.8


func _shoot_shuttle(p0: Vector3, L: Vector3, T: float, typ: String) -> void:
	var A := {"normal": 1.5, "forte": 0.0, "curto": 0.75, "alto": 4.2}[typ] as float
	var kk := {"normal": 1.4, "forte": 0.5, "curto": 1.3, "alto": 1.9}[typ] as float
	for tryk in 24:
		var un := 0.0
		var ok := true
		for s in 40:
			var u := s / 39.0
			var su := (1.0 - exp(-kk * u)) / (1.0 - exp(-kk))
			var z := lerpf(p0.z, L.z, su)
			if absf(z) < 0.18 and _shy(p0.y, u, A) < float(c["net"]) + 0.06:
				ok = false
		if ok or out == "rede":
			break
		A += 0.18
		T *= 1.015
	if out == "rede":
		A = -0.2
	var n := int(T / DT)
	for k in n + 1:
		var u := float(k) / n
		var su := (1.0 - exp(-kk * u)) / (1.0 - exp(-kk))
		var p := Vector3(lerpf(p0.x, L.x, su), maxf(0.03, _shy(p0.y, u, A)), lerpf(p0.z, L.z, su))
		if out == "rede" and (p.z * p0.z < 0.0):
			var q := tr[tr.size() - 1]
			for j in 60:
				tr.append(Vector3(q.x, maxf(0.03, q.y - 4.9 * pow(j * DT, 2)), q.z + signf(p0.z) * 0.04))
			bn = [tr.size() - 1]
			return
		tr.append(p)
	bn = [tr.size() - 1]
	for j in 60:
		tr.append(tr[tr.size() - 1])


func _shy(y0: float, u: float, A: float) -> float:
	return y0 * (1.0 - pow(u, 1.8)) + 4.0 * A * u * (1.0 - u) * (0.55 + 0.9 * u) * 0.72


func _shoot_squash(p0: Vector3, L: Vector3, T: float, typ: String) -> void:
	# até a parede da frente e de volta ao chão em L
	var wy := {"normal": 1.7, "forte": 1.1, "curto": 0.65, "alto": 3.6}[typ] as float
	var r := float(c["bola"])
	var zw := -9.72
	var d1 := absf(zw - p0.z)
	var d2 := absf(L.z - zw)
	var t1 := maxf(0.18, T * d1 / (d1 + d2 * 1.5))
	var wx := lerpf(p0.x, L.x, d1 / (d1 + d2))
	if out == "rede":
		wy = 0.3
	var g := 9.8
	var v := Vector3((wx - p0.x) / t1, (wy - p0.y + 0.5 * g * t1 * t1) / t1, (zw - p0.z) / t1)
	var p := p0
	var stage2 := false
	for k in int(3.4 / DT):
		tr.append(p)
		v.y -= g * DT
		p += v * DT
		if not stage2 and p.z <= zw:
			stage2 = true
			set_meta("parede", tr.size())
			p.z = zw
			var t2 := maxf(0.35, T - t1)
			v = Vector3((L.x - p.x) / t2, (r - p.y + 0.5 * g * t2 * t2) / t2, (L.z - zw) / t2)
		if p.y < r and v.y < 0.0:
			p.y = r
			bn.append(tr.size())
			v.y *= -0.52
			v.x *= 0.8
			v.z *= 0.8
		if absf(p.x) > 3.15:
			p.x = 3.15 * signf(p.x)
			v.x *= -0.6
		if p.z > -0.05:
			p.z = -0.05
			v.z *= -0.4


## Escolhe onde o recebedor vai bater.
func _plan() -> void:
	var j := 1 - hitter
	ih = -1
	if out == "rede" or tr.is_empty():
		return
	var s := _sgn(j)
	var hy := float(c["hy"])
	var best := 1e9
	var b0: int = bn[0] if bn.size() > 0 else tr.size()
	var b1: int = bn[1] if bn.size() > 1 else tr.size()
	if kind == "badminton":
		for k in range(10, b0):
			var p := tr[k]
			if p.z * s < 0.15:
				continue
			var e := absf(p.y - 2.45) * 0.8 if p.y > 1.2 else 1.0 + absf(p.y - 0.8)
			e += maxf(0.0, absf(p.z) - 6.2) * 2.0 + k * 0.0015
			if e < best:
				best = e
				ih = k
	else:
		for k in range(b0 + 4, b1):
			var p := tr[k]
			if kind == "mesa" and absf(p.z) < 1.42:
				continue
			var descending := k > b0 + 3 and tr[mini(k + 1, tr.size() - 1)].y < p.y
			var e := absf(p.y - hy) + (0.0 if descending else 0.25)
			if kind == "tenis":
				e += maxf(0.0, absf(p.z) - 14.5) * 0.8 + maxf(0.0, 1.5 - absf(p.z)) * 5.0
			elif kind == "squash":
				e += maxf(0.0, p.z + 0.9) * 6.0
			else:
				e += maxf(0.0, absf(p.z) - 2.3) * 1.2
			if e < best:
				best = e
				ih = k
		if ih < 0 and b1 - b0 > 6:
			ih = b1 - 4
	if ih >= 0:
		var f: Dictionary = F[j]
		var hp := tr[ih]
		var dx := (hp.x - (f["p"] as Vector3).x) * _face(j)
		f["side"] = 1.0 if dx > (-0.05 if kind != "mesa" else 0.12) else -1.0
		if hp.y > 1.85:
			f["side"] = 1.0


## Lado da mão direita do atleta no eixo X do mundo.
func _face(i: int) -> float:
	return 1.0 if i == 0 or kind == "squash" else -1.0


func _want_x(j: int) -> float:
	var f: Dictionary = F[j]
	var hp := tr[ih]
	var off := 0.72 if kind != "mesa" else 0.42
	var ob := 0.62 if kind != "mesa" else 0.16
	if hp.y > 1.85:
		off = 0.15
	return hp.x - _face(j) * (off if f["side"] > 0 else -ob)


func _want_z(j: int) -> float:
	var hp := tr[ih]
	return hp.z + (0.46 if kind != "mesa" else 0.50) * (_sgn(j) if kind != "squash" else 1.0)


# ------------------------------------------------------------------ laço

func _tick(dt: float) -> void:
	st_t += dt
	if Ctl.hit("a"):
		_press("normal")
	elif Ctl.hit("x"):
		_press("forte")
	elif Ctl.hit("b"):
		_press("curto")
	elif Ctl.hit("y"):
		_press("alto")
	match st:
		"saque":
			_serve(dt)
		"rali":
			tb += dt
			_rally(dt)
		"ponto":
			tb += dt
			if st_t > 1.25:
				_after_point()
	for i in 2:
		_walk(i, dt)
	_pose(dt)
	_ball_draw()
	_cams()


func _press(k: String) -> void:
	press_t = t
	press_k = k
	press_d = Ctl.dir


func _serve(dt: float) -> void:
	var f: Dictionary = F[server]
	if st_t < 0.45:
		serve_u = -1.0
		press_t = -9.0
		return
	serve_u = (st_t - 0.45) / 0.80
	var over_h := kind == "tenis"
	f["stroke"] = "smash" if over_h else "fore"
	f["k"] = clampf(serve_u, 0, 1.0) * 0.35
	var go := false
	var q := 0.7
	if server == 0:
		if press_t > 0.0 and t - press_t < 0.05 and serve_u > 0.45:
			q = clampf(1.0 - absf(serve_u - 1.0) * 2.4, 0.15, 1.0)
			go = true
		elif serve_u > 1.25:
			q = 0.3
			press_k = "normal"
			press_d = Vector2.ZERO
			go = true
	elif serve_u >= 1.0:
		q = clampf(rng.randfn(0.55 + 0.35 * lv(), 0.12), 0.2, 1.0)
		press_k = "normal" if rng.randf() < 0.6 else "forte"
		press_d = Vector2(rng.randf_range(-1, 1), 0)
		go = true
	if not go:
		return
	var i := server
	f["k"] = 0.35
	var hp := _hit_point(i)
	var s := _sgn(i)
	var tx := press_d.x * _view(i)
	var L: Vector3
	var T: float
	match kind:
		"tenis":
			var bx := -signf((f["p"] as Vector3).x)
			L = Vector3(bx * clampf(2.0 + tx * bx * 1.7, 0.4, 3.9), 0, -s * lerpf(4.4, 6.0, q))
			T = lerpf(0.82, 0.52, q) * (0.93 if press_k == "forte" else 1.0)
			if q < 0.35 and rng.randf() < 0.4:
				L.z = -s * 7.0
		"badminton":
			var bx := -signf((f["p"] as Vector3).x)
			L = Vector3(bx * clampf(1.2 + tx * bx, 0.3, 2.4), 0, -s * (2.4 if press_k != "forte" else 5.8))
			T = 0.95 if press_k != "forte" else 1.35
		"squash":
			L = Vector3(1.9 + tx * 0.8, 0, -1.5)
			T = 1.15
		_:
			L = Vector3(tx * 0.55, 0, -s * lerpf(0.75, 1.15, q))
			T = lerpf(0.66, 0.50, q)
	out = ""
	st = "rali"
	st_t = 0.0
	rally = 1
	if server == 0 and q > 0.9:
		hud.pop("SAQUE PERFEITO!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.3))
	press_t = -9.0
	_shoot(i, hp, L, T, "normal" if kind != "badminton" or press_k != "forte" else "alto")
	F[1 - i]["q_in"] = q
	slow = float(c["slow"]) * byd(0.86, 1.0, 1.1)


## Direção da tela para o mundo.
func _view(i: int) -> float:
	return 1.0 if i == 0 else 1.0


func _hit_point(i: int) -> Vector3:
	var f: Dictionary = F[i]
	var p: Vector3 = f["p"]
	var s := _sgn(i) if kind != "squash" else 1.0
	if st == "saque" and kind == "tenis":
		return p + Vector3(0.18 * _face(i), 2.55, -0.25 * s)
	if st == "saque":
		return p + Vector3(0.45 * _face(i), 1.02 if kind != "badminton" else 0.95, -0.5 * s)
	return tr[ih]


func _rally(_dt: float) -> void:
	var j := 1 - hitter
	var k := int(tb / DT)
	# quiques
	while nb < bn.size() and k >= int(bn[nb]):
		nb += 1
		if nb <= 2 and kind != "badminton":
			Sfx.play("mesa2" if kind == "mesa" else "quique", 0.6 if nb == 1 else 0.3)
		if nb == 1:
			_bounce1()
			if st != "rali":
				return
			if kind == "badminton":
				_point(hitter, "")
				return
		elif nb == 2:
			_point(hitter, "")
			return
	if kind == "squash" and has_meta("parede") and k >= int(get_meta("parede")):
		remove_meta("parede")
		Sfx.play("mesa", 0.6, 0.7)
	if out == "rede":
		if k * DT > 0.75 or nb >= 1:
			_point(1 - hitter, "NA REDE" if kind != "squash" else "NA LATA")
		return
	if ih < 0:
		return
	var th := ih * DT
	var f: Dictionary = F[j]
	var tau := th - tb
	# preparação automática do golpe
	if tau < 0.35 and not missed:
		var hp := tr[ih]
		f["stroke"] = "smash" if hp.y > 1.85 else ("fore" if f["side"] > 0 else "back")
		if tau > 0.0 or f["k"] < 0.35:
			f["k"] = 0.35 - maxf(tau, 0.0)
		f["ct"] = hp
	if j == 0:
		ring_u = 1.0 - tau / 0.62
		var w := byd(0.26, 0.20, 0.16)
		var e := press_t - (t + tau)          # erro do aperto em relação à hora certa
		if tau <= 0.0 and press_t > t - 0.9 and absf(e) <= w:
			_strike(0, 1.0 - clampf((absf(e) - 0.035) / w, 0.0, 1.0), press_k, press_d)
		elif tau < -w and not missed:
			missed = true
			f["k"] = 0.36
	elif tau <= 0.0:
		_ai_strike()


func _bounce1() -> void:
	var p := tr[mini(int(bn[0]), tr.size() - 1)]
	var ok := true
	match kind:
		"tenis":
			ok = absf(p.x) <= 4.115 + 0.05 and absf(p.z) <= 11.885 + 0.05 and p.z * _sgn(hitter) < 0.0
			if rally == 1:
				ok = ok and absf(p.z) <= 6.45
		"mesa":
			ok = p.y > 0.6 and p.z * _sgn(hitter) < 0.0
		"badminton":
			ok = absf(p.x) <= 2.59 + 0.04 and absf(p.z) <= 6.7 + 0.04 and p.z * _sgn(hitter) < 0.0
	if not ok:
		_point(1 - hitter, "FORA")


func _ai_strike() -> void:
	var f: Dictionary = F[1]
	var L := lv()
	var d := absf((f["p"] as Vector3).x - _want_x(1)) + 0.5 * absf((f["p"] as Vector3).z - _want_z(1))
	if d > float(c["reach"]) * 0.75:
		missed = true
		f["k"] = 0.36
		ih = -1
		return
	var spd := float(tr.size())
	var press := clampf(d * 0.5 + float(F[1].get("q_in", 0.5)) * 0.12, 0, 1)
	var bad := rng.randf() < lerpf(0.12, 0.02, L) * byd(1.35, 1.0, 0.8) + press * 0.20 + maxf(0.0, rally - 7.0) * 0.014
	var hp := tr[ih]
	var k := "normal"
	var r := rng.randf()
	if hp.y > 1.9 and rng.randf() < 0.45 + 0.45 * L:
		k = "forte"
	elif r < 0.14 + 0.16 * L:
		k = "forte"
	elif r > 0.90 - 0.06 * L:
		k = "curto"
	elif r > 0.80:
		k = "alto"
	var weak := float(F[1].get("q_in", 1.0)) < 0.55
	if weak and not bad and rng.randf() < 0.45 + 0.4 * L:
		k = "forte" if rng.randf() < 0.75 else "curto"
	# longe do jogador
	var px := (F[0]["p"] as Vector3).x
	var away_x := -signf(px) if absf(px) > 0.15 * float(c["hw"]) else (1.0 if rng.randf() < 0.5 else -1.0)
	var dx := away_x * rng.randf_range(0.7 if weak else 0.1, 0.75 + 0.35 * L) if weak or rng.randf() < 0.45 + 0.45 * L else rng.randf_range(-0.8, 0.8)
	_strike(1, (rng.randf_range(0.0, 0.18) if bad else clampf(rng.randfn(0.6 + 0.3 * L, 0.12), 0.35, 1.0)), k, Vector2(dx, 0))


func _strike(i: int, q: float, k: String, dir: Vector2) -> void:
	var f: Dictionary = F[i]
	var dist := absf((f["p"] as Vector3).x - _want_x(i))
	if i == 0:
		var rc := float(c["reach"]) * byd(1.15, 1.0, 0.9)
		if dist > rc * 0.95:
			missed = true
			hud.pop("NÃO CHEGOU", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.32))
			press_t = -9.0
			return
		q *= 1.0 - 0.55 * smoothstep(rc * 0.45, rc, dist)
		if q > 0.88:
			hud.pop("PERFEITO!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.32), 0.9)
	var hp := tr[ih]
	var s := _sgn(i)
	var hw := float(c["hw"])
	var hl := float(c["hl"])
	var T: float = c["T"][{"normal": 0, "forte": 1, "curto": 2, "alto": 3}[k]]
	var deep := {"normal": 0.78, "forte": 0.82, "curto": 0.28, "alto": 0.88}[k] as float
	if kind == "badminton":
		deep = {"normal": 0.62, "forte": 0.62, "curto": 0.24, "alto": 0.90}[k]
		if k == "forte" and hp.y < 1.75:
			k = "normal"
			T = c["T"][0]
	elif kind == "mesa":
		deep = {"normal": 0.72, "forte": 0.80, "curto": 0.32, "alto": 0.80}[k]
	if k == "normal" or k == "alto":
		deep += dir.y * 0.10
	T *= lerpf(1.16, 0.94, q) * maxf(0.80, 1.0 - rally * 0.010)
	if k == "forte":
		T *= lerpf(1.1, 0.94, float(P()["forca"]) if i == 0 else lv())
		if hp.y > 1.85:
			T *= 0.82
	var spread := (1.0 - q) * (0.42 if k != "forte" else 0.62)
	var tx := clampf(dir.x * 0.80, -0.92, 0.92) + rng.randfn(0.0, 0.05) + rng.randf_range(-1, 1) * spread * 0.7
	var tz := deep + rng.randfn(0.0, 0.02) + rng.randf_range(-0.3, 1.0) * spread * 0.55
	out = ""
	if q < 0.22 and rng.randf() < 0.6 or (k == "forte" and q < 0.4 and hp.y < 1.3 and rng.randf() < 0.45):
		out = "rede"
	var L := Vector3(tx * hw, 0, -s * tz * hl)
	if kind == "squash":
		L = Vector3(tx * hw * 0.95, 0, lerpf(-1.0, -7.4, {"normal": 0.18, "forte": 0.22, "curto": 0.72, "alto": 0.05}[k]))
	elif kind == "mesa":
		L.y = TY
	F[1 - i]["q_in"] = q
	f["k"] = 0.35
	f["ct"] = hp
	f["recuo"] = 0.0
	rally += 1
	max_rally = maxi(max_rally, rally)
	missed = false
	if i == 0:
		f["sta"] = maxf(0, float(f["sta"]) - (6.0 if k == "forte" else 2.0))
	press_t = -9.0
	ring_u = -1.0
	if rally % 8 == 0:
		cheer(0.4)
	if k == "forte" and q > 0.6:
		cam.shake = maxf(cam.shake, 0.10)
	_shoot(i, hp, L, T, k)


func _point(w: int, why: String) -> void:
	if st != "rali":
		return
	st = "ponto"
	st_t = 0.0
	slow = 1.0
	spot.visible = false
	pts[w] += 1
	var txt := why
	if txt == "":
		txt = "ACE!" if rally == 1 and w == server else ("PONTO!" if w == 0 else "PONTO DELE" if foe_p()["sexo"] == "m" else "PONTO DELA")
	note("ponto %d (%s) rali %d placar %s %s ultimo %d" % [w, txt, rally, pts, games, hitter])
	hud.pop(txt, Hud.GOLD if w == 0 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.34), 1.5)
	cheer(clampf(0.35 + rally * 0.05, 0.3, 1.0))


func _after_point() -> void:
	var done_m := false
	if kind == "tenis":
		var a: int = pts[0]
		var b: int = pts[1]
		if maxi(a, b) >= 4 and absi(a - b) >= 2 or maxi(a, b) >= 5:
			var g := 0 if a > b else 1
			games[g] += 1
			pts = [0, 0]
			server = 1 - server
			hud.say("GAME", "%s  %d a %d" % [name_of(P() if g == 0 else foe_p()), games[0], games[1]], Hud.GOLD if g == 0 else Hud.CORAL, 1.6)
			done_m = games[g] >= int(ev["p"].get("games", 2))
	else:
		var a: int = pts[0]
		var b: int = pts[1]
		done_m = maxi(a, b) >= int(c["win"]) and absi(a - b) >= 2 or maxi(a, b) >= int(c["win"]) + 4
		if kind == "mesa":
			if (a + b) % 2 == 0:
				server = 1 - server
		else:
			server = hitter if out == "" and nb > 0 and false else server
			server = 0 if a + b > 0 and _last_w(a, b) == 0 else 1
	set_meta("ant", [pts[0], pts[1]])
	if done_m:
		st = "fim"
		var x: Array = games if kind == "tenis" else pts
		var win: bool = x[0] > x[1]
		(home[0] if win else away[0]).play("comemorar_pulo", {"blend": 0.3})
		F[0 if win else 1]["festa"] = true
		over(win, "%d a %d" % [x[0], x[1]])
	else:
		_new_point()


func _last_w(a: int, _b: int) -> int:
	var prev: Array = get_meta("ant") if has_meta("ant") else [0, 0]
	return 0 if a > int(prev[0]) else 1


# ------------------------------------------------------------------ movimento e pose

func _walk(i: int, dt: float) -> void:
	var f: Dictionary = F[i]
	if f.has("festa"):
		return
	var p: Vector3 = f["p"]
	var want := Vector3.ZERO
	var run := float(c["run"])
	if st == "rali" and hitter != i and ih >= 0 and not missed:
		var tx := _want_x(i)
		var tz := _want_z(i)
		var left := maxf(0.12, ih * DT - tb)
		if i == 0:
			var help := byd(0.92, 0.66, 0.36)
			var vx := clampf((tx - p.x) / left * 1.3, -run, run) * help
			if absf(Ctl.dir.x) > 0.2:
				vx = Ctl.dir.x * run
				# freia sozinho quando já está no lugar certo
				if signf(tx - p.x) != signf(Ctl.dir.x) and absf(tx - p.x) < 0.5:
					vx *= 0.25
			want = Vector3(vx, 0, clampf((tz - p.z) / left * 1.4, -run, run))
		else:
			var L := lv()
			var r2 := run * lerpf(0.62, 1.0, L) * byd(0.86, 1.0, 1.10)
			if tb > lerpf(0.30, 0.10, L):
				want = Vector3(clampf((tx - p.x) / left * 1.5, -r2, r2), 0, clampf((tz - p.z) / left * 1.5, -r2, r2))
	elif st == "rali" and hitter == i:
		# volta para o centro
		var hx := 0.0
		var hz := _home_z(i)
		if kind == "squash":
			hx = 0.0
			hz = -4.0
			if (F[1 - i]["p"] as Vector3).distance_to(Vector3(0, 0, -4.0)) < 1.2:
				hx = 1.0 * signf(p.x + 0.01)
		var d := Vector3(hx - p.x, 0, hz - p.z)
		want = d.limit_length(1.0) * run * 0.62
		if i == 0 and absf(Ctl.dir.x) > 0.2:
			want.x = Ctl.dir.x * run * 0.8
	var acc := 30.0 if kind != "mesa" else 22.0
	f["v"] = (f["v"] as Vector3).move_toward(want, acc * dt)
	p += (f["v"] as Vector3) * dt
	var bx := 7.5 if kind == "tenis" else (3.0 if kind in ["badminton", "squash"] else 2.2)
	p.x = clampf(p.x, -bx, bx)
	if kind == "squash":
		p.z = clampf(p.z, -9.2, -0.35)
	else:
		var s := _sgn(i)
		p.z = s * clampf(p.z * s, 0.7 if kind != "mesa" else 1.75, 17.0 if kind == "tenis" else (6.9 if kind == "badminton" else 3.6))
	f["p"] = p


func _pose(dt: float) -> void:
	for i in 2:
		var f: Dictionary = F[i]
		if f.has("festa"):
			if live:
				f.erase("festa")
			continue
		var a: Athlete = f["a"]
		var v: Vector3 = f["v"]
		var base := PI if i == 0 or kind == "squash" else 0.0
		a.position = f["p"]
		var sp := v.length()
		if float(f["k"]) >= 0.0:
			if st != "saque" and (float(f["k"]) >= 0.35):
				f["k"] = float(f["k"]) + dt
			if float(f["k"]) > 0.80:
				f["k"] = -1.0
				f["stroke"] = ""
		a.rotation.y = base + float(f["yaw"])
		if str(f["stroke"]) != "" and float(f["k"]) >= 0.0:
			f["yaw"] = lerpf(float(f["yaw"]), 0.0, 1.0 - exp(-dt * 16.0))
			var keys: Array = {"fore": Strokes.FOREHAND, "back": Strokes.BACKHAND, "smash": Strokes.SMASH}[f["stroke"]]
			var ct: Variant = null
			if f["ct"] != null and st != "saque":
				ct = a.to_local(f["ct"])
				if (ct as Vector3).length() > 3.0:
					ct = null
			var r := Strokes.one(a, keys, f["k"], ct, float(c["L"]))
			_steps(f, r, v, dt, a, 0.6)
			a.set_rig(r, 0.10)
		elif sp > 2.5:
			var want := atan2(v.x, v.z) - base
			f["yaw"] = lerp_angle(float(f["yaw"]), wrapf(want, -PI, PI), 1.0 - exp(-dt * 12.0))
			a.run_at(sp)
		else:
			f["yaw"] = lerp_angle(float(f["yaw"]), 0.0, 1.0 - exp(-dt * 12.0))
			var r := Strokes.one(a, Strokes.FOREHAND, 0.0)
			_steps(f, r, v, dt, a, 1.0)
			a.set_rig(r, 0.14)
		a.grip = [0.4, 1.0]


## Passos laterais curtos enquanto se ajusta.
func _steps(f: Dictionary, r: Dictionary, v: Vector3, dt: float, a: Athlete, k: float) -> void:
	var lv3 := a.basis.inverse() * v
	var sp := Vector2(lv3.x, lv3.z).length()
	f["ph"] = float(f["ph"]) + dt * (1.2 + sp * 1.5)
	var ph := float(f["ph"]) * TAU
	var am := clampf(sp / 2.0, 0.0, 1.0) * k
	var d := Vector3(lv3.x, 0, lv3.z).normalized() * 0.16 * am if sp > 0.1 else Vector3.ZERO
	r["fl"] = (r["fl"] as Vector3) + d * cos(ph) + Vector3(0, maxf(0, sin(ph)) * 0.09 * am, 0)
	r["fr"] = (r["fr"] as Vector3) - d * cos(ph) + Vector3(0, maxf(0, -sin(ph)) * 0.09 * am, 0)
	r["hip"] = (r["hip"] as Vector3) + Vector3(0, sin(t * 6.0) * 0.012 * (1.0 - am), 0)


func _ball_draw() -> void:
	if st == "saque":
		var f: Dictionary = F[server]
		var a: Athlete = f["a"]
		if serve_u < 0.0:
			ball.position = a.palm(0) + Vector3(0, 0.04, 0)
		else:
			var hp := _hit_point(server)
			var h := a.palm(0) + Vector3(0, 0.04, 0)
			var u := clampf(serve_u, 0, 1.2)
			ball.position = h.lerp(hp, smoothstep(0.15, 1.0, u)) + Vector3(0, (0.9 if kind == "tenis" else 0.35) * 4.0 * maxf(0.0, u * (1.0 - u)) * 0.6, 0)
		return
	if tr.is_empty():
		return
	var k := clampf(tb / DT, 0, tr.size() - 1)
	var k0 := int(k)
	var p := tr[k0].lerp(tr[mini(k0 + 1, tr.size() - 1)], k - k0)
	if kind == "badminton":
		var d := tr[mini(k0 + 2, tr.size() - 1)] - tr[k0]
		if d.length() > 1e-4:
			ball.quaternion = Quaternion(Vector3.UP, d.normalized())
	else:
		ball.rotate_x(0.3)
	ball.position = p
	if draw_anim and kind != "squash":
		# a rede cede e volta quando a bola encosta nela
		var gp := ball.global_position
		NetCloth.ball(gp, (gp - _bp0) * 60.0, float(BALL_R.get(kind, 0.033)), 1.0 / 60.0)
		_bp0 = gp
	trail.push(p, cam.position)
	# marca de encontro no chão
	spot.visible = st == "rali" and hitter == 1 and ih >= 0 and not missed and out != "rede"
	if spot.visible:
		var hp := tr[ih]
		var R := (0.35 if kind != "mesa" else 0.14) * (1.0 + 2.2 * clampf(1.0 - ring_u, 0.0, 1.0))
		spot.position = Vector3(hp.x, 0.03, hp.z)
		spot.scale = Vector3(R, 0.3, R)


func _intro_cam(u: float) -> void:
	match kind:
		"mesa": cam.to(Vector3(2.6 - u, 1.7, 3.4), Vector3(0, 0.9, 0), 42, 3.0)
		"squash": cam.to(Vector3(4.6 - u, 2.6, 3.0), Vector3(0, 1.0, -4), 48, 3.0)
		_: cam.to(Vector3(7.0 - 2 * u, 3.4, _home_z(0) + 5.0), Vector3(0, 0.8, 0), 44, 3.0)


func _cams() -> void:
	var p: Vector3 = F[0]["p"]
	match kind:
		"tenis":
			cam.to(Vector3(p.x * 0.55, 4.6, maxf(p.z, 11.0) + 7.6), Vector3(p.x * 0.30, 0.4, -1.5), 38, 4.0)
		"mesa":
			cam.to(Vector3(p.x * 0.45 + 0.75, 2.75, 4.5), Vector3(p.x * 0.10, 0.80, -0.15), 34, 4.0)
		"badminton":
			cam.to(Vector3(p.x * 0.45, 3.9, 10.6), Vector3(p.x * 0.2, 1.2, -0.4), 42, 4.0)
		"squash":
			cam.to(Vector3(p.x * 0.2, 4.3, 5.4), Vector3(0, 0.8, -5.0), 46, 4.0)


# ------------------------------------------------------------------ grafismo e robô

func _hud(h: Hud) -> void:
	if phase != "play":
		return
	var ex: Array = []
	var sub: String = NAMES[stage]
	if kind == "tenis":
		var N := ["0", "15", "30", "40", "V"]
		ex.append([N[mini(pts[0], 4)], N[mini(pts[1], 4)]])
	h.score(P(), foe_p(), _score_txt(0), _score_txt(1), {"tenis": "TÊNIS", "mesa": "MESA", "badminton": "BADMINTON", "squash": "SQUASH"}[kind], sub + (" · RALI %d" % rally if rally > 3 and st == "rali" else ""), ex)
	if st == "saque":
		if server == 0 and serve_u > 0.0:
			var sp := cam.unproject_position(ball.global_position) * Vector2(h.W, h.H) / Vector2(cam.get_viewport().get_visible_rect().size)
			h.ring(serve_u, absf(serve_u - 1.0) < 0.1, "a", "SAQUE", Vector2(h.W * 0.72, h.H * 0.5))
	elif st == "rali" and hitter == 1 and ih >= 0 and not missed and ring_u > 0.0:
		h.ring(ring_u, absf(ring_u - 1.0) < 0.12, "a", "", Vector2(h.W * 0.80, h.H * 0.62))
	if t < 40.0:
		h.hint("{dir} corre e mira  ·  {a} normal  {x} forte  {b} curta  {y} alta", h.H - 44, 23)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if st == "saque":
		Ctl.bot_btn["a"] = server == 0 and serve_u > 0.98
	elif st == "rali" and hitter == 1 and ih >= 0:
		var dx := _want_x(0) - (F[0]["p"] as Vector3).x
		Ctl.bot_dir.x = clampf(dx * 3.0, -1, 1) if absf(dx) > 0.12 else 0.0
		var tau := ih * DT - tb
		if bot_r != rally:
			bot_r = rally
			bot_e = rng.randfn(0.02, 0.085)
		if tau < bot_e:
			Ctl.bot_dir.x = -signf((F[1]["p"] as Vector3).x + 0.01) * 0.8
			Ctl.bot_btn[["a", "x", "a", "b", "a", "y"][int(t * 7) % 6]] = true
