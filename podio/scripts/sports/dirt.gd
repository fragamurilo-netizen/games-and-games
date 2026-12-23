extends Sport
## BMX corrida e mountain bike. A pista é uma linha com altura: segurar {a} na descida empurra a bicicleta contra o
## chão e ganha velocidade; soltar na subida alivia e salta. Pousar na rampa de descida conserva a velocidade.

const DS := 0.5
const G := 9.8
const BMX_WAY := [[-46, 0], [-20, 0], [20, 0], [62, 0], [76, -7], [76, -21], [62, -28], [20, -28], [-22, -28], [-36, -35], [-36, -49], [-22, -56], [20, -56], [62, -56], [92, -56]]
const MTB_WAY := [[-30, 0], [10, 0], [60, -12], [112, 14], [122, 72], [76, 104], [20, 88], [-28, 122], [10, 172], [92, 160], [166, 184], [214, 128], [204, 52], [186, -26], [124, -66], [44, -64], [-24, -54], [-78, -30], [-120, -30]]
const MTB_H := [1, 1, 3, 10, 16, 19, 12, 7, 12, 22, 27, 20, 12, 5, 9, 4, 1, 1, 1]
## elementos: [tipo, s, ...] mesa: s, subida, topo, descida, altura | rol: s, comprimento, altura, quantos | dup: s, subida, vão, descida, altura
const BMX_EL := [["mesa", 52, 5.0, 4.5, 6.5, 1.35], ["rol", 74, 4.6, 0.62, 4], ["dup", 95, 5.0, 4.2, 6.0, 1.55],
	["mesa", 152, 4.6, 5.0, 6.0, 1.25], ["dup", 172, 4.8, 3.6, 5.8, 1.40], ["rol", 192, 4.4, 0.62, 5],
	["rol", 256, 4.4, 0.60, 4], ["mesa", 280, 5.0, 5.0, 6.5, 1.45], ["dup", 302, 4.8, 3.8, 6.0, 1.35], ["rol", 322, 4.4, 0.55, 3]]
const MTB_EL := [["rol", 52, 6.0, 0.45, 3], ["mesa", 262, 5.0, 3.5, 7.0, 0.95], ["rol", 292, 6.0, 0.50, 4], ["dup", 336, 5.0, 2.6, 6.5, 0.90], ["rol", 470, 6.5, 0.45, 3],
	["mesa", 655, 5.5, 4.0, 8.0, 1.15], ["rol", 690, 6.0, 0.55, 4], ["dup", 732, 5.0, 3.0, 7.0, 1.05], ["mesa", 775, 5.0, 4.0, 7.5, 1.0], ["rol", 860, 6.0, 0.5, 4], ["mesa", 930, 5.0, 4.0, 7.0, 1.0]]

var mtb := false
var path := PackedVector2Array()
var tan_ := PackedVector2Array()
var base := PackedFloat32Array()    # altura sem os elementos
var prof := PackedFloat32Array()    # altura com os elementos
var curv := PackedFloat32Array()
var plen := 0.0
var W := 4.0                        # meia largura
var fin := 0.0                      # chegada
var R: Array = []                   # corredores
var gate := -1.0                    # cancela: tempo até abrir
var open_ := false
var heat := 1
var clock := 0.0
var rocks: Array = []               # [s, x, raio]
var bikes: Array = []
var gate_n: Node3D
var order: Array = []
var dust: GPUParticles3D
var bid := -1
var react := -1.0
var semi: Array = []
var wait_end := -1.0
var kind := "bmx"
var last_txt := {"t": -9.0}
var samples: Array = []


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	mtb = kind == "mtb"
	hype_base = 0.22
	intro_len = 6.0
	W = 4.0 if not mtb else 1.5
	_line()
	if mtb:
		_forest()
	else:
		_stadium()
	for i in people.size():
		var c := Person.col(people[i]["pais"], 0)
		if c.get_luminance() > 0.8:
			c = Person.col(people[i]["pais"], 1)
		var b := Gear.bike(kind, c)
		add_child(b)
		bikes.append(b)
		Gear.helmet(ath[i], "bike" if mtb else "skate", c if i % 2 else Color("#f2f2f2"))
	dust = Fx.burst(self, "poeira", 18)
	if mtb:
		semi = range(people.size())
	else:
		semi = [me]
		for i in people.size():
			if i != me and semi.size() < 8:
				semi.append(i)
	_line_up(semi)


# ------------------------------------------------------------------ traçado

func _line() -> void:
	var w: Array = MTB_WAY if mtb else BMX_WAY
	var pts := PackedVector2Array()
	var hs := PackedFloat32Array()
	for i in w.size() - 1:
		var p0 := _wp(w, i - 1)
		var p1 := _wp(w, i)
		var p2 := _wp(w, i + 1)
		var p3 := _wp(w, i + 2)
		var n := maxi(6, int(p1.distance_to(p2) / 1.0))
		for k in n:
			var u := k / float(n)
			var u2 := u * u
			var u3 := u2 * u
			pts.append(0.5 * (2.0 * p1 + (p2 - p0) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * u3))
			if mtb:
				hs.append(lerpf(MTB_H[i], MTB_H[i + 1], smoothstep(0.0, 1.0, u)))
			else:
				hs.append(0.0)
	path = PackedVector2Array([pts[0]])
	base = PackedFloat32Array([hs[0]])
	var acc := 0.0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var d := a.distance_to(pts[i])
		var s := DS - acc
		while s <= d:
			path.append(a.lerp(pts[i], s / d))
			base.append(lerpf(hs[i - 1], hs[i], s / d))
			s += DS
		acc = d - (s - DS)
	var N := path.size()
	plen = (N - 1) * DS
	fin = plen - 24.0 if not mtb else 985.0
	for i in N:
		tan_.append((path[mini(i + 2, N - 1)] - path[maxi(i - 2, 0)]).normalized())
	for i in N:
		var a := tan_[maxi(i - 5, 0)]
		var b := tan_[mini(i + 5, N - 1)]
		curv.append(a.angle_to(b) / (10.0 * DS))        # + vira para a direita de quem anda (x cresce, z cresce)
	# suaviza a curva para a parede inclinada nascer e morrer aos poucos
	for q in 2:
		var c2 := curv.duplicate()
		var k := 9 if not mtb else 5
		for i in N:
			var sm := 0.0
			for j in range(-k, k + 1):
				sm += curv[clampi(i + j, 0, N - 1)]
			c2[i] = sm / (2.0 * k + 1.0)
		curv = c2
	if not mtb:
		for i in N:
			var s := i * DS
			base[i] = 7.6 * (1.0 - smoothstep(4.0, 34.0, s))
	prof = base.duplicate()
	for e: Array in (MTB_EL if mtb else BMX_EL):
		if e[0] == "rol":
			for k in int(e[4]):
				_bump(float(e[1]) + k * float(e[2]), float(e[2]) * 0.5, 0.0, float(e[2]) * 0.5, float(e[3]))
		elif e[0] == "mesa":
			_bump(e[1], e[2], e[3], e[4], e[5])
		else:
			# duplo: rampa, vão fundo e recepção
			_bump(e[1], e[2], 0.5, 1.6, e[5])
			_bump(float(e[1]) + float(e[2]) + float(e[3]) - 1.4, 1.9, 0.5, e[4], float(e[5]) * 0.94)
	if mtb:
		var rg := RandomNumberGenerator.new()
		rg.seed = 5
		for q: Array in [[120, 158, 9], [205, 250, 9], [385, 455, 14], [560, 640, 15], [810, 850, 8]]:
			for k in int(q[2]):
				rocks.append([lerpf(q[0], q[1], (k + rg.randf_range(0.1, 0.9)) / float(q[2])), rg.randf_range(-1.1, 1.1), rg.randf_range(0.16, 0.30)])


