class_name BatBall
extends Duel
## Beisebol, softbol e críquete: entrada decisiva. O rival rebate primeiro, depois o jogador.
## O resultado de cada rebatida é calculado inteiro (trajetória, defensor, arremesso, corredores) e depois encenado.
## Casa-base na origem, campo para -Z, primeira base em +X.

const G := 9.8
const DIRT := {"col": Color("#a8825e"), "col2": Color("#94704e"), "rel_k": 0.22, "rel_a": 0.18}
const CONF := {
	"beisebol": {"n": 9, "base": 27.4, "mound": 18.4, "run": 6.9, "fsp": 6.5, "thr": 34.0, "cerca": [100.0, 122.0], "ev": 45.0, "corpo": "forca", "bola": "beisebol",
		"tipos": {"a": ["Bola rápida", 0.50, 0.00, 0.10, 153], "b": ["Curva", 0.66, 0.10, -0.55, 126], "x": ["Slider", 0.57, 0.38, -0.18, 138], "r": ["Mudança", 0.70, -0.12, -0.20, 132]}},
	"softbol": {"n": 9, "base": 18.3, "mound": 13.1, "run": 6.2, "fsp": 5.8, "thr": 27.0, "cerca": [63.0, 68.0], "ev": 34.5, "corpo": "forca", "bola": "softbol",
		"tipos": {"a": ["Bola rápida", 0.48, 0.00, 0.08, 108], "b": ["Drop", 0.55, 0.00, -0.45, 101], "x": ["Curva", 0.54, 0.36, -0.08, 100], "r": ["Mudança", 0.72, 0.00, -0.22, 82]}},
	"cricket": {"n": 11, "base": 20.1, "mound": 20.1, "run": 6.4, "fsp": 6.4, "thr": 30.0, "cerca": [62.0, 66.0], "ev": 35.0, "corpo": "leve", "bola": "cricket",
		"tipos": {"a": ["Rápida", 0.62, 0.0, 0.0, 140], "b": ["Lenta", 0.86, 0.0, 0.0, 104], "x": ["Com efeito", 0.72, 0.30, 0.0, 118]}},
}

var kind := "beisebol"
var K: Dictionary = {}
var cr := false                    # críquete
var B: Array[Athlete] = []         # quem rebate
var F: Array = []                  # defesa: {a, home, p, yaw, alvo}
var bat_me := false                # o jogador está rebatendo
var inning := 1
var outs := 0
var balls := 0
var strikes := 0
var bases := [-1, -1, -1]          # índice em B de quem ocupa cada base
var up_i := 0                      # rebatedor atual
var left := 6                      # críquete: bolas que faltam
var st := "espera"
var st_t := 0.0
var bat: Node3D
var ball: MeshInstance3D
var bp := Vector3.ZERO
var trail: Trail
var dust: GPUParticles3D
var cur := Vector2(0, 0.8)         # mira do jogador no plano da base (x, altura)
var pitch := {}
var sw := -9.0                     # relógio do giro: 0 é o contato
var swung := false
var pw := false
var shot := Vector2.ZERO
var ai := {}
var pl := {}
var meter := -1.0
var mdir := 1.0
var pick := ""
var last_pick := ""
var acc := 0.0
var say_t := 0.0
var bl_vis := true
var msg := ""
var last_txt := ""
var stumps: Array = []
var stat := {"swings": 0, "hits": 0}


func _side(p: Dictionary, fora: bool) -> Array:
	kind = str(ev["p"]["tipo"])
	K = CONF[kind]
	cr = kind == "cricket"
	var f := fora and swap_kit(p)
	var ms := Roster.mates(p, int(K["n"]) - 1, str(K["corpo"]))
	var out: Array = [[p, ev["kit"], f]]
	for m in ms:
		out.append([m, ev["kit"], f])
	return out


func _setup() -> void:
	hype_base = 0.32
	intro_len = 6.0
	_field()
	bat = Gear.bat(kind, Color("#1c2850"))
	add_child(bat)
	ball = Gear.ball(str(K["bola"]), 1.35)
	add_child(ball)
	trail = Trail.new(0.03, Color(1, 1, 1, 0.45), 16)
	add_child(trail)
	dust = Fx.burst(self, "terra" if not cr else "poeira", 18)
	_split()
	_gear(home, P())
	_gear(away, foe_p())
	_sides(false)
	_line_up()


func _gear(list: Array[Athlete], p: Dictionary) -> void:
	var c := Person.col(p["pais"], 0)
	if c.get_luminance() > 0.8:
		c = Person.col(p["pais"], 1)
	for i in list.size():
		var a := list[i]
		Gear.helmet(a, "beisebol" if not cr else ("cricket" if i < 2 else "beisebol"), c)
		if not cr:
			a.set_meta("luva", Gear.mitt(a, Color("#8a4f26") if i % 3 else Color("#b06a34"), 1.0 if kind == "beisebol" else 1.12))
		a.grip = [0.6, 0.6]


func _swapped() -> void:
	_gear(away, foe_p())
	_sides(false)
	_line_up()


# ------------------------------------------------------------------ estádio

func base_p(i: int) -> Vector3:
	var b := float(K["base"]) * 0.7071
	match i:
		1: return Vector3(b, 0, -b)
		2: return Vector3(0, 0, -b * 2.0)
		3: return Vector3(-b, 0, -b)
	return Vector3.ZERO


func fence(dir: Vector2) -> float:
	var c: Array = K["cerca"]
	if cr:
		return float(c[0])
	var a := clampf(absf(rad_to_deg(atan2(dir.x, -dir.y))) / 45.0, 0, 1)
	return lerpf(c[1], c[0], a * a)


func _field() -> void:
	Stage.sky(self, str(ev["p"].get("hora", "tarde")), 215.0 if not cr else 30.0)
	Stage.ground(self, "mato", Vector2(700, 700), Vector3(0, -0.05, 0))
	var b := Build.new()
	if cr:
		_field_cricket(b)
		return
	var bb := float(K["base"]) * 0.7071
	var R: Array = K["cerca"]
	# gramado em leque e terra da área interna
	var fan := PackedVector2Array([Vector2(0, 9)])
	var warn := PackedVector2Array([Vector2(0, 13)])
	for i in 41:
		var a := deg_to_rad(lerpf(-52, 52, i / 40.0))
		var d := Vector2(sin(a), -cos(a))
		var r := fence(d)
		fan.append(d * (r - 4.5))
		warn.append(d * r)
	Stage.patch(self, "terra", warn, -0.012, DIRT)
	Stage.patch(self, "grama", fan, 0.0)
	var dirt := PackedVector2Array()
	var cc := Vector2(0, -float(K["mound"]))
	var rr := float(K["base"]) * 1.06
	dirt.append(Vector2(0, 5.0))
	for i in 33:
		var a := deg_to_rad(lerpf(-100, 100, i / 32.0))
		var q := cc + Vector2(sin(a), -cos(a)) * rr
		if absf(q.x) > -q.y + 4.0:
			q.x = signf(q.x) * (-q.y + 4.0)
		dirt.append(q)
	Stage.patch(self, "terra", dirt, 0.006, DIRT)
	if kind == "beisebol":
		var ins := PackedVector2Array([Vector2(0, -4.5), Vector2(bb - 3.2, -bb), Vector2(0, -bb * 2.0 + 3.6), Vector2(-bb + 3.2, -bb)])
		Stage.patch(self, "grama", ins, 0.012)
		var md := PackedVector2Array()
		for i in 28:
			md.append(cc + Vector2.from_angle(TAU * i / 28.0) * 2.7)
		Stage.patch(self, "terra", md, 0.018, DIRT)
	var circ := PackedVector2Array()
	for i in 32:
		circ.append(Vector2.from_angle(TAU * i / 32.0) * 3.9)
	Stage.patch(self, "terra", circ, 0.014, DIRT)
	var L: Array = []
	for s: float in [-1.0, 1.0]:
		L.append(["l", s * 0.9, -0.9, s * float(R[0]) * 0.7071, -float(R[0]) * 0.7071])
		L.append(["r", s * 0.40, -1.0, s * 1.65, 1.1])
	Stage.lines(self, L, 0.09, Color(1, 1, 1, 0.92), 0.024)
	b.color(Color("#f4f4f2"), 0.7)
	for i in [1, 2, 3]:
		b.box(base_p(i) + Vector3(0, 0.05, 0), Vector3(0.42, 0.10, 0.42), Basis(Vector3.UP, PI * 0.25))
	b.box(cc_v() + Vector3(0, 0.05, 0), Vector3(0.61, 0.05, 0.15))
	b.box(Vector3(0, 0.026, 0.0), Vector3(0.43, 0.02, 0.30))
	# cerca do campo externo
	var pts: Array = []
	for i in 19:
		var a := deg_to_rad(lerpf(-50, 50, i / 18.0))
		var d := Vector2(sin(a), -cos(a))
		var r := fence(d)
		pts.append(Vector3(d.x * r, 0, d.y * r))
	b.color(Color("#173a6e"), 0.7)
	for i in 18:
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[i + 1]
		var m := (p + q) * 0.5
		var dd := (q - p)
		b.box(m + Vector3(0, 1.3, 0), Vector3(0.25, 2.6, dd.length() + 0.05), Basis(Vector3.UP, atan2(dd.x, dd.z)))
	b.color(Color("#ffd23d"), 0.5)
	for i in 18:
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[i + 1]
		b.cyl(p + Vector3(0, 2.64, 0), q + Vector3(0, 2.64, 0), 0.07, 6)
	for s: float in [-1.0, 1.0]:
		var r := float(R[0])
		b.cyl(Vector3(s * r * 0.7071, 0, -r * 0.7071), Vector3(s * r * 0.7071, 11, -r * 0.7071), 0.09, 8)
	add_child(b.node())
	for i in range(1, 17, 2):
		Stage.boards(self, (pts[i] as Vector3) * 0.997 + Vector3(0, 0.75, 0), (pts[i + 1] as Vector3) * 0.997 + Vector3(0, 0.75, 0), 1.2, i % 4)
	# arquibancadas: atrás da casa, laterais e fundo
	var k := float(K["base"]) / 27.4
	Stage.stand(self, Vector3(-11, 0, 15), Vector3(11, 0, 15), 18, {"seed": 3})
	Stage.stand(self, Vector3(12.5, 0, 14.0), Vector3(70 * k + 8, 0, -44 * k), 16, {"seed": 4})
	Stage.stand(self, Vector3(-70 * k - 8, 0, -44 * k), Vector3(-12.5, 0, 14.0), 16, {"seed": 5})
	for q: Array in [[-38.0, -14.0, 7], [14.0, 38.0, 8]]:
		var a0 := deg_to_rad(q[1])
		var a1 := deg_to_rad(q[0])
		var r := float(R[1]) + 5.0
		Stage.stand(self, Vector3(sin(a0) * r, 0.4, -cos(a0) * r), Vector3(sin(a1) * r, 0.4, -cos(a1) * r), 14, {"seed": q[2], "base": 2.6})
	Venues._scoreboard(self, Vector3(0, 0, -float(R[1]) - 14.0), 0.0)
	var pal: Array = []
	for i in 22:
		var a := deg_to_rad(lerpf(-60, 60, i / 21.0))
		var r := float(R[1]) + rng.randf_range(34, 52)
		pal.append(Vector3(sin(a) * r, 0, -cos(a) * r))
	Stage.trees(self, pal, "palmeira", 4)
	Stage.skyline(self, Vector3(40, 0, -430), 480, 46, 6, 110.0)
	Stage.hills(self, 560.0, 120.0, Color("#8a7f5a"), 5)


