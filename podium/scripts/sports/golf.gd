extends Sport
## Golfe em jogo por tacadas (stroke play), num grupo de três: o jogador e dois rivais jogam em cena, na mesma
## bola e no mesmo terreno; os outros cinco jogam em outros grupos e aparecem no placar de líderes.
## O campo tem relevo de verdade (a bola quica e rola pela inclinação), pisos que mudam a tacada (tee, pista, mato,
## areia, green e o colar em volta), lagos, bancas fundas, árvores que param a bola e fora de campo.
## Em cada tacada: mira, taco, tipo de tacada (cheia, punch, flop, chip), efeito (draw ou fade) e três toques de
## força e precisão. No green, o putt cai para onde o terreno cai: o quadro de leitura mostra a queda.
## Encurtado: 3, 4 ou 6 buracos (opção de duração) em vez de 72; empate decide pelo último buraco jogado.

const CLUBS := [["Driver", 236.0], ["Madeira 3", 208.0], ["Ferro 4", 180.0], ["Ferro 6", 156.0], ["Ferro 8", 132.0], ["Pitching wedge", 106.0], ["Sand wedge", 74.0]]
const TYPES := ["CHEIA", "PUNCH", "FLOP", "CHIP", "PUTT"]
const TYPE_TIP := ["voo normal", "baixa: foge do vento e rola mais", "alta e curta: para logo", "rasteira: voa pouco e rola até a bandeira", "de fora do green: seguro, mas freia na grama mais alta"]
const SHAPES := ["DRAW FORTE", "DRAW", "RETA", "FADE", "FADE FORTE"]
const LIE_NAME := {"tee": "TEE", "fairway": "PISTA", "rough": "MATO", "areia": "AREIA", "green": "GREEN", "colar": "COLAR", "agua": "ÁGUA", "ob": "FORA"}
# buraco: par, comprimento, desvio do green, altura do tee, subida até o green, relevo, rota (pontos de queda),
# pistas, lagos e bancas ([x, z, raio x, raio z]) e árvores de destaque
const HOLES := [
	{"par": 4, "len": 332.0, "off": 34.0, "tee": 1.2, "up": 1.5, "amp": 2.2, "rt": [[226, 12]], "fw": [[140, 2, 95, 17], [262, 18, 64, 16]], "agua": [[235, -28, 40, 14]], "areia": [[205, 34, 9, 6], [318, 14, 7, 5], [338, 54, 6, 6]], "arv": [[196, 52], [204, 60], [214, 56]]},
	{"par": 3, "len": 148.0, "off": 0.0, "tee": 3.0, "up": -1.0, "amp": 1.4, "rt": [], "fw": [], "agua": [[70, 0, 26, 40]], "areia": [[134, -17, 7, 5], [152, 18, 6, 6]], "arv": []},
	{"par": 5, "len": 448.0, "off": -30.0, "tee": 1.5, "up": 0.0, "amp": 2.6, "rt": [[226, -4], [358, -15]], "fw": [[150, 0, 108, 18], [318, -14, 72, 18]], "agua": [[396, -10, 13, 28]], "areia": [[210, 24, 9, 6], [440, -52, 6, 7], [470, -8, 6, 5]], "arv": [[262, -42], [270, -50]]},
	{"par": 4, "len": 285.0, "off": -18.0, "tee": 0.8, "up": -2.0, "amp": 1.8, "rt": [[214, -7]], "fw": [[150, -4, 88, 15]], "agua": [[212, 26, 48, 11]], "areia": [[232, -24, 8, 6], [268, -38, 6, 5], [296, 2, 6, 5]], "arv": [[120, -34], [128, -40]]},
	{"par": 3, "len": 172.0, "off": 10.0, "tee": 0.5, "up": 4.0, "amp": 1.6, "rt": [], "fw": [[92, 5, 40, 13]], "agua": [], "areia": [[156, -8, 7, 5], [160, 30, 6, 5], [192, 12, 5, 6]], "arv": [[60, 30], [66, 36]]},
	{"par": 5, "len": 476.0, "off": 36.0, "tee": 2.5, "up": -4.0, "amp": 2.4, "rt": [[228, 8], [392, 28]], "fw": [[150, 4, 105, 19], [330, 22, 80, 18]], "agua": [[436, 0, 12, 18]], "areia": [[215, -18, 9, 6], [250, 42, 8, 6], [470, 60, 6, 6], [500, 30, 5, 7]], "arv": [[275, 52], [283, 58], [268, 60]]},
]
const BR := 0.03                   # folga da bola sobre o piso

var order: Array = []              # buracos desta rodada (índices em HOLES)
var hi := 0
var H: Dictionary = {}
var L := 100.0
var off := 0.0
var root: Node3D
var beds: Array[Sand] = []
var ball: Node3D
var trail: Trail
var bp := Vector3.ZERO
var flag := Vector3.ZERO
var gc := Vector2.ZERO             # centro do green
var route := PackedVector2Array()
var strokes := 0
var st := "espera"
var st_t := 0.0
var club := 0
var typ := 0
var shape := 0                     # -2 draw forte .. 2 fade forte
var aimang := 0.0
var pw := 0.0
var meter := 0.0
var err := 0.0
var an := 0.0
var an0 := 0.0
var stick: Node3D
var stick_kind := -1
var card: Array = []               # por pessoa: diferença para o par em cada buraco
var wind := Vector3.ZERO
var lie := "tee"
var from := Vector3.ZERO
var land_cam := Vector3.ZERO
var fx_sand: GPUParticles3D
var fx_water: GPUParticles3D
var putt_max := 10.0
var B := {}                        # bola do jogador em movimento
var big_map := false
var pred := {}                     # previsão da tacada cheia no vento indicado
var pred_key := ""
var pred_t := 0.0
var holed_out := false
# terreno do buraco
var hsd := [0.0, 0.0, 0.0, 0.0]
var amp := 2.0
var up := 0.0
var flats: Array = []
var fws: Array = []
var sands: Array = []
var waters: Array = []
var gblob: Array = [0.0, 0.0, 1.0, 1.0, 0.0]
var cblob: Array = [0.0, 0.0, 1.0, 1.0, 0.0]
var gtilt := Vector2.ZERO
var mounds: Array = []
var tgrid := {}
var mp: Array = []                 # [tipo, polígono] para o mapa
# grupo de jogo
var riv: Array = []                # rivais em cena: {i, p, n, done, ball, trail, stick, kind}
var rq: Array = []
var rv := {}
var lider := {}
var bot_plan := {}
var bot_err := 0.0
var _dbg_map := OS.get_environment("GOLFE_MAPA") == "1"


func _setup() -> void:
	cam.locked = true
	intro_len = 5.0
	hype_base = 0.08
	var d := int(Save.opt("dur"))
	order = [1, 0, 2] if d == 0 else ([0, 1, 3, 2] if d == 1 else [0, 1, 2, 3, 4, 5])
	Stage.sky(self, "dia", 40.0)
	Stage.ground(self, "mato", Vector2(1800, 1800), Vector3(220, -0.06, 0), {"col": Color("#4d7340"), "col2": Color("#3f6536"), "alt": 0.085})
	Stage.hills(self, 800, 90, Color("#68905e"), 3, "parque")
	ball = Gear.ball("golfe", 1.6)
	add_child(ball)
	trail = Trail.new(0.10, Color(1, 1, 1, 0.75), 40)
	add_child(trail)
	fx_sand = Fx.burst(self, "poeira", 30)
	fx_water = Fx.burst(self, "agua", 50)
	# o grupo: o jogador e os dois primeiros rivais da lista; os outros jogam em outros grupos
	var others: Array = []
	for i in ath.size():
		card.append([])
		if i != me:
			others.append(i)
	for k in others.size():
		var i: int = others[k]
		if k < 2:
			var rb := Gear.ball("golfe", 1.6)
			add_child(rb)
			var rt := Trail.new(0.08, Color(1.0, 0.9, 0.5, 0.7), 30)
			add_child(rt)
			riv.append({"i": i, "p": Vector3.ZERO, "n": 0, "done": false, "ball": rb, "trail": rt, "stick": null, "kind": -1})
		else:
			ath[i].visible = false
	_load_hole(0)


# ------------------------------------------------------------------ terreno