static func _wp(w: Array, i: int) -> Vector2:
	var q: Array = w[clampi(i, 0, w.size() - 1)]
	return Vector2(q[0], q[1])


func _bump(s: float, up: float, flat: float, down: float, h: float) -> void:
	for i in range(int(s / DS), mini(int((s + up + flat + down) / DS) + 2, prof.size())):
		var x := i * DS - s
		var y := 0.0
		if x < 0.0 or x > up + flat + down:
			continue
		if x < up:
			# rampa que abre no fim (lábio)
			var u := x / up
			y = h * lerpf(0.5 - 0.5 * cos(PI * u), u * u, 0.45)
		elif x < up + flat:
			y = h
		else:
			y = h * (0.5 + 0.5 * cos(PI * (x - up - flat) / down))
		prof[i] = maxf(prof[i], base[i] + y)


func _f(a: PackedFloat32Array, s: float) -> float:
	var q := clampf(s / DS, 0.0, a.size() - 1.001)
	var i := int(q)
	return lerpf(a[i], a[i + 1], q - i)


func _slope(s: float) -> float:
	return (_f(prof, s + 0.35) - _f(prof, s - 0.35)) / 0.7


func _p2(s: float) -> Vector2:
	var q := clampf(s / DS, 0.0, path.size() - 1.001)
	var i := int(q)
	return path[i].lerp(path[i + 1], q - i)


func _t2(s: float) -> Vector2:
	var q := clampf(s / DS, 0.0, path.size() - 1.001)
	var i := int(q)
	return tan_[i].lerp(tan_[i + 1], q - i).normalized()


## Curva inclinada: altura extra em x (+ esquerda).
func _bank(s: float, x: float) -> float:
	var c := _f(curv, s)
	var k := clampf(absf(c) * (13.0 if not mtb else 9.0), 0.0, 1.0)
	if k < 0.05:
		return 0.0
	# c > 0 vira à direita: o lado de fora é a esquerda
	var u := clampf((x * signf(c) / W + 1.0) * 0.5, 0.0, 1.2)
	return k * (2.3 if not mtb else 0.42) * pow(u, 1.7)


func _pt(s: float, x: float, y := 0.0) -> Vector3:
	var p := _p2(s)
	var t_ := _t2(s)
	var l := Vector2(t_.y, -t_.x)
	return Vector3(p.x + l.x * x, _f(prof, s) + _bank(s, x) + y, p.y + l.y * x)