func cc_v() -> Vector3:
	return Vector3(0, 0, -float(K["mound"]))


func _field_cricket(b: Build) -> void:
	var R := float(K["cerca"][0])
	var o := PackedVector2Array()
	for i in 72:
		o.append(Vector2(0, -10.0) + Vector2.from_angle(TAU * i / 72.0) * (R + 6.0))
	Stage.patch(self, "grama", o, 0.0)
	Stage.ground(self, "terra", Vector2(3.05, 24.0), Vector3(0, 0.012, -10.05), {"col": Color("#cdb684"), "col2": Color("#bda471")})
	var L: Array = []
	for z: Array in [[0.0, 1.0], [-20.1, -1.0]]:
		var c := float(z[0])
		var s := float(z[1])
		L.append(["l", -1.83, c - 1.22 * s, 1.83, c - 1.22 * s])
		L.append(["l", -1.32, c, 1.32, c])
		for x: float in [-1.32, 1.32]:
			L.append(["l", x, c - 1.22 * s, x, c + 1.22 * s])
	Stage.lines(self, L, 0.05, Color.WHITE, 0.022)
	b.color(Color("#f6f2e6"), 0.8)
	for i in 72:
		var a := TAU * i / 72.0
		var a1 := TAU * (i + 0.94) / 72.0
		b.cyl(Vector3(cos(a) * R, 0.12, -10.0 + sin(a) * R), Vector3(cos(a1) * R, 0.12, -10.0 + sin(a1) * R), 0.12, 7)
	add_child(b.node())
	for z: float in [0.0, -20.1]:
		var n := Node3D.new()
		var w := Build.new()
		w.color(Color("#ffb35a"), 0.4)
		for x: float in [-0.108, 0.0, 0.108]:
			w.cyl(Vector3(x, 0, 0), Vector3(x, 0.71, 0), 0.019, 10)
		w.color(Color("#ff5a4e"), 0.4)
		for x: float in [-0.055, 0.055]:
			w.cyl(Vector3(x - 0.05, 0.72, 0), Vector3(x + 0.05, 0.72, 0), 0.011, 6)
		n.add_child(w.node())
		n.position = Vector3(0, 0, z)
		add_child(n)
		stumps.append(n)
	var r := R + 7.0
	var c0 := Vector3(0, 0, -10)
	for i in 14:
		if i % 7 == 0:
			continue
		var a0 := TAU * (i + 0.06) / 14.0 + PI * 0.5 - PI / 14.0
		var a1 := TAU * (i + 0.94) / 14.0 + PI * 0.5 - PI / 14.0
		var p := c0 + Vector3(cos(a0), 0, sin(a0)) * r
		var q := c0 + Vector3(cos(a1), 0, sin(a1)) * r
		Stage.stand(self, q, p, 13, {"seed": 3 + i})
	for i in range(0, 72, 6):
		var a0 := TAU * i / 72.0
		var a1 := TAU * (i + 4) / 72.0
		Stage.boards(self, c0 + Vector3(cos(a0), 0, sin(a0)) * (R + 3.4), c0 + Vector3(cos(a1), 0, sin(a1)) * (R + 3.4), 0.9, i / 6)
	# telas brancas atrás dos arremessadores
	var s := Build.new()
	s.color(Color("#f4f6f8"), 0.8)
	s.box(Vector3(0, 3.2, -10 - r - 2), Vector3(14, 6.4, 0.3))
	s.box(Vector3(0, 3.2, -10 + r + 2), Vector3(14, 6.4, 0.3))
	add_child(s.node())
	Stage.label(self, "JOGOS MUNDIAIS 2028", Vector3(0, 5.4, -10 - r - 1.8), 1.0, Stage.NAVY)
	Stage.skyline(self, Vector3(60, 0, -330), 420, 40, 6, 90.0)
	Stage.hills(self, 520.0, 90.0, Color("#6f8f66"), 5)


# ------------------------------------------------------------------ escalação

func _homes() -> Array:
	if cr:
		return [Vector3(0, 0, -20.1), Vector3(0.5, 0, 9.0), Vector3(27, 0, -6), Vector3(24, 0, -34), Vector3(-25, 0, -32), Vector3(-28, 0, -4),
			Vector3(46, 0, -44), Vector3(-46, 0, -40), Vector3(10, 0, -66), Vector3(40, 0, 18), Vector3(-38, 0, 20)]
	var b := float(K["base"])
	var f := (float(K["cerca"][1]) / 122.0)
	return [cc_v(), Vector3(0, 0, 1.35), Vector3(b * 0.72, 0, -b * 0.90), Vector3(b * 0.36, 0, -b * 1.38), Vector3(-b * 0.36, 0, -b * 1.38), Vector3(-b * 0.72, 0, -b * 0.90),
		Vector3(-46 * f, 0, -74 * f), Vector3(0, 0, -96 * f), Vector3(46 * f, 0, -74 * f)]


func _sides(p_bat_me: bool) -> void:
	bat_me = p_bat_me
	B = home if bat_me else away
	var fl := away if bat_me else home
	F = []
	var hs := _homes()
	for i in fl.size():
		var a := fl[i]
		a.visible = true
		F.append({"a": a, "home": hs[i], "p": hs[i], "i": i, "yaw": 0.0, "alvo": null, "v": 0.0})
		if a.has_meta("luva"):
			(a.get_meta("luva") as Node3D).visible = true
	for a in B:
		a.visible = false
		if a.has_meta("luva"):
			(a.get_meta("luva") as Node3D).visible = false


func _line_up() -> void:
	for f: Dictionary in F:
		f["p"] = f["home"]
		_stand(f)
	_batter_up()
	_pose_bat(0.0)
	ball.visible = false


func _stand(f: Dictionary) -> void:
	var a: Athlete = f["a"]
	var p: Vector3 = f["p"]
	a.position = p
	var i: int = f["i"]
	if i == 0:
		a.rotation.y = -PI * 0.5 if kind == "beisebol" else 0.0
		a.play({"beisebol": "lancamento_beisebol", "softbol": "lancamento_softbol"}.get(kind, "parado"), {"blend": 0.25, "speed": 0.0, "loop": false} if not cr else {"blend": 0.25})
	elif i == 1 and not cr:
		a.rotation.y = PI
		_crouch(a, Vector3(0, 0.62, -0.7))
	else:
		a.rotation.y = atan2(-p.x, -p.z)
		a.set_rig({"hip": Vector3(0, a.hip_h * 0.84, -0.08), "spine": Vector3(34, 0, 0), "head": Vector3(-26, 0, 0), "al": Vector3(52, 14, 0), "ar": Vector3(52, 14, 0), "el": 46.0, "er": 46.0,
			"fl": Vector3(0.30, 0.085, 0.02), "fr": Vector3(-0.30, 0.085, 0.02), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.3, 0, 1)}, 0.3)


## Receptor agachado; m é onde a luva espera (espaço do mundo).
func _crouch(a: Athlete, m: Vector3) -> void:
	var q := a.transform.affine_inverse() * m
	q.z = clampf(q.z, 0.34, 0.62)
	a.set_rig({"hip": Vector3(0, 0.40, -0.16), "rot": Vector3(16, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-26, 0, 0), "hl": q, "hlf": Vector3(0, 1, 0.1), "hln": Vector3(0, 0, 1), "ar": Vector3(28, 18, 0), "er": 86.0,
		"fl": Vector3(0.30, 0.10, 0.08), "fr": Vector3(-0.30, 0.10, 0.08), "flf": Vector3(0.6, -0.12, 1), "frf": Vector3(-0.6, -0.12, 1), "flp": Vector3(0.8, 0.2, 1), "frp": Vector3(-0.8, 0.2, 1)}, 0.14)


func batter() -> Athlete:
	return B[up_i % B.size()]


func _batter_up() -> void:
	var a := batter()
	a.visible = true
	a.position = Vector3(-0.92, 0, 0.05) if not cr else Vector3(-0.42, 0, -0.95)
	a.rotation.y = PI * 0.5
	sw = -0.6
	swung = false


func _runners() -> void:
	for i in B.size():
		if i != up_i % B.size() and not i in bases:
			B[i].visible = false
	for k in 3:
		if bases[k] >= 0 and (not cr or k == 0):
			var a := B[bases[k]]
			a.visible = true
			var p := base_p(k + 1) if not cr else Vector3(1.0, 0, -19.4)
			var nx := base_p((k + 2) % 4) if not cr else Vector3(1.0, 0, 0)
			var d := (nx - p).normalized()
			a.position = p + d * (2.6 if not cr else 0.4)
			a.rotation.y = atan2(-a.position.x, -a.position.z)
			a.set_rig({"hip": Vector3(0, a.hip_h * 0.84, 0), "spine": Vector3(30, 0, 0), "head": Vector3(-22, 0, 0), "al": Vector3(35, 25, 0), "ar": Vector3(35, 25, 0), "el": 50.0, "er": 50.0,
				"fl": Vector3(0.34, 0.085, 0), "fr": Vector3(-0.34, 0.085, 0)}, 0.2)


