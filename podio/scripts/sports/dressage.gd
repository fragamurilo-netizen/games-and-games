extends Sport
## Adestramento: reprise livre com música (samba). O conjunto percorre a pista de 20 x 60 m e cada figura pede
## ajudas no compasso; a nota de cada figura (0 a 10) vem dos acertos. Entrada por A (z = 30), júri em C (z = -30).

const F := 104.0 / 60.0            # batidas por segundo da música
## nome, andamento, velocidade (0 = parado), caminho [[x, z]...], batidas (se parado), padrão de teclas, coeficiente
const FIG := [
	["Entrada", "trote", 3.7, [[0, 34], [0, 0.5]], 0, "trote", 0.0],
	["Saudação", "parado", 0.0, [], 5, "alto", 1.0],
	["Trote reunido", "trote", 3.5, [[0, 0.5], [0, -20], [2.5, -25.5], [6.5, -26], [8.6, -21]], 0, "trote", 1.0],
	["Trote alongado", "trote", 5.0, [[8.6, -21], [7.4, -17], [-7.4, 17], [-8.6, 21]], 0, "along", 2.0],
	["Passage", "passage", 1.65, [[-8.6, 21], [-6.5, 26], [-2.5, 25.5], [0, 20], [0, 9]], 0, "passage", 2.0],
	["Piaffe", "piaffe", 0.0, [], 14, "piaffe", 2.0],
	["Passage", "passage", 1.65, [[0, 9], [0, -3]], 0, "passage", 1.0],
	["Galope reunido", "galope", 4.6, [[0, -3], [0, -20], [-2.5, -25.5], [-6.5, -26], [-8.6, -21]], 0, "galope", 1.0],
	["Apoio a galope", "galope", 4.2, [[-8.6, -21], [-8.0, -17], [7.6, 12], [8.6, 16]], 0, "apoio", 2.0],
	["Galope alongado", "galope", 6.4, [[8.6, 16], [8.6, 21], [6, 26], [-6, 26], [-8.6, 21], [-8.6, -21]], 0, "along", 2.0],
	["Mudanças a cada tempo", "galope", 4.4, [[-8.6, -21], [-6, -26], [6, -26], [8.6, -21], [7.4, -17], [-7.4, 17], [-8.6, 21]], 0, "mudancas", 2.0],
	["Pirueta a galope", "galope", 0.0, [[-8.6, 21], [-6, 26], [-2.5, 25.5], [0, 20], [0, 4]], 8, "pirueta", 2.0],
	["Passage final", "passage", 1.7, [[0, 4], [0, -13]], 0, "passage", 1.0],
	["Saudação final", "parado", 0.0, [], 6, "alto", 1.0],
]

var E: Array = []                  # figuras com b0, b1, caminho amostrado, notas
var rh: Rhythm
var hs: Horse
var a: Athlete
var cur := -1
var marks: Array = []
var pos := Vector2(0, 38)
var yaw := PI
var upset := 0.0
var end_t := -1.0
var rivals: Array = []
var hname := ""
var other := 1.0
var cam_k := 0
var cam_was := -1
var turn_s := 0.0
var last_mark := {}


func _setup() -> void:
	hype_base = 0.14
	intro_len = 6.0
	a = ath[me]
	for i in ath.size():
		ath[i].visible = i == me
		rivals.append(0.0 if i == me else snappedf(clampf(rng.randfn(67.5 + 19.0 * power(i), 1.8), 58.0, 91.5), 0.001))
	hname = Horse.NAMES[rng.randi() % Horse.NAMES.size()]
	hs = Horse.create({"pelagem": ["castanho", "castanho escuro", "preto", "tordilho", "alazão", "baio"][rng.randi() % 6], "estilo": "adestramento", "manta": Color("#f6f5f0"), "vivo": Person.col(P()["pais"], 0), "marcas": rng.randi()})
	add_child(hs)
	hs.collect = 1.0
	Gear.helmet(a, "hipismo", Color("#14161c"))
	_figures()
	_arena()
	_move(0.0)


