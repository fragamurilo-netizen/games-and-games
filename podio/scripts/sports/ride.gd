extends Sport
## Hipismo: saltos (pista de areia, varas que caem, desempate) e cross-country do concurso completo (terreno com
## subidas, água e obstáculos fixos). O jogador guia, escolhe o ritmo e marca a hora de saltar.
## Direção h em radianos: frente = (sen h, cos h) em XZ; + vira à esquerda.

const DS := 0.5                    # passo da linha ideal (m)

## x, z, direção (graus), tipo, vão. Tipos: v vertical, o oxer, t tríplice, m muro, a rio
const JUMPS := [[-14, -22, 90, "v", 0.0], [11, -22, 90, "o", 1.5], [34, -2, 0, "v", 0.0], [14, 24, -90, "t", 1.8], [-10, 24, -90, "v", 0.0], [-33, 12, 180, "v", 0.0],
	[-33, 3.9, 180, "o", 1.4], [-6, -8.5, 90, "a", 3.6], [16, -4.5, 55, "v", 0.0], [10, 9, -90, "o", 1.6], [-13, 8, -100, "m", 0.0], [-3, -16, 90, "o", 1.5], [18, -16, 90, "v", 0.0]]
const JUMP_OFF := [0, 1, 2, 9, 10, 11, 12]
const JUMP_START := [-36.0, -8.0, 150.0]
## Tipos: tr tronco, se sebe, me mesa, va vala, ag entrada na água, sa saída da água, ca canto (estreito), ba barranco
const CROSS := [[10, 60, 0, "tr", 0.8], [-6, 128, -25, "se", 1.6], [-60, 190, -70, "me", 1.4], [-128, 196, -100, "va", 1.8], [-186, 150, -160, "tr", 0.8], [-192, 84, 172, "ag", 0.9], [-184, 48, 165, "sa", 0.9],
	[-160, 0, 140, "ca", 1.0], [-108, -38, 100, "se", 1.8], [-52, -30, 70, "ba", 0.9], [-26, -14, 50, "ca", 0.9], [30, 4, 95, "me", 1.6], [92, -20, 120, "se", 1.6], [128, -80, 175, "tr", 1.0]]
const CROSS_START := [10.0, 0.0, 0.0]
const POND := Vector3(-188, -1.35, 66)  # centro do lago (x, nível, z)

var cross := false
var fences: Array = []             # {p, h, d, l, kind, H, sp, w, rails, n, s, done}
var path := PackedVector2Array()
var plen := 0.0
var course: Array = []             # índices em fences na ordem desta volta
var nextf := 0
var mir := 1.0
var horses: Array = []
var hs: Horse
var a: Athlete
var pos := Vector2.ZERO
var h := 0.0
var v := 0.0
var want := 6.2
var hy := 0.0
var turn := 0.0
var ps := 0.0                      # posição na linha ideal
var st := "espera"                 # espera, galope, salto, refugo, fim, pausa
var st_t := 0.0
var J := {}                        # salto em andamento
var press_t := 9.0
var pressed := false
var auto_plan := -1
var bot_e := 0.0
var clock := 0.0
var running := false
var faults := 0
var refus := 0
var rnd := 1                       # 1 volta, 2 desempate
var allowed := 80.0
var res1 := {}
var out := false
var stam := 1.0
var dress := 0.0
var rivals: Array = []
var falling: Array = []            # varas caindo
var guide: MeshInstance3D
var gim := ImmediateMesh.new()
var dust: GPUParticles3D
var splash: GPUParticles3D
var noise := FastNoiseLite.new()
var hnames: Array = []
var gallop_t := 0.0
var msg_ideal := 0.0
var last_q := {}


func _setup() -> void:
	cross = str(ev["p"].get("tipo", "saltos")) == "cross"
	hype_base = 0.2
	intro_len = 6.5
	mir = -1.0 if rng.randf() < 0.5 else 1.0
	noise.seed = 11
	noise.frequency = 0.008
	noise.fractal_octaves = 3
	a = ath[me]
	var pal: Array = Horse.COATS.keys()
	var nm: Array = Horse.NAMES.duplicate()
	for i in people.size():
		ath[i].visible = i == me
		hnames.append(nm.pop_at(rng.randi() % nm.size()))
	var c0 := Person.col(P()["pais"], 0)
	var c1 := Person.col(P()["pais"], 1)
	hs = Horse.create({"pelagem": pal[rng.randi() % pal.size()], "estilo": "cross" if cross else "salto", "manta": c1 if c1.get_luminance() > 0.5 else Color("#f4f4f0"), "vivo": c0,
		"bota": c0 if cross else Color("#26262c"), "marcas": rng.randi()})
	add_child(hs)
	hs.step_hit = _hoof
	hs.collect = 0.2
	Gear.helmet(a, "hipismo", c0 if cross else Color("#17191f"))
	if cross:
		Gear.vest(a, c0.darkened(0.2))
	for i in (CROSS if cross else JUMPS).size():
		fences.append(_fence(i))
	_course_line(range(fences.size()))
	if cross:
		_field()
	else:
		_arena()
	dust = Fx.burst(self, "terra", 26)
	splash = Fx.burst(self, "agua", 90)
	guide = MeshInstance3D.new()
	guide.mesh = gim
	guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.vertex_color_use_as_albedo = true
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	guide.material_override = gm
	add_child(guide)
	_rivals()
	_to_start()


## Direção (graus) espelhada.
func _hd(deg: float) -> float:
	return deg_to_rad(deg * mir)


func _fence(i: int) -> Dictionary:
	var q: Array = (CROSS if cross else JUMPS)[i]
	var hh := _hd(float(q[2]))
	var d := Vector2(sin(hh), cos(hh))
	var kind: String = q[3]
	var H: float = {"v": 1.50, "o": 1.50, "t": 1.55, "m": 1.45, "a": 0.55, "tr": 1.05, "se": 1.25, "me": 1.15, "va": 0.55, "ag": 0.75, "sa": 0.75, "ca": 1.15, "ba": 0.95}[kind]
	var V: Array = {"v": [5.6, 6.6], "o": [6.1, 7.2], "t": [6.3, 7.4], "m": [5.6, 6.6], "a": [7.2, 8.4], "tr": [8.5, 11.5], "se": [9.5, 12.0], "me": [8.5, 11.0], "va": [9.0, 12.0], "ag": [5.5, 8.0], "sa": [5.5, 8.5],
		"ca": [7.0, 9.0], "ba": [6.5, 9.0]}[kind]
	return {"p": Vector2(float(q[0]) * mir, float(q[1])), "h": hh, "d": d, "l": Vector2(d.y, -d.x), "kind": kind, "H": H, "sp": float(q[4]), "w": {"ca": 1.5, "a": 2.4, "se": 3.0, "va": 3.0}.get(kind, 2.0),
		"vb": V, "rails": [], "n": 0, "s": 0.0, "i": i, "hit": false}


## Altura do terreno.
func ht(x: float, z: float) -> float:
	if not cross:
		return 0.0
	var y := noise.get_noise_2d(x * mir, z) * 9.0 + 0.6
	var pc := Vector2(x - POND.x * mir, (z - POND.z) * 1.0)
	var r := pc.length()
	var rim := 1.0 - smoothstep(17.0, 46.0, r)
	y = lerpf(y, 0.0, rim)
	y -= 1.75 * (1.0 - smoothstep(13.0, 17.5, r))
	return y


## Dentro do lago do cross.
func _wet(p: Vector2) -> bool:
	return cross and p.distance_to(Vector2(POND.x * mir, POND.z)) < 17.0


func ht2(p: Vector2) -> float:
	return ht(p.x, p.y)