func _ribbon(xs: Array, mat: Material, lift := 0.0, s0 := 0.0, s1 := -1.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if s1 < 0.0:
		s1 = plen
	var n := int((s1 - s0) / DS)
	var m := xs.size()
	for i in n + 1:
		var s := s0 + i * DS
		for x: float in xs:
			var p := Vector3.ZERO
			if absf(x) <= W + 0.5:
				p = _pt(s, x, lift)
			else:
				# talude até o terreno
				p = _pt(s, signf(x) * (W + 0.5))
				var t_ := _t2(s)
				var l := Vector2(t_.y, -t_.x) * signf(x)
				var gy := (_f(base, s) if mtb else 0.0) - 0.35
				var h := maxf(p.y - gy, 0.1)
				p += Vector3(l.x, 0, l.y) * h * 1.25
				p.y = gy
			st.add_vertex(p)
	for i in n:
		for k in m - 1:
			var o := i * m + k
			for q: int in [o, o + 1, o + m + 1, o, o + m + 1, o + m]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


# ------------------------------------------------------------------ cenários

func _stadium() -> void:
	Stage.sky(self, str(ev["p"].get("hora", "dia")), 40.0)
	Stage.ground(self, "grama", Vector2(420, 420), Vector3(20, -0.05, -28))
	_ribbon([-99.0, -W - 0.5, -W, -W * 0.5, 0.0, W * 0.5, W, W + 0.5, 99.0], Stage.floor_mat("terra", {"col": Color("#c8a273"), "col2": Color("#b48c5e"), "rel_k": 0.35}))
	# curvas de asfalto e bordas brancas
	for i in range(1, path.size() - 1):
		if absf(curv[i]) > 0.045 and absf(curv[i - 1]) <= 0.045:
			var j := i
			while j < path.size() - 1 and absf(curv[j]) > 0.045:
				j += 1
			_ribbon([-W + 0.05, -W * 0.5, 0.0, W * 0.5, W - 0.05], Stage.floor_mat("asfalto"), 0.012, i * DS, j * DS)
	var wm := Stage.floor_mat("liso", {"col": Color("#f4f4f0"), "col2": Color("#e8e8e2")})
	for sg: float in [-1.0, 1.0]:
		_ribbon([sg * W - 0.07, sg * W + 0.07] if sg > 0 else [-W - 0.07, -W + 0.07], wm, 0.02)
	# rampa de largada
	var b := Build.new()
	var g0 := _pt(3.4, 0)
	b.color(Color("#1c2850"), 0.6)
	b.box(Vector3(g0.x - 6.5, 3.6, g0.z), Vector3(8.0, 7.2, 12.0))
	b.color(Color("#f2f2f2"), 0.5)
	b.box(Vector3(g0.x - 6.5, 7.55, g0.z), Vector3(8.2, 0.12, 12.2))
	for sg: float in [-1.0, 1.0]:
		for i in 4:
			b.cyl(Vector3(g0.x - 10.0 + i * 2.6, 7.6, g0.z + sg * 6.0), Vector3(g0.x - 10.0 + i * 2.6, 8.7, g0.z + sg * 6.0), 0.035, 6)
		b.cyl(Vector3(g0.x - 10.2, 8.7, g0.z + sg * 6.0), Vector3(g0.x - 2.2, 8.7, g0.z + sg * 6.0), 0.04, 6)
		b.color(Color("#ff5a4e") if sg > 0 else Color("#17c3b2"), 0.5)
		b.box(Vector3(g0.x + 1.0, 9.6, g0.z + sg * 5.4), Vector3(0.4, 5.6, 0.4))
	b.color(Color("#1c2850"), 0.5)
	b.box(Vector3(g0.x + 1.0, 12.2, g0.z), Vector3(0.5, 1.3, 11.4))
	add_child(b.node())
	Stage.label(self, "JOGOS MUNDIAIS 2028", Vector3(g0.x + 1.28, 12.2, g0.z), 0.95, Color.WHITE, Vector3(0, 90, 0))
	_finish_arch()
	# cancela
	var gb := Build.new()
	gb.color(Color("#ffd23d"), 0.4)
	gb.box(Vector3(0, 0.28, 0), Vector3(0.06, 0.56, W * 2.0))
	gate_n = gb.node()
	add_child(gate_n)
	gate_n.position = _pt(5.2, 0)
	Stage.stand(self, Vector3(84, 0, 10.0), Vector3(-26, 0, 10.0) , 16, {"seed": 4, "inv": true})
	Stage.stand(self, Vector3(74, 0, -68.0), Vector3(-34, 0, -68.0), 18, {"seed": 5})
	Stage.stand(self, Vector3(-54.0, 0, -62), Vector3(-54.0, 0, -14), 14, {"seed": 6})
	Stage.stand(self, Vector3(104.0, 0, 6), Vector3(104.0, 0, -44), 14, {"seed": 7})
	Stage.boards(self, Vector3(-28, 0, 8.6), Vector3(80, 0, 8.6), 0.9, 2)
	Stage.boards(self, Vector3(-28, 0, -66.4), Vector3(70, 0, -66.4), 0.9, 1)
	var pal: Array = []
	for i in 24:
		var an := TAU * i / 24.0
		pal.append(Vector3(25 + cos(an) * rng.randf_range(125, 140), 0, -28 + sin(an) * rng.randf_range(84, 98)))
	for i in 6:
		pal.append(Vector3(-10.0 + i * 13.0, 0, -14.0 if i % 2 else -42.0))
	Stage.trees(self, pal, "palmeira", 4)
	Stage.skyline(self, Vector3(20, 0, -330), 460, 44, 6, 80.0)
	Stage.hills(self, 560.0, 90.0, Color("#8a7f5a"), 5)


func _finish_arch() -> void:
	var b := Build.new()
	var p := _pt(fin, 0)
	var t_ := _t2(fin)
	var bs := Basis(Vector3.UP, atan2(t_.x, t_.y))
	b.at(Transform3D(bs, p))
	for sg: float in [-1.0, 1.0]:
		b.color(Color("#1c2850"), 0.5)
		b.box(Vector3(sg * (W + 1.0), 2.4, 0), Vector3(0.5, 5.0, 0.5))
	b.box(Vector3(0, 5.2, 0), Vector3(W * 2.0 + 2.6, 1.0, 0.6))
	for i in 16:
		for j in 2:
			b.color(Color.WHITE if (i + j) % 2 == 0 else Color("#15181f"), 0.6)
			b.box(Vector3(-W + (i + 0.5) * W / 8.0, 0.03, j * 0.4), Vector3(W / 8.0, 0.02, 0.4))
	add_child(b.node())
	Stage.label(self, "CHEGADA", p + Vector3(0, 5.2, 0) - bs * Vector3(0, 0, 0.32), 0.7, Color.WHITE, Vector3(0, rad_to_deg(atan2(t_.x, t_.y)) + 180.0, 0))


## Terreno da montanha: média das alturas da trilha pela distância.
func _ground_h(x: float, z: float) -> float:
	var sw := 0.0
	var sh := 0.0
	var dm := 1e9
	for q: Array in samples:
		var dx := x - float(q[0])
		var dz := z - float(q[1])
		var d := dx * dx + dz * dz
		dm = minf(dm, d)
		var w := 1.0 / (d * d + 40.0)
		sw += w
		sh += w * float(q[2])
	var h := sh / sw
	dm = sqrt(dm)
	h += (sin(x * 0.061 + 1.0) * cos(z * 0.053) * 2.6 + sin(x * 0.021) * sin(z * 0.027 + 2.0) * 5.0) * smoothstep(8.0, 40.0, dm)
	return h - 0.25 - 0.9 * (1.0 - smoothstep(3.0, 7.0, dm))


func _forest() -> void:
	Stage.sky(self, str(ev["p"].get("hora", "manha")), 40.0)
	for i in range(0, path.size(), 14):
		samples.append([path[i].x, path[i].y, base[i]])
	var x0 := -210.0
	var z0 := -150.0
	var cell := 5.0
	var nx := 104
	var nz := 82
	var hs := PackedFloat32Array()
	for j in nz + 1:
		for i in nx + 1:
			hs.append(_ground_h(x0 + i * cell, z0 + j * cell))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz + 1:
		for i in nx + 1:
			st.add_vertex(Vector3(x0 + i * cell, hs[j * (nx + 1) + i], z0 + j * cell))
	for j in nz:
		for i in nx:
			var k := j * (nx + 1) + i
			for q: int in [k, k + 1, k + nx + 2, k, k + nx + 2, k + nx + 1]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Stage.floor_mat("mato", {"col": Color("#6f7a42"), "col2": Color("#8f8a52")})
	add_child(mi)
	_ribbon([-99.0, -W - 0.5, -W, -W * 0.5, 0.0, W * 0.5, W, W + 0.5, 99.0], Stage.floor_mat("terra", {"col": Color("#a47a4e"), "col2": Color("#8a6440"), "rel_k": 0.7}))
	var b := Build.new()
	for q: Array in rocks:
		var p := _pt(q[0], q[1], -0.05)
		b.color(Color("#8d8a84").darkened(fposmod(float(q[0]) * 0.37, 0.25)), 0.95)
		b.ball(p, float(q[2]), 7, Vector3(1.15, 0.72, 1.0))
	# pedras e estacas na beira
	for i in 130:
		var s := rng.randf_range(20, plen - 10)
		var sg := -1.0 if rng.randf() < 0.5 else 1.0
		var p := _pt(s, sg * W)
		var t_ := _t2(s)
		p += Vector3(t_.y, 0, -t_.x) * sg * rng.randf_range(2.2, 7.0)
		p.y = _ground_h(p.x, p.z) + 0.05
		b.color(Color("#8d8a84").darkened(rng.randf() * 0.25), 0.95)
		b.ball(p, rng.randf_range(0.2, 0.75), 7, Vector3(1.2, 0.75, 1.0))
	for i in int(plen / 9.0):
		for sg: float in [-1.0, 1.0]:
			var p := _pt(i * 9.0, sg * (W + 0.55))
			b.color(Color("#ff5a4e") if (i % 2 == 0) else Color("#f4f4f4"), 0.6)
			b.cyl(p - Vector3(0, 0.3, 0), p + Vector3(0, 0.75, 0), 0.025, 6)
	add_child(b.node())
	var tr: Array = []
	var tries := 0
	while tr.size() < 620 and tries < 6000:
		tries += 1
		var q := Vector2(rng.randf_range(-190, 290), rng.randf_range(-140, 240))
		var dm := 1e9
		for s: Array in samples:
			dm = minf(dm, Vector2(s[0], s[1]).distance_squared_to(q))
		if dm < 90.0:
			continue
		tr.append(Vector3(q.x, _ground_h(q.x, q.y) - 0.1, q.y))
	Stage.trees(self, tr, "arvore", 3)
	var seats: Array = []
	for q: Array in [[18, 60], [255, 300], [330, 356], [560, 640], [650, 700], [725, 800], [fin - 60, fin + 20]]:
		var s: float = q[0]
		while s < float(q[1]):
			for sg: float in [-1.0, 1.0]:
				if rng.randf() < 0.75:
					var t_ := _t2(s)
					var l := Vector2(t_.y, -t_.x) * sg
					var c := _p2(s) + l * (W + 2.2 + rng.randf() * 1.4)
					seats.append(Transform3D(Basis(Vector3.UP, atan2(-l.x, -l.y)), Vector3(c.x, maxf(_ground_h(c.x, c.y), _f(base, s) - 1.0), c.y)))
			s += 0.9
	Stage.crowd(self, seats, 1.0, 3, true)
	_finish_arch()
	Stage.hills(self, 560.0, 130.0, Color("#6f7a48"), 5)


# ------------------------------------------------------------------ corrida

func _line_up(ids: Array) -> void:
	R.clear()
	var n := ids.size()
	for k in people.size():
		ath[k].visible = k in ids
		bikes[k].visible = k in ids
	var lane := range(n)
	if not mtb:
		lane.sort_custom(func(a: int, b: int) -> bool: return hash(a * 7 + heat + int(rng.seed)) < hash(b * 7 + heat + int(rng.seed)))
	for k in n:
		var i: int = ids[k]
		var x := (int(lane[k]) - (n - 1) * 0.5) * (W * 2.0 - 1.0) / maxf(n - 1.0, 1.0)
		var s := 4.4
		if mtb:
			x = [-0.9, 0.0, 0.9][k % 3]
			s = 40.0 - 2.4 * (k / 3)
			if i == me:
				x = 0.0
				s = 40.0 - 2.4 * 1
			elif k == 4:
				x = 0.9
				s = 40.0 - 2.4 * ((n - 1) / 3 + 1)
		R.append({"i": i, "s": s, "x": x, "tx": x, "v": 0.0, "y": 0.0, "vy": 0.0, "air": false, "at": 0.0, "hold": false, "ph": rng.randf(), "w": power(i), "done": -1.0, "low": 0.3, "pit": 0.0, "roll": 0.0, "fall": -1.0, "stam": 1.0, "eff": (1.08 if not mtb else 1.0) if i == me else 1.0,
			"think": 0.0, "err": rng.randf_range(0.0, 0.12), "lean": 0.0, "pace": 1.0, "vis": 0.0})
	gate = 3.2 + rng.randf_range(0.0, 1.6)
	open_ = false
	react = -1.0
	clock = 0.0
	if gate_n != null:
		gate_n.rotation = Vector3.ZERO
	for r: Dictionary in R:
		_pose(r, 0.0)


func _mine() -> Dictionary:
	for r: Dictionary in R:
		if int(r["i"]) == me:
			return r
	return R[0]


func _play() -> void:
	hud.say("Semifinal" if not mtb else "Volta final", "Os quatro primeiros vão à final" if not mtb else "Guarde fôlego para as subidas", Hud.GOLD, 2.0)


func _tick(dt: float) -> void:
	if gate > 0.0:
		var g0 := gate
		gate -= dt
		for q: float in [2.4, 1.6, 0.8]:
			if g0 > q and gate <= q and gate > 0.0:
				Sfx.play("bipe", 0.7)
		if Ctl.hit("a") and gate > 0.0 and gate < 1.2:
			react = 0.45                            # queimou: a cancela segura a roda
		if gate <= 0.0:
			open_ = true
			Sfx.play("buzina", 0.7)
			clock = 0.0
	elif open_:
		clock += dt
		if gate_n != null:
			gate_n.rotation.z = move_toward(gate_n.rotation.z, -PI * 0.5, dt * 7.0)
		var mr := _mine()
		if react < 0.0:
			if Ctl.hit("a"):
				react = clock
				hud.pop("LARGADA PERFEITA" if clock < 0.22 else ("BOA LARGADA" if clock < 0.4 else "ATRASOU"), Hud.TEAL if clock < 0.22 else (Hud.GOLD if clock < 0.4 else Hud.CORAL))
				mr["v"] = 2.4 * clampf(1.0 - (clock - 0.12) * 1.6, 0.1, 1.0)
			elif clock > 0.8:
				react = 0.8
		for r: Dictionary in R:
			_step(r, dt)
		_contact(dt)
	for r: Dictionary in R:
		_pose(r, dt)
	if OS.has_environment("RASTRO") and open_ and fposmod(clock, 1.0) < dt:
		var q := _mine()
		note("s=%.0f v=%.1f y=%.1f ar=%s lug=%d f=%.2f lider=%.0f v=%.1f" % [q["s"], q["v"], q["y"], q["air"], _place_of(me), q["stam"], order[0]["s"], order[0]["v"]])
	_ranking()
	_camera(dt)
	if wait_end >= 0.0:
		wait_end += dt
		if wait_end > 2.6 or R.all(func(r: Dictionary) -> bool: return float(r["done"]) > 0.0) and wait_end > 1.6:
			wait_end = -1.0
			_heat_over()


## Um passo de física de um corredor.
func _step(r: Dictionary, dt: float) -> void:
	var is_me := int(r["i"]) == me
	if float(r["done"]) > 0.0:
		r["v"] = move_toward(float(r["v"]), 3.0, dt * 4.0)
		r["s"] = minf(float(r["s"]) + float(r["v"]) * dt, plen - 3.0)
		r["y"] = _f(prof, r["s"])
		r["air"] = false
		return
	if float(r["fall"]) >= 0.0:
		r["fall"] = float(r["fall"]) + dt
		r["v"] = move_toward(float(r["v"]), 0.0, dt * 9.0)
		r["s"] = float(r["s"]) + float(r["v"]) * dt
		r["y"] = _f(prof, r["s"])
		if float(r["fall"]) > 2.0:
			r["fall"] = -1.0
			r["v"] = 4.0
		return
	var hold := false
	var steer := 0.0
	var power_ := 1.0
	var s: float = r["s"]
	var v: float = r["v"]
	if is_me:
		if react < 0.0 or clock < react:
			return
		hold = Ctl.held("a")
		steer = -Ctl.dir.x
		if mtb:
			r["pace"] = clampf(float(r["pace"]) + Ctl.dir.y * dt * 1.2, 0.55, 1.45)
			power_ = r["pace"]
	else:
		if clock < 0.16 + float(r["err"]):
			return
		_ai(r, dt)
		hold = r["hold"]
		steer = clampf((float(r["tx"]) - float(r["x"])) * 1.6, -1, 1)
		power_ = r["pace"]
	var sl := _slope(s)
	var c := _f(curv, s)
	if mtb:
		var use := power_ * power_ * power_ * 0.0118 * (1.0 + maxf(0.0, sl) * 2.0)
		r["stam"] = clampf(float(r["stam"]) + (0.0145 - use * 1.12) * dt, 0.0, 1.0)
		power_ *= lerpf(0.62, 1.0, smoothstep(0.0, 0.18, float(r["stam"])))
	var k := float(r["eff"])
	if not bool(r["air"]):
		# descida com {a} empurra; subida com {a} pesa
		var gm := 1.0
		if sl < -0.05:
			gm = 1.55 if hold else 0.92
		elif sl > 0.05:
			gm = 1.18 if hold else 0.80
		var small := _f(prof, s) - _f(base, s) > 0.02 or not mtb
		if not small:
			gm = 1.0
		var ac := -G * sin(atan(sl)) * gm
		var Pw := (285.0 if not mtb else 460.0) * power_ * k
		var pedal := Pw / maxf(v, 2.6) / (88.0 if not mtb else 84.0) * (4.3 if not mtb else 1.0)
		if hold and absf(sl) < 0.05 or not mtb and absf(sl) > 0.16:
			pedal *= 0.35
		var drag := 0.0042 * v * v * (1.6 if not mtb else 1.0) + (0.20 if not mtb else 0.24)
		# curva: por dentro é mais curto, por fora embala; rápido demais no MTB escorrega
		var out_ := float(r["x"]) * signf(c) / W
		var bk := absf(c) * v * v
		if mtb:
			drag += maxf(0.0, bk - 5.5) * 0.42
		else:
			drag += absf(c) * 6.0 * clampf(0.2 - out_ * 0.8, 0.0, 1.0)
		if v > (16.5 if not mtb else 14.5):
			drag += (v - (16.5 if not mtb else 14.5)) * 1.2
		v = maxf(v + (ac + pedal - drag) * dt, 1.6)
		# por dentro anda menos (raio menor)
		var ds := v * dt * cos(atan(sl)) / (1.0 + float(r["x"]) * c)
		var y0 := _f(prof, s)
		var s1 := s + ds
		var y1 := _f(prof, s1)
		# decola quando o chão cai mais rápido que a bicicleta
		var vy0: float = r["vy"]
		var vg := (y1 - y0) / dt
		var pop := 0.0
		if bool(r.get("was", false)) and not hold and sl > 0.12:
			pop = 0.6
		var fallv := vy0 - G * dt
		if not hold and vg < fallv - 0.55 and v > 5.0 and vy0 > 0.6:
			r["air"] = true
			r["at"] = 0.0
			r["vy"] = vy0 * 0.80 + pop
			r["y"] = y0 + float(r["vy"]) * dt
			r["s0"] = s
			if is_me:
				Sfx.play("vento_passa", 0.3, 1.1)
		else:
			r["y"] = y1
			r["vy"] = lerpf(vy0, vg, 0.6)
			if hold and sl < -0.08 and is_me and small and fposmod(t, 0.12) < dt:
				Ctl.rumble(0.10, 0.0, 0.06)
		r["s"] = s1
		if mtb:
			_rock(r, is_me)
	else:
		r["at"] = float(r["at"]) + dt
		var g := G * (1.75 if hold else 1.0)
		r["vy"] = float(r["vy"]) - g * dt
		r["y"] = float(r["y"]) + float(r["vy"]) * dt
		v = maxf(v - 0.0035 * v * v * dt, 2.0)
		r["s"] = s + v * dt
		var gy := _f(prof, r["s"])
		if float(r["y"]) <= gy:
			r["air"] = false
			r["y"] = gy
			var sl2 := _slope(r["s"])
			var vs := float(r["vy"]) / maxf(v, 1.0)
			var mis := sl2 - vs                 # quanto a bicicleta bate de frente no chão
			var at: float = r["at"]
			if at > 0.22:
				var hit := maxf(0.0, mis - 0.10)
				if hit > 1.05 and is_me:
					_crash(r)
				elif hit > 0.48:
					v *= clampf(1.0 - hit * (0.26 if is_me else 0.26), 0.55, 1.0)
					if is_me:
						_say("BATEU SECO", Hud.CORAL)
						Sfx.play("queda", 0.6)
						Ctl.rumble(0.6, 0.6, 0.2)
						cam.shake = 0.35
				elif sl2 < -0.10:
					v += 0.75 if at > 0.35 else 0.3
					if is_me and at > 0.35:
						_say("POUSO LISO", Hud.TEAL)
						Sfx.play("skate_bate", 0.4, 0.8)
						cheer(0.35)
				else:
					v *= 0.965
				if is_me and hit <= 0.48 and sl2 >= -0.10:
					_say("CURTO" if at < 0.6 else "LONGO", Hud.GOLD)
					Sfx.play("skate_bate", 0.4, 0.7)
				if is_me:
					Fx.at(dust, _pt(r["s"], r["x"], 0.1), Vector3.UP)
			r["vy"] = sl2 * v
	r["was"] = hold
	r["v"] = v
	# lado
	var vx := steer * (3.6 if not mtb else 2.6) * (0.35 if bool(r["air"]) else 1.0) * clampf(v / 6.0, 0.3, 1.0)
	r["x"] = clampf(float(r["x"]) + vx * dt, -W + 0.35, W - 0.35)
	r["lean"] = lerpf(float(r["lean"]), steer, 1.0 - exp(-dt * 7.0))
	r["low"] = lerpf(float(r["low"]), 1.0 if hold else (0.12 if sl > 0.1 else 0.35), 1.0 - exp(-dt * 14.0))
	r["roll"] = float(r["roll"]) + v * dt
	if absf(sl) < 0.16 and not hold and not bool(r["air"]) or mtb and not hold and not bool(r["air"]):
		r["ph"] = fposmod(float(r["ph"]) + dt * clampf(v / (5.6 if not mtb else 5.0), 0.6, 2.5), 1.0)
	else:
		r["ph"] = lerpf(float(r["ph"]), 0.25 if float(r["ph"]) < 0.5 else 0.75, 1.0 - exp(-dt * 10.0))
	if float(r["s"]) >= fin:
		r["done"] = clock
		if is_me:
			_finish_me()


func _rock(r: Dictionary, is_me: bool) -> void:
	for q: Array in rocks:
		if absf(float(q[0]) - float(r["s"])) < 0.35 and absf(float(q[1]) - float(r["x"])) < float(q[2]) + 0.10:
			if float(r.get("rk", -1.0)) == float(q[0]):
				return
			r["rk"] = float(q[0])
			var k := clampf(float(q[2]) * 1.5, 0.2, 0.42)
			if Ctl.held("a") and is_me:
				k *= 1.2
			r["v"] = float(r["v"]) * (1.0 - k * (1.0 if is_me else 0.35))
			if is_me:
				_say("PEDRA!", Hud.CORAL)
				Sfx.play("queda", 0.5, 1.3)
				Ctl.rumble(0.7, 0.5, 0.18)
				cam.shake = 0.4
			return


## Inclinação do chão no ponto de pouso, segurando ou não.
func _land(r: Dictionary, hold: bool) -> float:
	var s: float = r["s"]
	var y: float = r["y"]
	var vy: float = r["vy"]
	var v: float = r["v"]
	var g := G * (1.75 if hold else 1.0)
	for k in 40:
		vy -= g * 0.045
		y += vy * 0.045
		s += v * 0.045
		if y <= _f(prof, s):
			return _slope(s) - vy / maxf(v, 1.0)
	return 0.0


## No ar: segurar ajuda a pousar mais liso?
func _dive(r: Dictionary) -> bool:
	return _land(r, true) < _land(r, false) - 0.02


func _crash(r: Dictionary) -> void:
	r["fall"] = 0.0
	r["v"] = float(r["v"]) * 0.5
	_say("CAIU!", Hud.CORAL)
	Sfx.play("queda", 1.0)
	Sfx.aww(0.8)
	Ctl.rumble(1.0, 1.0, 0.4)
	cam.shake = 0.6


func _say(s: String, c: Color) -> void:
	note(s)
	hud.pop(s, c, Vector2(hud.W * 0.5, hud.H * 0.40))


func _ai(r: Dictionary, dt: float) -> void:
	var s: float = r["s"]
	var w: float = r["w"]
	r["think"] = float(r["think"]) - dt
	if float(r["think"]) <= 0.0:
		r["think"] = rng.randf_range(0.6, 1.5)
		r["slip"] = rng.randf_range(0.0, (1.15 - w) * 0.9)
		var c := _f(curv, s + float(r["v"]) * 1.2)
		if absf(c) > 0.03:
			r["tx"] = -signf(c) * W * rng.randf_range(-0.1, 0.65)
		elif rng.randf() < 0.5:
			r["tx"] = clampf(float(r["x"]) + rng.randf_range(-1.4, 1.4), -W + 0.5, W - 0.5)
	var look := s + float(r["v"]) * (0.05 + 0.10 * float(r.get("slip", 0.0)))
	var sl := _slope(look)
	if bool(r["air"]):
		# mergulha se for pousar além da descida
		if fposmod(clock, 0.1) < dt:
			r["hold"] = _dive(r) if float(r.get("slip", 0.0)) < 0.34 else false
	else:
		r["hold"] = sl < -0.10
	# ritmo: vantagem pequena por força, e elástico leve com o jogador
	var gap := float(_mine()["s"]) - s
	r["eff"] = lerpf(0.86, 1.05, w) * (1.0 + clampf(gap * 0.0035, -0.045, 0.045)) * byd(0.95, 1.0, 1.04)
	if mtb:
		var up := _f(base, s + 14.0) - _f(base, s)
		r["pace"] = clampf(1.0 + up * 0.10 + (0.22 if s > fin - 130.0 else 0.0), 0.72, 1.32)
		for q: Array in rocks:
			var d := float(q[0]) - s
			if d > 0.5 and d < 7.0 and absf(float(q[1]) - float(r["x"])) < 0.5:
				r["tx"] = clampf(float(q[1]) + (0.75 if float(r["x"]) > float(q[1]) else -0.75), -W + 0.4, W - 0.4)


## Ombro com ombro: quem vem de trás desvia; de lado os dois se empurram.
func _contact(_dt: float) -> void:
	for i in R.size():
		for j in range(i + 1, R.size()):
			var a: Dictionary = R[i]
			var b: Dictionary = R[j]
			var ds := float(a["s"]) - float(b["s"])
			if absf(ds) > 1.7 or absf(float(a["y"]) - float(b["y"])) > 1.0:
				continue
			var dx := float(a["x"]) - float(b["x"])
			var lim := 0.62
			if absf(dx) < lim:
				var p := (lim - absf(dx)) * 0.18 * (1.0 if dx >= 0.0 else -1.0)
				a["x"] = clampf(float(a["x"]) + p, -W + 0.35, W - 0.35)
				b["x"] = clampf(float(b["x"]) - p, -W + 0.35, W - 0.35)
				if absf(ds) > 0.8:
					var back: Dictionary = b if ds > 0.0 else a
					back["v"] = float(back["v"]) * 0.996


func _ranking() -> void:
	order = R.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da := float(a["done"])
		var db := float(b["done"])
		if da > 0.0 or db > 0.0:
			return (da if da > 0.0 else 1e6) < (db if db > 0.0 else 1e6)
		return float(a["s"]) > float(b["s"]))