# ------------------------------------------------------------------ jogo

func _match() -> void:
	inning = 1
	up_i = 0
	pts = [0, 0]
	_half(false)


func _half(me_bats: bool) -> void:
	_sides(me_bats)
	outs = 0
	left = 6
	bases = [-1, -1, -1]
	up_i = 0
	if inning > 1 and not cr:
		bases[1] = B.size() - 1
	if cr:
		bases[0] = 1
	_line_up()
	_runners()
	st = "prep"
	st_t = -1.8
	if me_bats:
		hud.say("Sua vez de rebater", _need_txt(), Hud.GOLD, 2.0)
	else:
		hud.say("Você defende" if inning == 1 else "Entrada extra", "Segure o ataque de %s" % name_of(foe_p()), Hud.GOLD, 2.0)
	_reset_count()
	cam.cut(_cam_pos(), _cam_at(), _cam_z())


func _need_txt() -> String:
	var d: int = pts[1] - pts[0]
	if cr:
		return "Faltam %d corridas em %d bolas" % [d + 1, left]
	return "Empate por %d. Faça uma corrida para ganhar" % pts[0] if d == 0 else "Você precisa de %d corrida%s" % [d + 1, "s" if d > 0 else ""]


func _reset_count() -> void:
	balls = 1
	strikes = 1


func _tick(dt: float) -> void:
	st_t += dt
	say_t = maxf(0.0, say_t - dt)
	match st:
		"prep": _prep()
		"mira": _aiming(dt)
		"barra": _metering(dt)
		"arma": _windup()
		"voo": _flight(dt)
		"jogo": _play_out(dt)
		"pos":
			if st_t > msg_len:
				_next()
	_fielders(dt)
	if not cr:                         # o receptor taparia a zona de quem rebate
		(F[1]["a"] as Athlete).visible = not bat_me or st == "jogo" and st_t > 0.45 or st == "fim" or st == "pos" and pl.has("ps")
	_pose_bat(dt)
	if st != "jogo":
		ball.position = bp
	cam.to(_cam_pos(), _cam_at(), _cam_z(), 9.0 if st == "jogo" else 7.0)


var msg_len := 1.0


func _prep() -> void:
	if st_t < 0.35:
		return
	ball.visible = false
	if bat_me:
		_ai_pitch()
		_begin_windup()
	else:
		st = "mira"
		st_t = 0.0
		pick = ""
		cur = Vector2(0, 0.8) if not cr else Vector2(0, -5.5)


# -------- arremesso do jogador

func _aiming(dt: float) -> void:
	var d := Ctl.dir
	if cr:
		cur += Vector2(-d.x, d.y) * dt * Vector2(0.75, 5.5)
		cur = Vector2(clampf(cur.x, -0.75, 0.75), clampf(cur.y, -11.0, -0.6))
	else:
		cur += Vector2(-d.x, d.y) * dt * 0.75
		cur = Vector2(clampf(cur.x, -0.52, 0.52), clampf(cur.y, 0.22, 1.40))
	for k: String in K["tipos"]:
		if Ctl.hit(k):
			pick = k
			st = "barra"
			st_t = 0.0
			meter = 0.0
			mdir = 1.0
			return
	if st_t > 12.0:
		pick = "a"
		st = "barra"
		st_t = 0.0
		meter = 0.0


func _metering(dt: float) -> void:
	meter += dt / byd(1.05, 0.85, 0.68)
	if (Ctl.hit(pick) or Ctl.hit("a")) and st_t > 0.12 or meter >= 1.0:
		var e := absf(minf(meter, 1.0) - 0.80)
		acc = clampf(1.0 - maxf(0.0, e - 0.035) / 0.30, 0.0, 1.0)
		if meter >= 1.0:
			acc = 0.25
		if acc > 0.97:
			hud.pop("NA MARCA", Hud.GOLD)
		var sd := (1.0 - acc) * 0.42 + 0.03
		var q := cur + Vector2(rng.randfn(0.0, sd), rng.randfn(0.0, sd) * (1.0 if not cr else 6.0))
		if cr:
			q.y = clampf(q.y, -13.0, -0.3)
		_make_pitch(pick, q, 0.94 + 0.08 * acc)
		_ai_bat()
		_begin_windup()


func _ai_pitch() -> void:
	var ks: Array = (K["tipos"] as Dictionary).keys()
	var k: String = "a" if rng.randf() < 0.42 else ks[rng.randi() % ks.size()]
	var q := Vector2.ZERO
	if cr:
		q = Vector2(rng.randfn(0.05, 0.22), rng.randf_range(-8.5, -3.0) if rng.randf() < 0.72 else -1.0)
	else:
		var inz := rng.randf() < byd(0.72, 0.62, 0.56)
		q = Vector2(rng.randf_range(-0.21, 0.21), rng.randf_range(0.52, 1.06))
		if not inz:
			if rng.randf() < 0.5:
				q.x = (0.36 + rng.randf() * 0.16) * (1.0 if rng.randf() < 0.5 else -1.0)
			else:
				q.y = 0.30 if rng.randf() < 0.6 else 1.30
	_make_pitch(k, q, lerpf(0.92, 1.04, lv()) * byd(0.86, 1.0, 1.08))
	cur = Vector2(0, 0.8)


func _make_pitch(k: String, q: Vector2, spd: float) -> void:
	var tp: Array = K["tipos"][k]
	pitch = {"k": k, "nome": tp[0], "T": float(tp[1]) * 1.16 / spd, "q": q, "brk": Vector2(float(tp[2]), float(tp[3])), "kmh": roundf(float(tp[4]) * (0.93 + 0.07 * spd) * (0.94 if ev["sexo"] == "f" and cr else 1.0)), "t": 0.0}
	if cr:
		# bate no chão em (x, z) e sobe até a altura do taco
		var z: float = q.y
		pitch["h"] = clampf(0.16 + (-z) * 0.095, 0.12, 1.15)
		pitch["x"] = q.x * 0.8 + float(tp[2]) * (1.0 if q.x < 0.0 else -1.0) * clampf(-z / 8.0, 0.2, 1.0)
	last_pick = k


func rel_p() -> Vector3:
	match kind:
		"beisebol": return Vector3(-0.45, 1.78, -float(K["mound"]) + 1.5)
		"softbol": return Vector3(-0.28, 0.72, -float(K["mound"]) + 1.0)
	return Vector3(-0.35, 2.12, -19.0)


## Bola do lançamento no tempo u (0 a 1 é a casa; pode passar de 1).
func _ball_at(u: float) -> Vector3:
	var r := rel_p()
	if cr:
		var z: float = pitch["q"].y
		var ub := clampf(inverse_lerp(r.z, 0.0, z), 0.1, 0.98)
		var bx: float = pitch["q"].x
		if u < ub:
			var w := u / ub
			return Vector3(lerpf(r.x, bx, w), lerpf(r.y, 0.036, w) + 0.55 * w * (1.0 - w), lerpf(r.z, z, w))
		var w := (u - ub) / maxf(1.0 - ub, 0.02)
		return Vector3(lerpf(bx, pitch["x"], w), maxf(0.036, 0.036 + (float(pitch["h"]) - 0.036) * (w * 1.25 - 0.25 * w * w)), lerpf(z, 0.0, w))
	var q: Vector2 = pitch["q"]
	var k: Vector2 = pitch["brk"]
	var p := r.lerp(Vector3(q.x, q.y, 0.0), u)
	# o efeito aparece tarde: sai fora do rumo e quebra para o alvo
	var c := 1.0 - u
	p.x -= k.x * 2.6 * u * u * c * 1.6 + k.x * 0.5 * u * c
	p.y -= k.y * 2.6 * u * c * 0.9
	p.y += 0.9 * u * c * (float(pitch["T"]) / 0.6)
	return p


func _begin_windup() -> void:
	pl = {}
	st = "arma"
	st_t = 0.0
	sw = -0.6
	swung = false
	shot = Vector2.ZERO
	var a: Athlete = F[0]["a"]
	match kind:
		"beisebol": a.play("lancamento_beisebol", {"from": 0.85, "speed": 1.15, "blend": 0.2, "loop": false})
		"softbol": a.play("lancamento_softbol", {"from": 0.0, "speed": 0.9, "blend": 0.2, "loop": false})
		_: pass


func _wind_t() -> float:
	return {"beisebol": 1.24, "softbol": 1.12, "cricket": 1.9}[kind]


func _windup() -> void:
	if cr:
		_bowl_run(st_t - 1.9)
	bp = _ball_at(0.0)
	if st_t >= _wind_t():
		st = "voo"
		st_t = 0.0
		pitch["t"] = 0.0
		ball.visible = true
		trail.clear()
		Sfx.play("vento_passa", 0.5, 1.2)
		msg = ""


## Corrida do arremessador de críquete e braço esticado por cima; q = 0 é a soltura.
func _bowl_run(q: float) -> void:
	var a: Athlete = F[0]["a"]
	var z := -20.6 + q * 5.6 if q < 0.0 else -20.6 + 3.2 * (1.0 - exp(-q * 1.8))
	a.position = Vector3(-0.75, 0, z + 1.0)
	a.rotation.y = 0.0
	F[0]["p"] = a.position
	if q < -0.42:
		a.run_at(5.6)
		return
	var w := clampf((q + 0.42) / 0.42, 0.0, 1.6)
	var arm := lerpf(-60.0, 172.0, smoothstep(0.35, 1.0, w)) if w <= 1.0 else lerpf(172.0, 20.0, clampf((w - 1.0) / 0.6, 0, 1))
	var k := smoothstep(0.0, 1.0, minf(w, 1.0))
	a.set_rig({"hip": Vector3(0, a.hip_h * (0.97 - 0.05 * k), 0), "rot": Vector3(lerpf(-10, 18, k), lerpf(-55, 25, k), 0), "spine": Vector3(lerpf(-8, 30, k), lerpf(-15, 15, k), lerpf(-10, 8, k)), "head": Vector3(-10, lerpf(50, -20, k), 0),
		"ar": Vector3(arm, 6, 0), "er": 3.0, "al": Vector3(lerpf(165, -35, k), 10, 0), "el": lerpf(10, 40, k),
		"tl": Vector3(lerpf(70, 34, k), 3, 0), "kl": lerpf(60, 4, k), "tr": Vector3(lerpf(-20, -28, k), 3, 0), "kr": lerpf(20, 46, k)}, 0.05)