## Linha ideal pelos obstáculos da lista.
func _course_line(ids: Array) -> void:
	course = ids
	nextf = 0
	var S: Array = CROSS_START if cross else JUMP_START
	var cur := Vector2(float(S[0]) * mir, float(S[1]))
	var ch := _hd(float(S[2]))
	var cd := Vector2(sin(ch), cos(ch))
	var pre := 14.0 if cross else 7.0
	var post := 9.0 if cross else 4.0
	var pts := PackedVector2Array([cur])
	for k in ids.size():
		var f: Dictionary = fences[ids[k]]
		f["n"] = k + 1
		f["done"] = false
		var p: Vector2 = f["p"]
		var d: Vector2 = f["d"]
		var b := p - d * pre
		if cur.distance_to(b) > 3.0 and (b - cur).dot(cd) > -60.0 and not (p.distance_to(cur) < pre + 2.0):
			var L := cur.distance_to(b) * 1.25
			for i in range(1, 25):
				var t := i / 24.0
				var t2 := t * t
				var t3 := t2 * t
				pts.append((2 * t3 - 3 * t2 + 1) * cur + (t3 - 2 * t2 + t) * L * cd + (-2 * t3 + 3 * t2) * b + (t3 - t2) * L * d)
		pts.append(p)
		cur = p + d * (float(f["sp"]) + post)
		cd = d
		pts.append(cur)
	pts.append(cur + cd * (26.0 if cross else 13.0))
	path = PackedVector2Array([pts[0]])
	for i in range(1, pts.size()):
		var c := path[-1]
		var n := int(c.distance_to(pts[i]) / DS)
		for j in n:
			path.append(c + (pts[i] - c).normalized() * DS * (j + 1))
	plen = (path.size() - 1) * DS
	for k in ids.size():
		var f: Dictionary = fences[ids[k]]
		var bi := 0
		var bd := 1e9
		for i in range(int(float(fences[ids[k - 1]]["s"]) / DS) if k > 0 else 0, path.size()):
			var e := path[i].distance_to(f["p"])
			if e < bd - 0.01:
				bd = e
				bi = i
			elif bd < 1.0 and e > 8.0:
				break
		f["s"] = bi * DS
	allowed = ceilf(plen / (9.4 if cross else 6.1))


func _at(s: float) -> Vector2:
	var q := clampf(s / DS, 0, path.size() - 1.001)
	var i := int(q)
	return path[i].lerp(path[i + 1], q - i)


func _dir_at(s: float) -> Vector2:
	return (_at(s + 0.6) - _at(s - 0.6)).normalized()


func _rivals() -> void:
	for i in people.size():
		var w := power(i)
		if cross:
			var dr := snappedf(clampf(rng.randfn(33.0 - 8.0 * w, 2.4), 19.0, 42.0), 0.1)
			var late := maxf(0.0, rng.randfn(9.0 - 9.0 * w, 5.0))
			var ref := 20 if rng.randf() < 0.24 - 0.18 * w else 0
			rivals.append({"d": dr, "pen": ref, "t": late, "tot": snappedf(dr + ref + snappedf(late * 0.4, 0.1), 0.1)})
			if i == me:
				dress = snappedf(clampf(rng.randfn(27.0, 1.5), 23.0, 31.0), 0.1)
			continue
		var fl := 0
		for k in fences.size():
			if rng.randf() < 0.135 - 0.085 * w:
				fl += 4
		var tm := snappedf(allowed - 1.0 - rng.randf_range(0.0, 5.0) - 2.0 * w, 0.01)
		var lim := allowed
		if rng.randf() < 0.08:
			tm = allowed + rng.randf_range(0.2, 2.6)
		var tf := int(ceilf(maxf(0.0, tm - lim)))
		var jl := 0
		for k in JUMP_OFF.size():
			if rng.randf() < 0.17 - 0.09 * w:
				jl += 4
		rivals.append({"f": fl + tf, "t": tm, "f2": jl, "t2": 0.0, "w": w})


# ------------------------------------------------------------------ cenário de saltos

func _arena() -> void:
	Stage.sky(self, str(ev["p"].get("hora", "dia")), 35.0)
	Stage.ground(self, "grama", Vector2(420, 420), Vector3(0, -0.03, 0))
	Stage.ground(self, "areia", Vector2(90, 60), Vector3.ZERO, {"col": Color("#c9b08a"), "col2": Color("#b79d78"), "rel_k": 0.30, "rel_a": 0.2})
	var b := Build.new()
	# cerca branca e canteiros
	b.color(Color("#f1f2f0"), 0.5)
	for sg: float in [-1.0, 1.0]:
		for i in 31:
			b.box(Vector3(-45 + i * 3.0, 0.55, sg * 30.0), Vector3(0.10, 1.1, 0.10))
		b.box(Vector3(0, 1.02, sg * 30.0), Vector3(90.1, 0.12, 0.06))
		b.box(Vector3(0, 0.58, sg * 30.0), Vector3(90.1, 0.10, 0.05))
		for i in 20:
			b.box(Vector3(sg * 45.0, 0.55, -28.5 + i * 3.0), Vector3(0.10, 1.1, 0.10))
		b.box(Vector3(sg * 45.0, 1.02, 0), Vector3(0.06, 0.12, 60.1))
		b.box(Vector3(sg * 45.0, 0.58, 0), Vector3(0.05, 0.10, 60.1))
	var fl := [Color("#e23a5a"), Color("#ffd23d"), Color("#f4f4f4"), Color("#c04be0")]
	for sg: float in [-1.0, 1.0]:
		for i in 15:
			_planter(b, Vector3(-42 + i * 6.0, 0, sg * 31.0), fl[i % 4], 0.0)
	add_child(b.node())
	Stage.stand(self, Vector3(46, 0, -34.0), Vector3(-46, 0, -34.0), 20, {"seed": 4})
	Stage.stand(self, Vector3(-46, 0, 34.0), Vector3(46, 0, 34.0), 24, {"seed": 5})
	Stage.stand(self, Vector3(-49.0, 0, -28), Vector3(-49.0, 0, 28), 16, {"seed": 6})
	Stage.stand(self, Vector3(49.0, 0, 28), Vector3(49.0, 0, -28), 16, {"seed": 7})
	Stage.boards(self, Vector3(-45, 0, -32.6), Vector3(45, 0, -32.6), 0.9, 1)
	Stage.boards(self, Vector3(45, 0, 32.6), Vector3(-45, 0, 32.6), 0.9, 2)
	Stage.boards(self, Vector3(-47.4, 0, 28), Vector3(-47.4, 0, -28), 0.9, 0)
	Stage.boards(self, Vector3(47.4, 0, -28), Vector3(47.4, 0, 28), 0.9, 3)
	var pal: Array = []
	for i in 26:
		var an := TAU * i / 26.0
		pal.append(Vector3(cos(an) * rng.randf_range(92, 112), 0, sin(an) * rng.randf_range(76, 92)))
	Stage.trees(self, pal, "palmeira", 4)
	Stage.skyline(self, Vector3(0, 0, -330), 460, 44, 6, 80.0)
	Stage.hills(self, 560.0, 90.0, Color("#8a7f5a"), 5)
	Stage.flags(self, Vector3(-30, 0, -70), Vector3(6, 0, 0), people.map(func(p: Dictionary) -> String: return p["pais"]).slice(0, 10), 16.0)
	for f: Dictionary in fences:
		_build_jump(f)
	_gates()