func _figures() -> void:
	var b := 6.0
	var notes: Array = []
	for f: Array in FIG:
		var way: Array = f[3]
		var pts := PackedVector2Array()
		var L := 0.0
		if way.size() > 1:
			pts = _spline(way)
			for i in range(1, pts.size()):
				L += pts[i].distance_to(pts[i - 1])
		var v: float = f[2]
		var hold := int(f[4])
		var pir: bool = f[5] == "pirueta"
		if pir:
			v = 4.0
		var go := ceilf(L / maxf(v, 0.1) * F) if L > 0.0 else 0.0
		var n := go + hold
		var e := {"n": f[0], "g": f[1], "b0": b, "b1": b + n, "go": go, "pts": pts, "L": L, "v": L / maxf(go / F, 0.01), "pad": f[5], "k": f[6], "sum": 0.0, "cnt": 0, "mark": -1.0}
		var i := E.size()
		for q: Array in _pattern(f[5], n, go):
			notes.append({"b": b + float(q[0]), "k": q[1], "e": i})
		E.append(e)
		b += n
	rh = Rhythm.new(func(i: int) -> Dictionary: return {} if i >= notes.size() else (notes[i] as Dictionary).duplicate(), _judge, F)
	rh.window = byd(0.22, 0.17, 0.14)


## Teclas de cada figura: [batida, tecla].
func _pattern(p: String, n: float, go: float) -> Array:
	var o: Array = []
	var N := int(n)
	match p:
		"trote":
			for i in range(1, N - 1, 2):
				o.append([i, "left" if int(i / 2.0) % 2 == 0 else "right"])
		"alto":
			o = [[0.0, "down"], [2.0, "a"], [4.0 if N < 6 else 3.0, "up"]]
		"along":
			for i in range(1, N - 1, 2):
				o.append([i, "up" if int(i / 2.0) % 2 == 0 else "a"])
		"passage":
			for i in range(1, N - 1):
				if i % 4 != 0:
					o.append([i, "left" if i % 2 == 0 else "right"])
		"piaffe":
			for i in range(1, N):
				o.append([i, "a" if i % 4 == 0 else ("left" if i % 2 == 0 else "right")])
		"galope":
			for i in range(1, N - 1, 2):
				o.append([i, "a" if int(i / 2.0) % 2 == 0 else "left"])
		"apoio":
			for i in range(1, N - 1):
				if i % 4 != 3:
					o.append([i, "left" if i % 4 != 1 else "a"])
		"mudancas":
			var st0 := int(n * 0.44)
			for i in range(1, st0 - 1, 2):
				o.append([i, "a"])
			for i in range(st0, N - 3):
				o.append([i, "left" if i % 2 == 0 else "right"])
		"pirueta":
			for i in range(1, int(go) - 1, 2):
				o.append([i, "a"])
			for i in range(int(go), N):
				o.append([i, "down" if (i - int(go)) % 4 == 3 else "left"])
	return o


static func _spline(w: Array) -> PackedVector2Array:
	var P: Array = []
	for q: Array in w:
		P.append(Vector2(q[0], q[1]))
	var o := PackedVector2Array()
	for i in P.size() - 1:
		var p0: Vector2 = P[maxi(i - 1, 0)]
		var p1: Vector2 = P[i]
		var p2: Vector2 = P[i + 1]
		var p3: Vector2 = P[mini(i + 2, P.size() - 1)]
		var L := p1.distance_to(p2)
		var m1 := (p2 - p0).normalized() * L
		var m2 := (p3 - p1).normalized() * L
		for k in 12:
			var t := k / 12.0
			var t2 := t * t
			var t3 := t2 * t
			o.append((2 * t3 - 3 * t2 + 1) * p1 + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * p2 + (t3 - t2) * m2)
	o.append(P[-1])
	return o


# ------------------------------------------------------------------ cenário

