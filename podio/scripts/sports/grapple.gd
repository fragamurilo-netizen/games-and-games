extends Duel
## Judô e luta livre: ler a inclinação do adversário e entrar com o golpe na direção certa;
## defender no tempo quando ele entra. Os dois corpos são animados no mesmo referencial.

const FEET_A := {"fl": Vector3(0.20, 0.085, -0.28), "fr": Vector3(-0.18, 0.085, -0.50), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}
# referencial: quem ataca em z = -0.38 olhando para +Z; quem defende em z = +0.38 olhando para -Z
const T0 := {"hip": Vector3(0, 0.87, -0.40), "rot": Vector3(0, 0, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.24, 1.18, 0.12), "hr": Vector3(-0.10, 1.30, 0.20), "fl": Vector3(0.20, 0.085, -0.28), "fr": Vector3(-0.18, 0.085, -0.50), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}
const U0 := {"hip": Vector3(0, 0.87, 0.40), "rot": Vector3(0, 180, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(-0.24, 1.18, -0.12), "hr": Vector3(0.10, 1.30, -0.20), "fl": Vector3(-0.20, 0.085, 0.28), "fr": Vector3(0.18, 0.085, 0.50), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.3, 0, -1)}
# luta: posição mais baixa, mãos na nuca e no braço
const T0L := {"hip": Vector3(0, 0.74, -0.46), "rot": Vector3(0, 0, 0), "spine": Vector3(38, 0, 0), "head": Vector3(-22, 0, 0), "hl": Vector3(0.22, 1.02, 0.16), "hr": Vector3(-0.08, 1.24, 0.26), "fl": Vector3(0.24, 0.085, -0.24), "fr": Vector3(-0.22, 0.085, -0.60), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}
const U0L := {"hip": Vector3(0, 0.74, 0.46), "rot": Vector3(0, 180, 0), "spine": Vector3(38, 0, 0), "head": Vector3(-22, 0, 0), "hl": Vector3(-0.22, 1.02, -0.16), "hr": Vector3(0.08, 1.24, -0.26), "fl": Vector3(-0.24, 0.085, 0.24), "fr": Vector3(0.22, 0.085, 0.60), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.3, 0, -1)}
const DEITA := {"rot": Vector3(-90, 180, 0), "spine": Vector3(14, 0, 0), "head": Vector3(14, 0, 0), "al": Vector3(20, 60, 0), "ar": Vector3(20, 60, 0), "el": 10.0, "er": 10.0, "tl": Vector3(28, 8, 0), "kl": 50.0, "tr": Vector3(18, 8, 0), "kr": 30.0}

var judo := true
var TH := {}
var st := "espera"
var st_t := 0.0
var clock := 60.0
var ctr := Vector3.ZERO
var yaw := 90.0
var lean_d := Vector2.ZERO         # para onde o adversário pende
var lean_t := 0.0
var lean_len := 1.0
var gap_t := 0.8
var atk := 0                       # quem ataca
var mv: Array = []                 # golpe em curso
var mv_t := 0.0
var ql := 0.0
var ring := -1.0
var ai_t := 3.0
var sta := [100.0, 100.0]
var golden := false
var waza := [0, 0]
var fly := Vector2.ZERO
var fx: GPUParticles3D
var pend := ""


func _mk(d: Dictionary, o: Dictionary) -> Dictionary:
	var r := d.duplicate()
	r.merge(o, true)
	return r