func _planter(b: Build, p: Vector3, c: Color, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	b.color(Color("#f3f1ea"), 0.6)
	b.box(p + Vector3(0, 0.17, 0), Vector3(1.5, 0.34, 0.42), bs)
	for i in 9:
		var q := bs * Vector3(-0.64 + i * 0.16, 0.42 + 0.05 * sin(i * 2.1), 0.07 * sin(i * 3.7))
		b.color(Color("#3f7a3a"), 0.9)
		b.ball(p + q - Vector3(0, 0.05, 0), 0.115, 7)
		b.color(c, 0.8)
		b.ball(p + q + Vector3(0.02, 0.06, 0.03), 0.062, 6)
		b.ball(p + q + Vector3(-0.05, 0.03, -0.07), 0.055, 6)


func _gates() -> void:
	# partida e chegada: células de tempo
	var b := Build.new()
	for q: Array in [[_at(6.0), _dir_at(6.0)], [_at(plen - (8.0 if cross else 5.0)), _dir_at(plen - 5.0)]]:
		var p: Vector2 = q[0]
		var l := Vector2((q[1] as Vector2).y, -(q[1] as Vector2).x)
		for sg: float in [-1.0, 1.0]:
			var g := p + l * sg * 3.6
			var y := ht2(g)
			b.color(Color("#f4f4f4"), 0.5)
			b.box(Vector3(g.x, y + 0.55, g.y), Vector3(0.3, 1.1, 0.3))
			b.color(Stage.CORAL if sg < 0 else Color("#f4f4f4"), 0.5)
			b.box(Vector3(g.x, y + 1.35, g.y), Vector3(0.34, 0.5, 0.34))
	add_child(b.node())


## Vara listrada: nó próprio, para poder cair.
func _rail(f: Dictionary, c: Vector3, L: float, c1: Color, c2: Color, r := 0.05) -> Node3D:
	var b := Build.new()
	var n := 7
	for i in n:
		b.color(c1 if i % 2 == 0 else c2, 0.35)
		var x0 := -L * 0.5 + L * i / n
		b.cyl(Vector3(x0, 0, 0), Vector3(x0 + L / n, 0, 0), r, 10)
	var no := Node3D.new()
	no.add_child(b.node())
	no.transform = Transform3D(Basis(Vector3.UP, float(f["h"])), c)
	add_child(no)
	return no


func _build_jump(f: Dictionary) -> void:
	var i := int(f["i"])
	var th: Array = [[Color("#0a8f4c"), Color("#ffd23d")], [Color("#e2433a"), Color("#f6f6f4")], [Color("#1f66c8"), Color("#f6f6f4")], [Color("#ff7a2a"), Color("#1c2850")], [Color("#7a3fc0"), Color("#f6f6f4")], [Color("#12a89a"), Color("#f6f6f4")], [Color("#e2433a"), Color("#ffd23d")]][i % 7]
	var p := Vector3(f["p"].x, 0, f["p"].y)
	var bs := Basis(Vector3.UP, float(f["h"]))
	var kind: String = f["kind"]
	var H: float = f["H"]
	var sp: float = f["sp"]
	var b := Build.new()
	b.at(Transform3D(bs, p))
	var planes: Array = [0.0]
	if kind == "o":
		planes = [0.0, sp]
	elif kind == "t":
		planes = [0.0, sp * 0.5, sp]
	elif kind == "a":
		planes = [sp * 0.5]
	for k in planes.size():
		var z: float = planes[k]
		var hh := H
		if kind == "t":
			hh = [0.85, 1.20, 1.55][k]
		elif kind == "a":
			hh = 0.70
		# paraflancos
		for sg: float in [-1.0, 1.0]:
			b.color(Color("#f6f6f4"), 0.45)
			for xx: float in [2.02, 2.72]:
				b.box(Vector3(sg * xx, 0.92 if xx < 2.5 else 0.72, z), Vector3(0.09, 1.84 if xx < 2.5 else 1.44, 0.09))
				b.box(Vector3(sg * xx, 0.04, z), Vector3(0.10, 0.08, 0.62))
			for y: float in [0.30, 0.62, 0.94, 1.26]:
				b.color(th[0] if int(y * 3.2) % 2 == 0 else th[1], 0.45)
				b.box(Vector3(sg * 2.37, y, z), Vector3(0.62, 0.22, 0.04))
			b.color(th[0], 0.45)
			b.ball(Vector3(sg * 2.02, 1.90, z), 0.075, 10)
		if kind == "m":
			continue
		var top_only := k > 0 and kind == "o"
		var n := 1 if top_only else maxi(1, int(hh / 0.34))
		for r in n:
			var y := hh - r * 0.33
			var no := _rail(f, p + bs * Vector3(0, y, z), 3.95, th[0], th[1])
			if r == 0:
				f["rails"].append(no)
	if kind == "m":
		for r in 5:
			for c in 8:
				b.color(Color("#b5523a").darkened(0.12 * float((r * 3 + c * 5) % 3) * 0.5), 0.8)
				b.box(Vector3(-1.72 + c * 0.49 + (0.12 if r % 2 else -0.12), 0.12 + r * 0.232, 0), Vector3(0.475, 0.22, 0.34))
		for c in 7:
			var bb := Build.new()
			bb.color(Color("#f6f2e8"), 0.6)
			bb.box(Vector3.ZERO, Vector3(0.53, 0.22, 0.42))
			var no := bb.node()
			no.transform = Transform3D(bs, p + bs * Vector3(-1.65 + c * 0.55, 1.33, 0))
			add_child(no)
			if c == 3 or c == 2 or c == 4:
				f["rails"].append(no)
	if kind == "a":
		b.color(Color("#f4f4f4"), 0.5)
		b.box(Vector3(0, 0.02, sp + 0.05), Vector3(4.8, 0.04, 0.14))
		b.color(Color("#1f7fd0"), 0.25)
		b.box(Vector3(0, 0.0, sp * 0.5), Vector3(4.7, 0.02, sp))
		Stage.water(self, Vector2(4.7, sp), p + bs * Vector3(0, 0.03, sp * 0.5), {}, 0.4).set_shader_parameter("amp", 0.01)
		(get_child(get_child_count() - 1) as Node3D).rotation.y = float(f["h"])
		b.color(Color("#3f7a3a"), 0.9)
		for c in 12:
			b.ball(Vector3(-2.2 + c * 0.4, 0.22, -0.25), 0.26, 8, Vector3(1, 0.9, 0.7))
	b.at(Transform3D.IDENTITY)
	var fl := [Color("#e23a5a"), Color("#ffd23d"), Color("#f4f4f4"), Color("#c04be0")]
	for sg: float in [-1.0, 1.0]:
		_planter(b, p + bs * Vector3(sg * 3.7, 0, 0.0), fl[(i + (0 if sg < 0 else 1)) % 4], float(f["h"]))
	add_child(b.node())
	_flags(f, 2.02, 2.15)


## Bandeiras: vermelha à direita, branca à esquerda, e o número.
func _flags(f: Dictionary, half: float, top: float) -> void:
	var b := Build.new()
	var p2: Vector2 = f["p"]
	var bs := Basis(Vector3.UP, float(f["h"]))
	b.at(Transform3D(bs, Vector3(p2.x, ht2(p2), p2.y)))
	for sg: float in [-1.0, 1.0]:
		b.color(Color("#f4f4f4"), 0.5)
		b.cyl(Vector3(sg * half, top - 0.5 if not cross else 0.0, 0), Vector3(sg * half, top + 0.35, 0), 0.02, 6)
		b.color(Color("#e2302a") if sg < 0 else Color("#ffffff"), 0.6)
		b.tri(Vector3(sg * half, top + 0.34, 0), Vector3(sg * half, top + 0.06, 0), Vector3(sg * (half + 0.34), top + 0.20, 0))
	add_child(b.node())
	var lb := Stage.label(self, str(int(f["i"]) + 1), Vector3(p2.x, ht2(p2), p2.y) + bs * Vector3(-half - (0.5 if cross else 1.75), 0.62 if not cross else 0.75, -0.30), 0.42, Color.WHITE, Vector3(0, rad_to_deg(float(f["h"])) + 180.0, 0))
	lb.outline_size = 24
	lb.outline_modulate = Color("#1c2850")
	f["label"] = lb


# ------------------------------------------------------------------ cenário do cross

func _field() -> void:
	Stage.sky(self, str(ev["p"].get("hora", "manha")), 40.0)
	var st_ := SurfaceTool.new()
	st_.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := -330.0
	var z0 := -260.0
	var cell := 3.2
	var nx := 206
	var nz := 200
	for j in nz + 1:
		for i in nx + 1:
			var x := x0 + i * cell
			var z := z0 + j * cell
			var e := 0.8
			st_.set_normal(Vector3(ht(x - e, z) - ht(x + e, z), 2.0 * e, ht(x, z - e) - ht(x, z + e)).normalized())
			st_.add_vertex(Vector3(x, ht(x, z), z))
	for j in nz:
		for i in nx:
			var k := j * (nx + 1) + i
			for q: int in [k, k + 1, k + nx + 2, k, k + nx + 2, k + nx + 1]:
				st_.add_index(q)
	var mi := MeshInstance3D.new()
	mi.mesh = st_.commit()
	mi.material_override = Stage.floor_mat("mato")
	add_child(mi)
	# pista aparada um pouco mais clara
	_ribbon(-3.4, 3.4, 0.035, Stage.floor_mat("grama", {"col": Color("#6a9a48"), "col2": Color("#76a653")}))
	Stage.water(self, Vector2(40, 40), Vector3(POND.x * mir, POND.y + 0.05, POND.z), {}, 0.5)
	for f: Dictionary in fences:
		_build_cross(f)
	_gates()
	# bosque: árvores longe da linha
	var tr: Array = []
	var bu: Array = []
	var tries := 0
	while tr.size() < 620 and tries < 9000:
		tries += 1
		var q := Vector2(rng.randf_range(-300, 220), rng.randf_range(-150, 300))
		if noise.get_noise_2d(q.x * 1.7 + 300.0, q.y * 1.7) < -0.12 and tries < 8000:
			continue
		var dmin := 1e9
		for i in range(0, path.size(), 10):
			dmin = minf(dmin, path[i].distance_squared_to(q))
		if dmin < 150.0 or q.distance_to(Vector2(POND.x * mir, POND.z)) < 30.0:
			continue
		tr.append(Vector3(q.x, ht2(q) - 0.1, q.y))
	Stage.trees(self, tr, "arvore", 3)
	# público de pé atrás das cordas, perto dos obstáculos
	var seats: Array = []
	var rope := Build.new()
	rope.color(Color("#f2f2ee"), 0.7)
	for f: Dictionary in fences:
		var d: Vector2 = f["d"]
		var l: Vector2 = f["l"]
		for sg: float in [-1.0, 1.0]:
			var pv := Vector3.INF
			for k in 13:
				var c: Vector2 = (f["p"] as Vector2) + l * sg * (8.5 + 0.10 * absf(k - 6.0)) + d * ((k - 6) * 2.0)
				if f["kind"] in ["ag", "sa"] and c.distance_to(Vector2(POND.x * mir, POND.z)) < 18.5:
					pv = Vector3.INF
					continue
				var g := Vector3(c.x, ht2(c), c.y)
				rope.cyl(g, g + Vector3.UP * 0.95, 0.02, 5)
				if pv != Vector3.INF:
					rope.cyl(pv + Vector3.UP * 0.92, g + Vector3.UP * 0.92, 0.012, 4)
				pv = g
				for r in 2:
					if rng.randf() < 0.75:
						var e := c + l * sg * (0.9 + r * 0.8) + d * rng.randf_range(-0.5, 0.5)
						var fw := -l * sg
						seats.append(Transform3D(Basis(Vector3.UP, atan2(fw.x, fw.y)), Vector3(e.x, ht2(e), e.y)))
	add_child(rope.node())
	Stage.crowd(self, seats, 1.0, 3, true)
	Stage.hills(self, 620.0, 110.0, Color("#5f7a48"), 5)


## Faixa ao longo da linha ideal, colada no terreno.
func _ribbon(a0: float, a1: float, y: float, mat: Material) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int(plen / 1.5)
	var m := 4
	for i in n + 1:
		var q := _at(i * 1.5)
		var d := _dir_at(i * 1.5)
		var l := Vector2(d.y, -d.x)
		for k in m + 1:
			var c := q + l * lerpf(a0, a1, k / float(m)) * (1.0 + 0.12 * sin(i * 0.7 + k))
			s.set_normal(Vector3(ht(c.x - 0.8, c.y) - ht(c.x + 0.8, c.y), 1.6, ht(c.x, c.y - 0.8) - ht(c.x, c.y + 0.8)).normalized())
			s.add_vertex(Vector3(c.x, _mesh_ht(c) + y, c.y))
	for i in n:
		for k in m:
			var o := i * (m + 1) + k
			for q: int in [o, o + m + 1, o + m + 2, o, o + m + 2, o + 1]:
				s.add_index(q)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mat is ShaderMaterial or mat is BaseMaterial3D:
		add_child(mi)


## Altura da malha do terreno (interpolada na grade de 3,2 m), um pouco diferente da função exata.
func _mesh_ht(c: Vector2) -> float:
	var gx := (c.x + 330.0) / 3.2
	var gz := (c.y + 260.0) / 3.2
	var i := floorf(gx)
	var j := floorf(gz)
	var fx := gx - i
	var fz := gz - j
	var X0 := -330.0 + i * 3.2
	var Z0 := -260.0 + j * 3.2
	var a_ := ht(X0, Z0)
	var c_ := ht(X0 + 3.2, Z0 + 3.2)
	if fx > fz:
		return a_ + (ht(X0 + 3.2, Z0) - a_) * fx + (c_ - ht(X0 + 3.2, Z0)) * fz
	return a_ + (ht(X0, Z0 + 3.2) - a_) * fz + (c_ - ht(X0, Z0 + 3.2)) * fx


func _log(b: Build, p: Vector3, L: float, r: float) -> void:
	b.color(Color("#7a5a3c"), 0.95)
	b.tube([p + Vector3(-L * 0.5, 0, 0), p + Vector3(-L * 0.2, 0.02, 0.02), p + Vector3(L * 0.2, -0.01, -0.02), p + Vector3(L * 0.5, 0.01, 0)], [r, r * 1.05, r * 0.97, r * 1.02], 14)
	b.color(Color("#c9a87a"), 0.9)
	for sg: float in [-1.0, 1.0]:
		b.cyl(p + Vector3(sg * L * 0.5, 0, 0), p + Vector3(sg * (L * 0.5 + 0.015), 0, 0), r * 0.86, 14)


func _build_cross(f: Dictionary) -> void:
	var p2: Vector2 = f["p"]
	var p := Vector3(p2.x, ht2(p2), p2.y)
	var bs := Basis(Vector3.UP, float(f["h"]))
	var b := Build.new()
	b.at(Transform3D(bs, p))
	var sp: float = f["sp"]
	var w: float = float(f["w"]) + 0.4
	var green := Color("#3c6a30")
	match str(f["kind"]):
		"tr", "ag", "sa":
			var r := 0.40 if f["kind"] == "tr" else 0.27
			if f["kind"] == "tr":
				_log(b, Vector3(0, 0.62, r), w * 2.0, r)
				for sg: float in [-1.0, 1.0]:
					_log(b, Vector3(sg * w * 0.62, 0.12, r), 0.9, 0.22)
			else:
				_log(b, Vector3(0, 0.46, r), w * 2.0, r)
				b.color(Color("#6b4e34"), 0.95)
				b.box(Vector3(0, 0.10, r), Vector3(w * 2.0, 0.42, 0.5))
		"se":
			b.color(Color("#8a6a48"), 0.9)
			b.box(Vector3(0, 0.40, sp * 0.5), Vector3(w * 2.0, 0.80, sp))
			for i in 90:
				b.color(green.lightened(rng.randf_range(0.0, 0.16)), 0.95)
				b.ball(Vector3(rng.randf_range(-w, w), 0.92 + rng.randf_range(-0.12, 0.14), rng.randf_range(0.05, sp - 0.05)), rng.randf_range(0.13, 0.22), 6)
		"me":
			b.color(Color("#a9784a"), 0.8)
			for i in 7:
				b.box(Vector3(0, 0.98 + 0.03 * i, sp * (i + 0.5) / 7.0), Vector3(w * 2.0, 0.07, sp / 7.0 - 0.02))
			b.color(Color("#5e4128"), 0.9)
			for sg: float in [-1.0, 1.0]:
				b.box(Vector3(sg * (w - 0.2), 0.48, sp * 0.5), Vector3(0.18, 0.96, sp * 0.86))
			b.box(Vector3(0, 0.55, 0.10), Vector3(w * 2.0 - 0.4, 0.62, 0.06))
			for i in 9:
				b.color([Color("#e23a5a"), Color("#ffd23d"), Color("#f4f4f4")][i % 3], 0.8)
				b.ball(Vector3(-w + 0.4 + i * (w * 2.0 - 0.8) / 8.0, 0.18, -0.18), 0.15, 7)
		"va":
			b.color(Color("#4a3522"), 1.0)
			b.box(Vector3(0, 0.02, sp * 0.5), Vector3(w * 2.0, 0.06, sp))
			_log(b, Vector3(0, 0.12, -0.05), w * 2.0, 0.15)
			_log(b, Vector3(0, 0.12, sp + 0.05), w * 2.0, 0.15)
			_log(b, Vector3(0, 0.62, sp * 0.5), w * 2.0 + 0.5, 0.15)
			for sg: float in [-1.0, 1.0]:
				b.color(Color("#5e4128"), 0.9)
				b.box(Vector3(sg * (w + 0.1), 0.35, sp * 0.5), Vector3(0.2, 0.8, 0.2))
		"ca", "ba":
			b.color(Color("#5e4128"), 0.9)
			b.box(Vector3(0, 0.42, sp * 0.5), Vector3(w * 2.0, 0.84, sp))
			for i in 60:
				b.color(green.lightened(rng.randf_range(0.0, 0.16)), 0.95)
				b.ball(Vector3(rng.randf_range(-w, w), 0.94 + rng.randf_range(-0.10, 0.14), rng.randf_range(0.05, sp - 0.05)), rng.randf_range(0.12, 0.20), 6)
			b.color([Color("#e2433a"), Color("#1f66c8")][int(f["i"]) % 2], 0.6)
			for sg: float in [-1.0, 1.0]:
				b.prism(PackedVector2Array([Vector2(sg * w, 0), Vector2(sg * (w + 0.55), 0), Vector2(sg * w, 1.55)]) if sg > 0 else PackedVector2Array([Vector2(-w, 0), Vector2(-w, 1.55), Vector2(-w - 0.55, 0)]), 0.0, sp)
	add_child(b.node())
	_flags(f, w + 0.15, 1.5)


# ------------------------------------------------------------------ volta

func _to_start() -> void:
	ps = 0.0
	pos = path[0]
	var d := _dir_at(1.0)
	h = atan2(d.x, d.y)
	v = 0.0
	st = "espera"
	running = false
	clock = 0.0
	hs.set_gait("parado")
	hy = ht2(pos)


func _play() -> void:
	if cross:
		hud.say("Cross-country", "Tempo ideal: %s. Refugo custa 20 pontos" % Sport.fmt_time(allowed, 0), Hud.GOLD, 2.4)
	else:
		hud.say("Pista de saltos", "Tempo concedido: %d s. Vara no chão custa 4 pontos" % int(allowed), Hud.GOLD, 2.4)
	st = "galope"
	want = 9.6 if cross else 6.2
	v = 3.0
	Sfx.play("sino", 0.8)


func _tick(dt: float) -> void:
	st_t += dt
	press_t += dt
	if running and st != "fim":
		clock += dt
	match st:
		"galope": _ride(dt)
		"salto": _fly(dt)
		"refugo": _refusal(dt)
		"fim": _finish_run(dt)
	_fall_rails(dt)
	_place(dt)
	_camera(dt)
	_guide()


func _fence_next() -> Dictionary:
	return fences[course[nextf]] if nextf < course.size() else {}


## Limite de giro (rad/s) pela velocidade: raio menor quando reunido.
func _max_turn() -> float:
	return clampf(v / (4.2 + maxf(0.0, v - 5.0) * 1.9), 0.0, 1.25) if not cross else clampf(v / (6.5 + maxf(0.0, v - 7.0) * 2.4), 0.0, 1.0)


func _ride(dt: float) -> void:
	# ritmo
	var lo := 6.0 if cross else 4.9
	var hi := 12.6 if cross else 8.6
	want = clampf(want + Ctl.dir.y * dt * (3.4 if cross else 2.2), lo, hi)
	var top := want
	if cross:
		var use := 0.0
		if v > 9.6:
			use = (v - 9.6) * 0.0085
		stam = clampf(stam - use * dt + (0.010 * dt if v < 9.2 else 0.0), 0, 1)
		top = minf(want, lerpf(9.0, 12.6, smoothstep(0.0, 0.25, stam)))
		var g := _slope()
		top -= clampf(g * 7.0, -0.6, 1.6)
		if _wet(pos):
			top = minf(top, 7.2)
			if int(t * 6.0) != int((t - dt) * 6.0):
				Fx.at(splash, Vector3(pos.x, POND.y + 0.1, pos.y), Vector3.UP)
				Sfx.play("mergulho", 0.25, 1.5)
	v = move_toward(v, top, dt * (3.2 if v > top else 2.4))
	# guia: puxa para a linha ideal quando o jogador não vira
	_track()
	var f := _fence_next()
	var auto := 0.0
	var aim := _at(ps + clampf(v * 0.75, 4.0, 8.5))
	var td := aim - pos
	auto = clampf(angle_difference(h, atan2(td.x, td.y)) * 3.2, -1.0, 1.0)
	var k := byd(1.0, 0.92, 0.72)
	var inp := -Ctl.dir.x
	var goal := auto * k if absf(inp) < 0.12 else inp
	if absf(inp) >= 0.12 and dif == 0:
		goal = clampf(inp + auto * 0.4, -1, 1)
	turn = lerpf(turn, goal, 1.0 - exp(-dt * 6.5))
	h += turn * _max_turn() * dt
	v -= absf(turn) * _max_turn() * dt * 0.35
	var d := Vector2(sin(h), cos(h))
	pos += d * v * dt
	if not cross:
		pos.x = clampf(pos.x, -43.6, 43.6)
		pos.y = clampf(pos.y, -28.6, 28.6)
	if not running and ps > 6.0:
		running = true
		Sfx.play("bipe", 0.6)
	if f.is_empty():
		if ps >= plen - (8.0 if cross else 5.0):
			running = false
			st = "fim"
			st_t = 0.0
			_end_round()
		return
	# aproximação
	if Ctl.hit("a"):
		pressed = true
		press_t = 0.0
	var rel := pos - (f["p"] as Vector2)
	var dist := -rel.dot(f["d"])
	var lat := rel.dot(f["l"])
	var ang := absf(angle_difference(h, float(f["h"])))
	if dist > 26.0 or dist < -1.0 or ang > 1.0:
		pressed = false
		if dist < -1.0 and dist > -6.0 and absf(lat) < 14.0 and ang < 1.2:
			_disobey("Passou por fora")
		return
	if absf(lat) > float(f["w"]) + 0.2 and dist < 0.3:
		_disobey("Passou por fora")
		return
	var best := _ideal(f)
	if pressed and press_t < 0.05 and dist < best + 5.0 + v * 0.15:
		_takeoff(f, dist, lat, ang, true)
	elif dist < maxf(0.35, best - v * 0.17):
		_takeoff(f, dist, lat, ang, false)


## Distância certa da batida antes do obstáculo.
func _ideal(f: Dictionary) -> float:
	return (1.75 if not cross else 2.1) + (v - (6.0 if not cross else 9.0)) * 0.14 + (0.35 if f["kind"] == "a" else 0.0)


func _slope() -> float:
	var d := Vector2(sin(h), cos(h))
	return (ht2(pos + d * 1.2) - ht2(pos - d * 1.2)) / 2.4


func _track() -> void:
	var bi := int(ps / DS)
	var bd := 1e9
	var top := path.size() - 1
	var f := _fence_next()
	if not f.is_empty():
		top = mini(top, int(float(f["s"]) / DS) + 3)
	var b0 := bi
	for i in range(maxi(b0 - 4, 0), mini(b0 + 44, top) + 1):
		var e := path[i].distance_squared_to(pos) + absf(i - b0) * 0.02
		if e < bd:
			bd = e
			bi = i
	ps = bi * DS


func _takeoff(f: Dictionary, dist: float, lat: float, ang: float, asked: bool) -> void:
	pressed = false
	var best := _ideal(f)
	var e := (dist - best) / maxf(v, 4.0)          # erro em segundos: + cedo
	var et := clampf((absf(e) - 0.045) / byd(0.30, 0.25, 0.21), 0, 1)
	if not asked:
		et = 0.80
	var vb: Array = f["vb"]
	var ev_ := clampf(maxf(float(vb[0]) - v, v - float(vb[1])) / (1.6 if not cross else 2.6), 0, 1)
	var ea := clampf((ang - 0.16) / 0.7, 0, 1) + clampf((absf(lat) - 0.9) / 1.6, 0, 1) * 0.4
	var q := 1.0 - 0.72 * et - 0.42 * ev_ - 0.40 * ea
	if cross:
		q -= 0.15 * (1.0 - smoothstep(0.0, 0.25, stam))
	last_q = {"e": e, "v": v, "vb": vb, "q": q}
	# recusa: chegou muito mal
	var ref := q < (0.10 if asked else 0.02) or (v < 4.4 and not cross) or ang > 0.75
	if not ref and not asked and rng.randf() < byd(0.10, 0.22, 0.34):
		ref = true
	if ref:
		_disobey("Refugou!")
		return
	var sp := float(f["sp"])
	var land := (1.9 if not cross else 2.6) + maxf(0.0, best - dist) * 0.2
	var L := dist + sp + land
	var Hj := maxf(0.42, float(f["H"]) - 0.42 + sp * 0.05) + 0.10 * clampf(q, 0, 1)
	var fault := false
	var touch := false
	if not cross:
		if q < byd(0.34, 0.42, 0.50):
			fault = true
		elif q < byd(0.50, 0.60, 0.70):
			touch = true
			fault = rng.randf() < 0.30
	else:
		touch = q < 0.45
	var y0 := ht2(pos)
	var ld := pos + Vector2(sin(h), cos(h)) * L
	J = {"f": f, "L": L, "T": L / maxf(v * 0.96, 4.6), "H": Hj * (0.88 if fault else 1.0), "p0": pos, "y0": y0, "y1": ht2(ld), "d": Vector2(sin(h), cos(h)), "fault": fault, "touch": touch, "q": q, "at": dist, "hitd": false, "e": e}
	st = "salto"
	st_t = 0.0
	Sfx.play("vento_passa", 0.35, 0.9)
	Ctl.rumble(0.2, 0.3, 0.1)
	var w := Vector3(pos.x, ht2(pos) + 0.1, pos.y)
	Fx.at(dust, w, Vector3.UP)
	var tx := "PERFEITO" if q > 0.88 else ("BOM" if q > 0.62 else ("CEDO" if e > 0.0 else "TARDE"))
	if q <= 0.62 and ev_ > et:
		tx = "LENTO" if v < float(vb[0]) else "RÁPIDO"
	hud.pop(tx, Hud.TEAL if q > 0.88 else (Hud.GOLD if q > 0.62 else Hud.CORAL), Vector2(hud.W * 0.5 + 250, hud.H - 300))
	note("salto %d %s q=%.2f e=%.2f v=%.1f lat=%.1f ang=%.2f %s" % [int(f["n"]), f["kind"], q, e, v, lat, ang, "FALTA" if fault else ""])


func _fly(dt: float) -> void:
	var T: float = J["T"]
	var u := clampf(st_t / T, 0, 1)
	pos = (J["p0"] as Vector2) + (J["d"] as Vector2) * float(J["L"]) * u
	hs.jump = u
	var slope := (4.0 * float(J["H"]) * (1.0 - 2.0 * u) + float(J["y1"]) - float(J["y0"])) / float(J["L"])
	hs.jump_pitch = rad_to_deg(atan(slope)) * 0.78
	hy = lerpf(J["y0"], J["y1"], u) + 4.0 * float(J["H"]) * u * (1.0 - u)
	var f: Dictionary = J["f"]
	if not bool(J["hitd"]):
		var bk: bool = bool(J["fault"]) and f["rails"].size() > 1 and float(J["e"]) > 0.0
		var when := (float(J["at"]) + (float(f["sp"]) if bk else 0.0) + 0.4) / float(J["L"])
		if u >= when:
			J["hitd"] = true
			if bool(J["fault"]):
				_knock(f, bk)
			elif bool(J["touch"]):
				Sfx.play("barra", 0.35, 1.3)
				if not cross and f["kind"] != "a":
					hud.pop("Tocou, mas ficou!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.36))
				Sfx.aww(0.4)
	if u >= 1.0:
		hs.jump = -1.0
		st = "galope"
		v = maxf(v - (0.5 if float(J["q"]) > 0.6 else 1.3), 4.8 if not cross else 6.4)
		_track()
		ps = maxf(ps, float(f["s"]) + float(f["sp"]) + 1.0)
		f["done"] = true
		nextf += 1
		cam.shake = maxf(cam.shake, 0.18)
		Fx.at(dust, Vector3(pos.x, ht2(pos) + 0.1, pos.y), Vector3.UP)
		if _wet(pos):
			Fx.at(splash, Vector3(pos.x, POND.y + 0.2, pos.y), Vector3.UP)
			Sfx.play("mergulho", 0.8)
		else:
			Sfx.play("queda", 0.35, 1.2)
		if bool(J["fault"]) and f["kind"] == "a":
			Fx.at(splash, Vector3(pos.x, 0.1, pos.y) - Vector3(sin(h), 0, cos(h)) * 1.0, Vector3.UP)
		if not bool(J["fault"]):
			cheer(0.35 + 0.35 * clampf(float(J["q"]), 0, 1))
		_track()


func _knock(f: Dictionary, back: bool) -> void:
	faults += 4
	hype_base = 0.2
	Sfx.aww(0.7)
	Ctl.rumble(0.7, 0.5, 0.25)
	if f["kind"] == "a":
		hud.say("Pé na água", "4 pontos perdidos", Hud.CORAL, 1.5)
		Sfx.play("mergulho", 0.6)
	else:
		hud.say("Derrubou a vara" if f["kind"] != "m" else "Derrubou o muro", "4 pontos perdidos", Hud.CORAL, 1.5)
		Sfx.play("trave", 0.8, 0.8)
		var rs: Array = f["rails"]
		var pick: Array = rs if f["kind"] == "m" else [rs[-1] if back else rs[0]]
		if f["kind"] == "t":
			pick = [rs[-1]]
		for r: Node3D in pick:
			var d: Vector2 = J["d"]
			falling.append({"n": r, "v": Vector3(d.x, 0, d.y) * rng.randf_range(1.2, 2.4) + Vector3(0, rng.randf_range(0.2, 0.9), 0), "w": Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.8, 0.8), rng.randf_range(-1.6, 1.6)), "b": 0})
	J["fault"] = true