# -------- rebatida

func _flight(dt: float) -> void:
	var T: float = pitch["T"]
	pitch["t"] = float(pitch["t"]) + dt
	var pt_: float = pitch["t"]
	var u := pt_ / T
	if cr:
		_bowl_run(pt_)
	bp = _ball_at(u)
	if visible_anim():
		trail.push(bp, cam.global_position)
	if u < 1.0 and not swung:
		sw = lerpf(-0.6, -0.30, clampf((u - 0.15) / 0.5, 0, 1))
	if bat_me:
		_me_bat(dt, pt_, T)
	elif not swung and ai["go"] and pt_ >= T + float(ai["te"]) - 0.15:
		_swing(ai["pw"])
	if swung:
		sw += dt
		if ai.get("hit", false) and not ai.has("done"):
			# a bola encontra o taco no contato
			if sw >= 0.0:
				ai["done"] = true
				_launch()
				return
	if u >= (1.09 if not cr else 1.06):
		_past()


func _me_bat(dt: float, pt_: float, T: float) -> void:
	if not cr:
		var want := Vector2(Ctl.dir.x * 0.36, 0.80 + Ctl.dir.y * 0.36)
		cur = cur.lerp(want, 1.0 - exp(-dt * 11.0))
	else:
		shot = shot.lerp(Ctl.dir, 1.0 - exp(-dt * 14.0))
	if swung or pt_ < T * 0.25:
		return
	var p := Ctl.hit("b")
	if Ctl.hit("a") or p:
		_swing(p)
		var te := pt_ + 0.15 - T
		var win := byd(0.105, 0.078, 0.060) * (0.86 if p else 1.0)
		var ok := absf(te) < win * 1.35
		var q := 1.0 - clampf(absf(te) / (win * 1.35), 0, 1)
		var d := 0.0
		if not cr:
			var e: Vector2 = (pitch["q"] as Vector2) - cur
			d = e.length()
			var rr := byd(0.40, 0.30, 0.24) * (0.88 if p else 1.0)
			ok = ok and d < rr
			q *= 1.0 - 0.75 * clampf((d - 0.05) / rr, 0, 1)
			ai = {"hit": ok, "q": q, "te": te / win, "dy": e.y, "pw": p, "f": float(P()["forca"])}
		else:
			var side := shot.x
			var line: float = pitch["x"]
			var fit := 1.0 - 0.55 * clampf(absf(side - clampf(line * 2.2, -1, 1)) - 0.55, 0, 1) if absf(side) > 0.25 else 1.0 - 0.45 * clampf(absf(line) * 2.0 - 0.35, 0, 1)
			q *= fit
			ok = ok and absf(line) < 0.95 and q > 0.08
			ai = {"hit": ok, "q": q, "te": te / win, "dy": 0.0, "pw": p, "f": float(P()["forca"]), "dir": side}
		stat["swings"] += 1
		stat["hits"] += int(ok)


func _swing(p: bool) -> void:
	swung = true
	pw = p
	sw = -0.15
	Sfx.play("vento_passa", 0.6, 0.8)


## O rival decide se gira e quanto erra.
func _ai_bat() -> void:
	var L := lv() * byd(0.80, 1.0, 1.12)
	var q: Vector2 = pitch["q"]
	var go := true
	var hard := 0.0
	if cr:
		var yk := 1.0 if q.y > -1.6 else 0.0
		hard = 0.55 * yk * acc + 0.25 * float(pitch["k"] == "x") + 0.20 * float(pitch["k"] == "b") + 0.30 * clampf(absf(float(pitch["x"])) - 0.35, 0, 1)
		go = absf(float(pitch["x"])) < 0.85
	else:
		var z := _in_zone(q)
		var edge := clampf(maxf(absf(q.x) / 0.24, absf(q.y - 0.79) / 0.30), 0, 1.4)
		hard = 0.55 * smoothstep(0.55, 1.05, edge) + 0.30 * float(pitch["k"] != "a") + 0.10 * float(acc > 0.9)
		go = rng.randf() < (0.74 if z else lerpf(0.52, 0.24, L) * (1.3 if pitch["k"] != "a" else 0.9))
		if not z:
			hard += 0.35
	var sd := lerpf(1.02, 0.60, L) * (1.0 + hard * 0.9)
	var te := rng.randfn(0.0, 0.5 * sd)
	var d := absf(rng.randfn(0.0, 0.5 * sd))
	var ok := absf(te) < 1.0 and d < 0.86
	var p := rng.randf() < 0.42 if not cr else rng.randf() < (0.45 if left < 4 else 0.35)
	var qq := (1.0 - absf(te)) * (1.0 - 0.75 * d) * (1.0 - 0.25 * hard)
	ai = {"go": go, "te": te * 0.07, "hit": go and ok, "q": clampf(qq, 0, 1), "dy": rng.randfn(0.03, 0.09), "pw": p, "f": 0.45 + 0.4 * L, "dir": clampf(rng.randfn(float(pitch.get("x", 0.0)) * 1.5, 0.6), -1, 1)}
	ai["te2"] = te


func _in_zone(q: Vector2) -> bool:
	return absf(q.x) < 0.26 and q.y > 0.46 and q.y < 1.12


# -------- passou da base sem contato

func _past() -> void:
	ball.visible = false
	if cr:
		left -= 1
		var x: float = pitch["x"]
		if absf(x) < 0.15 and float(pitch["h"]) < 0.80 and (swung or absf(x) < 0.13):
			bp = Vector3(x, 0.4, 0.0)
			(stumps[0] as Node3D).rotation.x = 0.5
			Sfx.play("trave", 0.9, 1.4)
			_wicket("BOLA NO WICKET!")
		elif absf(x) > 0.95:
			pts[1 if not bat_me else 0] += 1
			left += 1
			_flash("ABERTA", "Uma corrida e bola extra", Hud.WHITE, 1.4)
		else:
			_flash("NADA" if swung else "PASSOU", "", Hud.WHITE, 1.1)
		return
	Sfx.play("soco", 0.7, 1.4)
	var kmh := "%d km/h" % int(pitch["kmh"])
	if swung or _in_zone(pitch["q"]):
		strikes += 1
		if strikes >= 3:
			outs += 1
			up_i += 1
			_reset_count()
			_flash("STRIKEOUT!", str(pitch["nome"]) + "  " + kmh, Hud.GOLD if not bat_me else Hud.CORAL, 1.7)
			note("%s: strikeout" % ("eu" if bat_me else "rival"))
			if not bat_me:
				cheer(0.8)
		else:
			_flash("STRIKE", str(pitch["nome"]) + "  " + kmh, Hud.WHITE, 0.9)
	else:
		balls += 1
		if balls >= 4:
			_walk()
		else:
			_flash("BOLA", str(pitch["nome"]) + "  " + kmh, Hud.WHITE, 0.9)


func _walk() -> void:
	var who_: int = up_i % B.size()
	var runs := 0
	if bases[0] >= 0:
		if bases[1] >= 0:
			if bases[2] >= 0:
				runs = 1
			bases[2] = bases[1]
		bases[1] = bases[0]
	bases[0] = who_
	up_i += 1
	_reset_count()
	_runs(runs)
	_flash("BASE POR BOLAS", "", Hud.WHITE, 1.5)
	note("%s: base por bolas" % ("eu" if bat_me else "rival"))


func _runs(n: int) -> void:
	if n > 0:
		pts[0 if bat_me else 1] += n


func _wicket(t1: String) -> void:
	outs += 1
	Sfx.play("lamento" if bat_me else "ok", 0.5)
	if not bat_me:
		cheer(0.95)
	else:
		Sfx.aww(0.8)
	_flash(t1, "%d de 2 eliminados" % outs, Hud.CORAL if bat_me else Hud.GOLD, 2.0)
	note("%s: eliminado" % ("eu" if bat_me else "rival"))
	up_i = 2
	bases[0] = 1 if up_i != 1 else 0


func _flash(t1: String, t2: String, c: Color, dur: float) -> void:
	hud.say(t1, t2, c, dur + 0.2)
	st = "pos"
	st_t = 0.0
	msg_len = dur


func _next() -> void:
	if stumps.size() > 0:
		(stumps[0] as Node3D).rotation.x = 0.0
	var end := outs >= (2 if cr else 3) or cr and left <= 0
	var ahead: bool = bat_me and pts[0] > pts[1]
	if ahead or end:
		if not bat_me:
			_half(true)
			return
		if pts[0] == pts[1]:
			inning += 1
			if inning > 3:
				_end(rng.randf() < 0.5)
				return
			_half(false)
			return
		_end(pts[0] > pts[1])
		return
	for f: Dictionary in F:
		f["alvo"] = null
		f["p"] = f["home"]
		_stand(f)
	_batter_up()
	_runners()
	bp = _ball_at(0.0)
	st = "prep"
	st_t = 0.0
	cam.cut(_cam_pos(), _cam_at(), _cam_z())


func _end(win: bool) -> void:
	st = "fim"
	note("fim %d x %d" % [pts[0], pts[1]])
	over(win, "%d x %d" % [pts[0], pts[1]])


# ------------------------------------------------------------------ bola em jogo