func _arena() -> void:
	Stage.sky(self, str(ev["p"].get("hora", "tarde")), 40.0)
	Stage.ground(self, "grama", Vector2(360, 360), Vector3(0, -0.03, 0))
	Stage.ground(self, "areia", Vector2(34, 74), Vector3(0, -0.01, 0), {"col": Color("#cbb594"), "col2": Color("#bba582"), "rel_k": 0.18, "rel_a": 0.12})
	Stage.ground(self, "areia", Vector2(20, 60), Vector3(0, 0.0, 0), {"col": Color("#dccaa8"), "col2": Color("#d0bc98"), "rel_k": 0.16, "rel_a": 0.10})
	var b := Build.new()
	# cerquinha baixa, com a entrada em A
	b.color(Color("#fbfbf8"), 0.4)
	for i in 20:
		for sg: float in [-1.0, 1.0]:
			b.box(Vector3(sg * 10.05, 0.17, -28.5 + i * 3.0), Vector3(0.05, 0.14, 2.8))
			b.box(Vector3(sg * 10.05, 0.13, -30.0 + i * 3.0), Vector3(0.10, 0.26, 0.10))
	for i in 7:
		var x := -9.0 + i * 3.0
		b.box(Vector3(x, 0.17, -30.05), Vector3(2.8, 0.14, 0.05))
		if i != 3:
			b.box(Vector3(x, 0.17, 30.05), Vector3(2.8, 0.14, 0.05))
	# letras
	var LT := {"A": [0, 32.4], "K": [-11, 24], "V": [-11, 12], "E": [-11, 0], "S": [-11, -12], "H": [-11, -24], "C": [0, -31.0], "M": [11, -24], "R": [11, -12], "B": [11, 0], "P": [11, 12], "F": [11, 24]}
	var fl := [Color("#e23a5a"), Color("#ffd23d"), Color("#c04be0"), Color("#ffffff")]
	var n := 0
	for k: String in LT:
		var p := Vector3(float(LT[k][0]) + (2.2 if k == "A" else 0.0), 0, float(LT[k][1]))
		b.color(Color("#f6f5f0"), 0.5)
		b.box(p + Vector3(0, 0.36, 0), Vector3(0.62, 0.72, 0.62))
		b.color(Color("#1c2850"), 0.5)
		b.box(p + Vector3(0, 0.02, 0), Vector3(0.70, 0.05, 0.70))
		for j in 7:
			var q := p + Vector3(sin(j * 2.4) * 0.20, 0.84 + 0.06 * cos(j * 1.7), cos(j * 2.4) * 0.20)
			b.color(Color("#3f7a3a"), 0.9)
			b.ball(q - Vector3(0, 0.05, 0), 0.13, 7)
			b.color(fl[n % 4], 0.8)
			b.ball(q + Vector3(0, 0.08, 0), 0.075, 6)
		n += 1
		var face := Vector3(-signf(p.x), 0, 0) if absf(p.x) > 5.0 else Vector3(0, 0, -signf(p.z))
		Stage.label(self, k, p + Vector3(0, 0.38, 0) + face * 0.32, 0.46, Color("#1c2850"), Vector3(0, rad_to_deg(atan2(face.x, face.z)), 0))
	# cabines dos juízes
	for q: Array in [[0, -35.5, 0], [-7.5, -35.5, 0], [7.5, -35.5, 0], [-15.5, 0, 90], [15.5, 0, -90]]:
		b.at(Transform3D(Basis(Vector3.UP, deg_to_rad(float(q[2]))), Vector3(q[0], 0, q[1])))
		b.color(Color("#f2efe6"), 0.6)
		b.box(Vector3(0, 0.6, 0), Vector3(2.6, 1.2, 2.0))
		b.box(Vector3(0, 1.7, -0.92), Vector3(2.6, 1.6, 0.14))
		for sg: float in [-1.0, 1.0]:
			b.box(Vector3(sg * 1.24, 1.75, 0), Vector3(0.12, 1.5, 0.12))
			b.box(Vector3(sg * 1.24, 1.75, 0.92), Vector3(0.12, 1.5, 0.12))
		b.color(Color("#1c2850"), 0.6)
		b.prism(PackedVector2Array([Vector2(-1.6, 2.5), Vector2(1.6, 2.5), Vector2(0, 3.3)]), -1.2, 1.2)
		b.color(Color("#17c3b2"), 0.6)
		b.box(Vector3(0, 0.62, 1.01), Vector3(2.3, 0.5, 0.03))
	b.at(Transform3D.IDENTITY)
	add_child(b.node())
	var jud: Array = []
	for q: Array in [[0, -35.6, 0], [-7.5, -35.6, 0], [7.5, -35.6, 0], [-15.6, 0, 90], [15.6, 0, -90]]:
		jud.append(Transform3D(Basis(Vector3.UP, deg_to_rad(float(q[2]))), Vector3(q[0], 0.75, q[1])))
	Stage.crowd(self, jud, 1.0, 3)
	Stage.stand(self, Vector3(-21.0, 0, -34), Vector3(-21.0, 0, 34), 20, {"seed": 6})
	Stage.stand(self, Vector3(21.0, 0, 34), Vector3(21.0, 0, -34), 20, {"seed": 7})
	Stage.stand(self, Vector3(20, 0, -43.0), Vector3(-20, 0, -43.0), 22, {"seed": 4})
	Stage.boards(self, Vector3(-19.6, 0, 33), Vector3(-19.6, 0, -33), 0.8, 0)
	Stage.boards(self, Vector3(19.6, 0, -33), Vector3(19.6, 0, 33), 0.8, 3)
	var pal: Array = []
	for i in 14:
		pal.append(Vector3((i - 6.5) * 7.5, 0, 56.0 + 5.0 * sin(i * 1.9)))
		pal.append(Vector3((i - 6.5) * 9.0, 0, -78.0 - 5.0 * sin(i * 2.3)))
	Stage.trees(self, pal, "palmeira", 4)
	Stage.trees(self, [Vector3(-30, 0, 48), Vector3(-22, 0, 52), Vector3(24, 0, 50), Vector3(33, 0, 47)], "arvore", 2)
	Stage.skyline(self, Vector3(0, 0, -330), 460, 44, 6, 80.0)
	Stage.hills(self, 560.0, 90.0, Color("#8a7f5a"), 5)