func _fall_rails(dt: float) -> void:
	for i in range(falling.size() - 1, -1, -1):
		var q: Dictionary = falling[i]
		var n: Node3D = q["n"]
		q["v"] += Vector3(0, -9.8 * dt, 0)
		n.position += q["v"] * dt
		var w: Vector3 = q["w"]
		if w.length() > 0.01:
			n.global_basis = Basis(w.normalized(), w.length() * dt) * n.global_basis
		var gy := ht(n.position.x, n.position.z) + 0.06
		if n.position.y < gy:
			n.position.y = gy
			q["b"] = int(q["b"]) + 1
			q["v"] = Vector3(q["v"].x * 0.5, -q["v"].y * 0.32, q["v"].z * 0.5)
			q["w"] = Vector3(0, w.y * 0.4, 0)
			# deita no chão
			var e := n.global_basis.get_euler()
			n.global_basis = Basis(Vector3.UP, e.y)
			Sfx.play("barra", 0.5 / float(q["b"]), 0.8)
			if int(q["b"]) > 4:
				falling.remove_at(i)


func _disobey(why: String) -> void:
	refus += 1
	st = "refugo"
	st_t = 0.0
	J = {"v": v}
	Sfx.aww(0.9)
	Ctl.rumble(0.8, 0.5, 0.3)
	faults += 20 if cross else 4
	note("desobediência: " + why)
	var lim := 3 if cross else 2
	if refus >= lim:
		out = true
		hud.say("Eliminado", "%d desobediências" % lim, Hud.CORAL, 2.6)
	else:
		hud.say(why, "%d pontos perdidos. Tente de novo" % (20 if cross else 4), Hud.CORAL, 1.8)