func _place_of(i: int) -> int:
	for k in order.size():
		if int(order[k]["i"]) == i:
			return k + 1
	return 9


func _finish_me() -> void:
	_ranking()
	var p := _place_of(me)
	hud.say("%dº lugar" % p, Sport.fmt_time(_time(clock)), Hud.GOLD if p <= 3 else Hud.WHITE, 2.4)
	cheer(1.0 if p <= 3 else 0.6)
	Sfx.play("palmas", 0.5)
	wait_end = 0.0


func _time(c: float) -> float:
	return c


func _heat_over() -> void:
	# quem não chegou termina no ritmo em que vinha
	for r: Dictionary in R:
		if float(r["done"]) <= 0.0:
			r["done"] = clock + (fin - float(r["s"])) / maxf(float(r["v"]), 6.0)
	_ranking()
	if mtb or heat == 2:
		finish(_table(), 2.0)
		return
	var ids: Array = order.slice(0, 4).map(func(r: Dictionary) -> int: return int(r["i"]))
	semi = order.map(func(r: Dictionary) -> Dictionary: return {"i": r["i"], "t": r["done"]})
	var rest_: Array = range(people.size()).filter(func(i: int) -> bool: return not semi.any(func(q: Dictionary) -> bool: return int(q["i"]) == i))
	var key := {}
	for i in people.size():
		key[i] = power(i) + rng.randf() * 0.09
	rest_.sort_custom(func(a: int, b: int) -> bool: return key[a] > key[b])
	if not me in ids:
		# eliminado: a final é simulada
		var fin_ids: Array = ids + rest_.slice(0, 4)
		fin_ids.sort_custom(func(a: int, b: int) -> bool: return key[a] > key[b])
		var rows: Array = []
		for k in fin_ids.size():
			rows.append({"p": people[fin_ids[k]], "valor": k, "txt": "Final"})
		for k in range(4, order.size()):
			rows.append({"p": people[int(order[k]["i"])], "valor": 8 + k * 2, "txt": "Semi"})
		for k in range(4, rest_.size()):
			rows.append({"p": people[rest_[k]], "valor": 9 + k * 2, "txt": "Semi"})
		hud.say("Fora da final", "Só os quatro primeiros avançam", Hud.CORAL, 2.4)
		finish(rank(rows, true), 3.0)
		return
	heat = 2
	set_meta("fora", order.slice(4).map(func(r: Dictionary) -> int: return int(r["i"])) + rest_.slice(4))
	_line_up(ids + rest_.slice(0, 4))
	hud.say("Final", "Oito na rampa, três medalhas", Hud.GOLD, 2.2)
	_camera(0.0)
	cam.cut(cam.pos, cam.at, cam.zoom)