func _blob(cx: float, cz: float, rx: float, rz: float, sd: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		var k := 1.0 + 0.10 * sin(a * 2.0 + sd) + 0.08 * sin(a * 3.0 + sd * 1.7)
		out.append(Vector2(cx + cos(a) * rx * k, cz + sin(a) * rz * k))
	return out


## Quanto um ponto está dentro de uma mancha [cx, cz, rx, rz, semente]: 1 no centro, 0 na borda, negativo fora.
func _bu(x: float, z: float, b: Array) -> float:
	var dx := (x - float(b[0])) / float(b[2])
	var dz := (z - float(b[1])) / float(b[3])
	if absf(dx) > 1.5 or absf(dz) > 1.5:
		return -1.0
	var a := atan2(dz, dx)
	var sd: float = b[4]
	return 1.0 - sqrt(dx * dx + dz * dz) / (1.0 + 0.10 * sin(a * 2.0 + sd) + 0.08 * sin(a * 3.0 + sd * 1.7))


func _hills(x: float, z: float) -> float:
	var v := 0.5 * sin(x * 0.021 + float(hsd[0])) * cos(z * 0.017 + float(hsd[1])) + 0.3 * sin(x * 0.043 + z * 0.031 + float(hsd[2])) + 0.2 * sin(z * 0.06 - x * 0.012 + float(hsd[3]))
	return amp * (1.0 + v) + 2.2 + absf(up) + up * smoothstep(40.0, L - 20.0, x)


## Altura do terreno.
func _h(x: float, z: float) -> float:
	var hh := _hills(x, z)
	for f: Array in flats:
		var dx := x - float(f[0])
		var dz := z - float(f[1])
		var r: float = f[2]
		var e: float = f[4]
		if absf(dx) > r + e or absf(dz) > r + e:
			continue
		hh = lerpf(hh, f[3], 1.0 - smoothstep(r, r + e, sqrt(dx * dx + dz * dz)))
	# green: caimento geral e ondulações
	var gx := x - gc.x
	var gz := z - gc.y
	if absf(gx) < 26.0 and absf(gz) < 26.0:
		var w := 1.0 - smoothstep(15.0, 24.0, sqrt(gx * gx + gz * gz))
		var m := gx * gtilt.x + gz * gtilt.y
		for q: Array in mounds:
			var ex := x - float(q[0])
			var ez := z - float(q[1])
			m += float(q[2]) * exp(-(ex * ex + ez * ez) / float(q[3]))
		hh += w * m
	for s: Array in sands:
		var u := _bu(x, z, s)
		if u > -0.3:
			hh += -0.6 * smoothstep(0.0, 0.5, u) + 0.14 * (1.0 - smoothstep(0.0, 0.3, absf(u + 0.04)))
	for s: Array in waters:
		var u := _bu(x, z, s)
		if u > -0.12:
			hh -= 1.5 * smoothstep(-0.12, 0.4, u)
	# fora do corredor do buraco o terreno desce até o chão geral
	var ed := maxf(maxf(-58.0 - x, x - (L + 95.0)), absf(z - off * clampf(x / L, 0.0, 1.0)) - 112.0)
	if ed > 0.0:
		hh *= 1.0 - smoothstep(0.0, 34.0, ed)
	return hh


## Terreno de base (mato): afunda debaixo dos outros pisos, para não aparecer no meio deles.
func _hb(x: float, z: float) -> float:
	var hh := _h(x, z)
	if _bu(x, z, cblob) > 0.1:
		return hh - 0.4
	if absf(x) < 3.6 and absf(z) < 2.8:
		return hh - 0.3
	for s: Array in sands:
		if _bu(x, z, s) > 0.16:
			return hh - 0.4
	for s: Array in waters:
		if _bu(x, z, s) > -0.02:
			return hh - 0.4
	for s: Array in fws:
		if _bu(x, z, s) > 0.1:
			return hh - 0.16
	return hh


func _grad(x: float, z: float) -> Vector2:
	return Vector2(_h(x + 0.2, z) - _h(x - 0.2, z), _h(x, z + 0.2) - _h(x, z - 0.2)) / 0.4


func _nrm(x: float, z: float) -> Vector3:
	var g := _grad(x, z)
	return Vector3(-g.x, 1.0, -g.y).normalized()


## Piso num ponto: tee, green, colar, areia, agua, fairway, rough ou ob (fora de campo).
func _surface(x: float, z: float) -> String:
	if absf(x) < 4.5 and absf(z) < 3.5:
		return "tee"
	for s: Array in waters:
		if _bu(x, z, s) > 0.07:
			return "agua"
	for s: Array in sands:
		if _bu(x, z, s) > 0.0:
			return "areia"
	if _bu(x, z, gblob) > 0.0:
		return "green"
	if _bu(x, z, cblob) > 0.0:
		return "colar"
	for s: Array in fws:
		if _bu(x, z, s) > 0.0:
			return "fairway"
	if x < -50.0 or x > L + 82.0 or _lat(x, z) > 84.0:
		return "ob"
	return "rough"


## Distância de um ponto até a linha do buraco (tee, pontos de queda, green).
func _lat(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 1.0e9
	for k in route.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, route[k], route[k + 1])
		best = minf(best, p.distance_to(q))
	return best


## Malha de um piso que acompanha o relevo: o contorno é cortado numa grade alinhada com o mundo.
func _overlay(poly: PackedVector2Array, res: float, dy: float, mat: Material, avoid: Array = []) -> MeshInstance3D:
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo := poly[0]
	var hiv := poly[0]
	for p: Vector2 in poly:
		lo = lo.min(p)
		hiv = hiv.max(p)
	var memo := {}
	var put := func(p: Vector2) -> void:
		var d: Array
		if memo.has(p):
			d = memo[p]
		else:
			var y := _h(p.x, p.y)
			d = [y, Vector3(y - _h(p.x + 0.3, p.y), 0.3, y - _h(p.x, p.y + 0.3)).normalized()]
			memo[p] = d
		st2.set_normal(d[1])
		st2.add_vertex(Vector3(p.x, float(d[0]) + dy, p.y))
	var tri := func(pl: PackedVector2Array) -> void:
		var idx := Geometry2D.triangulate_polygon(pl)
		for t2 in range(0, idx.size(), 3):
			var a := pl[idx[t2]]
			var b := pl[idx[t2 + 1]]
			var c := pl[idx[t2 + 2]]
			if (b - a).cross(c - a) < 0.0:
				var q := b
				b = c
				c = q
			put.call(a)
			put.call(b)
			put.call(c)
	var i0 := int(floorf(lo.x / res))
	var i1 := int(ceilf(hiv.x / res))
	var j0 := int(floorf(lo.y / res))
	var j1 := int(ceilf(hiv.y / res))
	for i in range(i0, i1):
		for j in range(j0, j1):
			var c: Array[Vector2] = [Vector2(i * res, j * res), Vector2((i + 1) * res, j * res), Vector2((i + 1) * res, (j + 1) * res), Vector2(i * res, (j + 1) * res)]
			var inside := 0
			for p: Vector2 in c:
				if Geometry2D.is_point_in_polygon(p, poly):
					inside += 1
			if inside == 0 and not Geometry2D.is_point_in_polygon((c[0] + c[2]) * 0.5, poly):
				continue
			var cut := false
			for av: PackedVector2Array in avoid:
				for p: Vector2 in c:
					if Geometry2D.is_point_in_polygon(p, av):
						cut = true
			if inside == 4 and not cut:
				for p: Vector2 in [c[0], c[2], c[1], c[0], c[3], c[2]]:
					put.call(p)
				continue
			var pieces: Array = Geometry2D.intersect_polygons(PackedVector2Array(c), poly) if inside < 4 else [PackedVector2Array(c)]
			for av: PackedVector2Array in avoid:
				var nxt: Array = []
				for pc: PackedVector2Array in pieces:
					for r: PackedVector2Array in Geometry2D.clip_polygons(pc, av):
						if not Geometry2D.is_polygon_clockwise(r):
							nxt.append(r)
				pieces = nxt
			for pc: PackedVector2Array in pieces:
				if pc.size() >= 3:
					tri.call(pc)
	var mi := MeshInstance3D.new()
	mi.mesh = st2.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


func _gmat(kind: String, over: Dictionary) -> ShaderMaterial:
	return Stage.floor_mat(kind, Grass.prep(kind, 0.0, over))


func _load_hole(n: int) -> void:
	beds.clear()
	hi = n
	var hn := int(order[n])
	H = HOLES[hn]
	if root != null:
		root.queue_free()
	root = Node3D.new()
	add_child(root)
	L = H["len"]
	off = H["off"]
	amp = H["amp"]
	up = H["up"]
	var r := RandomNumberGenerator.new()
	r.seed = 40 + hn * 13
	hsd = [r.randf() * TAU, r.randf() * TAU, r.randf() * TAU, r.randf() * TAU]
	gc = Vector2(L, off)
	route = PackedVector2Array([Vector2.ZERO])
	for w: Array in H["rt"]:
		route.append(Vector2(w[0], w[1]))
	route.append(gc)
	flats = []
	fws = []
	sands = []
	waters = []
	mounds = []
	gtilt = Vector2.ZERO
	gblob = [L, off, 14.5, 12.0, float(hn + 4)]
	cblob = [L, off, 19.0, 16.0, float(hn + 4)]
	# planos: tee, green, arquibancada e a volta dos lagos
	flats.append([0.0, 0.0, 7.0, _hills(0, 0) + float(H["tee"]), 9.0])
	var gl := _hills(L, off)
	flats.append([L, off, 21.0, gl, 16.0])
	flats.append([L + 36.0, off, 16.0, gl, 12.0])
	for w: Array in H["agua"]:
		flats.append([float(w[0]), float(w[1]), sqrt(float(w[2]) * float(w[2]) + float(w[3]) * float(w[3])) * 1.12 + 2.0, _hills(w[0], w[1]) - 0.2, 16.0])
		waters.append([float(w[0]), float(w[1]), float(w[2]), float(w[3]), float(hn + 7)])
	for w: Array in H["areia"]:
		sands.append([float(w[0]), float(w[1]), float(w[2]), float(w[3]), float(hn + 2)])
	for w: Array in H["fw"]:
		fws.append([float(w[0]), float(w[1]), float(w[2]), float(w[3]), float(hn + 1)])
	gtilt = Vector2.from_angle(r.randf() * TAU) * r.randf_range(0.012, 0.028)
	for k in 3:
		var a := r.randf() * TAU
		var d := r.randf_range(3.0, 9.0)
		mounds.append([L + cos(a) * d, off + sin(a) * d, r.randf_range(0.10, 0.26) * (1.0 if k % 2 == 0 else -1.0), r.randf_range(14.0, 30.0)])
	# bandeira num ponto do green com pouca inclinação em volta
	var fp := Vector2(L, off)
	for k in 12:
		var c := Vector2(L + rng.randf_range(-7, 7), off + rng.randf_range(-6, 6))
		fp = c
		if _grad(c.x, c.y).length() < 0.03 and _surface(c.x, c.y) == "green":
			break
	flag = Vector3(fp.x, _h(fp.x, fp.y), fp.y)
	# Direções dos corredores no campo. Mesma rajada para o grupo todo, em coordenadas do buraco.
	wind = Ar.vento(Vector3(0, 10, 0), hi * 53.0).rotated(Vector3.UP, [0.0, 1.9, 3.2, 4.4, 0.9, 2.6][hn])
	_build_hole(r)
	bp = Vector3(0, _h(0, 0) + BR, 0)
	ball.position = bp
	_stance(A(), bp, atan2(flag.z, flag.x))
	strokes = 0
	holed_out = false
	for k in riv.size():
		var q: Dictionary = riv[k]
		q["p"] = Vector3(-0.6, 0, (k * 2 - 1) * 1.6)
		q["n"] = 0
		q["done"] = false
		(q["trail"] as Trail).clear()
		_rival_idle(q, true)


func _build_hole(r: RandomNumberGenerator) -> void:
	mp = []
	var hn := int(order[hi])
	# polígonos
	var fwp: Array = []
	for s: Array in fws:
		fwp.append(_blob(s[0], s[1], s[2], s[3], s[4]))
	var sandp: Array = []
	for s: Array in sands:
		sandp.append(_blob(s[0], s[1], s[2], s[3], s[4]))
	var bankp: Array = []
	var waterp: Array = []
	for s: Array in waters:
		bankp.append(_blob(s[0], s[1], float(s[2]) * 1.06 + 1.2, float(s[3]) * 1.06 + 1.2, s[4]))
		waterp.append(_blob(s[0], s[1], float(s[2]) * 0.93, float(s[3]) * 0.93, s[4]))
	var colp := _blob(cblob[0], cblob[1], cblob[2], cblob[3], cblob[4])
	var grp := _blob(gblob[0], gblob[1], gblob[2], gblob[3], gblob[4])
	var teep := PackedVector2Array([Vector2(-4.5, -3.5), Vector2(4.5, -3.5), Vector2(4.5, 3.5), Vector2(-4.5, 3.5)])
	# base de mato com lâminas
	var base := Terrain.mesh(root, _hb, Rect2(-96, minf(0.0, off) - 150.0, L + 236.0, absf(off) + 300.0), 3.0, _gmat("mato", {"col": Color("#4d7340"), "col2": Color("#3f6536"), "alt": 0.11}), false)
	Stage.grass3d(base, 0.11)
	# pistas (cortadas onde há banca, lago ou green), colar, green, tee
	var fm := _gmat("grama", {"col": Color("#66994f"), "col2": Color("#558745"), "alt": 0.018, "scale": 1.4, "corte": 0})
	var cutp: Array = sandp + bankp
	cutp.append(colp)
	for p: PackedVector2Array in fwp:
		var mi := _overlay(p, 3.0, 0.03, fm, cutp)
		Stage.grass3d(mi, 0.018)
		mp.append(["fairway", p])
	_overlay(colp, 0.75, 0.035, _gmat("grama", {"col": Color("#5d924c"), "col2": Color("#558845"), "alt": 0.0, "corte": 2}), sandp)
	_overlay(grp, 0.75, 0.05, _gmat("grama", {"col": Color("#699b58"), "col2": Color("#619351"), "alt": 0.0, "corte": 1, "scale": 0.35}))
	_overlay(teep, 1.5, 0.03, _gmat("grama", {"col": Color("#6b9f57"), "col2": Color("#62964f"), "alt": 0.0, "corte": 1, "scale": 0.5}))
	mp.append(["colar", colp])
	mp.append(["green", grp])
	# lagos: margem de terra e areia que desce até o fundo, e a água
	for k in waters.size():
		var s: Array = waters[k]
		_overlay(bankp[k], 1.5, 0.03, Stage.floor_mat("areia", {"col": Color("#b9a878"), "col2": Color("#8f8660")}))
		var wl := float(flats[3 + k][3]) - 0.32
		Lago.make(root, Vector2(float(s[2]) * 2.5, float(s[3]) * 2.5), Vector3(s[0], wl, s[1]), {"seed": hn + k})
		mp.append(["agua", waterp[k]])
	# bancas fundas, com areia riscada de rastelo
	for k in sands.size():
		if Sport.draw_anim:
			var bounds := Rect2(sandp[k][0], Vector2.ZERO)
			for pt: Vector2 in sandp[k]:
				bounds = bounds.expand(pt)
			var bed := Sand.make(root, bounds.grow(0.45), 0.0, 0.0, 0, {"res": 0.032, "ondula": 0.005}, false)
			bed.terrain = _bunker_y
			beds.append(bed)
			_overlay(sandp[k], 0.16 if Stage.quality >= 2 else 0.24, 0.045, bed.mat)
		mp.append(["areia", sandp[k]])
	# árvores: bosque dos dois lados e as de destaque (todas param a bola)
	tgrid = {}
	var tr: Array = []
	for i in 300:
		var x := r.randf_range(-45, L + 90)
		var side := -1.0 if i % 2 == 0 else 1.0
		var z := _mid(x) + side * r.randf_range(34, 100)
		if _surface(x, z) in ["rough", "ob"] and Vector2(x - L, z - off).length() > 34.0 and _lat(x, z) > 30.0:
			tr.append(Vector3(x, _h(x, z) - 0.1, z))
	for a: Array in H["arv"]:
		tr.append(Vector3(a[0], _h(a[0], a[1]) - 0.1, a[1]))
	for p: Vector3 in tr:
		var key := Vector2i(int(floorf(p.x / 12.0)), int(floorf(p.z / 12.0)))
		if not tgrid.has(key):
			tgrid[key] = []
		(tgrid[key] as Array).append(p)
	Stage.trees(root, tr, "arvore", hn + 2)
	if Sport.draw_anim:
		_mato(hn)
	_furniture(r)


## Vegetação que não para a bola: moitas de capim dourado na divisa da área jogável, arbustos e a mata densa do fundo.
func _mato(hn: int) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = 700 + hn
	var capim: Array = []
	var moita: Array = []
	var fundo: Array = []
	var pinho: Array = []
	var nc: int = [140, 420, 900][Stage.quality]
	for i in nc:
		var x := rg.randf_range(-40.0, L + 80.0)
		var z := _mid(x) + (1.0 if i % 2 else -1.0) * (27.0 + 40.0 * rg.randf() * rg.randf())
		if _surface(x, z) != "rough" and _surface(x, z) != "ob" or _lat(x, z) < 26.0 or Vector2(x, z).length() < 26.0 or Vector2(x - gc.x, z - gc.y).length() < 32.0:
			continue
		# em manchas, como cresce de verdade
		if sin(x * 0.11 + hn) * cos(z * 0.13) < 0.12:
			continue
		if rg.randf() < 0.10:
			moita.append(_g(x, z, -0.05))
		else:
			capim.append(_g(x, z, -0.06))
	for i in [160, 320, 560][Stage.quality]:
		var x := rg.randf_range(-70.0, L + 130.0)
		var z := _mid(x) + (1.0 if i % 2 else -1.0) * rg.randf_range(92.0, 210.0)
		var p := _g(x, z, -0.2)
		if rg.randf() < 0.4:
			pinho.append(p)
		else:
			fundo.append(p)
	Stage.trees(root, capim, "capim", hn + 20)
	Stage.trees(root, moita, "arbusto", hn + 21)
	Stage.trees(root, fundo, "arvore", hn + 22)
	Stage.trees(root, pinho, "pinheiro", hn + 23)


## Meio da linha de jogo em z, na altura x.
func _mid(x: float) -> float:
	for k in route.size() - 1:
		if x <= route[k + 1].x or k == route.size() - 2:
			return lerpf(route[k].y, route[k + 1].y, clampf((x - route[k].x) / maxf(route[k + 1].x - route[k].x, 1.0), 0.0, 1.0))
	return off


func _g(x: float, z: float, dy := 0.0) -> Vector3:
	return Vector3(x, _h(x, z) + dy, z)


## Mobília do buraco: tee, bandeira, público atrás de cordas, arquibancada, placar de líderes, torre de TV,
## caminho e carrinhos, estacas de distância, rastelos.
func _furniture(r: RandomNumberGenerator) -> void:
	var b := Build.new()
	# tee: marcas, placa, lavador de bolas, banco, bolsas, lixeira
	for s: float in [-2.6, 2.6]:
		b.color(Stage.CORAL, 0.6).mat("plastico")
		b.ball(_g(0.4, s, 0.1), 0.085, 10, Vector3(1, 0.8, 1))
		b.color(Color("#f4f4f0"), 0.6).mat("plastico")
		b.ball(_g(-2.2, s, 0.09), 0.075, 10, Vector3(1, 0.8, 1))
	var sg := PropsPrecisao.tee_sign(b, Transform3D(Basis(Vector3.UP, -PI * 0.5 - 0.5), _g(-3.4, -5.6)))
	PropsPrecisao.ball_washer(b, _g(-1.4, -5.4))
	Props.bench(b, Transform3D(Basis(Vector3.UP, 0.0), _g(-3.2, 5.8)), 2.2, Color("#1c4a2e"))
	PropsPrecisao.golf_bag(b, Transform3D(Basis(Vector3.UP, 1.0), _g(-2.4, 3.0)), Stage.NAVY)
	PropsPrecisao.golf_bag(b, Transform3D(Basis(Vector3.UP, -0.6), _g(-3.2, -2.9)), Stage.CORAL)
	PropsPrecisao.bin(b, _g(-5.2, 5.6))
	# bandeira e copo
	PropsPrecisao.pin(b, flag, Stage.CORAL, wind)
	# estacas de distância ao green, dos dois lados da pista
	for d: Array in [[100.0, "#c8262f"], [150.0, "#f4f4f0"], [200.0, "#2450c4"]]:
		var x := L - float(d[0])
		if x > 40.0:
			for sd: float in [-1.0, 1.0]:
				PropsPrecisao.yard_post(b, _g(x, _mid(x) + sd * 21.0), Color(str(d[1])))
	# rastelo em cada banca
	for s: Array in sands:
		PropsCampo.rake(b, Transform3D(Basis(Vector3.UP, r.randf() * TAU), _g(float(s[0]) + float(s[2]) + 1.2, s[1], 0.04)))
	# caminho dos carrinhos, do lado de fora da curva, com três carrinhos
	var sd2 := -1.0 if off >= 0.0 else 1.0
	var path := PackedVector2Array()
	var px := -30.0
	while px < L + 30.0:
		path.append(Vector2(px, _mid(px) + sd2 * (30.0 + 4.0 * sin(px * 0.03))))
		px += 12.0
	for pl: PackedVector2Array in Geometry2D.offset_polyline(path, 1.3, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
		if not Geometry2D.is_polygon_clockwise(pl):
			_overlay(pl, 3.0, 0.035, Stage.floor_mat("concreto", {"col": Color("#cfc8b4"), "col2": Color("#c2bba6")}))
	for k in 3:
		var cx: float = [-14.0, L * 0.5, L - 6.0][k]
		var cz := _mid(cx) + sd2 * (30.0 + 4.0 * sin(cx * 0.03))
		var nz := _mid(cx + 3.0) + sd2 * (30.0 + 4.0 * sin((cx + 3.0) * 0.03))
		PropsPrecisao.golf_cart(b, Transform3D(Basis(Vector3.UP, atan2(3.0, nz - cz)), _g(cx, cz, 0.04)), [Color("#f4f4f0"), Color("#1c4a2e"), Color("#f4f4f0")][k])
	# cordas e público: em volta do green e nas zonas de queda
	var ppl: Array = []
	var posts: Array = []
	for k in 26:
		var a := lerpf(-2.3, 2.3, k / 25.0)
		var q := Vector2(L + cos(a) * 25.5, off + sin(a) * 23.0)
		if _surface(q.x, q.y) in ["rough", "fairway"]:
			posts.append(_g(q.x, q.y))
			for j in 3:
				var q2 := Vector2(L + cos(a + j * 0.03) * (26.8 + j * 1.1), off + sin(a + j * 0.03) * (24.3 + j * 1.1))
				if r.randf() < 0.8 and _surface(q2.x, q2.y) == "rough":
					ppl.append(Props.facing(_g(q2.x, q2.y), flag))
		else:
			if posts.size() >= 2:
				Props.rope_posts(b, posts, Stage.CORAL)
			posts = []
	if posts.size() >= 2:
		Props.rope_posts(b, posts, Stage.CORAL)
	for wi in range(1, route.size() - 1):
		var w := route[wi]
		for sd: float in [-1.0, 1.0]:
			posts = []
			for k in 9:
				var x := w.x - 28.0 + k * 7.0
				var z := _mid(x) + sd * 25.0
				if _surface(x, z) != "rough":
					continue
				posts.append(_g(x, z))
				for j in 2:
					var z2 := z + sd * (1.3 + j * 1.0)
					var x2 := x + j * 2.5 + r.randf_range(-1, 1)
					if r.randf() < 0.7 and _surface(x2, z2) == "rough":
						ppl.append(Props.facing(_g(x2, z2), _g(x, _mid(x))))
			if posts.size() >= 2:
				Props.rope_posts(b, posts, Stage.TEAL)
	# espectadores do tee
	posts = []
	for k in 7:
		posts.append(_g(-7.5, -7.5 + k * 2.5))
		if k % 2 == 0 or r.randf() < 0.6:
			ppl.append(Props.facing(_g(-8.8 - (k % 2) * 0.9, -7.0 + k * 2.4), _g(0, 0)))
	Props.rope_posts(b, posts, Stage.CORAL)
	root.add_child(b.node())
	Props.people(root, ppl, false, 60 + hi)
	var gl := float(flats[1][3])
	Stage.stand(root, Vector3(L + 30, gl, off + 14), Vector3(L + 30, gl, off - 14), 8, {"seed": hi, "mastros": false})
	Props.camera_crew(root, Props.facing(_g(L + 14.0, off - 24.0), flag), 3.0)
	Props.camera_crew(root, Props.facing(_g(-9.0, 4.5), _g(30, 0)), 0.0)
	lider = Props.scoreboard(root, Props.facing(_g(L - 6.0, off - sd2 * 27.0), _g(L - 40.0, _mid(L - 40.0))), 4.4, 2.8, 1.6, "LÍDERES · JOGOS MUNDIAIS 2028")
	_leaders()
	var txt := [["%d" % (hi + 1), Vector3(-0.22, 0.12, 0), 0.5, Color("#e8d9a8")], ["PAR %d" % int(H["par"]), Vector3(0.18, 0.2, 0), 0.16, Color.WHITE], ["%d m" % int(L), Vector3(0.18, -0.02, 0), 0.16, Color.WHITE]]
	for e: Array in txt:
		var lb := Stage.label(root, str(e[0]), sg * (e[1] as Vector3), float(e[2]), e[3])
		lb.basis = sg.basis
		lb.double_sided = false
	PropsPrecisao.clubhouse(root, Props.xf(Vector3(-98.0, -0.25, 34.0 if off <= 0.0 else -34.0), 80.0 if off <= 0.0 else 100.0), 20.0, "CLUBE DE GOLFE")


func _leaders() -> void:
	if lider.is_empty() or card.is_empty():
		return
	var rows := _table()
	for k in mini(rows.size(), 6):
		var rw: Dictionary = rows[k]
		var col := Hud.GOLD if bool(rw["p"].get("eu", false)) else Color.WHITE
		Props.board_text(lider, "n%d" % k, "%d  %s" % [k + 1, rw["p"]["pais"]], Vector2(-0.2, 0.2 - k * 0.115), 0.09, col)
		Props.board_text(lider, "s%d" % k, str(rw["txt"]), Vector2(0.26, 0.2 - k * 0.115), 0.09, col)


# ------------------------------------------------------------------ bola

## Monta uma tacada: devolve a bola em movimento (dicionário usado por _ball_step).
func _launch(p0: Vector3, ang: float, power: float, er: float, cl: int, tp: int, shp: int, li: String, noise: float) -> Dictionary:
	var d := Vector3(cos(ang), 0, sin(ang))
	var c: Array = CLUBS[cl]
	var full := float(c[1])
	match tp:
		1:
			full *= 0.85
		2:
			full *= 0.62
		3:
			full = 16.0
	var lk: float = {"rough": 0.82, "areia": 0.62, "colar": 0.97}.get(li, 1.0)
	if li == "areia" and tp == 2:
		lk = 0.9
	var carry := full * lk * maxf(power, 0.06) * (1.0 - absf(er) * 0.9) * (1.0 - absi(shp) * 0.02) * (1.0 + noise)
	# pisando em ladeira a bola sai torta: morro de um lado puxa a bola para o outro
	var side := _grad(p0.x, p0.z).dot(Vector2(-d.z, d.x))
	var tilt := er * 0.95 - shp * 0.06 + (clampf(side, -0.15, 0.15) * 0.35 if li != "tee" else 0.0)
	var q := GolfeVoo.sai(d.rotated(Vector3.UP, er * 0.55), cl, tp, full, carry, tilt, li)
	return {"p": p0, "v": q[0], "w": q[1], "air": true, "tree": false, "land": Vector3.ZERO, "dry": p0, "t": 0.0}


func _launch_putt(p0: Vector3, ang: float, dist: float, er: float) -> Dictionary:
	var d := Vector3(cos(ang + er * 0.35), 0, sin(ang + er * 0.35))
	return {"p": p0, "v": d * sqrt(2.0 * GolfeVoo.brake("green", rain) * maxf(dist, 0.05)), "w": Vector3.ZERO, "air": false, "tree": false, "land": p0, "dry": p0, "t": 0.0}


## Anda com a bola um passo. Devolve "", "quique", "arvore" (bateu, segue), "agua", "ob", "buraco" ou "parou".
func _ball_step(bl: Dictionary, dt: float, with_wind: bool) -> String:
	var p: Vector3 = bl["p"]
	var v: Vector3 = bl["v"]
	var start := p
	var out := ""
	var gap := float(bl.get("gap", 0.0))
	bl["t"] = float(bl["t"]) + dt
	if bool(bl["air"]):
		var q := GolfeVoo.voa(p, v, bl["w"], wind if with_wind else Vector3.ZERO, gap + BR, dt)
		p = q[0]
		v = q[1]
		bl["w"] = q[2]
	else:
		p += v * dt
	var gy := _h(p.x, p.z) + BR if bl["air"] else 0.0
	if bool(bl["air"]) and not bool(bl["tree"]) and p.y - gy > 1.2 and p.y - gy < 11.0:
		# copa e tronco das árvores
		var key := Vector2i(int(floorf(p.x / 12.0)), int(floorf(p.z / 12.0)))
		for dx: int in [-1, 0, 1]:
			for dz: int in [-1, 0, 1]:
				for tp: Vector3 in tgrid.get(key + Vector2i(dx, dz), []):
					var d2 := Vector2(p.x - tp.x, p.z - tp.z).length()
					if d2 < 2.9 and p.y - tp.y < 10.5 and (p.y - tp.y > 3.0 or d2 < 0.45):
						bl["tree"] = true
						bl["w"] = (bl["w"] as Vector3) * 0.2
						v = Vector3(v.x * 0.18, minf(v.y, 0.0) - 1.0, v.z * 0.18)
						out = "arvore"
	var s := ""
	if bool(bl["air"]):
		if p.y <= gy:
			# Resolve o contato entre amostras. Evita atravessar a margem de um lago ou
			# ganhar meio metro no primeiro quique quando a frequência de desenho cai.
			var u := clampf(gap / maxf(gap + gy - p.y, 0.00001), 0.0, 1.0)
			p = start.lerp(p, u)
			v = (bl["v"] as Vector3).lerp(v, u)
			s = _surface(p.x, p.z)
			p.y = _h(p.x, p.z) + BR
			if s == "agua":
				bl["p"] = p
				bl["v"] = v
				return "agua"
			if (bl["land"] as Vector3) == Vector3.ZERO:
				bl["land"] = p
			var n := _nrm(p.x, p.z)
			var vn := v.dot(n)
			if vn < -0.9:
				var q := GolfeVoo.quica(v, bl["w"], n, s, rain)
				v = q[0]
				bl["w"] = q[1]
				var rest := (1.0 - u) * dt
				p += v * rest
				v.y -= Bola.G * rest
				p.y -= 0.5 * Bola.G * rest * rest
				bl["gap"] = maxf(0.0, p.y - _h(p.x, p.z) - BR)
				if out == "":
					out = "quique"
			else:
				bl["air"] = false
				v.y = 0.0
		else:
			bl["gap"] = p.y - gy
			if _surface(p.x, p.z) != "agua":
				bl["dry"] = p
	else:
		# rolando: a ladeira puxa, o piso freia
		s = _surface(p.x, p.z)
		if s == "agua":
			p.y = _h(p.x, p.z) + BR
			bl["p"] = p
			bl["v"] = v
			return "agua"
		var h2 := Vector2(v.x, v.z)
		var fr := GolfeVoo.brake(s, rain)
		var g := _grad(p.x, p.z) * -6.9
		h2 += g * dt
		h2 = h2.move_toward(Vector2.ZERO, fr * dt)
		v = Vector3(h2.x, 0, h2.y)
		p.x = start.x + ((bl["v"] as Vector3).x + v.x) * 0.5 * dt
		p.z = start.z + ((bl["v"] as Vector3).z + v.z) * 0.5 * dt
		p.y = _h(p.x, p.z) + BR
		bl["dry"] = p
		var hd := Vector2(flag.x - p.x, flag.z - p.z).length()
		if hd < byd(0.17, 0.14, 0.12) and h2.length() < 2.3 and s == "green":
			bl["p"] = Vector3(flag.x, flag.y - 0.1, flag.z)
			bl["v"] = Vector3.ZERO
			return "buraco"
		if (h2.length() < 0.05 and g.length() < fr) or float(bl["t"]) > 45.0:
			bl["p"] = p
			bl["v"] = Vector3.ZERO
			return "ob" if s == "ob" else "parou"
	bl["p"] = p
	bl["v"] = v
	return out


## Joga uma bola até o fim sem mostrar. Devolve {ev, end, land, dry, pts}.
func _run(bl: Dictionary, with_wind: bool, keep := false) -> Dictionary:
	var pts: Array = [bl["p"]] if keep else []
	var ev2 := "parou"
	for k in 3600:
		var e := _ball_step(bl, 1.0 / 60.0, with_wind)
		if keep and k % 3 == 2:
			pts.append(bl["p"])
		if e in ["agua", "ob", "buraco", "parou"]:
			ev2 = e
			break
	if keep and pts[-1] != bl["p"]:
		pts.append(bl["p"])
	return {"ev": ev2, "end": bl["p"], "land": bl["land"], "pts": pts, "dry": bl["dry"]}


## Ponto de drope depois da água: onde a bola cruzou a margem, voltando na direção de onde veio.
func _drop(dry: Vector3, origin: Vector3) -> Vector3:
	var p := dry
	for k in 8:
		if _surface(p.x, p.z) in ["rough", "fairway", "colar"]:
			return Vector3(p.x, _h(p.x, p.z) + BR, p.z)
		p = p.move_toward(origin, 3.0)
	return origin


# ------------------------------------------------------------------ escolha da tacada (rivais e robô)

## Alvo de quem está em p: o ponto mais adiantado da rota que dá para alcançar.
func _target(p: Vector3, reach: float) -> Vector3:
	if Vector2(flag.x - p.x, flag.z - p.z).length() <= reach:
		return flag
	for k in range(route.size() - 2, 0, -1):
		var w := route[k]
		if w.x > p.x + 25.0 and Vector2(w.x - p.x, w.y - p.z).length() <= reach:
			return Vector3(w.x, 0, w.y)
	# nenhum ponto ao alcance: o próximo à frente
	for k in range(1, route.size() - 1):
		if route[k].x > p.x + 25.0:
			return Vector3(route[k].x, 0, route[k].y)
	return flag


func _min_club(li: String) -> int:
	return {"tee": 0, "fairway": 1, "colar": 2, "rough": 2, "areia": 3}.get(li, 1) as int


## Plano de tacada: {putt, ang, club, typ, pw, dist} para alguém em p; skill (0..1) é o quanto lê vento e queda.
func _plan(p: Vector3, li: String, skill: float, swing := 1.0) -> Dictionary:
	var df := Vector2(flag.x - p.x, flag.z - p.z).length()
	if li == "green" or (li == "colar" and df < 16.0):
		var aim := Vector2(flag.x, flag.z)
		var dist := df * 1.06 + 0.25
		var fwd := Vector2(flag.x - p.x, flag.z - p.z).normalized()
		for it in 4:
			var r := _run(_launch_putt(p, atan2(aim.y - p.z, aim.x - p.x), dist, 0.0), false)
			if str(r["ev"]) == "buraco":
				break
			var e: Vector3 = r["end"]
			var miss := Vector2(e.x - flag.x, e.z - flag.z)
			var lat := miss - fwd * miss.dot(fwd)
			aim -= lat * 0.9 * skill
			dist = clampf(dist - (miss.dot(fwd) - 0.3) * 0.8, 0.3, 60.0)
		return {"putt": true, "ang": atan2(aim.y - p.z, aim.x - p.x), "dist": dist, "club": 0, "typ": 0 if li == "green" else 4, "pw": 0.0}
	var mc := _min_club(li)
	var lk: float = {"rough": 0.82, "areia": 0.62, "colar": 0.97}.get(li, 1.0)
	var tg := _target(p, float(CLUBS[mc][1]) * lk * swing)
	var d := Vector2(tg.x - p.x, tg.z - p.z).length()
	var cl := mc
	var tp := 0
	if df < (15.0 if li == "rough" else 24.0) and li != "areia":
		tp = 3
		cl = 5
	elif li == "areia" and df < 55.0:
		tp = 2
		cl = 6 if df < 41.0 * swing else 5
	else:
		for i in range(mc, CLUBS.size()):
			if float(CLUBS[i][1]) * lk * swing >= d - 2.0:
				cl = i
	var ang := atan2(tg.z - p.z, tg.x - p.x)
	var power := 1.0
	var want := Vector2(tg.x - p.x, tg.z - p.z)
	for it in 3:
		var r := _run(_launch(p, ang, power * swing, 0.0, cl, tp, 0, li, 0.0), it == 2)
		var e: Vector3 = r["end"]
		var got := Vector2(e.x - p.x, e.z - p.z)
		if got.length() < 1.0:
			break
		power = clampf(power * lerpf(1.0, want.length() / got.length(), 0.9), 0.08, 1.0)
		if it > 0:
			ang += clampf(angle_difference(got.angle(), want.angle()), -0.2, 0.2) * skill
	return {"putt": false, "ang": ang, "club": cl, "typ": tp, "pw": power, "dist": 0.0}


# ------------------------------------------------------------------ jogo

func _intro_cam(u: float) -> void:
	cam.to(_above(Vector3(flag.x - 30 - 10 * u, flag.y + 11 - 4 * u, flag.z + 20), 2.0), flag + Vector3(0, 1, 0), 42, 3.0)


func _above(v: Vector3, m := 0.7) -> Vector3:
	return Vector3(v.x, maxf(v.y, _h(v.x, v.z) + m), v.z)


func _play() -> void:
	_start_hole()


func _start_hole() -> void:
	hud.say("BURACO %d" % (hi + 1), "Par %d · %d m" % [H["par"], int(L)], Hud.GOLD, 2.4)
	note("buraco %d" % (hi + 1))
	_address()


func _putting() -> bool:
	return lie == "green" or typ == 4


## Força máxima do putt: de fora do green a grama freia mais, então o medidor vai mais longe.
func _set_putt_max() -> void:
	putt_max = clampf(ceilf(_dist() * (1.7 if lie == "green" else 3.0) + 1.0), 3.0, 60.0)


func _dist() -> float:
	return Vector2(flag.x - bp.x, flag.z - bp.z).length()


func _swing_power() -> float:
	return 1.0 + 0.052 * game_plan


func _address() -> void:
	if phase != "play":
		return
	st = "mira"
	st_t = 0.0
	lie = _surface(bp.x, bp.z)
	if lie in ["agua", "ob"]:
		lie = "rough"
	var d := _dist()
	pw = 0.0
	meter = 0.0
	an = 0.0
	typ = 0
	shape = 0
	pred_key = ""
	pred = {}
	bot_plan = {}
	var tg := flag if _putting() else _target(bp, float(CLUBS[_min_club(lie)][1]) * _lie_k() * _swing_power())
	aimang = atan2(tg.z - bp.z, tg.x - bp.x)
	if _putting():
		_set_putt_max()
	else:
		var dtg := Vector2(tg.x - bp.x, tg.z - bp.z).length()
		club = _min_club(lie)
		for i in range(_min_club(lie), CLUBS.size()):
			if float(CLUBS[i][1]) * _lie_k() * _swing_power() >= dtg - 4.0:
				club = i
		if d < (15.0 if lie == "rough" else 24.0) and lie != "areia":
			typ = 3
			club = 5
	bp.y = _h(bp.x, bp.z) + BR
	ball.position = bp
	trail.clear()
	if stick_kind == -2:
		A().held[1] = false
	_make_stick()
	A().emote_stop()
	_stance(A(), bp, aimang)
	_anim(A(), stick, stick_kind, an, _putting())
	cam.cut(_above(_back(4.6, 1.9)), _ahead(18.0, 0.6), 44)
	note("tacada %d em %s" % [strokes + 1, lie])


func _lie_k() -> float:
	return {"rough": 0.82, "areia": 0.62, "colar": 0.97}.get(lie, 1.0) as float


func _dir() -> Vector3:
	return Vector3(cos(aimang), 0, sin(aimang))


func _back(b: float, h: float) -> Vector3:
	return bp - _dir() * b + Vector3(0, h, 0) + Vector3(-sin(aimang), 0, cos(aimang)) * -0.55


func _ahead(d: float, h: float) -> Vector3:
	var q := bp + _dir() * d
	return Vector3(q.x, lerpf(bp.y, _h(q.x, q.z), 0.5) + h, q.z)


func _kind() -> int:
	return 2 if _putting() else (0 if club < 2 else 1)


func _make_stick() -> void:
	var k := _kind()
	if k == stick_kind:
		return
	stick_kind = k
	if stick != null:
		stick.queue_free()
	stick = Gear.club(k)
	A().add_child(stick)


func _stance(a: Athlete, p: Vector3, ang: float) -> void:
	a.rotation.y = -ang
	var z := a.basis.z
	var k := a.hip_h / 0.95
	var reach := (0.36 + 0.545 * 0.94) * k
	var q := p - z * (reach + 0.02) - a.basis.x * 0.05
	a.position = Vector3(q.x, _h(q.x, q.z), q.z)


func _anim(a: Athlete, sk: Variant, kind: int, v: float, putting: bool) -> void:
	var r: Dictionary
	if putting or kind == 2:
		r = Athlete.sample_keys(Strokes.GOLF, 0.0).duplicate()
		var s := sin(v) * 0.34
		r["hl"] = (r["hl"] as Vector3) + Vector3(s * 0.45, absf(s) * 0.05, 0)
		r["club"] = (r["club"] as Vector3) + Vector3(s, absf(s) * 0.2, 0)
		r["spine"] = Vector3(44, s * 20, 3)
	else:
		r = Athlete.sample_keys(Strokes.GOLF, v)
	r = Strokes.fix(a, r)
	a.set_rig(r, 0.15)
	a.grip = [1.0, 1.0]
	if sk != null:
		Strokes.place(sk as Node3D, r)


## Tipos de tacada que valem no piso e com o taco em uso.
func _type_ok(tp: int) -> bool:
	match tp:
		1:
			return lie != "areia" and club >= 1 and club <= 5
		2:
			return club >= 5
		3:
			return lie != "areia" and _dist() < 55.0
		4:
			return lie in ["colar", "fairway"] and _dist() < 30.0
	return true


func _bunker_y(x: float, z: float) -> float:
	return _h(x, z) + 0.045


func _impact(p: Vector3, velocity: Vector3, club: bool) -> void:
	for i in beds.size():
		if _bu(p.x, p.z, sands[i]) > 0.0:
			beds[i].bunker_hit(p, velocity, club)
			break


func _tick(dt: float) -> void:
	for bed in beds:
		bed.track(ath, dt)
	st_t += dt
	slow = 1.0
	match st:
		"mira":
			var turn := (0.10 if not _putting() else 0.16) * (1.0 + minf(st_t, 1.0)) * (2.4 if Ctl.held("b") else 1.0)
			aimang += Ctl.dir.x * dt * turn
			if lie != "green":
				if typ != 3 and typ != 4:
					if Ctl.hit("up"):
						club = maxi(club - 1, _min_club(lie))
					if Ctl.hit("down"):
						club = mini(club + 1, CLUBS.size() - 1)
				if Ctl.hit("x"):
					for k in 5:
						typ = (typ + 1) % 5
						if typ == 3:
							club = 5
						if _type_ok(typ):
							break
					Sfx.play("bipe_fino", 0.4)
					if typ == 4:
						_set_putt_max()
						shape = 0
				if not _type_ok(typ):
					typ = 0
				if typ != 4:
					shape = clampi(shape + int(Ctl.hit("r")) - int(Ctl.hit("l")), -2, 2)
				_make_stick()
			if Ctl.hit("y"):
				big_map = not big_map
			_stance(A(), bp, aimang)
			_anim(A(), stick, stick_kind, an, _putting())
			_predict(dt)
			cam.to(_above(_back(4.6 if not _putting() else 3.2, 1.9 if not _putting() else 1.5)), _ahead(18.0 if not _putting() else 4.0, 0.6 if not _putting() else 0.0), 44, 6.0)
			if Ctl.hit("a") and st_t > 0.4:
				st = "forca"
				st_t = 0.0
				big_map = false
		"forca":
			meter = minf(1.0, st_t / byd(1.45, 1.25, 1.05))
			pw = meter
			an = -meter * 1.2 if _putting() else 0.75 * ease(meter, 0.6)
			_anim(A(), stick, stick_kind, an, _putting())
			if (Ctl.hit("a") and st_t > 0.12) or meter >= 1.0:
				st = "volta"
				st_t = 0.0
				an0 = an
		"volta":
			var T := byd(0.80, 0.66, 0.54) * lerpf(0.75, 1.0, pw) * Sport.ease_k()
			meter = lerpf(pw, 0.0, st_t / T)
			var u := clampf(st_t / T, 0, 1)
			an = lerpf(an0, 0.0, u) if _putting() else lerpf(an0, 1.0, u * u)
			_anim(A(), stick, stick_kind, an, _putting())
			if (Ctl.hit("a") and st_t > 0.15) or meter < -0.14:
				err = clampf(meter, -0.14, 0.2)
				if absf(err) < 0.016:
					err = 0.0
				_strike()
		"voo":
			an += dt * (3.5 if stick_kind == 2 else 1.0)
			if stick_kind == 2:
				an = minf(an, 1.0)
			_anim(A(), stick, stick_kind, an, stick_kind == 2)
			_fly(dt)
		"rival":
			_rival_tick(dt)


func _strike() -> void:
	strokes += 1
	st = "voo"
	st_t = 0.0
	from = bp
	land_cam = Vector3.ZERO
	if _putting():
		an = 0.0
		B = _launch_putt(bp, aimang, putt_max * pw, err)
		Sfx.play("golfe", 0.35, 1.2)
		return
	an = 1.0
	var noise := rng.randfn(0.0, {"tee": 0.012, "fairway": 0.012, "colar": 0.02, "rough": 0.05, "areia": 0.06}.get(lie, 0.02) as float)
	var spread := 1.0 + 0.28 * game_plan
	B = _launch(bp, aimang, pw * _swing_power(), err * spread, club, typ, shape, lie, noise * spread)
	Sfx.play("golfe", 0.9)
	if err == 0.0 and pw > 0.5:
		hud.pop("PERFEITO!", Hud.GOLD)
		Sfx.play("perfeito", 0.6)
	elif absf(err) > 0.08:
		hud.pop("TORTA!", Hud.CORAL)
	if lie == "areia":
		_impact(bp, B["v"], true)
		Fx.at(fx_sand, bp)


func _fly(dt: float) -> void:
	var incoming: Vector3 = B["v"]
	var e := _ball_step(B, dt, true)
	bp = B["p"]
	var bv: Vector3 = B["v"]
	ball.position = bp
	var w: Vector3 = B["w"] if B["air"] else Vector3.UP.cross(bv) / float(Bola.K.golfe.r)
	if w.length_squared() > 0.01:
		ball.rotate(w.normalized(), w.length() * dt)
	if stick_kind != 2:
		trail.push(bp, cam.position)
	match e:
		"quique":
			if _surface(bp.x, bp.z) == "areia":
				_impact(bp, incoming, false)
				Fx.at(fx_sand, bp)
			Sfx.play("quique", 0.3, 1.4)
		"arvore":
			hud.pop("NA ÁRVORE!", Hud.CORAL)
			Sfx.play("quique", 0.5, 0.7)
		"agua":
			Fx.at(fx_water, bp)
			Sfx.play("mergulho_limpo", 0.6)
			hud.say("NA ÁGUA", "Uma tacada de penalidade · drope na margem", Hud.CORAL, 2.0)
			Sfx.aww(0.6)
			strokes += 1
			st = "parou"
			_reage_tacada("agua")
			bp = _drop(B["dry"], from)
			ball.position = bp
			after(2.0, _after_shot)
			return
		"ob":
			hud.say("FORA DE CAMPO", "Uma tacada de penalidade · repete do mesmo lugar", Hud.CORAL, 2.0)
			Sfx.aww(0.6)
			strokes += 1
			st = "parou"
			_reage_tacada("ob")
			bp = from
			after(2.0, _after_shot)
			return
		"buraco":
			_holed()
			return
		"parou":
			st = "parou"
			_say_result()
			_reage_tacada("")
			after(1.5, _after_shot)
			return
	# câmeras
	if stick_kind == 2:
		cam.to(_above(bp - (flag - bp).normalized() * 2.2 + Vector3(0, 1.2, 0)), bp.lerp(flag, 0.5), 42, 3.5)
	elif st_t < 1.1:
		cam.to(_above(from - _dir() * 5.4 + Vector3(0, 2.2, 0)), bp, 34, 8.0)
	else:
		if land_cam == Vector3.ZERO and (bv.y < 0.0 or st_t > 1.6):
			# A câmera acompanha o relevo e os obstáculos do voo real.
			var fall := B.duplicate()
			for k in 360:
				if not fall["air"] or fall["land"] != Vector3.ZERO or _ball_step(fall, 1.0 / 30.0, true) == "agua":
					break
			var lp: Vector3 = fall["p"]
			var f := Vector3(bv.x, 0, bv.z).normalized()
			land_cam = _above(Vector3(lp.x, 0, lp.z) + f * 17.0 + Vector3(-f.z, 0, f.x) * 7.0, 4.2)
			cam.cut(land_cam, bp, 40)
		if land_cam != Vector3.ZERO:
			cam.to(land_cam, bp, clampf(900.0 / maxf(cam.pos.distance_to(bp), 12.0), 16, 46), 9.0)
		else:
			cam.to(_above(from - _dir() * 5.4 + Vector3(0, 2.6, 0)), bp, 24, 8.0)


## O que a tacada vale para quem bateu, de -1 (água) a 1 (abaixo do par).
func _nota_tacada(ev_: String, p: Vector3, putt: bool, n: int) -> float:
	if ev_ in ["agua", "ob"]:
		return -0.95
	var d := n - int(H["par"])
	if ev_ == "buraco":
		return 1.0 if d < 0 else (0.45 if d == 0 else -0.45)
	var longe := Vector2(flag.x - p.x, flag.z - p.z).length()
	if putt:
		return -0.75 if longe < 2.5 else -0.2
	match _surface(p.x, p.z):
		"green":
			return 0.85 if longe < 4.0 else 0.4
		"areia":
			return -0.6
		"rough":
			return -0.4
	return 0.1


## Sai da pose da batida com o taco solto na mão direita e reage ao resultado.
func _solta_taco(a: Athlete, sk: Node3D, nota: float) -> void:
	if sk != null and sk.get_parent() == a:
		a.remove_child(sk)
		a.hold(1, sk, Transform3D(Basis(Vector3(0, 0, 1), Vector3(0.6, 0.8, 0), Vector3(-0.8, 0.6, 0)), Vector3.ZERO))
	a.grip = [0.3, 1.0]
	a.play("parado", {"blend": 0.4})
	Reage.lance(a, nota)


## A minha reação: nos lances que contam muito a transmissão corta para o jogador.
func _reage_tacada(ev_: String) -> void:
	var nota := _nota_tacada(ev_, bp, stick_kind == 2, strokes)
	_solta_taco(A(), stick, nota)
	stick_kind = -2
	if absf(nota) < 0.8:
		return
	after(0.55, func() -> void:
		if st != "parou":
			return
		var a := A()
		var p := a.position + a.basis.z * 3.7 + a.basis.x * 0.9
		cam.cut(Vector3(p.x, maxf(_h(p.x, p.z), a.position.y) + 1.55, p.z), a.position + Vector3(0, 1.2, 0), 36))


func _say_result() -> void:
	var s := _surface(bp.x, bp.z)
	var d := _dist()
	if stick_kind == 2:
		return
	hud.say({"green": "NO GREEN", "colar": "NO COLAR", "fairway": "NA PISTA", "rough": "NO MATO", "areia": "NA AREIA", "tee": "CURTA"}.get(s, "NO MATO") as String, "%s m até a bandeira" % Sport.num(d, 1 if d < 30 else 0), Hud.GOLD if s == "green" else Hud.WHITE, 1.4)
	if s == "green":
		cheer(0.7 if d < 4 else 0.45)


func _holed() -> void:
	bp = flag + Vector3(0, -0.1, 0)
	ball.position = bp
	Sfx.play("quique", 0.5, 0.7)
	holed_out = true
	st = "parou"
	_reage_tacada("buraco")
	var d := strokes - int(H["par"])
	hud.say(_score_name(strokes, d), "%d tacadas" % strokes, Hud.GOLD if d < 0 else (Hud.WHITE if d == 0 else Hud.CORAL), 2.4)
	if d < 0:
		cheer(1.0)
	elif d > 0:
		Sfx.aww(0.4)
	after(2.2, _after_shot)


func _score_name(n: int, d: int) -> String:
	if n == 1:
		return "HOLE IN ONE!"
	return {-3: "ALBATROZ!", -2: "EAGLE!", -1: "BIRDIE!", 0: "PAR", 1: "BOGEY", 2: "BOGEY DUPLO"}.get(d, "+%d" % d) as String


## Depois da tacada do jogador, os rivais do grupo jogam até alcançar o número de tacadas dele (ou até o fim).
func _after_shot() -> void:
	if phase != "play":
		return
	if not holed_out and strokes >= int(H["par"]) + 4:
		holed_out = true
		strokes = int(H["par"]) + 5
		hud.say("BOLA LEVANTADA", "Limite de tacadas: %d" % strokes, Hud.CORAL, 2.0)
	ball.position = bp
	_leaders()
	rq = []
	for q: Dictionary in riv:
		if not bool(q["done"]) and (holed_out or int(q["n"]) < strokes):
			rq.append(q)
	_rival_next()


func _rival_next() -> void:
	if phase != "play":
		return
	if rq.is_empty() and holed_out:
		for q: Dictionary in riv:
			if not bool(q["done"]):
				rq.append(q)
	if rq.is_empty():
		if holed_out:
			_close()
		else:
			_address()
		return
	var q2: Dictionary = rq.pop_front()
	_rival_go(q2)


func _skill(i: int, parte := "") -> float:
	var x := power(i)
	if parte != "":
		# cada um joga com o que tem: quem bate longe pode ser fraco no green, e a mão pesa quando o buraco vale o torneio
		x += Atributos.v(people[i], parte) - float(people[i]["forca"])
		x -= 0.16 * _nervos(i)
	return clampf((x - 0.35) / 0.65, 0.0, 1.0)


var _minds := {}


func _nervos(i: int) -> float:
	if not _minds.has(i):
		_minds[i] = Mente.new(people[i], dif, int(rng.seed) + i)
	var mt: Mente = _minds[i]
	var melhor := 999
	var meu := 0
	for k in card.size():
		var s := 0
		for v in card[k]:
			s += int(v)
		melhor = mini(melhor, s)
		if k == i:
			meu = s
	var jogados := (card[i] as Array).size() if i < card.size() else 0
	mt.stress = Mente.pressure(float(meu - melhor), 1.0 - float(jogados + 1) / 4.0, jogados >= 2)
	return mt.nerves()


## Um rival dá uma tacada: escolhe como o robô, erra conforme a força dele, e a bola voa em cena.
func _rival_go(q: Dictionary) -> void:
	var i := int(q["i"])
	var a := ath[i]
	var p: Vector3 = q["p"]
	if int(q["n"]) == 0:
		p = Vector3(0, _h(0, 0) + BR, 0)
	var li := _surface(p.x, p.z)
	if li in ["agua", "ob"]:
		li = "rough"
	var dq := Vector2(flag.x - p.x, flag.z - p.z).length()
	var sk := _skill(i, "putt" if li == "green" else ("curto" if dq < 45.0 else ("distancia" if int(q["n"]) == 0 else "ferros")))
	var swing := 1.0 + 0.052 * athlete_plan(i)
	var pl := _plan(p, li, 0.55 + 0.4 * sk, swing)
	var bl: Dictionary
	var kind := 1
	if bool(pl["putt"]):
		kind = 2
		bl = _launch_putt(p, float(pl["ang"]) + rng.randfn(0.0, lerpf(0.026, 0.008, sk)), float(pl["dist"]) * (1.0 + rng.randfn(0.0, lerpf(0.10, 0.035, sk))), 0.0)
	else:
		kind = 0 if int(pl["club"]) < 2 else 1
		var sg := lerpf(0.060, 0.018, sk) * (1.0 + 0.28 * athlete_plan(i)) * (1.5 if li in ["rough", "areia"] else 1.0)
		bl = _launch(p, float(pl["ang"]) + rng.randfn(0.0, sg), clampf(float(pl["pw"]) * (1.0 + rng.randfn(0.0, lerpf(0.07, 0.022, sk))), 0.05, 1.0) * swing, rng.randfn(0.0, lerpf(0.05, 0.015, sk)), int(pl["club"]), int(pl["typ"]), 0, li, 0.0)
	if q.get("mao") != null:
		(q["mao"] as Node3D).queue_free()
		q["mao"] = null
		a.held[1] = false
	a.emote_stop()
	if kind != int(q["kind"]) or q["stick"] == null:
		if q["stick"] != null:
			(q["stick"] as Node3D).queue_free()
		var ns := Gear.club(kind)
		a.add_child(ns)
		q["stick"] = ns
		q["kind"] = kind
	var res := _run(bl, true, true)
	var np: Vector3 = res["end"]
	var n := int(q["n"]) + 1
	var msg := ""
	match str(res["ev"]):
		"agua":
			n += 1
			np = _drop(res["dry"], p)
			msg = "na água"
		"ob":
			n += 1
			np = p
			msg = "fora de campo"
		"buraco":
			msg = _score_name(n, n - int(H["par"])).to_lower()
		_:
			var s := _surface(np.x, np.z)
			msg = "%s · %s m" % [str(LIE_NAME.get(s, "MATO")).to_lower(), Sport.num(Vector2(flag.x - np.x, flag.z - np.z).length(), 1 if s == "green" else 0)]
	var fin := str(res["ev"]) == "buraco"
	if not fin and n >= int(H["par"]) + 4:
		fin = true
		n = int(H["par"]) + 5
	a.visible = true
	_routes.erase(i)
	_stance(a, p, float(pl["ang"]))
	(q["ball"] as Node3D).visible = true
	(q["ball"] as Node3D).position = p
	(q["trail"] as Trail).clear()
	rv = {"q": q, "pts": res["pts"], "np": np, "n": n, "fin": fin, "msg": msg, "putt": kind == 2, "said": false, "ev": str(res["ev"])}
	st = "rival"
	st_t = 0.0
	var d := Vector3(cos(float(pl["ang"])), 0, sin(float(pl["ang"])))
	var sd := Vector3(-d.z, 0, d.x)
	if kind == 2:
		cam.cut(_above(p - d * 3.4 + sd * 1.6 + Vector3(0, 1.5, 0)), p.lerp(flag, 0.5), 44)
	else:
		cam.cut(_above(p - d * 6.5 + sd * 2.2 + Vector3(0, 2.2, 0), 1.4), p + d * 30.0 + Vector3(0, 3.0, 0), 44)
	note("rival %s tacada %d" % [people[i]["pais"], n])


func _rival_tick(dt: float) -> void:
	var q: Dictionary = rv["q"]
	var i := int(q["i"])
	var a := ath[i]
	var putt: bool = rv["putt"]
	slow = 2.4 if Ctl.held("a") or holed_out else 1.0
	var t0 := 0.6
	var pts: Array = rv["pts"]
	var rb: Node3D = q["ball"]
	if st_t < t0:
		var u := st_t / t0
		_anim(a, q["stick"], int(q["kind"]), -u * 0.9 if putt else 0.75 * ease(u, 0.6), putt)
		return
	if not bool(rv["said"]):
		rv["said"] = true
		if pts.size() > 1:
			_impact(pts[0], ((pts[1] as Vector3) - pts[0]) * 20.0, true)
		Sfx.play("golfe", 0.35 if putt else 0.6, 1.2 if putt else 1.0)
	var dur := clampf(pts.size() * 0.05 / 2.4, 0.8, 2.6)
	var u2 := clampf((st_t - t0) / dur, 0.0, 1.0)
	_anim(a, q["stick"], int(q["kind"]), lerpf(-0.9, 0.9, minf(u2 * 3.0, 1.0)) if putt else lerpf(0.75, 1.45, minf(u2 * 2.5, 1.0)), putt)
	if pts.size() >= 2:
		var f := u2 * (pts.size() - 1)
		var k := mini(int(f), pts.size() - 2)
		rb.position = (pts[k] as Vector3).lerp(pts[k + 1], f - k)
		if not putt:
			(q["trail"] as Trail).push(rb.position, cam.position)
	cam.to(cam.pos, rb.position, clampf(1100.0 / maxf(cam.pos.distance_to(rb.position), 12.0), 14, 44), 7.0)
	if u2 >= 1.0 and st_t > t0 + dur + 0.7:
		q["p"] = rv["np"]
		q["n"] = rv["n"]
		q["done"] = rv["fin"]
		rb.position = rv["np"]
		if pts.size() > 1:
			_impact(rb.position, ((pts[-1] as Vector3) - pts[-2]) * 20.0, false)
		if str(rv["ev"]) == "buraco" or bool(rv["fin"]):
			rb.visible = false
		hud.pop("%s: %s" % [people[i]["pais"], rv["msg"]], Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.32), 1.0)
		_rival_idle(q, false)
		_leaders()
		st = "parou"
		after(0.5, _rival_next)


## O rival espera atrás do tee e dá espaço após bater.
func _rival_idle(q: Dictionary, tee: bool) -> void:
	var a := ath[int(q["i"])]
	var p: Vector3 = q["p"]
	var rb: Node3D = q["ball"]
	if tee:
		_routes.erase(int(q["i"]))
		a.position = Vector3(p.x - 3.0, _h(p.x - 3.0, p.z * 1.6), p.z * 1.6)
		a.rotation.y = PI * 0.5
		rb.visible = false
	else:
		# A câmera ainda acompanha a bola. Deixe o jogador sair da linha
		# no lugar da batida e só avance pelo campo no corte da próxima tacada.
		var d := Vector2(flag.x - a.position.x, flag.z - a.position.z).normalized()
		var side := Vector2(d.y, -d.x) * 1.4 - d * 0.6
		var target := a.position + Vector3(side.x, 0, side.y)
		target.y = _h(target.x, target.z)
		leave_mark(int(q["i"]), target, atan2(d.x, d.y))
	a.visible = true
	if not tee and bool(q["done"]):
		# quem embocou reage antes de deixar o green
		var buraco := hi
		after(2.0, func() -> void: a.visible = hi != buraco or not bool(q["done"]))
	if q.get("mao") != null:
		(q["mao"] as Node3D).queue_free()
	q["mao"] = null
	a.held[1] = false
	if q["stick"] != null:
		if tee:
			(q["stick"] as Node3D).queue_free()
		else:
			_solta_taco(a, q["stick"], _nota_tacada(str(rv["ev"]), p, bool(rv["putt"]), int(q["n"])))
			q["mao"] = q["stick"]
		q["stick"] = null
		q["kind"] = -1
	if tee:
		a.grip = [0.3, 0.3]
		a.play("parado")


## Fecha o buraco: cartões do grupo (o que jogaram) e dos outros grupos (sorteio pela força).
func _close() -> void:
	st = "fim_buraco"
	var par := int(H["par"])
	card[me].append(strokes - par)
	for q: Dictionary in riv:
		card[int(q["i"])].append(int(q["n"]) - par)
	for i in people.size():
		if (card[i] as Array).size() <= hi:
			var m := lerpf(0.75, -0.62, _skill(i)) - (0.25 if par == 5 else 0.0)
			card[i].append(clampi(roundi(m + rng.randfn(0, 0.62)), -2, 3))
	_leaders()
	note("fim do buraco %d: %+d" % [hi + 1, strokes - par])
	after(2.6, func() -> void:
		if hi >= order.size() - 1:
			var rows := _table()
			if bool(rows[0]["p"].get("eu", false)):
				cheer(1.0)
			finish(rows, 1.0)
		else:
			_load_hole(hi + 1)
			_start_hole())


## Classificação: tacadas em relação ao par; empate decide pelo último buraco jogado, depois o anterior.
func _table() -> Array:
	var rows: Array = []
	for i in people.size():
		var s := 0
		var tb := 0.0
		var l: Array = card[i]
		for k in l.size():
			s += int(l[k])
			tb += float(l[k]) * pow(0.1, l.size() - k)
		if l.size() <= hi and st != "fim_buraco":
			if i == me:
				s += maxi(0, strokes - int(H["par"]))
			for q: Dictionary in riv:
				if int(q["i"]) == i:
					s += maxi(0, int(q["n"]) - int(H["par"]))
		rows.append({"p": people[i], "valor": float(s) + tb * 0.01 + i * 0.00001, "txt": "PAR" if s == 0 else ("%+d" % s), "i": i})
	return Sport.rank(rows, true)


# ------------------------------------------------------------------ previsão, mapa e painel

## Previsão da tacada cheia, com vento: onde cai e onde para (para o mapa e a marca de força).
func _predict(dt: float) -> void:
	pred_t -= dt
	var key := "%.3f %d %d %d %s" % [aimang, club, typ, shape, lie]
	if key == pred_key or pred_t > 0.0:
		return
	pred_key = key
	pred_t = 0.12
	if _putting():
		pred = {}
		return
	var r := _run(_launch(bp, aimang, _swing_power(), 0.0, club, typ, shape, lie, 0.0), true)
	var e: Vector3 = r["end"]
	pred = {"land": r["land"], "end": e, "ev": r["ev"], "d": Vector2(e.x - bp.x, e.z - bp.z).length()}


func _need() -> float:
	if _putting():
		return _dist() / putt_max
	if pred.is_empty() or float(pred["d"]) < 1.0:
		return _dist() / (float(CLUBS[club][1]) * _lie_k() * _swing_power())
	return _dist() / float(pred["d"])


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results)
	if phase != "play":
		return
	h.board("LÍDERES", _table())
	h.clock("%d/%d" % [hi + 1, order.size()], "BURACO · PAR %d" % int(H["par"]))
	var mine := st in ["mira", "forca", "volta"]
	h.text(Vector2(h.W - 60, 176), "tacada %d · %s" % [strokes + (1 if mine else 0), LIE_NAME.get(lie, "")], 24, Hud.WHITE, "destaque", 1, 6)
	h.text(Vector2(h.W - 60, 212), "%s m" % Sport.num(_dist(), 1 if _dist() < 30 else 0), 34, Hud.GOLD, "destaque", 1, 6)
	if big_map and st == "mira":
		_map(h, Rect2(h.W * 0.5 - 300, 110, 600, h.H - 330), true)
	else:
		_map(h, Rect2(h.W - 288, 410, 240, 380), false)
	if st == "rival":
		var q: Dictionary = rv["q"]
		h.text(Vector2(h.W * 0.5, 150), "%s  ·  tacada %d" % [str(people[int(q["i"])]["sobrenome"]).to_upper(), int(rv["n"])], 28, Hud.WHITE, "destaque", 0, 6)
		h.hint("Segure {a} para acelerar", h.H - 50, 22)
		return
	if not mine:
		return
	var c := Vector2(h.W - 130, 318)
	h.draw_circle(c, 50, Color(Hud.NAVY, 0.85), true, -1, true)
	if _putting():
		_read(h, Rect2(h.W * 0.5 + 300, h.H - 400, 250, 250))
		var g := _grad(bp.x, bp.z)
		if g.length() > 0.002:
			_arrow(h, c, (-g).rotated(-aimang - PI / 2).normalized() * 36.0, Hud.TEAL)
		h.text(c + Vector2(0, 66), "QUEDA %s%%" % Sport.num(g.length() * 100.0, 1), 19, Hud.WHITE, "destaque", 0, 5)
		if lie != "green":
			h.text(Vector2(h.W * 0.5, h.H - 196), "PUTT DE FORA DO GREEN", 28, Hud.WHITE, "destaque", 0, 7)
			h.text(Vector2(h.W * 0.5, h.H - 164), "até %d m no green (%s)" % [int(putt_max), TYPE_TIP[4]], 20, Hud.GOLD, "texto_forte", 0, 5)
	else:
		var v := Vector2(wind.x, wind.z).rotated(-aimang - PI / 2)
		_arrow(h, c, v.normalized() * 36.0, Hud.TEAL)
		h.text(c + Vector2(0, 66), "VENTO %s m/s" % Sport.num(wind.length(), 1), 19, Hud.WHITE, "destaque", 0, 5)
		var reach := float(pred.get("d", float(CLUBS[club][1]) * _lie_k() * _swing_power()))
		var bad := not pred.is_empty() and str(pred.get("ev", "")) != "parou"
		h.text(Vector2(h.W * 0.5, h.H - 196), "%s  ·  %s  ·  %s" % [CLUBS[club][0], TYPES[typ], SHAPES[shape + 2]], 28, Hud.WHITE, "destaque", 0, 7)
		h.text(Vector2(h.W * 0.5, h.H - 164), "até %d m (%s)%s" % [int(reach), TYPE_TIP[typ], "  ·  a tacada cheia cai em " + ("água" if str(pred.get("ev", "")) == "agua" else "fora de campo") if bad else ""], 20, Hud.CORAL if bad else Hud.GOLD, "texto_forte", 0, 5)
	# medidor
	var w := 720.0
	var r := Rect2(h.W * 0.5 - w * 0.5, h.H - 130, w, 26)
	h.rect(r.grow(5), Color(Hud.NAVY, 0.9), 10)
	var x0 := r.position.x + w * 0.14
	var ww := w * 0.86
	h.rect(Rect2(x0 - ww * 0.05, r.position.y, ww * 0.10, 26), Color(Hud.TEAL, 0.5), 4)
	h.rect(Rect2(x0 - ww * 0.016, r.position.y, ww * 0.032, 26), Hud.GOLD, 3)
	var need := _need()
	if need < 1.0:
		h.rect(Rect2(x0 + ww * need - 3, r.position.y - 8, 6, 42), Hud.CORAL, 3)
	if st != "mira":
		h.rect(Rect2(x0, r.position.y + 8, ww * pw, 10), Color(1, 1, 1, 0.5), 4)
		h.rect(Rect2(x0 + ww * meter - 4, r.position.y - 6, 8, 38), Color.WHITE, 3)
	var tip := "{left}{right} mira · {up}{down} taco · {x} tipo · {l}{r} efeito · {y} mapa · {a} começa"
	if _putting():
		tip = "{left}{right} mira: a bola cai para onde as setas apontam  ·  {a} começa o putt"
		if lie != "green":
			tip = "{left}{right} mira  ·  {x} volta às tacadas no ar  ·  {a} começa o putt"
	h.hint({"mira": tip, "forca": "{a} na força certa (a marca vermelha é a distância até a bandeira, sem contar o vento)", "volta": "{a} na faixa dourada"}[st], h.H - 50, 22)