func _refusal(dt: float) -> void:
	var f := _fence_next()
	if st_t < 0.75:
		v = move_toward(v, 0.0, dt * 14.0)
		hs.refuse = smoothstep(0.0, 0.25, st_t)
		var d := Vector2(sin(h), cos(h))
		if (pos + d * v * dt - (f["p"] as Vector2)).dot(f["d"]) < -0.9 or absf((pos - (f["p"] as Vector2)).dot(f["l"])) > float(f["w"]):
			pos += d * v * dt
		else:
			v = 0.0
	elif st_t < 1.8:
		v = 0.0
		hs.refuse = 1.0 - smoothstep(0.75, 1.2, st_t)
	else:
		hs.refuse = 0.0
		if out:
			st = "fim"
			st_t = 0.0
			_end_round()
			return
		# volta para a linha e tenta outra vez
		ps = maxf(float(f["s"]) - (26.0 if cross else 17.0), 0.0)
		pos = _at(ps)
		var d := _dir_at(ps)
		h = atan2(d.x, d.y)
		v = 4.0 if not cross else 6.0
		want = 6.2 if not cross else 8.6
		turn = 0.0
		pressed = false
		clock += 4.0 if not cross else 6.0
		st = "galope"
		cam.cut(_cam_pos(), Vector3(pos.x, ht2(pos) + 1.7, pos.y), 48)