func _launch() -> void:
	var q: float = ai["q"]
	var te: float = ai.get("te2", ai["te"])
	var p: bool = ai["pw"]
	var f: float = ai["f"]
	var top := float(K["ev"])
	var v := top * (0.52 + 0.44 * q + 0.06 * f) * (1.05 if p else 0.97)
	var la := 0.0
	var sp := 0.0
	if cr:
		sp = float(ai.get("dir", 0.0)) * 78.0 + te * 20.0 + rng.randfn(0.0, 6.0)
		if absf(sp) > 50 and rng.randf() < 0.3:
			sp *= 1.3
		la = lerpf(56.0, 38.0, q) + rng.randfn(0.0, 4.0) if p else lerpf(16.0, 2.0, q) + rng.randfn(0.0, 4.0)
		v *= 0.98 if p else 0.86
	else:
		var dy: float = ai["dy"]
		la = 13.0 + dy * 105.0 + rng.randfn(0.0, 7.0) + (9.0 if p else 0.0)
		sp = te * 38.0 + rng.randfn(0.0, 8.0)
	la = clampf(la, -14.0, 72.0)
	bp = Vector3(clampf(bp.x, -0.5, 0.5), maxf(bp.y, 0.3), 0.0)
	Sfx.play("taco", 0.7 + 0.3 * q)
	Ctl.rumble(0.3 + 0.4 * q, 0.3 * q, 0.10)
	if q > 0.72:
		slow = 0.35
		after(0.10, func() -> void: slow = 1.0)
		cam.shake = 0.25
	_plan(v, la, sp)
	st = "jogo"
	note("contato")
	st_t = 0.0
	trail.clear()
	if absf(sp) < 45.0 or cr:
		hud.pop(["CONTATO", "BOA!", "EM CHEIO!"][int(clampf(q * 3.0, 0, 2))], Hud.GOLD if q > 0.66 else Hud.WHITE)


## Calcula a jogada inteira.
func _plan(v: float, la: float, sp: float) -> void:
	var a := deg_to_rad(sp)
	var e := deg_to_rad(la)
	var vel := Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e)) * v
	var p := bp
	var ps := PackedVector3Array()
	var bounce_i := -1
	var hr := false
	var four := -1
	var dt := 1.0 / 60.0
	var c0 := Vector3(0, 0, -10) if cr else Vector3.ZERO
	var kd := 0.0052 if not cr else 0.0040
	for i in 480:
		ps.append(p)
		if p.y > 0.045 or vel.y > 0.5:
			vel -= vel * vel.length() * kd * dt
			vel.y -= G * dt
		else:
			if bounce_i < 0:
				bounce_i = i
			var h := Vector2(vel.x, vel.z)
			h = h.move_toward(Vector2.ZERO, dt * (3.6 if not cr else 2.6))
			vel = Vector3(h.x, 0, h.y)
		p += vel * dt
		if p.y < 0.04 and vel.y < 0.0:
			p.y = 0.04
			if bounce_i < 0:
				bounce_i = i
			vel.y = -vel.y * 0.42 if vel.y < -1.2 else 0.0
			vel.x *= 0.80
			vel.z *= 0.80
		var q := Vector2(p.x - c0.x, p.z - c0.z)
		if q.length() > fence(q.normalized()):
			if cr:
				if four < 0:
					four = i
					hr = bounce_i < 0
			elif p.y > 2.7 and bounce_i < 0:
				hr = true
			elif not hr:
				vel.x *= -0.35
				vel.z *= -0.35
				p.x -= q.normalized().x * 0.4
				p.z -= q.normalized().y * 0.4
	pl = {"ps": ps, "b": bounce_i, "hr": hr, "four": four, "who": -1, "tf": 99.0, "fly": false, "v": v, "la": la, "txt": "", "sub": "", "rn": [], "t1": 99.0}
	var land := ps[bounce_i if bounce_i >= 0 else ps.size() - 1]
	var dist := Vector2(land.x, land.z).length()
	pl["dist"] = dist
	# bola fora das linhas
	if not cr:
		var fb := land if dist > float(K["base"]) * 0.9 else ps[mini(ps.size() - 1, 90)]
		if absf(rad_to_deg(atan2(fb.x, -fb.z))) > 45.5 or fb.z > 0.0:
			pl["foul"] = true
			pl["end"] = 1.7
			return
	if hr:
		pl["end"] = 5.2 if not cr else 3.4
		_result_hr()
		return
	# quem chega primeiro
	var best := 99.0
	var wf := -1
	var lim := (ps.size() - 1) if four < 0 else four
	for k in F.size():
		var f: Dictionary = F[k]
		if k == 1 and not cr and v > 16.0:
			continue
		var fp: Vector3 = f["home"]
		var react := (0.42 if k != 0 else 0.70) + (0.12 if v > 38.0 else 0.0)
		var spd := float(K["fsp"]) * (byd(0.93, 1.0, 1.04) if bat_me else 1.02)
		for i in range(6, lim, 2):
			var q := ps[i]
			var tt := i / 60.0
			if tt >= best:
				break
			if q.y > 2.25:
				continue
			var need := Vector2(q.x - fp.x, q.z - fp.z).length() - (1.0 if q.y < 1.9 else 0.5)
			if need <= maxf(0.0, tt - react) * spd * 0.96:
				best = tt
				wf = k
				break
	if wf < 0:
		if four >= 0:
			pl["end"] = four / 60.0 + 1.6
			_result_four()
			return
		wf = 7
		best = (ps.size() - 1) / 60.0
	pl["who"] = wf
	pl["tf"] = best
	var pf := ps[mini(int(best * 60.0), ps.size() - 1)]
	pl["pf"] = pf
	pl["fly"] = (bounce_i < 0 or best * 60.0 < bounce_i) and pf.y > 0.12
	if cr:
		_resolve_cricket(best, pf)
	else:
		_resolve(best, pf)


func _arr(tf: float, pf: Vector3, b: Vector3) -> float:
	return tf + 0.72 + Vector2(pf.x - b.x, pf.z - b.z).length() / float(K["thr"]) + 0.12


func _run_time(n: int) -> float:
	var b := float(K["base"])
	return 0.42 + b / float(K["run"]) + (n - 1) * b / (float(K["run"]) * 1.12)


func _who_txt() -> String:
	return "eu" if bat_me else "rival"


func _resolve(tf: float, pf: Vector3) -> void:
	var me_i: int = up_i % B.size()
	var rn: Array = []
	var runs := 0
	var nb := [-1, -1, -1]
	if pl["fly"]:
		outs += 1
		pl["txt"] = "ELIMINADO"
		pl["sub"] = "Bola pega no ar"
		pl["mau"] = true
		for k in 3:
			nb[k] = bases[k]
		if bases[2] >= 0 and outs < 3 and Vector2(pf.x, pf.z).length() > float(K["base"]) * 2.35:
			runs += 1
			rn.append({"i": bases[2], "de": 3, "a": 4, "t0": tf + 0.05})
			nb[2] = -1
			pl["sub"] = "Corrida no voo de sacrifício"
		pl["t1"] = tf
		pl["end"] = tf + (1.2 if rn.is_empty() else 3.6)
		rn.append({"i": me_i, "de": 0, "a": 1, "t0": 0.35, "volta": tf + 0.2})
	else:
		var n := 0
		for k in [1, 2, 3]:
			var slack := 0.05 if k == 1 else 0.28
			if _run_time(k) + slack < _arr(tf, pf, base_p(k)):
				n = k
			else:
				break
		if n == 0:
			outs += 1
			var tgt := 1
			pl["mau"] = true
			pl["txt"] = "ELIMINADO"
			pl["sub"] = "Fora na primeira base"
			var dp: bool = bases[0] >= 0 and outs < 3 and tf < 1.9 and rng.randf() < 0.45
			if dp:
				outs += 1
				pl["txt"] = "QUEIMADA DUPLA"
				pl["sub"] = "Dois eliminados na mesma jogada"
				rn.append({"i": bases[0], "de": 1, "a": 2, "t0": 0.15, "out": true})
				bases[0] = -1
			if outs < 3:
				if bases[2] >= 0:
					runs += 1
					rn.append({"i": bases[2], "de": 3, "a": 4, "t0": 0.2})
				if bases[1] >= 0:
					nb[2] = bases[1]
					rn.append({"i": bases[1], "de": 2, "a": 3, "t0": 0.2})
				if bases[0] >= 0:
					nb[1] = bases[0]
					rn.append({"i": bases[0], "de": 1, "a": 2, "t0": 0.15})
			rn.append({"i": me_i, "de": 0, "a": 1, "t0": 0.35, "out": true})
			pl["alvo"] = base_p(tgt)
			pl["cob"] = 2
			pl["t1"] = _arr(tf, pf, base_p(tgt))
			pl["end"] = maxf(float(pl["t1"]) + 1.0, _run_time(1) + 0.4)
		else:
			pl["txt"] = ["", "SIMPLES", "DUPLA!", "TRIPLA!"][n]
			for k in [2, 1, 0]:
				if bases[k] < 0:
					continue
				var to: int = k + 1 + n
				if k + 1 + n < 4 and (n == 1 and k == 1 and rng.randf() < 0.62 or n == 2 and k == 0 and rng.randf() < 0.5):
					to += 1
				to = mini(to, 4)
				rn.append({"i": bases[k], "de": k + 1, "a": to, "t0": 0.15})
				if to >= 4:
					runs += 1
				else:
					while to > n and to <= 3 and nb[to - 1] >= 0:
						to -= 1
					rn[-1]["a"] = to
					nb[to - 1] = bases[k]
			nb[n - 1] = me_i
			rn.append({"i": me_i, "de": 0, "a": n, "t0": 0.35})
			var tb := base_p(mini(n + 1, 3))
			pl["alvo"] = tb
			pl["cob"] = [2, 2, 4, 5][mini(n + 1, 3)]
			pl["t1"] = _arr(tf, pf, tb)
			pl["end"] = maxf(float(pl["t1"]), _run_time(n)) + 1.0
			if runs > 0:
				pl["sub"] = "%d corrida%s" % [runs, "s" if runs > 1 else ""]
	pl["rn"] = rn
	pl["runs"] = runs
	pl["bases"] = nb


func _result_hr() -> void:
	if cr:
		pl["txt"] = "SEIS!"
		pl["sub"] = "%d metros, por cima da linha" % int(maxf(pl["dist"], 63.0))
		pl["runs"] = 6
		pl["bases"] = bases.duplicate()
		return
	var runs := 1
	var rn: Array = []
	for k in 3:
		if bases[k] >= 0:
			runs += 1
			rn.append({"i": bases[k], "de": k + 1, "a": 4, "t0": 0.8, "lento": true})
	rn.append({"i": up_i % B.size(), "de": 0, "a": 4, "t0": 0.9, "lento": true})
	pl["rn"] = rn
	pl["runs"] = runs
	pl["bases"] = [-1, -1, -1]
	pl["txt"] = "HOME RUN!" if runs < 4 else "GRAND SLAM!"
	pl["sub"] = "%d metros" % int(pl["dist"])


func _result_four() -> void:
	pl["txt"] = "QUATRO!"
	pl["sub"] = "Bola na linha"
	pl["runs"] = 4
	pl["bases"] = bases.duplicate()