## Mapa do buraco visto de cima, com a rota, a previsão da tacada e os rivais.
func _map(h: Hud, rc: Rect2, big: bool) -> void:
	h.rect(rc, Color(Hud.NAVY, 0.88), 10)
	var zmin := minf(0.0, off) - 46.0
	var zmax := maxf(0.0, off) + 46.0
	var sc := minf((rc.size.y - 24.0) / (L + 60.0), (rc.size.x - 16.0) / (zmax - zmin))
	var o := Vector2(rc.position.x + rc.size.x * 0.5 - (zmin + zmax) * 0.5 * sc, rc.end.y - 12.0 - 24.0 * sc)
	var T := func(x: float, z: float) -> Vector2: return o + Vector2(z * sc, -x * sc)
	var tee0: Vector2 = T.call(4.5, -3.5)
	h.draw_rect(Rect2(tee0, Vector2(7.0, 9.0) * sc), Color("#7fc862"))
	var cols := {"fairway": Color("#4f9a44"), "colar": Color("#62a351"), "green": Color("#8fd070"), "agua": Color("#3a8ed0"), "areia": Color("#e6d39c")}
	for it: Array in mp:
		var src: PackedVector2Array = it[1]
		var pl := PackedVector2Array()
		for k in range(0, src.size(), 1 if big else 2):
			pl.append(T.call(src[k].x, src[k].y))
		h.draw_colored_polygon(pl, cols[str(it[0])])
	if big:
		for key: Vector2i in tgrid:
			for tp: Vector3 in tgrid[key]:
				var tm: Vector2 = T.call(tp.x, tp.z)
				if rc.grow(-4.0).has_point(tm):
					h.draw_circle(tm, maxf(2.6 * sc, 1.5), Color("#1f4a22"), true, -1, true)
	# rota sugerida
	for k in route.size() - 1:
		h.draw_dashed_line(T.call(route[k].x, route[k].y), T.call(route[k + 1].x, route[k + 1].y), Color(1, 1, 1, 0.35), 1.5, 6.0)
	var fm: Vector2 = T.call(flag.x, flag.z)
	h.draw_line(fm, fm + Vector2(0, -12), Color.WHITE, 2)
	h.draw_colored_polygon(PackedVector2Array([fm + Vector2(0, -12), fm + Vector2(8, -9), fm + Vector2(0, -6)]), Hud.CORAL)
	for q: Dictionary in riv:
		var rp: Vector3 = q["p"]
		if int(q["n"]) > 0 and not bool(q["done"]):
			h.draw_circle(T.call(rp.x, rp.z), 4, Color("#ffb347"), true, -1, true)
	var bm: Vector2 = T.call(bp.x, bp.z)
	if st in ["mira", "forca", "volta"] and not _putting() and not pred.is_empty():
		var e: Vector3 = pred["end"]
		var ld: Vector3 = pred["land"]
		var em: Vector2 = T.call(e.x, e.z)
		var lm: Vector2 = T.call(ld.x, ld.z) if ld != Vector3.ZERO else em
		h.draw_line(bm, lm, Color(1, 1, 1, 0.8), 2, true)
		h.draw_line(lm, em, Color(1, 1, 1, 0.45), 2, true)
		h.draw_arc(lm, 5, 0, TAU, 14, Hud.GOLD, 2, true)
		h.draw_circle(em, 3, Hud.GOLD if str(pred["ev"]) == "parou" else Hud.CORAL, true, -1, true)
		if st != "mira":
			h.draw_circle(bm.lerp(em, meter), 4, Color.WHITE, true, -1, true)
	h.draw_circle(bm, 4.5, Color.WHITE, true, -1, true)
	if big:
		h.text(Vector2(rc.position.x + rc.size.x * 0.5, rc.position.y + 18), "BURACO %d  ·  círculo: onde cai  ·  ponto: onde para (tacada cheia, com vento)" % (hi + 1), 18, Hud.WHITE, "texto_forte", 0, 4)