func _end_round() -> void:
	var tf := 0
	if not cross:
		tf = int(ceilf(maxf(0.0, clock - allowed)))
	Sfx.play("buzina", 0.5)
	if out:
		after(2.0, func() -> void: finish(_table(), 2.0))
		return
	var tot := faults + tf
	if cross:
		var lt := maxf(0.0, clock - allowed)
		var s := dress + faults + snappedf(lt * 0.4, 0.1)
		hud.say("Percurso limpo!" if faults == 0 and lt <= 0.0 else "Fim do percurso", "Total: %s pontos perdidos" % Sport.num(s, 1), Hud.TEAL if faults == 0 else Hud.GOLD, 2.6)
		cheer(1.0 if faults == 0 else 0.6)
		after(2.8, func() -> void: finish(_table(), 2.0))
		return
	if rnd == 1:
		res1 = {"f": tot, "t": clock}
		var zer := rivals.filter(func(r: Dictionary) -> bool: return int(r["f"]) == 0 and r != rivals[me]).size()
		if tot == 0 and zer > 0:
			hud.say("Zero ponto!", "%d no desempate. Agora vale o relógio" % (zer + 1), Hud.TEAL, 3.0)
			cheer(1.0)
			after(3.2, _start_jump_off)
			return
		hud.say("Zero ponto!" if tot == 0 else "%d pontos perdidos" % tot, Sport.fmt_time(clock) + " s", Hud.TEAL if tot == 0 else Hud.GOLD, 2.6)
		cheer(1.0 if tot == 0 else 0.5)
	else:
		hud.say("Zero no desempate!" if tot == 0 else "%d pontos no desempate" % tot, Sport.fmt_time(clock) + " s", Hud.TEAL if tot == 0 else Hud.GOLD, 2.6)
		cheer(1.0 if tot == 0 else 0.6)
	after(2.8, func() -> void: finish(_table(), 2.0))