# ------------------------------------------------------------------ apresentação

func _play() -> void:
	Sfx.music("samba", 0.85)
	hud.say("Reprise livre", "Aperte as ajudas no compasso da música", Hud.GOLD, 2.2)


func _judge(n: Dictionary, q: float, g: String) -> void:
	var e: Dictionary = E[n["e"]]
	e["sum"] = float(e["sum"]) + q
	e["cnt"] = int(e["cnt"]) + 1
	if q > 0.0:
		if e["pad"] == "mudancas" and n["k"] in ["left", "right"]:
			hs.lead = 1.0 if n["k"] == "left" else -1.0
			hs.g["off"] = _lead_off()
		if g == "perfeito" and rh.streak % 10 == 0 and rh.streak > 0:
			cheer(0.4)
	else:
		upset = 1.0
		Sfx.play("erro", 0.22)


func _lead_off() -> Array:
	var o: Array = (Horse.GAITS["galope"]["off"] as Array).duplicate()
	return o if hs.lead > 0.0 else [o[1], o[0], o[3], o[2]]


func _close(i: int) -> void:
	var e: Dictionary = E[i]
	var u := float(e["sum"]) / maxf(1.0, float(e["cnt"]))
	e["mark"] = snappedf(clampf(3.2 + 6.1 * pow(u, 2.1) + rng.randf_range(-0.15, 0.25), 2.0, 10.0), 0.1)
	if float(e["k"]) <= 0.0:
		return
	last_mark = {"n": e["n"], "m": e["mark"], "t": t}
	if float(e["mark"]) >= 8.8:
		cheer(0.55)
	elif float(e["mark"]) < 5.5:
		Sfx.aww(0.35)


func _percent() -> float:
	var s := 0.0
	var k := 0.0
	for e: Dictionary in E:
		if float(e["mark"]) >= 0.0 and float(e["k"]) > 0.0:
			s += float(e["mark"]) * float(e["k"])
			k += float(e["k"])
	return snappedf(s / maxf(k, 1.0) * 10.0, 0.001)


func _tick(dt: float) -> void:
	upset = maxf(0.0, upset - dt * 1.6)
	if end_t < 0.0:
		rh.step(dt)
	_move(dt)
	_camera()
	if end_t < 0.0 and rh.pos > float(E[-1]["b1"]) + 1.0:
		end_t = 0.0
		_close(E.size() - 1)
		cheer(1.0)
		Sfx.music("", 1.0)
		hud.say(Sport.num(_percent(), 3) + "%", "Nota da reprise livre", Hud.GOLD, 3.0)
		after(3.4, func() -> void: finish(_table(), 2.2))