func _build_moves() -> void:
	var seoi := [
		[0.0, T0, U0],
		[0.32, {"hip": Vector3(0, 0.66, 0.08), "rot": Vector3(0, 180, 0), "spine": Vector3(24, 0, 0), "head": Vector3(0, 0, 0), "hl": Vector3(-0.16, 1.18, -0.22), "hr": Vector3(0.10, 1.20, -0.20), "fl": Vector3(-0.18, 0.085, 0.0), "fr": Vector3(0.18, 0.085, 0.0), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.2, 0, -1)},
			{"hip": Vector3(0, 0.95, 0.36), "rot": Vector3(18, 180, 0), "spine": Vector3(16, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(80, 10, 0), "ar": Vector3(85, 5, 0), "el": 10.0, "er": 10.0, "tl": Vector3(6, 6, 0), "kl": 14.0, "tr": Vector3(6, 6, 0), "kr": 14.0}],
		[0.62, {"hip": Vector3(0, 0.84, 0.12), "rot": Vector3(0, 180, 0), "spine": Vector3(74, 0, 0), "head": Vector3(10, 0, 0), "hl": Vector3(-0.14, 0.86, -0.56), "hr": Vector3(0.12, 0.84, -0.54), "fl": Vector3(-0.20, 0.085, 0.0), "fr": Vector3(0.20, 0.085, 0.0), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.2, 0, -1)},
			{"hip": Vector3(0, 1.36, 0.02), "rot": Vector3(112, 180, 0), "spine": Vector3(10, 0, 0), "head": Vector3(10, 0, 0), "al": Vector3(120, 10, 0), "ar": Vector3(120, 10, 0), "el": 10.0, "er": 10.0, "tl": Vector3(-6, 12, 0), "kl": 30.0, "tr": Vector3(10, 8, 0), "kr": 16.0}],
		[0.88, {"hip": Vector3(0, 0.80, 0.06), "rot": Vector3(0, 180, 0), "spine": Vector3(82, 0, 0), "head": Vector3(10, 0, 0), "hl": Vector3(-0.12, 0.48, -0.66), "hr": Vector3(0.14, 0.50, -0.62), "fl": Vector3(-0.22, 0.085, 0.0), "fr": Vector3(0.22, 0.085, 0.0), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.2, 0, -1)},
			{"hip": Vector3(0, 0.72, -0.88), "rot": Vector3(218, 180, 0), "spine": Vector3(16, 0, 0), "head": Vector3(24, 0, 0), "al": Vector3(90, 20, 0), "ar": Vector3(90, 20, 0), "el": 10.0, "er": 10.0, "tl": Vector3(26, 10, 0), "kl": 20.0, "tr": Vector3(12, 8, 0), "kr": 20.0}],
		[1.06, {"hip": Vector3(0, 0.78, 0.02), "rot": Vector3(0, 180, 0), "spine": Vector3(78, 0, 0), "head": Vector3(0, 0, 0), "hl": Vector3(-0.14, 0.40, -0.62), "hr": Vector3(0.14, 0.42, -0.58), "fl": Vector3(-0.22, 0.085, 0.0), "fr": Vector3(0.22, 0.085, 0.0), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.2, 0, -1)},
			{"hip": Vector3(0, 0.14, -1.12), "rot": Vector3(270, 180, 0), "spine": Vector3(14, 0, 0), "head": Vector3(18, 0, 0), "al": Vector3(20, 70, 0), "ar": Vector3(40, 50, 0), "el": 8.0, "er": 10.0, "tl": Vector3(34, 10, 0), "kl": 46.0, "tr": Vector3(18, 8, 0), "kr": 26.0}],
	]
	var uchi: Array = []
	for k: Array in seoi:
		uchi.append([k[0], (k[1] as Dictionary).duplicate(), (k[2] as Dictionary).duplicate()])
	# uchi-mata: perna de trás varre para cima
	for i: int in [2, 3]:
		var d: Dictionary = uchi[i][1]
		d.erase("fr")
		d.erase("frf")
		d["tr"] = Vector3(-62 if i == 2 else -40, 14, 0)
		d["kr"] = 12.0
		uchi[i][2]["rot"] = Vector3(uchi[i][2]["rot"].x, 180, 34 if i == 2 else 16)
	var osoto := [
		[0.0, T0, U0],
		[0.30, {"hip": Vector3(-0.26, 0.90, -0.02), "rot": Vector3(0, 0, 0), "spine": Vector3(4, 0, 0), "head": Vector3(0, 0, 0), "hl": Vector3(0.20, 1.18, 0.30), "hr": Vector3(-0.02, 1.36, 0.36), "fl": Vector3(-0.10, 0.085, 0.10), "flf": Vector3(0, 0, 1), "tr": Vector3(62, 4, 0), "kr": 20.0},
			{"hip": Vector3(0.02, 0.90, 0.46), "rot": Vector3(-12, 180, 0), "spine": Vector3(-8, 0, 0), "head": Vector3(6, 0, 0), "al": Vector3(60, 14, 0), "ar": Vector3(60, 14, 0), "el": 30.0, "er": 30.0, "tl": Vector3(10, 5, 0), "kl": 14.0, "tr": Vector3(-4, 5, 0), "kr": 12.0}],
		[0.58, {"hip": Vector3(-0.22, 0.92, 0.10), "rot": Vector3(18, 0, 0), "spine": Vector3(38, 0, 0), "head": Vector3(0, 0, 0), "hl": Vector3(0.18, 0.90, 0.66), "hr": Vector3(0.0, 0.98, 0.74), "fl": Vector3(-0.10, 0.085, 0.10), "flf": Vector3(0, 0, 1), "tr": Vector3(-58, 4, 0), "kr": 16.0},
			{"hip": Vector3(0.02, 0.74, 0.72), "rot": Vector3(-58, 180, 0), "spine": Vector3(8, 0, 0), "head": Vector3(20, 0, 0), "al": Vector3(70, 24, 0), "ar": Vector3(70, 24, 0), "el": 20.0, "er": 20.0, "tl": Vector3(40, 10, 0), "kl": 30.0, "tr": Vector3(64, 8, 0), "kr": 20.0}],
		[0.84, {"hip": Vector3(-0.20, 0.82, 0.22), "rot": Vector3(16, 0, 0), "spine": Vector3(56, 0, 0), "head": Vector3(0, 0, 0), "hl": Vector3(0.18, 0.48, 0.92), "hr": Vector3(0.0, 0.52, 1.0), "fl": Vector3(-0.10, 0.085, 0.10), "flf": Vector3(0, 0, 1), "tr": Vector3(-24, 6, 0), "kr": 30.0},
			{"hip": Vector3(0.02, 0.14, 0.96), "rot": Vector3(-90, 180, 0), "spine": Vector3(14, 0, 0), "head": Vector3(18, 0, 0), "al": Vector3(20, 66, 0), "ar": Vector3(40, 50, 0), "el": 8.0, "er": 10.0, "tl": Vector3(46, 10, 0), "kl": 40.0, "tr": Vector3(62, 8, 0), "kr": 36.0}],
		[1.06, {"hip": Vector3(-0.20, 0.80, 0.20), "rot": Vector3(6, 0, 0), "spine": Vector3(58, 0, 0), "head": Vector3(0, 0, 0), "hl": Vector3(0.18, 0.44, 0.90), "hr": Vector3(0.0, 0.46, 0.96), "fl": Vector3(-0.10, 0.085, 0.16), "fr": Vector3(-0.36, 0.085, -0.10), "flf": Vector3(0, 0, 1), "frf": Vector3(-0.3, 0, 1)},
			{"hip": Vector3(0.02, 0.13, 0.98), "rot": Vector3(-90, 180, 0), "spine": Vector3(12, 0, 0), "head": Vector3(14, 0, 0), "al": Vector3(14, 70, 0), "ar": Vector3(30, 56, 0), "el": 8.0, "er": 10.0, "tl": Vector3(30, 12, 0), "kl": 46.0, "tr": Vector3(20, 8, 0), "kr": 26.0}],
	]
	var dupla := [
		[0.0, T0L, U0L],
		[0.24, {"hip": Vector3(0, 0.46, -0.10), "rot": Vector3(0, 0, 0), "spine": Vector3(34, 0, 0), "head": Vector3(-26, 0, 0), "hl": Vector3(0.20, 0.66, 0.42), "hr": Vector3(-0.20, 0.66, 0.42), "fl": Vector3(0.14, 0.085, 0.10), "fr": Vector3(-0.18, 0.12, -0.72), "flf": Vector3(0, 0, 1), "frf": Vector3(0, -0.6, 1)},
			{"hip": Vector3(0, 0.80, 0.42), "rot": Vector3(6, 180, 0), "spine": Vector3(36, 0, 0), "head": Vector3(-6, 0, 0), "al": Vector3(70, 20, 0), "ar": Vector3(70, 20, 0), "el": 40.0, "er": 40.0, "tl": Vector3(8, 8, 0), "kl": 20.0, "tr": Vector3(6, 8, 0), "kr": 20.0}],
		[0.55, {"hip": Vector3(0, 0.80, 0.14), "rot": Vector3(0, 0, 0), "spine": Vector3(12, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.20, 0.98, 0.48), "hr": Vector3(-0.20, 0.98, 0.48), "fl": Vector3(0.16, 0.085, 0.28), "fr": Vector3(-0.16, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)},
			{"hip": Vector3(0, 1.26, 0.42), "rot": Vector3(16, 180, 0), "spine": Vector3(44, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(50, 30, 0), "ar": Vector3(50, 30, 0), "el": 20.0, "er": 20.0, "tl": Vector3(46, 16, 0), "kl": 60.0, "tr": Vector3(46, 16, 0), "kr": 60.0}],
		[0.86, {"hip": Vector3(0, 0.44, 0.44), "rot": Vector3(10, 0, 0), "spine": Vector3(44, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.20, 0.34, 0.90), "hr": Vector3(-0.20, 0.34, 0.90), "fl": Vector3(0.20, 0.085, 0.36), "fr": Vector3(-0.20, 0.12, -0.20), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, -0.6, 1)},
			{"hip": Vector3(0, 0.30, 1.0), "rot": Vector3(-66, 180, 0), "spine": Vector3(20, 0, 0), "head": Vector3(22, 0, 0), "al": Vector3(30, 60, 0), "ar": Vector3(30, 60, 0), "el": 10.0, "er": 10.0, "tl": Vector3(58, 22, 0), "kl": 60.0, "tr": Vector3(58, 22, 0), "kr": 60.0}],
		[1.06, {"hip": Vector3(0, 0.40, 0.62), "rot": Vector3(30, 0, 0), "spine": Vector3(40, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.26, 0.24, 1.10), "hr": Vector3(-0.26, 0.24, 1.10), "fl": Vector3(0.24, 0.085, 0.10), "fr": Vector3(-0.24, 0.10, -0.26), "flf": Vector3(0.1, -0.5, 1), "frf": Vector3(-0.1, -0.6, 1)},
			{"hip": Vector3(0, 0.14, 1.12), "rot": Vector3(-90, 180, 0), "spine": Vector3(14, 0, 0), "head": Vector3(20, 0, 0), "al": Vector3(30, 60, 0), "ar": Vector3(30, 60, 0), "el": 20.0, "er": 20.0, "tl": Vector3(50, 26, 0), "kl": 70.0, "tr": Vector3(50, 26, 0), "kr": 70.0}],
	]
	var suplex := [
		[0.0, T0L, U0L],
		[0.28, {"hip": Vector3(0, 0.76, 0.0), "rot": Vector3(-4, 0, 0), "spine": Vector3(10, 0, 0), "head": Vector3(0, 30, 0), "hl": Vector3(0.16, 1.0, 0.50), "hr": Vector3(-0.16, 1.0, 0.50), "fl": Vector3(0.18, 0.085, 0.16), "fr": Vector3(-0.18, 0.085, 0.10), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)},
			{"hip": Vector3(0, 0.92, 0.32), "rot": Vector3(4, 180, 0), "spine": Vector3(12, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(60, 34, 0), "ar": Vector3(60, 34, 0), "el": 50.0, "er": 50.0, "tl": Vector3(6, 8, 0), "kl": 12.0, "tr": Vector3(6, 8, 0), "kr": 12.0}],
		[0.58, {"hip": Vector3(0, 0.80, 0.14), "rot": Vector3(-46, 0, 0), "spine": Vector3(-28, 0, 0), "head": Vector3(-16, 0, 0), "al": Vector3(96, -2, 0), "ar": Vector3(96, -2, 0), "el": 34.0, "er": 34.0, "fl": Vector3(0.20, 0.10, 0.22), "fr": Vector3(-0.20, 0.10, 0.18), "flf": Vector3(0.1, -0.2, 1), "frf": Vector3(-0.1, -0.2, 1)},
			{"hip": Vector3(0, 1.36, 0.06), "rot": Vector3(62, 180, 0), "spine": Vector3(8, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(60, 40, 0), "ar": Vector3(60, 40, 0), "el": 40.0, "er": 40.0, "tl": Vector3(6, 14, 0), "kl": 34.0, "tr": Vector3(-4, 14, 0), "kr": 40.0}],
		[0.86, {"hip": Vector3(0, 0.52, 0.02), "rot": Vector3(-84, 0, 0), "spine": Vector3(-30, 0, 0), "head": Vector3(-20, 0, 0), "al": Vector3(110, 0, 0), "ar": Vector3(110, 0, 0), "el": 30.0, "er": 30.0, "fl": Vector3(0.22, 0.12, 0.30), "fr": Vector3(-0.22, 0.12, 0.28), "flf": Vector3(0.1, -0.5, 1), "frf": Vector3(-0.1, -0.5, 1)},
			{"hip": Vector3(0, 0.92, -0.78), "rot": Vector3(168, 180, 0), "spine": Vector3(20, 0, 0), "head": Vector3(30, 0, 0), "al": Vector3(80, 40, 0), "ar": Vector3(80, 40, 0), "el": 30.0, "er": 30.0, "tl": Vector3(10, 18, 0), "kl": 20.0, "tr": Vector3(30, 14, 0), "kr": 30.0}],
		[1.10, {"hip": Vector3(0, 0.20, 0.0), "rot": Vector3(-96, 0, 0), "spine": Vector3(-4, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(120, 10, 0), "ar": Vector3(120, 10, 0), "el": 20.0, "er": 20.0, "tl": Vector3(40, 12, 0), "kl": 70.0, "tr": Vector3(40, 12, 0), "kr": 70.0},
			{"hip": Vector3(0, 0.16, -1.36), "rot": Vector3(270, 180, 0), "spine": Vector3(14, 0, 0), "head": Vector3(20, 0, 0), "al": Vector3(30, 66, 0), "ar": Vector3(30, 66, 0), "el": 10.0, "er": 10.0, "tl": Vector3(40, 12, 0), "kl": 50.0, "tr": Vector3(20, 12, 0), "kr": 40.0}],
	]
	if judo:
		TH = {"up": ["O-soto-gari", osoto, 1], "down": ["Seoi-nage", seoi, 1], "left": ["Uchi-mata", uchi, 1], "right": ["Tai-otoshi", seoi, 1]}
	else:
		TH = {"up": ["Queda de duas pernas", dupla, 2], "down": ["Suplex", suplex, 4], "left": ["Queda de duas pernas", dupla, 2], "right": ["Suplex", suplex, 4]}


func _setup() -> void:
	judo = str(ev["p"]["tipo"]) == "judo"
	hype_base = 0.28
	intro_len = 5.0
	_split()
	_build_moves()
	Stage.sky(self, "interno", 60)
	Stage.arena(self, 14, 11, 16, {"seat": Color("#e8483c") if judo else Color("#2457c8"), "seat2": Color("#2a2f55") if judo else Color("#ffb52e")})
	Stage.ground(self, "tatame", Vector2(30, 24), Vector3.ZERO, {"col": Color("#c8402e") if judo else Color("#23408e"), "col2": Color("#c8402e") if judo else Color("#23408e")})
	if judo:
		Stage.ground(self, "tatame", Vector2(10, 10), Vector3(0, 0.006, 0), {"col": Color("#f0c84a"), "col2": Color("#f0c84a")})
	else:
		Stage.lines(self, [["d", 0, 0, 4.5]], 0.05, Color("#f0b83a"), 0.006)
		Stage.lines(self, [["c", 0, 0, 3.9, 0, 360]], 0.9, Color("#d8402e"), 0.010)
		Stage.lines(self, [["c", 0, 0, 0.5, 0, 360]], 0.08, Color("#d8402e"), 0.012)
	fx = Fx.burst(self, "poeira", 18)
	_stance(0.0)


func _hs(a: Athlete, r: Dictionary) -> Dictionary:
	var k := a.hip_h / 0.95
	for n: String in ["hip", "hl", "hr", "fl", "fr"]:
		if r.has(n):
			r[n] = (r[n] as Vector3) * Vector3(1, k, 1)
	return r


func _frame(i: int, a: Athlete) -> void:
	a.position = ctr
	a.rotation_degrees.y = yaw + (180.0 if i == 1 else 0.0)


## Pegada: os dois se empurram e giram; o corpo de quem pende inclina.
func _stance(bl := 0.12) -> void:
	var A0 := T0 if judo else T0L
	var B0 := U0 if judo else U0L
	for i in 2:
		var a := home[0] if i == 0 else away[0]
		a.position = ctr
		a.rotation_degrees.y = yaw
		var r := (A0 if i == 0 else B0).duplicate()
		var s := t * 2.3 + i * 1.4
		var L := Vector3.ZERO
		if i == 1:
			var w := sin(clampf(lean_t / lean_len, 0, 1) * PI) if lean_d != Vector2.ZERO else 0.0
			L = Vector3(lean_d.x, 0, lean_d.y) * w
		r["hip"] = (r["hip"] as Vector3) + Vector3(sin(s) * 0.03 - L.x * 0.10, sin(s * 2.0) * 0.012, cos(s) * 0.03 + L.z * 0.12)
		r["spine"] = (r["spine"] as Vector3) + Vector3(-L.z * 26.0 * 1.0, sin(s * 0.7) * 8.0, L.x * 24.0)
		for f: String in ["fl", "fr"]:
			var ph := s + (0.0 if f == "fl" else PI)
			r[f] = (r[f] as Vector3) + Vector3(sin(ph * 0.5) * 0.05, maxf(0.0, sin(ph)) * 0.05, cos(ph * 0.5) * 0.05)
		a.set_rig(_hs(a, r), bl)
		a.grip = [0.9, 0.9]


func _intro_cam(u: float) -> void:
	_stance()
	cam.to(Vector3(-2.6 + u, 1.6, 4.0), Vector3(0, 0.95, 0), 40, 3.0)


func _match() -> void:
	clock = 60.0
	golden = false
	waza = [0, 0]
	sta = [100.0, 100.0]
	ctr = Vector3.ZERO
	yaw = 90.0
	_hajime()


func _hajime() -> void:
	st = "pega"
	st_t = 0.0
	lean_d = Vector2.ZERO
	gap_t = 1.0
	ai_t = rng.randf_range(2.6, 5.0)
	ring = -1.0
	hud.pop("HAJIME!" if judo else "LUTA!", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.33), 1.4)
	Sfx.play("apito", 0.3)


func _tick(dt: float) -> void:
	st_t += dt
	match st:
		"pega":
			if not golden:
				clock -= dt
			else:
				clock += dt
			for i in 2:
				sta[i] = minf(100.0, sta[i] + dt * 7.0)
			yaw += sin(t * 0.6) * 16.0 * dt
			ctr += Vector3(sin(t * 0.43), 0, cos(t * 0.37)) * 0.18 * dt
			ctr = ctr.limit_length(2.4)
			_lean(dt)
			_stance()
			_try(dt)
			if st == "pega" and clock <= 0.0 and not golden:
				if pts[0] != pts[1]:
					_finish_m(pts[0] > pts[1], "%d a %d" % [pts[0], pts[1]])
				elif judo:
					golden = true
					clock = 0.0
					hud.say("GOLDEN SCORE", "Quem pontuar vence", Hud.GOLD, 1.8)
				else:
					_finish_m(rng.randf() < 0.5, "Decisão no critério")
		"golpe":
			_move(dt)
		"chao":
			if st_t > 1.4:
				_hajime()
				_stance(0.6)
		_:
			pass
	_cams()


const DIRS := {"up": Vector2(0, 1), "down": Vector2(0, -1), "left": Vector2(1, 0), "right": Vector2(-1, 0)}


## O adversário perde a postura de tempos em tempos.
func _lean(dt: float) -> void:
	if lean_d != Vector2.ZERO:
		lean_t += dt
		if lean_t > lean_len:
			lean_d = Vector2.ZERO
			gap_t = rng.randf_range(0.5, 1.5) * lerpf(0.8, 1.35, lv())
	else:
		gap_t -= dt
		if gap_t <= 0.0:
			pend = ["up", "down", "left", "right"][rng.randi() % 4]
			lean_d = DIRS[pend]
			lean_t = 0.0
			lean_len = lerpf(1.5, 0.95, lv()) * byd(1.25, 1.0, 0.85)


func _try(dt: float) -> void:
	# ataque do jogador: direção junto com o botão
	if Ctl.hit("a") and sta[0] > 12.0 and ring < 0.0:
		var k := ""
		if absf(Ctl.dir.x) > absf(Ctl.dir.y):
			k = "right" if Ctl.dir.x > 0.4 else ("left" if Ctl.dir.x < -0.4 else "")
		else:
			k = "up" if Ctl.dir.y > 0.4 else ("down" if Ctl.dir.y < -0.4 else "")
		if k != "":
			sta[0] -= 16.0
			if lean_d != Vector2.ZERO and k == pend:
				var u := lean_t / lean_len
				ql = clampf(1.12 - absf(u - 0.38) * 1.5, 0.1, 1.0) * lerpf(0.75, 1.0, sta[0] / 100.0) * lerpf(1.02, 0.80, lv()) * lerpf(0.94, 1.04, float(P()["forca"])) + rng.randfn(0.0, 0.05)
			else:
				ql = 0.0
			_begin_move(0, k)
			return
	# ataque do adversário
	if ring >= 0.0:
		ring += dt / byd(0.85, 0.68, 0.56)
		var hit := Ctl.hit("b")
		if hit or ring > 1.18:
			var e := absf(ring - 1.0)
			ring = -1.0
			if hit and e < 0.24:
				hud.pop("DEFENDEU!", Hud.TEAL)
				Sfx.play("ok", 0.6)
				ai_t = rng.randf_range(2.6, 5.5)
				sta[1] -= 15.0
				if e < 0.09:
					pend = ["up", "down"][rng.randi() % 2]
					lean_d = DIRS[pend]
					lean_t = 0.0
					lean_len = 1.6
					hud.pop("CONTRA-ATAQUE!", Hud.GOLD)
			else:
				ql = clampf(rng.randf_range(0.35, 0.78) + 0.25 * lv(), 0, 1)
				_begin_move(1, ["up", "down", "left"][rng.randi() % 3])
	else:
		ai_t -= dt
		if ai_t <= 0.0 and lean_d == Vector2.ZERO:
			ring = 0.0
			ai_t = rng.randf_range(3.0, 6.0) * lerpf(1.3, 0.75, lv())


func _begin_move(i: int, k: String) -> void:
	atk = i
	mv = TH[k]
	mv_t = 0.0
	st = "golpe"
	st_t = 0.0
	lean_d = Vector2.ZERO
	Sfx.play("vento_passa", 0.5)
	note("golpe %s %.2f" % [mv[0], ql])


func _move(dt: float) -> void:
	var good := ql >= 0.45
	mv_t += dt * (1.0 if good else 1.1)
	var ks: Array = mv[1]
	var tt := mv_t
	if not good:
		# entra, não derruba e volta
		tt = 0.30 * sin(clampf(mv_t / 0.8, 0, 1) * PI)
	elif mv_t > 0.32 and mv_t < 0.95 and ql > 0.8:
		slow = 0.55
	else:
		slow = 1.0
	var ta: Array = []
	var ua: Array = []
	for k: Array in ks:
		ta.append([k[0], k[1]])
		ua.append([k[0], k[2]])
	var T := home[0] if atk == 0 else away[0]
	var U := away[0] if atk == 0 else home[0]
	for a: Athlete in [T, U]:
		a.position = ctr
		a.rotation_degrees.y = yaw + (0.0 if atk == 0 else 180.0)
	T.set_rig(_hs(T, Athlete.sample_keys(ta, tt)), 0.06)
	U.set_rig(_hs(U, Athlete.sample_keys(ua, tt)), 0.06)
	if not good:
		if mv_t > 0.8:
			if atk == 0:
				hud.pop("DIREÇÃO ERRADA" if ql <= 0.0 else "FALTOU FORÇA", Hud.CORAL)
			st = "pega"
			gap_t = 0.8
		return
	var end := float(ks[-1][0])
	if mv_t - dt < end - 0.10 and mv_t >= end - 0.10:
		Sfx.play("queda", 1.0)
		cam.shake = 0.5
		Fx.at(fx, ctr + Vector3(0, 0.1, 0))
	if mv_t >= end + 0.12:
		slow = 1.0
		_award()


func _award() -> void:
	st = "chao"
	st_t = 0.0
	var i := atk
	var col := Hud.GOLD if i == 0 else Hud.CORAL
	if judo:
		var ippon: bool = ql > 0.86 or waza[i] >= 1
		if ippon:
			pts[i] = 10
			hud.say("IPPON!", str(mv[0]), col, 2.0)
			cheer(1.0)
			_finish_m(i == 0, "Ippon de " + str(mv[0]).to_lower())
			return
		waza[i] += 1
		pts[i] += 1
		hud.say("WAZA-ARI", str(mv[0]), col, 1.8)
		cheer(0.7)
		if golden:
			_finish_m(i == 0, "Waza-ari no golden score")
	else:
		var g := int(mv[2]) + (1 if ql > 0.9 else 0)
		pts[i] += g
		hud.say("%d PONTOS" % g, str(mv[0]), col, 1.8)
		cheer(0.4 + 0.12 * g)
		if absi(pts[0] - pts[1]) >= 10:
			_finish_m(i == 0, "Superioridade técnica, %d a %d" % [pts[0], pts[1]])


func _finish_m(win: bool, txt: String) -> void:
	st = "fim"
	slow = 1.0
	after(1.2, func() -> void:
		var w := home[0] if win else away[0]
		var l := away[0] if win else home[0]
		var s := 1.0 if win else -1.0
		w.position = ctr + Vector3(-0.8 * s, 0, 0)
		w.rotation_degrees.y = 20.0 * s
		w.play("comemorar_pulo", {"blend": 0.4})
		l.position = ctr + Vector3(1.1 * s, 0, 0)
		l.rotation_degrees.y = -10.0 * s
		l.play("parado", {"blend": 0.5}))
	over(win, txt)


func _cams() -> void:
	var y := deg_to_rad(yaw)
	var ax := Vector3(sin(y), 0, cos(y))
	var n := Vector3(-ax.z, 0, ax.x)
	if st == "fim":
		cam.to(ctr + Vector3(0.6, 1.5, 3.8), ctr + Vector3(0, 0.95, 0), 40, 2.5)
	elif st in ["golpe", "chao"]:
		cam.to(ctr + n * 3.3 + Vector3(0, 1.15, 0), ctr + Vector3(0, 0.72, 0), 42, 4.0)
	else:
		cam.to(ctr + n * 3.0 + Vector3(0, 1.4, 0), ctr + Vector3(0, 0.95, 0), 40, 3.0)


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	var m := maxf(0.0, clock) * (4.0 if not golden else 1.0)
	h.score(P(), foe_p(), str(pts[0]), str(pts[1]), "%d:%02d" % [int(m) / 60, int(m) % 60], ("GOLDEN SCORE" if golden else NAMES[stage]))
	for i in 2:
		var x := h.W * 0.5 - 470 if i == 0 else h.W * 0.5 + 110
		h.rect(Rect2(x, 130, 360, 12), Color(Hud.NAVY, 0.85), 5)
		var w2 := 354.0 * clampf(sta[i] / 100.0, 0, 1)
		h.rect(Rect2(x + 3 + (354 - w2 if i == 0 else 0.0), 132, w2, 8), Hud.TEAL if sta[i] > 25 else Hud.CORAL, 3)
	if st != "pega":
		return
	if lean_d != Vector2.ZERO:
		var u := lean_t / lean_len
		var c := Vector2(h.W * 0.5, h.H - 205)
		h.draw_circle(c, 62, Color(Hud.NAVY, 0.9), true, -1, true)
		h.draw_arc(c, 62, -PI / 2, -PI / 2 + TAU * (1.0 - u), 48, Hud.GOLD if u < 0.65 else Hud.CORAL, 8, true)
		var d: Vector2 = {"up": Vector2(0, -1), "down": Vector2(0, 1), "left": Vector2(-1, 0), "right": Vector2(1, 0)}[pend]
		var s := d.orthogonal()
		h.draw_colored_polygon(PackedVector2Array([c + d * 38, c - d * 18 + s * 32, c - d * 18 - s * 32]), Hud.GOLD if absf(u - 0.38) < 0.2 else Color.WHITE)
		h.text(c + Vector2(110, 0), TH[pend][0], 26, Hud.WHITE, "destaque", -1, 6)
	if ring >= 0.0:
		h.ring(ring, absf(ring - 1.0) < 0.1, "b", "DEFENDE!", Vector2(h.W * 0.5, h.H * 0.42))
	h.hint("Direção da seta + {a} para entrar no golpe  ·  {b} defende no anel", h.H - 46, 24)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if st != "pega":
		return
	if ring >= 0.0:
		if ring > 0.96:
			Ctl.bot_btn["b"] = true
		return
	if lean_d != Vector2.ZERO and lean_t / lean_len > 0.30:
		Ctl.bot_dir = {"up": Vector2(0, 1), "down": Vector2(0, -1), "left": Vector2(-1, 0), "right": Vector2(1, 0)}[pend]
		Ctl.bot_btn["a"] = lean_t / lean_len > 0.34 + 0.25 * fposmod(t * 1.37, 1.0)