func _start_jump_off() -> void:
	if phase != "play":
		return
	rnd = 2
	faults = 0
	refus = 0
	for i in fences.size():
		fences[i]["label"].visible = i in JUMP_OFF
	_course_line(JUMP_OFF)
	for k in JUMP_OFF.size():
		(fences[JUMP_OFF[k]]["label"] as Label3D).text = str(k + 1)
	for i in people.size():
		rivals[i]["t2"] = snappedf(plen / (6.55 + 0.55 * float(rivals[i]["w"]) + rng.randfn(0.0, 0.12)), 0.01)
	_to_start()
	st = "galope"
	want = 6.8
	v = 3.5
	hud.say("Desempate", "Sem erro e no menor tempo", Hud.GOLD, 2.2)
	Sfx.play("sino", 0.8)
	cam.cut(_cam_pos(), Vector3(pos.x, 1.7, pos.y), 48)


func _finish_run(dt: float) -> void:
	v = move_toward(v, 2.2 if not out else 0.0, dt * 2.2)
	var d := Vector2(sin(h), cos(h))
	turn = lerpf(turn, 0.75, 1.0 - exp(-dt * 2.0))
	h += turn * clampf(v / 6.0, 0, 0.8) * dt
	pos += d * v * dt
	if not cross:
		pos.x = clampf(pos.x, -43.0, 43.0)
		pos.y = clampf(pos.y, -28.0, 28.0)


func _hoof(_i: int) -> void:
	if t - gallop_t > 0.05:
		gallop_t = t
		var wet := _wet(pos)
		Sfx.play("passo" if not wet else "bracada", 0.22 + 0.02 * v, 0.62 + rng.randf() * 0.12)


func _place(dt: float) -> void:
	if st in ["galope", "refugo", "fim", "espera"]:
		hy = lerpf(hy, ht2(pos), 1.0 - exp(-dt * 18.0)) if dt > 0.0 else ht2(pos)
	var g := "galope"
	if v < 0.15:
		g = "parado"
	elif v < 2.3:
		g = "passo"
	elif v < 3.9 and st == "fim":
		g = "trote"
	elif v > 8.8:
		g = "corrida"
	hs.set_gait(g)
	if absf(turn) > 0.35 and st == "galope":
		hs.lead = signf(turn)
	hs.bend = clampf(turn, -1, 1) * 0.8
	var pit := 0.0
	if cross and st != "salto":
		pit = atan(_slope())
	hs.position = Vector3(pos.x, hy, pos.y)
	hs.rotation = Vector3(-pit * 0.85, h, 0)
	hs.step(dt, v if st != "salto" else 0.01 + v * 0.0)
	var js := sin(PI * clampf(hs.jump, 0, 1)) if hs.jump >= 0.0 else 0.0
	var two := smoothstep(4.0, 6.0, v) * (0.38 if not cross else 0.62)
	hs.seat(a, two + (0.95 - two) * js, two * 0.62 + (0.80 - two * 0.62) * js, js, -turn * 6.0)


# ------------------------------------------------------------------ câmera e linha

func _cam_pos() -> Vector3:
	var d := Vector2(sin(h), cos(h))
	var l := Vector2(d.y, -d.x)
	var back := 6.6 if not cross else 8.0
	var c := pos - d * back + l * (2.3 + (1.6 * sin(PI * hs.jump) if hs.jump > 0.0 else 0.0))
	return Vector3(c.x, maxf(ht2(c), ht2(pos)) + 3.35, c.y)


func _camera(_dt: float) -> void:
	var d := Vector2(sin(h), cos(h))
	var ld := pos + d * 5.0
	if st == "fim":
		var an := h + 2.3 + st_t * 0.12
		var c := pos + Vector2(sin(an), cos(an)) * 6.2
		cam.to(Vector3(c.x, ht2(c) + 2.3, c.y), Vector3(pos.x, hy + 1.6, pos.y), 38, 2.5)
		return
	cam.to(_cam_pos() + Vector3(0, (hy - ht2(pos)) * 0.45, 0), Vector3(ld.x, lerpf(ht2(ld), hy, 0.5) + 1.35, ld.y), 48.0 + clampf((v - 6.0) * 1.2, 0, 7), 7.0)