func _move(dt: float) -> void:
	var b := rh.pos if rh != null else 0.0
	var i := 0
	while i < E.size() - 1 and b >= float(E[i]["b1"]):
		i += 1
	if i != cur:
		if cur >= 0:
			_close(cur)
		cur = i
		cam_k += 1
	var e: Dictionary = E[i]
	var u := clampf((b - float(e["b0"])) / maxf(float(e["go"]), 0.01), 0, 1) if float(e["go"]) > 0.0 else 1.0
	var gait: String = e["g"]
	var v := 0.0
	hs.side = 0.0
	hs.bow = 0.0
	var salute := 0.0
	var goal := yaw
	if b < float(e["b0"]):
		# espera a música do lado de fora
		pos = Vector2(0, 34)
		yaw = PI
		gait = "parado"
	else:
		if (e["pts"] as PackedVector2Array).size() > 1:
			var q := _along(e["pts"], u)
			pos = q[0]
			var d: Vector2 = q[1]
			if u < 1.0:
				v = float(e["v"])
			goal = atan2(d.x, d.y)
			if e["pad"] == "apoio":
				var w := smoothstep(0.08, 0.2, u) * (1.0 - smoothstep(0.82, 0.96, u))
				goal = lerp_angle(goal, 0.06, w)
				hs.side = 1.3 * w
		if e["pad"] == "pirueta" and u >= 1.0:
			var w := clampf((b - float(e["b0"]) - float(e["go"])) / 8.0, 0, 1)
			goal = PI + TAU * w
			yaw = goal if w > 0.05 else yaw
			v = 0.0
		if e["pad"] == "alto":
			gait = "parado"
			goal = PI
			var h := b - float(e["b0"])
			salute = smoothstep(1.4, 2.0, h) * (1.0 - smoothstep(3.0, 3.8, h))
	if dt > 0.0:
		var dy := angle_difference(yaw, goal)
		yaw += dy * (1.0 - exp(-dt * 7.0))
		turn_s = lerpf(turn_s, clampf(dy * 2.4, -1, 1), 1.0 - exp(-dt * 5.0))
	else:
		yaw = goal
	hs.set_gait(gait)
	hs.collect = lerpf(hs.collect, 0.45 if e["pad"] == "along" else 1.0, 1.0 - exp(-dt * 3.0))
	hs.bend = turn_s * 0.8 + hs.side * 0.25
	hs.bow = 0.0
	hs.refuse = upset * upset * 0.22 if gait != "parado" else 0.0
	hs.position = Vector3(pos.x, 0, pos.y)
	hs.rotation = Vector3(0, yaw, 0)
	# compasso: a passada fica presa à batida
	var per := {"trote": 0.75, "passage": 0.5, "piaffe": 0.5, "galope": 1.0}
	if gait in per and b > 0.0:
		if gait == "piaffe" or gait == "passage":
			hs.phase = fposmod(b * 0.5 + 0.02, 1.0)
		else:
			hs.phase = fposmod(b * float(per[gait]), 1.0)
		hs.g["len"] = float(Horse.GAITS[gait]["len"])
	if e["pad"] == "pirueta" and u >= 1.0:
		hs.step(0.0, 1.6)
		hs.g["duty"] = 0.5
	else:
		var ph := hs.phase
		hs.step(dt, v)
		hs.phase = ph
	hs.seat(a, 0.0, 0.0, 0.0, 0.0)
	if salute > 0.0:
		# cumprimento: baixa a mão direita e inclina a cabeça
		var r := a.rig.duplicate()
		var hr: Vector3 = r["hr"]
		r["hr"] = hr.lerp(Vector3(-0.42, 1.42, 0.02), salute)
		r["head"] = Vector3(26.0 * salute, 0, 0)
		a.set_rig(r, 0.0)
	if hs.phase < 0.12 and b > 6.0 and gait != "parado" and int(b * 2.0) != int((b - dt * F) * 2.0):
		Sfx.play("passo", 0.22, 0.6)