func _resolve_cricket(tf: float, pf: Vector3) -> void:
	pl["bases"] = bases.duplicate()
	pl["runs"] = 0
	if pl["fly"]:
		pl["pego"] = true
		pl["mau"] = true
		pl["txt"] = "PEGO NO AR!"
		pl["t1"] = tf
		pl["end"] = tf + 1.2
		return
	var near := Vector3.ZERO if pf.z > -10.0 else Vector3(0, 0, -20.1)
	var arr := _arr(tf, pf, near)
	var n := 0
	while n < 3 and 0.4 + (n + 1) * 2.7 < arr - 0.10:
		n += 1
	pl["runs"] = n
	pl["txt"] = ["SEM CORRIDA", "UMA CORRIDA", "DUAS CORRIDAS", "TRÊS CORRIDAS"][n]
	pl["alvo"] = near
	pl["cob"] = 1 if near == Vector3.ZERO else 0
	pl["t1"] = arr
	pl["end"] = maxf(arr, 0.4 + n * 2.7) + 0.7
	if n > 0:
		pl["rn"] = [{"i": up_i % B.size(), "cr": 0, "n": n}, {"i": bases[0], "cr": 1, "n": n}]


func _play_out(_dt: float) -> void:
	sw += _dt
	var ps: PackedVector3Array = pl["ps"]
	var tf: float = pl["tf"]
	var t1: float = pl["t1"]
	if st_t < tf:
		var i := mini(int(st_t * 60.0), ps.size() - 2)
		bp = ps[i].lerp(ps[i + 1], clampf(st_t * 60.0 - i, 0, 1))
		if int(pl["b"]) >= 0 and not pl.has("pó") and i >= int(pl["b"]):
			pl["pó"] = true
			Fx.at(dust, bp, Vector3.UP)
			Sfx.play("quique", 0.3, 0.8)
	elif int(pl["who"]) >= 0:
		var a: Athlete = F[int(pl["who"])]["a"]
		if not pl.has("pegou"):
			pl["pegou"] = true
			Sfx.play("soco", 0.5, 1.3)
			if pl["fly"]:
				hud.pop("PEGOU!", Hud.WHITE)
		if pl.has("alvo") and st_t > tf + 0.60:
			if not pl.has("jogou"):
				pl["jogou"] = true
				pl["dep"] = a.position + Vector3(0, 1.75, 0)
				Sfx.play("vento_passa", 0.4)
			var u := clampf((st_t - tf - 0.60) / maxf(t1 - tf - 0.60, 0.1), 0, 1)
			var q := (pl["alvo"] as Vector3) + Vector3(0, 1.25, 0)
			var d := (pl["dep"] as Vector3).distance_to(q)
			bp = (pl["dep"] as Vector3).lerp(q, u) + Vector3(0, 4.0 * u * (1.0 - u) * d * 0.045, 0)
			if u >= 1.0 and not pl.has("chegou"):
				pl["chegou"] = true
				Sfx.play("soco", 0.6, 1.2)
		else:
			bp = a.palm(0) if a.is_inside_tree() and visible_anim() else a.position + Vector3(0, 1.2, 0)
	ball.position = bp
	if visible_anim():
		trail.push(bp, cam.global_position)
	hype = maxf(hype, 0.55)
	if (pl["hr"] or int(pl["four"]) >= 0 and int(pl["who"]) < 0) and st_t > 1.4 and not pl.has("festa"):
		pl["festa"] = true
		if bat_me:
			cheer(1.0)
		else:
			Sfx.aww(0.8)
	_move_runners()
	if st_t >= float(pl["end"]):
		_done_play()


func _done_play() -> void:
	var tag := _who_txt()
	if pl.get("foul", false):
		if strikes < 2:
			strikes += 1
		_flash("FALTA", "Bola fora das linhas", Hud.WHITE, 0.8)
		return
	if cr:
		left -= 1
	if pl.get("pego", false):
		_wicket(pl["txt"])
		return
	var n: int = pl.get("runs", 0)
	_runs(n)
	bases = pl["bases"]
	if cr:
		if n % 2 == 1:
			var q: int = up_i % B.size()
			up_i = bases[0]
			bases[0] = q
	else:
		up_i += 1
		_reset_count()
	note("%s: %s %s (%.0f m/s, %.0f°) %d x %d" % [tag, pl["txt"], pl["sub"], pl["v"], pl["la"], pts[0], pts[1]])
	var good: bool = not pl.get("mau", false) and n + int(not cr) > 0
	_flash(pl["txt"], pl["sub"], (Hud.GOLD if good else Hud.CORAL) if bat_me else (Hud.CORAL if good else Hud.GOLD), 1.5 if n < 4 else 2.2)
	if bat_me and good and n > 0:
		cheer(0.9)
	elif not bat_me and pl.get("mau", false):
		cheer(0.7)


# ------------------------------------------------------------------ corpos

func _move_runners() -> void:
	for r: Dictionary in pl["rn"]:
		var a := B[int(r["i"])]
		if r.has("cr"):
			_run_wickets(a, r)
			continue
		var de: int = r["de"]
		var to: int = r["a"]
		var tt := st_t - float(r["t0"])
		if r["i"] == up_i % B.size() and sw < 0.32:
			continue
		if tt <= 0.0:
			continue
		var v := float(K["run"]) * (1.06 if de > 0 else 1.0) * (0.62 if r.get("lento", false) else 1.0)
		if r.has("volta") and st_t > float(r["volta"]):
			a.run_at(0.0)
			continue
		var s := tt * v
		var L := float(K["base"])
		var k := mini(de + int(s / L), to)
		var u := fposmod(s, L) / L if k < to else 0.0
		if k >= to:
			if a.clip != "parado":
				a.position = base_p(to % 4) + (Vector3(1.6, 0, 1.6) if to >= 4 else Vector3.ZERO)
				a.run_at(0.0)
				if r.get("out", false):
					a.play("cansado" if Clips.has("cansado") else "parado", {"blend": 0.3})
			continue
		var p := base_p(k % 4).lerp(base_p((k + 1) % 4), u)
		var d := (base_p((k + 1) % 4) - base_p(k % 4)).normalized()
		var side := d.cross(Vector3.UP)
		p += side * 1.1 * sin(PI * u) * (1.0 if to - de > 1 else 0.2)
		a.position = p
		a.rotation.y = lerp_angle(a.rotation.y, atan2(d.x, d.z), 0.2)
		a.run_at(v)


func _run_wickets(a: Athlete, r: Dictionary) -> void:
	var tt := st_t - 0.4
	var mine: bool = r["cr"] == 0
	if mine and sw < 0.35 or tt <= 0.0:
		return
	var n: int = r["n"]
	var k := mini(int(tt / 2.7), n)
	var u := fposmod(tt, 2.7) / 2.7 if k < n else 0.0
	var at0 := (k % 2 == 0) == mine
	var z0 := -1.0 if at0 else -19.2
	var z1 := -19.2 if at0 else -1.0
	var x := -1.15 if mine else 1.15
	a.position = Vector3(x, 0, lerpf(z0, z1, u) if k < n else z0)
	if k < n:
		a.rotation.y = lerp_angle(a.rotation.y, 0.0 if z1 > z0 else PI, 0.25)
		a.run_at(6.7)
	else:
		a.run_at(0.0)


## Defesa: quem persegue a bola, quem cobre a base e os demais acompanhando.
func _fielders(dt: float) -> void:
	if st == "voo" and not cr:
		var a: Athlete = F[1]["a"]
		var u := clampf(float(pitch["t"]) / float(pitch["T"]), 0, 1)
		var q: Vector2 = pitch["q"]
		_crouch(a, Vector3(0, 0.62, 0.7).lerp(Vector3(q.x, q.y * 0.96, 0.72), smoothstep(0.2, 0.9, u)))
	if st != "jogo" or pl.get("foul", false):
		return
	for f: Dictionary in F:
		var i: int = f["i"]
		var a: Athlete = f["a"]
		if i == int(pl["who"]):
			_chase(f, a, dt)
			continue
		if pl.get("cob", -1) == i and pl.has("alvo"):
			var tg := (pl["alvo"] as Vector3)
			var go := _step_to(f, a, tg, 6.6, dt)
			if not go:
				_face(a, bp, dt)
				if st_t > float(pl["t1"]) - 0.35 and st_t < float(pl["t1"]) + 0.7:
					_reach(a, bp if st_t < float(pl["t1"]) else tg + Vector3(0, 1.25, 0))
				else:
					a.run_at(0.0)
			continue
		if i == 0 and cr and st_t < 0.8:
			continue
		if i == 0 and not cr and st_t < 0.9:
			continue
		if i == 1 and not cr and st_t < 0.5:
			continue
		# acompanha a jogada de longe
		var h: Vector3 = f["home"]
		var ps: PackedVector3Array = pl["ps"]
		var q := ps[mini(150, ps.size() - 1)]
		var w := h + (Vector3(q.x, 0, q.z) - h).limit_length(7.0 if i > 1 else 1.5)
		if st_t > 0.4 and not _step_to(f, a, w, 3.8, dt):
			_face(a, bp, dt)
			a.run_at(0.0)


func _face(a: Athlete, q: Vector3, dt: float) -> void:
	a.rotation.y = lerp_angle(a.rotation.y, atan2(q.x - a.position.x, q.z - a.position.z), 1.0 - exp(-dt * 8.0))


func _step_to(f: Dictionary, a: Athlete, w: Vector3, v: float, dt: float) -> bool:
	var p: Vector3 = f["p"]
	var d := Vector3(w.x - p.x, 0, w.z - p.z)
	if d.length() < 0.25:
		return false
	var s := minf(v * dt, d.length())
	p += d.normalized() * s
	f["p"] = p
	a.position = p
	a.rotation.y = lerp_angle(a.rotation.y, atan2(d.x, d.z), 1.0 - exp(-dt * 10.0))
	a.run_at(v)
	return true