func _intro_cam(u: float) -> void:
	var c := Vector3(pos.x, ht2(pos), pos.y)
	if hs != null and phase == "intro":
		hs.set_gait("parado")
		_place(1.0 / 60.0)
	if u < 0.5:
		var w := u * 2.0
		if cross:
			cam.to(c + Vector3(lerpf(30, 16, w) * mir, 13 - 4 * w, lerpf(-34, -18, w)), c + Vector3(-6 * mir, 0, 30), 52, 3.0)
		else:
			cam.to(Vector3(lerpf(-40, -16, w) * mir, 17 - 4 * w, lerpf(24, 27, w)), Vector3(4 * mir, 0, -4), 50, 3.0)
	else:
		var w := u * 2.0 - 1.0
		var an := h + lerpf(1.1, 0.35, w)
		cam.to(c + Vector3(sin(an) * 5.6, 1.9, cos(an) * 5.6), c + Vector3(0, 1.55, 0), 34, 6.0)


## Setas no chão até o obstáculo e a faixa da batida.
func _guide() -> void:
	gim.clear_surfaces()
	var f := _fence_next()
	if st != "galope" or f.is_empty():
		return
	gim.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var end := float(f["s"]) - 3.4
	var q := ceilf((ps + 5.0) / 2.4) * 2.4
	var n := 0
	while q < end and n < 14:
		var p := _at(q)
		var d := _dir_at(q)
		var l := Vector2(d.y, -d.x)
		var al := (1.0 - n / 14.0) * 0.55
		_chev(p, d, l, Color(1, 1, 1, al))
		q += 2.4
		n += 1
	# faixa verde: lugar certo para saltar
	var best := _ideal(f)
	var d: Vector2 = f["d"]
	var l: Vector2 = f["l"]
	var vb: Array = f["vb"]
	var okv := v >= float(vb[0]) and v <= float(vb[1])
	var c := (f["p"] as Vector2) - d * best
	var z := v * 0.11
	_quad(c - d * z, c + d * z, l * 1.3, Color(Hud.TEAL if okv else Hud.GOLD, 0.50))
	gim.surface_end()


func _gy(p: Vector2) -> Vector3:
	return Vector3(p.x, (_mesh_ht(p) if cross else 0.0) + 0.06, p.y)


func _quad(a0: Vector2, a1: Vector2, l: Vector2, c: Color) -> void:
	for p: Vector2 in [a0 - l, a0 + l, a1 + l, a0 - l, a1 + l, a1 - l]:
		gim.surface_set_color(c)
		gim.surface_add_vertex(_gy(p))


func _chev(p: Vector2, d: Vector2, l: Vector2, c: Color) -> void:
	for sg: float in [-1.0, 1.0]:
		for q: Vector2 in [p + d * 0.45, p + d * 0.10, p + l * sg * 0.55 - d * 0.35, p + d * 0.45, p + l * sg * 0.55 - d * 0.35, p + l * sg * 0.55]:
			gim.surface_set_color(c)
			gim.surface_add_vertex(_gy(q))


# ------------------------------------------------------------------ resultado e tela

func _table() -> Array:
	var rows: Array = []
	for i in people.size():
		var r: Dictionary = rivals[i]
		var val := 0.0
		var tx := ""
		if cross:
			val = float(r["tot"])
			if i == me:
				val = dress + faults + snappedf(maxf(0.0, clock - allowed) * 0.4, 0.1)
				if out:
					val = 999.0
			tx = Sport.num(val, 1) if val < 900.0 else "Elim."
		else:
			var f1 := int(r["f"])
			var t1 := float(r["t"])
			var f2 := int(r["f2"])
			var t2 := float(r["t2"])
			if i == me:
				if rnd == 1:
					f1 = faults + int(ceilf(maxf(0.0, clock - allowed)))
					t1 = clock
					if out:
						f1 = 900
				else:
					f1 = 0
					t1 = float(res1["t"])
					f2 = faults if not out else 90
					t2 = clock
			var jo := rnd == 2 and f1 == 0
			val = f1 * 1000.0 + (f2 * 10.0 + t2 * 0.01 if jo else t1 * 0.1 + 990.0 * float(rnd == 2 and f1 == 0))
			if f1 >= 900:
				tx = "Elim."
			elif jo:
				tx = "0/%d  %s" % [f2, Sport.num(t2)]
			else:
				tx = "%d  %s" % [f1, Sport.num(t1)]
		rows.append({"p": people[i], "valor": val, "txt": tx})
	return rank(rows, true)


func _hud(hd: Hud) -> void:
	if phase == "intro":
		return
	var lim := allowed
	if cross:
		hd.clock(Sport.fmt_time(clock, 1), "Ideal %s" % Sport.fmt_time(allowed, 0))
	else:
		hd.clock(Sport.num(clock, 1), ("Desempate" if rnd == 2 else "Concedido %d s" % int(lim)))
	var pts := faults + (int(ceilf(maxf(0.0, clock - lim))) if not cross else 0)
	hd.name_card(P(), str(pts) if not cross else Sport.num(dress + faults + snappedf(maxf(0.0, clock - lim) * 0.4, 0.1), 1), "com " + str(hnames[me]))
	if st == "fim":
		hd.board(str(ev["prova"]), _table())
		return
	var f := _fence_next()
	hd.text(Vector2(hd.W - 60, 172), "Obstáculo %d de %d" % [mini(nextf + 1, course.size()), course.size()], 24, Hud.WHITE, "texto_forte", 1, 5)
	# ritmo com a faixa boa do próximo obstáculo
	var lo := 4.5 if not cross else 5.0
	var hi := 9.0 if not cross else 13.0
	var gd := Vector2(-1, -1)
	if not f.is_empty():
		var vb: Array = f["vb"]
		gd = Vector2(remap(float(vb[0]), lo, hi, 0, 1), remap(float(vb[1]), lo, hi, 0, 1))
	hd.bar(Rect2(hd.W * 0.5 - 170, hd.H - 112, 340, 16), remap(v, lo, hi, 0, 1), Hud.TEAL, Vector2(0, 1) if gd.x < 0.0 else Vector2(0, 0), gd, "Ritmo  %d m/min" % int(v * 60.0))
	if cross:
		hd.bar(Rect2(hd.W * 0.5 + 200, hd.H - 112, 170, 16), stam, Hud.TEAL if stam > 0.25 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Fôlego")
	if st == "galope" and not f.is_empty():
		var rel := (pos - (f["p"] as Vector2))
		var dist := -rel.dot(f["d"])
		if dist > 0.0 and dist < 26.0 and absf(rel.dot(f["l"])) < 7.0:
			var e := (dist - _ideal(f)) / maxf(v, 4.0)
			hd.ring(1.0 - e / 1.3, absf(e) < 0.10, "a", "Salte", Vector2(hd.W * 0.5 + 250, hd.H - 300))
	hd.hint("{left}{right} direção  ·  {up}{down} ritmo  ·  {a} salta", hd.H - 50, 24)


func _bot(_dt: float) -> void:
	Ctl.bot_btn["a"] = false
	Ctl.bot_dir = Vector2.ZERO
	var f := _fence_next()
	if st != "galope" or f.is_empty():
		return
	var vb: Array = f["vb"]
	var mid := (float(vb[0]) + float(vb[1])) * 0.5
	if cross and float(f["s"]) - ps > 45.0:
		mid = 10.2
	if rnd == 2:
		mid = float(vb[1])
	Ctl.bot_dir.y = clampf((mid - v) * 2.0, -1, 1) if absf(want - mid) > 0.1 else 0.0
	if absf(want - mid) > 0.1:
		Ctl.bot_dir.y = signf(mid - want)
	var dist := -(pos - (f["p"] as Vector2)).dot(f["d"])
	if auto_plan != nextf + rnd * 100 + refus * 1000:
		auto_plan = nextf + rnd * 100 + refus * 1000
		bot_e = rng.randfn(0.0, 0.055)
	if dist > 0.0 and dist < 9.0 and absf(angle_difference(h, float(f["h"]))) < 0.7:
		if (dist - _ideal(f)) / maxf(v, 4.0) <= bot_e + 0.012:
			Ctl.bot_btn["a"] = true