static func _along(p: PackedVector2Array, u: float) -> Array:
	var L := 0.0
	for i in range(1, p.size()):
		L += p[i].distance_to(p[i - 1])
	var s := u * L
	for i in range(1, p.size()):
		var d := p[i].distance_to(p[i - 1])
		if s <= d or i == p.size() - 1:
			return [p[i - 1].lerp(p[i], clampf(s / maxf(d, 0.001), 0, 1)), (p[i] - p[i - 1]).normalized()]
		s -= d
	return [p[-1], Vector2(0, -1)]


func _camera() -> void:
	var p := Vector3(pos.x, 1.25, pos.y)
	if end_t >= 0.0:
		cam.to(Vector3(2.8, 1.9, pos.y - 5.4), p + Vector3(0, 0.45, 0), 36, 2.0)
		return
	var c := Vector3.ZERO
	var z := 34.0
	match cam_k % 4:
		1:                                    # do alto do júri
			c = Vector3(3.0, 2.4, maxf(pos.y - 12.0, -33.0))
			z = 30.0
		2:                                    # lateral
			c = Vector3(12.5 if pos.x < 0 else -12.5, 1.9, pos.y - 2.0)
			z = 34.0
		3:
			c = Vector3(pos.x + (7.5 if pos.x < 0 else -7.5), 1.5, pos.y - 4.5 * (1.0 if cos(yaw) < 0.0 else -1.0))
			z = 40.0
		_:
			c = Vector3(-12.5 if pos.x > 0 else 12.5, 3.6, clampf(pos.y * 0.6, -20, 20))
			z = 36.0
	c.x = clampf(c.x, -13.5, 13.5)
	var dst := c.distance_to(p)
	z = clampf(rad_to_deg(2.0 * atan(2.35 / maxf(dst, 1.0))), 14.0, 46.0)
	if cam_k != cam_was:
		cam_was = cam_k
		cam.cut(c, p, z)
	cam.to(c, p, z, 3.0)


func _intro_cam(u: float) -> void:
	if hs == null:
		return
	_move(1.0 / 60.0)
	if u < 0.5:
		cam.to(Vector3(lerpf(17, 13, u * 2), lerpf(9, 6, u * 2), 38), Vector3(0, 0, 0), 48, 3.0)
	else:
		cam.to(Vector3(lerpf(3.6, 2.4, u), 1.9, 34 - 5.0), Vector3(0, 1.5, 34), 36, 6.0)


# ------------------------------------------------------------------ resultado e tela

func _table() -> Array:
	var rows: Array = []
	for i in people.size():
		var val: float = _percent() if i == me else float(rivals[i])
		rows.append({"p": people[i], "valor": val, "txt": Sport.num(val, 3)})
	return rank(rows)


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	if phase == "fim":
		if pt > 0.8:
			h.board(str(ev["prova"]), results)
		return
	h.clock(Sport.num(_percent(), 2) + "%" if cur > 1 else "0%", "Nota parcial")
	h.name_card(P(), "", "com " + hname, 48.0, 60.0)
	if end_t < 0.0:
		rh.draw(h, h.H - 96.0)
		if cur >= 0 and rh.pos >= float(E[0]["b0"]):
			h.text(Vector2(h.W * 0.5, h.H - 176 - 36), str(E[cur]["n"]), 30, Hud.WHITE, "destaque", 0, 6)
	if not last_mark.is_empty():
		var q := t - float(last_mark["t"])
		if q < 3.2:
			var al := minf(1.0, (3.2 - q) * 2.0)
			var m := float(last_mark["m"])
			h.slab(Rect2(h.W - 392, 150, 344, 64), Color(Hud.NAVY, 0.9 * al), 14)
			h.text(Vector2(h.W - 366, 182), str(last_mark["n"]), 25, Color(1, 1, 1, al), "texto_forte", -1, 0, 226)
			h.text(Vector2(h.W - 74, 182), Sport.num(m, 1), 40, Color(Hud.TEAL if m >= 8.0 else (Hud.GOLD if m >= 6.0 else Hud.CORAL), al), "numero", 1)


func _bot(_dt: float) -> void:
	rh.bot(0.84, rng)