## Leitura do green: setas apontam para onde a bola cai, entre a bola (embaixo) e o buraco.
func _read(h: Hud, rc: Rect2) -> void:
	h.rect(rc, Color(Hud.NAVY, 0.88), 10)
	h.text(Vector2(rc.position.x + rc.size.x * 0.5, rc.position.y - 14), "QUEDA DO GREEN", 18, Hud.WHITE, "destaque", 0, 5)
	var d := Vector2(flag.x - bp.x, flag.z - bp.z)
	var ln := maxf(d.length(), 1.5)
	var f := d.normalized() if d.length() > 0.01 else Vector2(cos(aimang), sin(aimang))
	var s := Vector2(-f.y, f.x)
	var span := ln + 1.6
	var sc := (rc.size.y - 30.0) / span
	var o := Vector2(rc.position.x + rc.size.x * 0.5, rc.end.y - 15.0 - 0.8 * sc)
	for i in 5:
		for j in 6:
			var a := (j / 5.0) * ln
			var c := (i - 2) * minf(span * 0.2, rc.size.x * 0.2 / sc)
			var w := Vector2(bp.x, bp.z) + f * a + s * c
			var g := -_grad(w.x, w.y)
			var gm := g.length()
			if gm < 0.004:
				continue
			var v := Vector2(g.dot(s), -g.dot(f)).normalized() * clampf(gm * 420.0, 6.0, 20.0)
			_arrow(h, o + Vector2(c * sc, -a * sc), v * 0.5, Hud.TEAL if gm < 0.025 else (Hud.GOLD if gm < 0.045 else Hud.CORAL), 0.4)
	h.draw_circle(o, 5, Color.WHITE, true, -1, true)
	h.draw_circle(o + Vector2(0, -ln * sc), 6, Color("#0c0d10"), true, -1, true)
	h.draw_arc(o + Vector2(0, -ln * sc), 6, 0, TAU, 14, Color.WHITE, 1.5, true)
	var ad := Vector2(cos(aimang), sin(aimang))
	var am := Vector2(ad.dot(s), -ad.dot(f)) * (ln * sc)
	h.draw_dashed_line(o, o + am, Color(1, 1, 1, 0.8), 2.0, 6.0)