func _table() -> Array:
	var rows: Array = []
	for r: Dictionary in order:
		rows.append({"p": people[int(r["i"])], "valor": float(r["done"]) if float(r["done"]) > 0.0 else 900.0 - float(r["s"]) * 0.1, "txt": Sport.fmt_time(_time(float(r["done"])))})
	var k := 0
	for i: int in get_meta("fora", []):
		rows.append({"p": people[i], "valor": 1000.0 + k, "txt": "Semi"})
		k += 1
	return rank(rows, true)


# ------------------------------------------------------------------ corpo e câmera

func _pose(r: Dictionary, dt: float) -> void:
	var i: int = r["i"]
	var a := ath[i]
	var s: float = r["s"]
	var x: float = r["x"]
	var t_ := _t2(s)
	var l := Vector2(t_.y, -t_.x)
	var c2 := _p2(s) + l * x
	var bank_y := _bank(s, x)
	var y := (float(r["y"]) if open_ else _f(prof, s)) + bank_y
	if not bool(r["air"]):
		y = _f(prof, s) + bank_y
	var sl := _slope(s)
	var want := atan(sl)
	if bool(r["air"]):
		# no ar o bico acompanha a descida que vem
		var ahead := atan(_slope(s + float(r["v"]) * 0.30))
		want = lerpf(float(r["pit"]), minf(ahead, 0.25), 0.5)
	r["pit"] = lerpf(float(r["pit"]), want, 1.0 - exp(-dt * (16.0 if not bool(r["air"]) else 5.0))) if dt > 0.0 else want
	var side := (_bank(s, x + 0.2) - _bank(s, x - 0.2)) / 0.4
	var c := _f(curv, s)
	var lean := clampf(c * float(r["v"]) * float(r["v"]) / G * (0.45 if side != 0.0 else 0.8), -0.75, 0.75) - float(r["lean"]) * 0.16
	var f := Vector3(t_.x * cos(float(r["pit"])), sin(float(r["pit"])), t_.y * cos(float(r["pit"])))
	var left := Vector3(l.x, side, l.y).normalized()
	var up := f.cross(left).normalized()
	left = up.cross(f)
	var bs := Basis(left, up, f) * Basis(Vector3.BACK, lean)
	var p := Vector3(c2.x, y, c2.y)
	var bk: Node3D = bikes[i]
	var bd: Dictionary = Gear.BIKES[kind]
	if float(r["fall"]) >= 0.0:
		var ft: float = r["fall"]
		var q := smoothstep(0.0, 0.35, ft) * (1.0 - smoothstep(1.5, 2.0, ft))
		bk.transform = Transform3D(bs * Basis(Vector3.BACK, 1.45 * q), p + Vector3(0, 0.12 * q, 0))
		var rg := Moves.bike(a, 0.25, bd, 1.0)
		rg["hip"] = (rg["hip"] as Vector3).lerp(Vector3(-0.7, 0.24, 0.1), q)
		rg["rot"] = (rg["rot"] as Vector3).lerp(Vector3(20, 0, -80), q)
		a.transform = Transform3D(bs, p)
		a.set_rig(rg, 0.12)
		return
	# quem passa colado na câmera some para não tapar a vista
	var seen := i == me or cam.position.distance_to(p + Vector3(0, 1, 0)) > 2.7 or phase == "intro"
	bk.visible = seen
	a.visible = seen
	bk.transform = Transform3D(bs, p)
	Gear.spin(bk, kind, float(r["roll"]), float(r["ph"]))
	var moving := open_ and float(r["v"]) > 0.3
	var stand := 1.0 if not mtb else clampf(maxf(sl * 3.0, float(r["pace"]) - 1.05) * 2.0 + (1.0 if absf(sl - _f(base, s + 0.35) + _f(base, s - 0.35)) > 0.25 or bool(r["air"]) or bool(r["hold"]) else 0.0), 0.0, 1.0)
	r["vis"] = lerpf(float(r["vis"]), stand, 1.0 - exp(-dt * 8.0)) if dt > 0.0 else stand
	var rig := Moves.bike(a, float(r["ph"]), bd, float(r["vis"]))
	var hk := a.hip_h / 0.95
	if float(r["vis"]) > 0.5:
		var low: float = r["low"]
		if bool(r["air"]):
			low = 0.75
		var atk := 1.0 if absf(sl) > 0.12 or bool(r["air"]) or low > 0.6 else 0.35
		var hip := Vector3(0, lerpf(1.06, 0.78, low) * hk, lerpf(0.0, -0.34, low))
		if mtb:
			hip.y += 0.06
		rig["hip"] = (rig["hip"] as Vector3).lerp(hip, atk)
		rig["rot"] = (rig["rot"] as Vector3).lerp(Vector3(lerpf(30, 54, low), 0, 0), atk)
		rig["hlp"] = Vector3(1.0, 0.1, -0.5)
		rig["hrp"] = Vector3(-1.0, 0.1, -0.5)
	if not moving:
		rig["hip"] = Vector3(0, 0.98 * hk, -0.12) if not mtb else rig["hip"]
	a.transform = Transform3D(bs, p)
	a.set_rig(rig, 0.06 if dt > 0.0 else 0.0)