func _chase(f: Dictionary, a: Athlete, dt: float) -> void:
	var tf: float = pl["tf"]
	var pf: Vector3 = pl["pf"]
	var h: Vector3 = f["home"]
	if st_t < 0.28:
		return
	if st_t < tf:
		# chega junto com a bola, com o corpo um pouco antes do ponto
		var p: Vector3 = f["p"]
		var g := Vector3(pf.x, 0, pf.z)
		var back := (g - h)
		back.y = 0
		g -= back.limit_length(0.55 if pf.y < 1.9 else 0.25)
		var d := Vector3(g.x - p.x, 0, g.z - p.z)
		var rem := maxf(tf - st_t, 0.02)
		if d.length() > 0.2:
			_step_to(f, a, g, minf(d.length() / rem, 9.0), dt)
		if tf - st_t < 0.32:
			_face(a, bp, dt)
			_reach(a, bp)
		elif d.length() <= 0.2:
			_face(a, bp, dt)
			a.run_at(0.0)
	elif st_t < tf + 0.30:
		_reach(a, a.position + a.basis.z * 0.35 + Vector3(0, 1.2, 0))
	elif pl.has("alvo") and st_t < tf + 1.1:
		var tg: Vector3 = pl["alvo"]
		_face(a, tg, dt * 1.6)
		if not f.has("arr") or a.clip != "arremesso_mao" or a.mode != 0:
			if not pl.has("anim"):
				pl["anim"] = true
				a.play("arremesso_mao", {"blend": 0.10, "loop": false, "speed": 1.6, "from": Clips.length("arremesso_mao") * 0.25})
	elif st_t > tf + 1.4 and a.is_done():
		a.run_at(0.0)


## Estica a luva (ou as duas mãos) até a bola.
func _reach(a: Athlete, q: Vector3) -> void:
	var l := a.transform.affine_inverse() * q
	l.x = clampf(l.x, -0.7, 0.9)
	l.z = clampf(l.z, 0.15, 0.85)
	l.y = clampf(l.y, 0.12, a.height() * 1.28)
	var low := 1.0 - smoothstep(0.25, 1.1, l.y)
	a.set_rig({"hip": Vector3(0, a.hip_h * lerpf(0.97, 0.56, low), -0.10 * low), "spine": Vector3(lerpf(4, 52, low), 0, 0), "head": Vector3(lerpf(-10, -30, low), 0, 0), "hl": l, "hr": l + Vector3(-0.16, 0.02 if cr else 0.12, 0),
		"fl": Vector3(0.28, 0.085, 0.16), "fr": Vector3(-0.28, 0.085, -0.12), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}, 0.12)


const SW := [
	[-0.60, {"hip": Vector3(-0.06, 0.86, 0.0), "rot": Vector3(6, -6, 0), "spine": Vector3(14, -14, 0), "head": Vector3(-6, 78, 0), "fl": Vector3(0.30, 0.085, 0.04), "fr": Vector3(-0.36, 0.085, 0.0)}, Vector3(-0.24, 1.36, 0.20), Vector3(-0.30, 0.90, -0.28)],
	[-0.28, {"hip": Vector3(-0.12, 0.85, 0.0), "rot": Vector3(6, -16, 0), "spine": Vector3(14, -26, 0), "head": Vector3(-6, 88, 0), "fl": Vector3(0.36, 0.20, 0.06), "fr": Vector3(-0.36, 0.085, 0.0)}, Vector3(-0.36, 1.40, 0.10), Vector3(-0.20, 0.84, -0.50)],
	[-0.10, {"hip": Vector3(-0.02, 0.82, 0.02), "rot": Vector3(8, 26, 0), "spine": Vector3(16, -10, 0), "head": Vector3(0, 52, 0), "fl": Vector3(0.50, 0.085, 0.08), "fr": Vector3(-0.34, 0.10, 0.02)}, Vector3(-0.20, 1.16, 0.26), Vector3(-0.82, 0.30, 0.48)],
	[0.00, {"hip": Vector3(0.08, 0.82, 0.04), "rot": Vector3(6, 62, 0), "spine": Vector3(12, 8, 0), "head": Vector3(8, 6, 0), "fl": Vector3(0.52, 0.085, 0.08), "fr": Vector3(-0.28, 0.14, 0.04)}, Vector3(0.14, 1.00, 0.36), Vector3(0.22, -0.14, 0.96)],
	[0.07, {"hip": Vector3(0.10, 0.83, 0.04), "rot": Vector3(2, 78, 0), "spine": Vector3(6, 18, 0), "head": Vector3(6, -14, 0), "fl": Vector3(0.52, 0.085, 0.08), "fr": Vector3(-0.24, 0.16, 0.06)}, Vector3(0.40, 1.12, 0.30), Vector3(0.94, 0.12, 0.30)],
	[0.20, {"hip": Vector3(0.10, 0.85, 0.04), "rot": Vector3(-4, 92, 0), "spine": Vector3(-4, 34, 0), "head": Vector3(4, -44, 0), "fl": Vector3(0.52, 0.085, 0.08), "fr": Vector3(-0.20, 0.17, 0.08)}, Vector3(0.30, 1.46, -0.04), Vector3(0.10, 0.36, -0.92)],
	[0.55, {"hip": Vector3(0.10, 0.87, 0.04), "rot": Vector3(-4, 94, 0), "spine": Vector3(-4, 36, 0), "head": Vector3(4, -46, 0), "fl": Vector3(0.52, 0.085, 0.08), "fr": Vector3(-0.20, 0.17, 0.08)}, Vector3(0.24, 1.44, -0.12), Vector3(-0.40, 0.00, -0.91)],
]
const CK := [
	[-0.60, {"hip": Vector3(-0.02, 0.84, -0.04), "rot": Vector3(14, 0, 0), "spine": Vector3(26, 0, 0), "head": Vector3(-20, 74, 0), "fl": Vector3(0.18, 0.085, 0.04), "fr": Vector3(-0.18, 0.085, 0.0)}, Vector3(0.02, 0.88, 0.30), Vector3(-0.28, -0.95, 0.10)],
	[-0.28, {"hip": Vector3(-0.04, 0.85, -0.02), "rot": Vector3(10, -8, 0), "spine": Vector3(20, -10, 0), "head": Vector3(-14, 80, 0), "fl": Vector3(0.24, 0.16, 0.06), "fr": Vector3(-0.22, 0.085, 0.0)}, Vector3(-0.22, 1.14, 0.22), Vector3(-0.82, 0.50, 0.05)],
	[-0.10, {"hip": Vector3(0.10, 0.78, 0.02), "rot": Vector3(14, 18, 0), "spine": Vector3(26, 0, 0), "head": Vector3(-10, 60, 0), "fl": Vector3(0.56, 0.085, 0.16), "fr": Vector3(-0.24, 0.10, 0.0)}, Vector3(0.02, 0.98, 0.34), Vector3(-0.80, -0.58, 0.12)],
	[0.00, {"hip": Vector3(0.20, 0.74, 0.06), "rot": Vector3(16, 30, 0), "spine": Vector3(28, 4, 0), "head": Vector3(-4, 44, 0), "fl": Vector3(0.62, 0.085, 0.18), "fr": Vector3(-0.22, 0.12, 0.02)}, Vector3(0.34, 0.92, 0.42), Vector3(-0.10, -0.98, 0.12)],
	[0.07, {"hip": Vector3(0.22, 0.75, 0.06), "rot": Vector3(12, 38, 0), "spine": Vector3(20, 8, 0), "head": Vector3(-4, 36, 0), "fl": Vector3(0.62, 0.085, 0.18), "fr": Vector3(-0.22, 0.13, 0.02)}, Vector3(0.58, 1.08, 0.40), Vector3(0.86, -0.48, 0.14)],
	[0.20, {"hip": Vector3(0.22, 0.79, 0.06), "rot": Vector3(4, 46, 0), "spine": Vector3(6, 14, 0), "head": Vector3(-2, 26, 0), "fl": Vector3(0.62, 0.085, 0.18), "fr": Vector3(-0.20, 0.14, 0.02)}, Vector3(0.50, 1.50, 0.24), Vector3(0.48, 0.86, 0.02)],
	[0.55, {"hip": Vector3(0.22, 0.81, 0.06), "rot": Vector3(0, 48, 0), "spine": Vector3(2, 16, 0), "head": Vector3(0, 22, 0), "fl": Vector3(0.62, 0.085, 0.18), "fr": Vector3(-0.20, 0.14, 0.02)}, Vector3(0.36, 1.62, 0.10), Vector3(-0.30, 0.86, -0.40)],
]


func _pose_bat(_dt: float) -> void:
	var a := batter()
	if not a.visible:
		bat.visible = false
		return
	# largou o taco para correr
	if st == "jogo" and sw > 0.42 and not cr and not pl.get("foul", false) or st == "pos" and a.position.distance_to(Vector3(-0.92, 0, 0.05)) > 1.6 and not cr:
		bat.position = bat.position.lerp(Vector3(-1.9, 0.05, -0.3), 0.12)
		bat.basis = bat.basis.slerp(Basis(Vector3.RIGHT, 1.45), 0.12).orthonormalized()
		return
	bat.visible = true
	if cr and st == "jogo" and sw > 0.42 and (pl["rn"] as Array).size() > 0:
		var h := a.palm(1) if visible_anim() else a.position + Vector3(0, 0.9, 0)
		bat.transform = Transform3D(Basis(Vector3.RIGHT, 2.0), h)
		return
	var T: Array = CK if cr else SW
	var i := 0
	while i < T.size() - 2 and sw > float(T[i + 1][0]):
		i += 1
	var A: Array = T[i]
	var C: Array = T[i + 1]
	var u := clampf((sw - float(A[0])) / (float(C[0]) - float(A[0])), 0, 1)
	var rig := Moves.mix(A[1], C[1], u)
	var g := (A[2] as Vector3).lerp(C[2], u)
	var d := (A[3] as Vector3).normalized().slerp((C[3] as Vector3).normalized(), u).normalized()
	# leva o taco até a altura da bola
	if swung and not cr:
		var w := exp(-pow((sw + 0.02) / 0.09, 2.0))
		var ty: float = cur.y if bat_me else (pitch["q"].y if ai.get("hit", false) else 0.8)
		g.y += (clampf(ty, 0.35, 1.3) - 0.92) * w * 0.75
		d.y += (clampf(ty, 0.35, 1.3) - 0.92) * w * 0.25
		d = d.normalized()
	elif not swung:
		var s := sin(t * 3.1) * 0.03
		d = (d + Vector3(s, 0, s * 1.4)).normalized()
	var hk := a.hip_h / 0.95
	rig["hip"] = Vector3(rig["hip"].x, float(rig["hip"].y) * hk, rig["hip"].z)
	g.y *= lerpf(1.0, hk, 0.8)
	var hl := g
	var hr := g + d * 0.105
	rig["hl"] = hl
	rig["hr"] = hr
	rig["hlp"] = Vector3(0.6, -0.8, 0.1)
	rig["hrp"] = Vector3(-0.8, -0.6, -0.1)
	rig["flf"] = Vector3(0.35, 0, 1)
	rig["frf"] = Vector3(-0.1 if sw < -0.15 else 0.5, -0.5 if sw > -0.05 and not cr else 0.0, 1)
	a.set_rig(rig, 0.06)
	var x := Vector3(1, 0, 0) - d * d.x
	x = x.normalized() if x.length() > 0.08 else Vector3(0, 1, 0)
	bat.transform = a.transform * Transform3D(Basis(x, d, x.cross(d)), g - d * 0.02)