func _arrow(h: Hud, c: Vector2, v: Vector2, col: Color, k := 1.0) -> void:
	var n := v.normalized()
	var s := Vector2(-n.y, n.x)
	h.draw_line(c - v, c + v * 0.6, col, 7 * k, true)
	h.draw_colored_polygon(PackedVector2Array([c + v, c + v * 0.35 + s * 17 * k, c + v * 0.35 - s * 17 * k]), col)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	match st:
		"mira":
			if bot_plan.is_empty():
				bot_plan = _plan(bp, lie, 0.85, _swing_power())
				bot_err = rng.randfn(0.0, 0.013)
			var diff := wrapf(float(bot_plan["ang"]) + (bot_err if not _putting() else bot_err * 0.5) - aimang, -PI, PI)
			var ready := absf(diff) < 0.006
			Ctl.bot_dir.x = clampf(diff * 30.0, -1.0, 1.0)
			if lie != "green":
				var tick := int(t * 20) % 2 == 0
				if typ != int(bot_plan["typ"]):
					Ctl.bot_btn["x"] = tick
					ready = false
				elif typ != 3 and typ != 4 and club != int(bot_plan["club"]):
					Ctl.bot_dir.y = (1.0 if club > int(bot_plan["club"]) else -1.0) if tick else 0.0
					ready = false
			if _dbg_map and lie != "green":
				# teste: GOLFE_MAPA=1 abre o mapa grande e espera um pouco antes de bater (para foto)
				Ctl.bot_btn["y"] = not big_map and st_t > 0.3 and st_t < 0.5
				ready = ready and st_t > 3.0
			Ctl.bot_btn["a"] = st_t > 0.8 and ready
		"forca":
			var goal := float(bot_plan.get("pw", 0.5))
			if _putting():
				goal = float(bot_plan.get("dist", 1.0)) / putt_max
			Ctl.bot_btn["a"] = meter >= minf(goal * (1.0 + bot_err * 2.0), 0.99) - 0.008
		"volta":
			Ctl.bot_btn["a"] = meter <= 0.02 + bot_err