func _camera(dt: float) -> void:
	var r := _mine()
	var s: float = r["s"]
	if gate > 0.9 and not mtb:
		var g := _pt(9.5, 0)
		cam.to(Vector3(g.x + 1.5, g.y + 1.2, g.z + 4.4 - (3.2 - gate) * 0.9), _pt(4.4, 0, 1.1), 44, 4.0)
		return
	if float(r["done"]) > 0.0:
		var c := _pt(minf(fin + 9.0, plen - 1.0), W + 1.5, 1.7)
		cam.to(c, _pt(s, r["x"], 1.0), 40, 4.0)
		return
	var back := 5.6 if not mtb else 5.2
	var p := _pt(maxf(s - back, 0.0), float(r["x"]) * 0.75)
	var y := lerpf(_f(prof, s), float(r["y"]), 0.5) + _bank(s, r["x"]) * 0.7
	p.y = maxf(p.y + 1.2, y + 2.25)
	var q := _pt(minf(s + 6.5, plen - 1.0), float(r["x"]) * 0.7)
	q.y = lerpf(q.y, y, 0.5) + 0.85
	cam.to(p, q, 52.0 + clampf((float(r["v"]) - 9.0) * 1.4, 0.0, 10.0), 8.0)
	if dt <= 0.0:
		return