# ------------------------------------------------------------------ câmera, tela e robô

func _cam_pos() -> Vector3:
	if st == "jogo" or st == "pos" and pl.has("ps") and st_t < 3.0 and not pl.get("foul", false) and pl.has("vista"):
		pl["vista"] = true
		var q := bp
		var h := clampf(st_t * 9.0, 0.0, 9.0) if st == "jogo" else 9.0
		return Vector3(clampf(q.x * 0.25, -14, 14), 3.0 + h * (1.0 if not cr else 1.2), 7.5 + minf(h, 6.0) + minf(0.0, (q.z + 34.0) * 0.42))
	if bat_me or st == "fim":
		return Vector3(0.42, 1.72, 4.9) if not cr else Vector3(0.75, 1.95, 4.4)
	return Vector3(1.15, 2.35, -float(K["mound"]) - 6.6)


func _cam_at() -> Vector3:
	if st == "jogo" or st == "pos" and pl.has("vista") and st_t < 3.0 and not pl.get("foul", false):
		return bp if bp.y < 14.0 else Vector3(bp.x, 14.0 + (bp.y - 14.0) * 0.6, bp.z)
	if bat_me or st == "fim":
		return Vector3(-0.04, 1.08, -6.0)
	return Vector3(-0.10, 0.95 if not cr else 0.6, 0.0)


func _cam_z() -> float:
	if st == "jogo" or st == "pos" and pl.has("vista") and not pl.get("foul", false):
		return clampf(46.0 - Vector2(bp.x, bp.z).length() * 0.24, 24.0, 46.0)
	return 40.0 if bat_me else (17.0 if not cr else 20.0)


func _intro_cam(u: float) -> void:
	var m := float(K["mound"])
	cam.to(Vector3(lerpf(26, 7, u), lerpf(13, 2.4, u), lerpf(16, 7, u)), Vector3(0, 1.0, lerpf(-m * 1.4, -m * 0.6, u)), 48, 3.0)


func _spt(p: Vector3) -> Vector2:
	return cam.unproject_position(p) * hud.W / float(hud.get_viewport().get_visible_rect().size.x)


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	var mid := "%s %dª" % ["▼" if bat_me else "▲", inning] if not cr else "%d bolas" % left
	h.score(P(), foe_p(), str(pts[0]), str(pts[1]), ("ATAQUE" if bat_me else "DEFESA"), NAMES[stage] + ("" if inning < 2 else "  ·  entrada %d" % inning))
	if mid == "" or st == "fim":
		return
	_count(h)
	if st in ["mira", "barra"] and draw_anim:
		if cr:
			var c := _spt(Vector3(cur.x, 0.03, cur.y))
			h.draw_arc(c, 20.0, 0, TAU, 32, Hud.GOLD, 4.0, true)
			h.draw_circle(c, 4.0, Hud.GOLD)
		else:
			_zone(h)
			var c := _spt(Vector3(cur.x, cur.y, 0))
			h.draw_arc(c, 19.0, 0, TAU, 32, Hud.GOLD, 4.0, true)
			h.draw_circle(c, 4.0, Hud.GOLD)
	if st == "mira":
		var s := "{dir} mira"
		for k: String in K["tipos"]:
			s += "  ·  {%s} %s" % [k, str(K["tipos"][k][0]).to_lower()]
		h.hint(s, h.H - 50, 24)
	elif st == "barra":
		h.bar(Rect2(h.W * 0.5 - 220, h.H - 130, 440, 24), clampf(meter, 0, 1), Hud.WHITE, Vector2(0.70, 0.90), Vector2(0.765, 0.835), str(K["tipos"][pick][0]))
		h.hint("{%s} na marca" % ("a" if pick == "" else pick), h.H - 50, 26)
	elif bat_me and st in ["arma", "voo", "prep"] and draw_anim:
		if not cr:
			_zone(h)
			if st == "voo":
				var u := float(pitch["t"]) / float(pitch["T"])
				var see := byd(0.12, 0.34, 0.52)
				if u > see and u < 1.02:
					var q: Vector2 = pitch["q"]
					var c := _spt(Vector3(q.x, q.y, 0))
					h.draw_arc(c, 12.0 + 44.0 * (1.0 - u), 0, TAU, 32, Color(Hud.CORAL, clampf((u - see) * 6.0, 0, 1)), 4.0, true)
				var m := _spt(Vector3(cur.x, cur.y, 0))
				h.draw_arc(m, 26.0, 0, TAU, 36, Hud.GOLD, 4.0, true)
				h.draw_circle(m, 3.0, Hud.GOLD)
			h.hint("{dir} mira o taco  ·  {a} rebate  ·  {b} com força", h.H - 50, 24)
		else:
			if st == "voo":
				var u := float(pitch["t"]) / float(pitch["T"])
				h.ring(u * 0.80, u > 0.68 and u < 0.86, "a", "")
			h.hint("{left}{right} escolhe o lado  ·  {a} rasteira  ·  {b} por cima", h.H - 50, 24)


func _zone(h: Hud) -> void:
	var a := _spt(Vector3(-0.23, 1.09, 0))
	var b := _spt(Vector3(0.23, 0.49, 0))
	var r := Rect2(a, b - a).abs()
	h.draw_rect(r, Color(1, 1, 1, 0.10), true)
	h.draw_rect(r, Color(1, 1, 1, 0.75), false, 2.0, true)
	for i in [1, 2]:
		h.draw_line(Vector2(r.position.x + r.size.x * i / 3.0, r.position.y), Vector2(r.position.x + r.size.x * i / 3.0, r.end.y), Color(1, 1, 1, 0.25), 1.0, true)
		h.draw_line(Vector2(r.position.x, r.position.y + r.size.y * i / 3.0), Vector2(r.end.x, r.position.y + r.size.y * i / 3.0), Color(1, 1, 1, 0.25), 1.0, true)


## Contagem, eliminados e bases ocupadas.
func _count(h: Hud) -> void:
	var R := Rect2(h.W - 268, 48, 220, 132 if not cr else 96)
	h.rect(R, Color(Hud.NAVY, 0.88), 12)
	var x := R.position.x + 18
	var y := R.position.y + 26
	if cr:
		h.text(Vector2(x, y), "Bolas que faltam", 20, Hud.WHITE, "texto_forte", -1)
		for i in 6:
			h.draw_circle(Vector2(x + 12 + i * 32, y + 28), 10, Hud.TEAL if i < left else Color(1, 1, 1, 0.18), true, -1, true)
		var d: int = pts[1] - pts[0] + 1
		h.text(Vector2(x, y + 56), ("Faltam %d corridas" % maxi(d, 0)) if bat_me else "Eliminados: %d de 2" % outs, 20, Hud.GOLD, "texto_forte", -1)
		return
	for q: Array in [["B", balls, 3, Hud.TEAL], ["S", strikes, 2, Hud.GOLD], ["E", outs, 2, Hud.CORAL]]:
		h.text(Vector2(x, y), q[0], 24, Hud.WHITE, "texto_forte", -1)
		for i in int(q[2]):
			h.draw_circle(Vector2(x + 38 + i * 26, y), 9, q[3] if i < int(q[1]) else Color(1, 1, 1, 0.18), true, -1, true)
		y += 40
	var c := Vector2(R.end.x - 52, R.position.y + 70)
	for k in 3:
		var o: Vector2 = c + [Vector2(26, 0), Vector2(0, -26), Vector2(-26, 0)][k]
		h.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -15), o + Vector2(15, 0), o + Vector2(0, 15), o + Vector2(-15, 0)]), Hud.GOLD if bases[k] >= 0 else Color(1, 1, 1, 0.2))


var _be := 0.0
var _bm := 0.8
func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	match st:
		"mira":
			if st_t < 0.05:
				_be = rng.randf_range(-0.2, 0.2)
				_bm = 0.80 + rng.randfn(0.0, 0.05)
			var g := Vector2(_be, 0.55 if _be > 0 else 1.0) if not cr else Vector2(_be * 0.5, -1.6 if _be > 0 else -5.0)
			var d := g - cur
			Ctl.bot_dir = Vector2(-signf(d.x) if absf(d.x) > 0.04 else 0.0, signf(d.y) if absf(d.y) > (0.04 if not cr else 0.4) else 0.0)
			if st_t > 0.9:
				var ks: Array = (K["tipos"] as Dictionary).keys()
				Ctl.bot_btn[ks[rng.randi() % ks.size()]] = true
		"barra":
			Ctl.bot_btn["a"] = meter > _bm
		"arma":
			_be = rng.randfn(0.0, 0.034)
			_bm = rng.randf()
		"voo":
			if not bat_me:
				return
			var u: float = pitch["t"]
			var T: float = pitch["T"]
			if not cr:
				var q: Vector2 = pitch["q"]
				if u / T > 0.36:
					Ctl.bot_dir = Vector2(q.x / 0.36, (q.y - 0.8) / 0.36).limit_length(1.0)
				if not _in_zone(q) and _bm > 0.25:
					return
			else:
				Ctl.bot_dir = Vector2(clampf(float(pitch["x"]) * 2.5, -1, 1), 0)
			if u + 0.15 >= T + _be:
				Ctl.bot_btn["b" if fposmod(_bm * 7.0, 1.0) < 0.4 else "a"] = true