func _intro_cam(u: float) -> void:
	for r: Dictionary in R:
		_pose(r, 0.0)
	if mtb:
		var g := _pt(38.0, 0)
		cam.to(g + Vector3(lerpf(16, 9, u), lerpf(7, 2.2, u), lerpf(14, 5, u)), g + Vector3(0, 1, 0), 44, 3.0)
	else:
		cam.to(Vector3(lerpf(70, 5, u), lerpf(22, 11, u), lerpf(34, 13, u)), Vector3(lerpf(15, -34, u), lerpf(0, 7.5, u), lerpf(-28, 0, u)), 48, 3.0)


# ------------------------------------------------------------------ tela e robô

func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	var r := _mine()
	var rows: Array = []
	for q: Dictionary in order:
		var gap := (float(order[0]["s"]) - float(q["s"])) / maxf(float(q["v"]), 5.0)
		rows.append({"p": people[int(q["i"])], "txt": Sport.fmt_time(_time(float(q["done"]))) if float(q["done"]) > 0.0 else ("" if gate > 0.0 or q == order[0] else "+" + Sport.num(gap, 1))})
	h.board(("Final" if heat == 2 else "Semifinal") if not mtb else str(ev["prova"]), rows)
	if gate > 0.0:
		h.clock("•" if gate > 2.4 else ("• •" if gate > 1.6 else "• • •"), "Atenção à buzina")
		h.hint("Aperte {a} quando a cancela cair" if not mtb else "Aperte {a} na buzina", h.H - 60, 28)
		return
	h.clock(Sport.fmt_time(_time(clock), 1), "%dº de %d" % [_place_of(me), R.size()])
	if float(r["done"]) > 0.0:
		return
	h.bar(Rect2(h.W * 0.5 - 170, h.H - 112, 340, 14), float(r["v"]) / 17.0, Hud.TEAL, Vector2(-1, -1), Vector2(-1, -1), "%d km/h" % int(float(r["v"]) * 3.6))
	if mtb:
		h.bar(Rect2(h.W * 0.5 + 200, h.H - 112, 170, 14), float(r["stam"]), Hud.TEAL if float(r["stam"]) > 0.25 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Fôlego")
		h.bar(Rect2(h.W * 0.5 - 370, h.H - 112, 170, 14), (float(r["pace"]) - 0.55) / 0.9, Hud.GOLD, Vector2(-1, -1), Vector2(-1, -1), "Força")
		h.hint("{left}{right} linha  ·  {up}{down} força  ·  segure {a} na descida, solte na subida", h.H - 50, 23)
	else:
		h.hint("{left}{right} linha  ·  segure {a} na descida, solte na subida", h.H - 50, 24)
	# seta sobre o jogador
	var top := _pt(r["s"], r["x"], 0.0)
	top.y = (float(r["y"]) if bool(r["air"]) else _f(prof, r["s"])) + _bank(r["s"], r["x"]) + 1.95
	if not cam.is_position_behind(top):
		var sp := cam.unproject_position(top) * (h.W / cam.get_viewport().get_visible_rect().size.x)
		h.draw_colored_polygon(PackedVector2Array([sp, sp + Vector2(-13, -20), sp + Vector2(13, -20)]), Hud.GOLD)
	# perfil da pista à frente
	_strip(h, r)


func _strip(h: Hud, r: Dictionary) -> void:
	var R0 := Rect2(h.W * 0.5 - 230, h.H - 218, 460, 62)
	h.rect(R0, Color(Hud.NAVY, 0.55), 10)
	var s: float = r["s"]
	var n := 92
	var yb := _f(base, s)
	var prev := Vector2.ZERO
	for i in n + 1:
		var q := s - 5.0 + i * 0.5
		var hgt := _f(prof, q) - (_f(base, q) if mtb else minf(_f(base, q), 99.0)) if mtb or yb < 1.0 else (_f(prof, q) - yb) * 0.35 + 1.0
		var p := Vector2(R0.position.x + R0.size.x * i / n, R0.end.y - 12.0 - clampf(hgt, -0.4, 2.2) * 20.0)
		if i > 0:
			var sl := _slope(q)
			var loc := sl if not mtb else sl - (_f(base, q + 0.35) - _f(base, q - 0.35)) / 0.7
			h.draw_line(prev, p, Hud.TEAL if loc < -0.08 else (Hud.CORAL if loc > 0.08 else Color(1, 1, 1, 0.8)), 4.0, true)
		prev = p
	var mx := R0.position.x + R0.size.x * 10.0 / n
	var my := R0.end.y - 12.0 - clampf((float(r["y"]) - _f(base, s)) if mtb or yb < 1.0 else (float(r["y"]) - yb) * 0.35 + 1.0, -0.4, 2.4) * 20.0
	h.draw_circle(Vector2(mx, my - 6), 7, Hud.GOLD, true, -1, true)


func _bot(_dt: float) -> void:
	Ctl.bot_btn["a"] = false
	Ctl.bot_dir = Vector2.ZERO
	if gate > 0.0:
		return
	var r := _mine()
	if react < 0.0:
		Ctl.bot_btn["a"] = clock > 0.2
		return
	var s: float = r["s"]
	if bool(r["air"]):
		Ctl.bot_btn["a"] = _dive(r)
	else:
		Ctl.bot_btn["a"] = _slope(s + float(r["v"]) * 0.10) < -0.10
	if mtb:
		var up := _f(base, s + 14.0) - _f(base, s)
		var want := clampf(1.0 + up * 0.10 + (0.25 if s > fin - 130.0 else 0.0), 0.72, 1.35)
		Ctl.bot_dir.y = signf(want - float(r["pace"])) if absf(want - float(r["pace"])) > 0.04 else 0.0
		var tx: float = r["tx"]
		for q: Array in rocks:
			var d := float(q[0]) - s
			if d > 0.5 and d < 8.0 and absf(float(q[1]) - float(r["x"])) < 0.5:
				tx = clampf(float(q[1]) + (0.8 if float(r["x"]) > float(q[1]) else -0.8), -W + 0.4, W - 0.4)
				break
		r["tx"] = tx
		Ctl.bot_dir.x = -clampf((tx - float(r["x"])) * 3.0, -1, 1) if absf(tx - float(r["x"])) > 0.08 else 0.0
