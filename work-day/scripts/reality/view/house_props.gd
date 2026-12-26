extends Furniture
## Desenho dos móveis próprios da casa (formas "r_*" de data/reality/moveis.json), no espaço do móvel
## (frente = +z, chão = y 0). c.mb recebe o que fica inteiro; c.wall recebe o que está preso na
## parede e some com ela no recorte. O que precisa de nó (espelho, água, luz, letreiro) vai para c.casa.

const Plants := preload("res://scripts/reality/view/house_plants.gd")
const ROUPAS := ["#d9583f", "#1f7a78", "#f2a33a", "#f3e3c8", "#7a3fa0", "#2f6db3", "#c93a6b", "#3f8f62", "#2b2d33", "#e9e4da"]


static func draw(c: Dictionary) -> bool:
	match str(c.f.forma):
		"r_nada": pass
		"r_cama": _cama(c)
		"r_criado": _criado(c)
		"r_guarda_roupa": _guarda_roupa(c)
		"r_penteadeira": _penteadeira(c)
		"r_sofa_u": _sofa_u(c)
		"r_sofa": _sofa_reto(c, false)
		"r_sofa_ext": _sofa_reto(c, true)
		"r_poltrona": _poltrona_r(c)
		"r_pufe": _pufe(c)
		"r_mesa_centro": _mesa_centro_r(c)
		"r_mesa_canto": _mesa_canto(c)
		"r_rack": _rack(c)
		"r_tapete": _tapete_r(c)
		"r_planta": _folhagem(c)
		"r_estante": _estante_r(c)
		"r_quadro": _quadro(c)
		"r_espelho_corpo", "r_espelho_parede": _espelho(c)
		"r_vidro_camera": pass
		"r_neon": c.casa.neon(c.xf * Transform3D(Basis.IDENTITY, Vector3(0, float(c.p.get("y", 2.2)), 0.05)), str(c.p.get("texto", "")), c.f.mat.luz.a, 0.46)
		"r_telao": _telao(c)
		"r_tv":
			_rbox(_w(c), 0, 1.65, 0.03, Vector3(1.62, 0.94, 0.05), 0.01, _wm(c, "moldura"))
			c.casa.tv(_t(c, 0, 1.65, 0.057), Vector2(1.56, 0.88))
		"r_geladeira": _geladeira_r(c)
		"r_torre_forno": _torre(c)
		"r_bancada_fogao": _bancada_fogao(c)
		"r_bancada_pia": _bancada_pia_r(c)
		"r_ilha": _ilha(c)
		"r_mesa_jantar": _mesa_jantar(c)
		"r_aparador": _aparador_r(c)
		"r_pendente": _pendente_r(c)
		"r_box": _box_banho(c)
		"r_ducha": _ducha(c)
		"r_cabine_vaso": _cabine_vaso(c)
		"r_pias": _pias(c)
		"r_toalheiro": _toalheiro(c)
		"r_banco": _banco(c)
		"r_lavadora": _lavadora(c)
		"r_tanque": _tanque(c)
		"r_varal": _varal(c)
		"r_prateleira": _prateleira(c)
		"r_limpeza": _limpeza(c)
		"r_trono": _trono(c)
		"r_cenario_conf": _cenario_conf(c)
		"r_camera_estudio": _camera_estudio(c)
		"r_esteira": _esteira(c)
		"r_bicicleta": _bicicleta(c)
		"r_banco_supino": _supino(c)
		"r_halteres": _halteres(c)
		"r_colchonete": _rbox(c, 0, 0.012, 0, Vector3(0.7, 0.02, 1.8), 0.009, _m(c, "tapete"))
		"r_saco": _saco(c)
		"r_mesa_jogo": _mesa_jogo(c)
		"r_rede": _rede(c)
		"r_fogueira": _fogueira(c)
		"r_espreguicadeira": _espreguicadeira(c)
		"r_guarda_sol": _guarda_sol(c)
		"r_piscina": c.casa.pool(c.xf, Vector2(c.f.def.tam[0], c.f.def.tam[1]))
		"r_palmeira": Plants.palm(c.leaf, c.mb, c.xf, c.rng, _m(c, "tronco"))
		"r_arvore": Plants.tree(c.leaf, c.mb, c.xf, c.rng, _m(c, "tronco"))
		"r_arbusto": Plants.shrub(c.leaf, c.xf, c.rng, Vector3(0.6, 0.5, 0.45))
		"r_canteiro": _canteiro(c)
		"r_holofote": _holofote(c)
		"r_poste_jardim": _poste(c)
		"r_pista": c.casa.dance_floor(c.xf, Vector2(c.f.def.tam[0], c.f.def.tam[1]))
		"r_trelica": _trelica(c)
		"r_dj": _dj(c)
		"r_bar": _bar(c)
		"r_prova_posto": _posto(c)
		"r_prova_portal": _portal(c)
		"r_prova_led": _led_prova(c)
		"r_prova_blocos": _blocos(c)
		"r_pulpito": _pulpito(c)
		_: return false
	return true


# ------------------------------------------------------------------ utilidades

## Cor de vértice: o shader de superfície multiplica sem converter, então vai em linear.
static func _cl(h: Variant) -> Color:
	return Color(str(h)).srgb_to_linear()


static func _wm(c: Dictionary, role: String) -> Material:
	return Mats.surface(c.f.mat.get(role, "mesa_branca"), 1)


static func _w(c: Dictionary) -> Dictionary:
	var d := c.duplicate()
	d.mb = c.wall
	return d


static func _glow(hex: String, e := 2.0, cut := 0) -> Material:
	return Mats.surface({"p": "liso", "a": hex, "ec": hex, "e": e, "bump": 0, "v": 0}, cut)


static func _pillow(c: Dictionary, x: float, y: float, z: float, s: float, mat: Material, yaw := 0.0, tilt := -0.3) -> void:
	_stuffed(c, _t(c, x, y, z, yaw, tilt), Vector3(s, s, s * 0.36), mat)


## Almofada ou travesseiro estufado, deitado no plano xy de `xf`: as quinas espicham, o meio dos lados recolhe
## para a costura e o pano enruga perto dela.
static func _stuffed(c: Dictionary, xf: Transform3D, size: Vector3, mat: Material, box := 4.0, edge := 0.46, pinch := 0.09, crease := 1.0) -> void:
	const N := 12
	var n := FastNoiseLite.new()
	n.seed = (c.rng as RandomNumberGenerator).randi()
	n.frequency = 1.1
	for side: float in [1.0, -1.0]:
		var rings: Array = []
		for k in N + 1:
			var r := PackedVector3Array()
			var v := sin((float(k) / N - 0.5) * PI)            # mais pontos perto da costura
			for i in N + 1:
				var u := sin((float(i) / N - 0.5) * PI)
				var fat := pow(maxf(0.0, (1.0 - pow(absf(u), box)) * (1.0 - pow(absf(v), box))), edge)
				var bump := n.get_noise_3d(u * 1.6, v * 1.6, side) * 0.16 * (1.0 - fat * 0.5) + n.get_noise_2d(u * 4.5 + side * 9.0, v * 4.5) * 0.05
				var p := Vector3(u * (1.0 - pinch * (1.0 - v * v)), v * (1.0 - pinch * (1.0 - u * u)), side * fat * (1.0 + bump * crease))
				r.append(xf * (p * size * 0.5))
			rings.append(r)
		(c.mb as MeshBatch).loft(rings, mat, false, false, Color.WHITE, [], xf.basis.z * side)


## Almofadão de estofado: mesmas medidas de uma caixa, mas cheio de pena, com costura no meio da espessura.
static func _plush(c: Dictionary, x: float, y: float, z: float, size: Vector3, mat: Material, yaw := 0.0, pitch := 0.0) -> void:
	var xf := _t(c, x, y, z, yaw, pitch)
	if size.y <= size.x and size.y <= size.z:
		xf.basis = xf.basis * Basis(Vector3.RIGHT, -PI * 0.5)
		size = Vector3(size.x, size.z, size.y)
	elif size.x < size.z:
		xf.basis = xf.basis * Basis(Vector3.UP, PI * 0.5)
		size = Vector3(size.z, size.y, size.x)
	_stuffed(c, xf, size * Vector3(1.0, 1.0, 1.14), mat, 9.0, 0.36, 0.012, 0.55)


## Pano estendido sobre a cama: acompanha a quina arredondada, cai dos lados com pregas e, no pé, a ponta sobra.
## `z0`..`z1` é o trecho coberto no comprimento; `foot` diz se ele cai também no pé da cama.
static func _drape(c: Dictionary, w: float, z0: float, z1: float, top: float, drop: float, mat: Material, foot := true, puff := 0.012) -> void:
	const R := 0.06                          # raio da quina do colchão com a colcha por cima
	var n := FastNoiseLite.new()
	n.seed = (c.rng as RandomNumberGenerator).randi()
	n.frequency = 1.0
	var reach := R * PI * 0.5 + drop         # quanto pano passa da borda
	var hx := w * 0.5 - R
	var hz := z1 - (R if foot else 0.0)
	var along: Array = []
	var nz := maxi(3, roundi((hz - z0) / 0.085))
	for k in nz + 1:
		along.append(lerpf(z0, hz, float(k) / nz))
	if foot:
		for k in 7:
			along.append(hz + reach * (k + 1) / 7.0)
	var across: Array = []
	for k in 8:
		across.append(-hx - reach * (1.0 - k / 8.0))
	var nx := maxi(6, roundi(hx * 2.0 / 0.085))
	for k in nx + 1:
		across.append(lerpf(-hx, hx, float(k) / nx))
	for k in 8:
		across.append(hx + reach * (k + 1) / 8.0)
	var rings: Array = []
	for b: float in along:
		var r := PackedVector3Array()
		for a: float in across:
			var o := Vector2(signf(a) * maxf(0.0, absf(a) - hx), maxf(0.0, b - hz) if foot else 0.0)
			var q := o.length()
			var d := o / q if q > 0.0001 else Vector2.ZERO
			var arc := minf(q / R, PI * 0.5)
			var fall := maxf(0.0, q - R * PI * 0.5)
			var hang := smoothstep(0.0, 1.0, fall / maxf(drop, 0.01))
			# prega: corre pela borda e só abre perto da barra
			var run := (b if absf(d.x) > 0.7 else a) * 9.0 + (d.x + d.y * 2.0) * 3.0
			var fold := (sin(run + 2.2 * n.get_noise_2d(run * 0.35, d.x * 5.0)) * 0.5 + n.get_noise_2d(run * 0.9, 7.0)) * 0.028 * hang
			var out := R * sin(arc) + 0.02 * hang + fold
			var y := top - R * (1.0 - cos(arc)) - fall * (1.0 - 0.10 * hang)
			var flat := 1.0 - clampf(q / (R * 1.5), 0.0, 1.0)
			y += puff * flat * (n.get_noise_2d(a * 2.6, b * 2.6) * 1.5 + n.get_noise_2d(a * 7.0 + 31.0, b * 7.0) * 0.55)
			r.append((c.xf as Transform3D) * Vector3(clampf(a, -hx, hx) + d.x * out, maxf(y, 0.085), (minf(b, hz) if foot else b) + d.y * out))
		rings.append(r)
	_sheet(c.mb, rings, mat)


## Manta largada sobre o sofá: segue o caminho (z, y) e desce torta, com pregas soltas.
static func _throw(c: Dictionary, x: float, w: float, path: Array, mat: Material) -> void:
	var n := FastNoiseLite.new()
	n.seed = (c.rng as RandomNumberGenerator).randi()
	n.frequency = 1.0
	var rows: Array = []
	for k in path.size():
		var r := PackedVector3Array()
		var p: Vector2 = path[k]
		var v := float(k) / (path.size() - 1)
		for i in 17:
			var u := i / 16.0 - 0.5
			var wave := (n.get_noise_2d(u * 6.0, v * 1.2) + 0.5 * n.get_noise_2d(u * 15.0, 9.0 + v * 2.0)) * 0.035
			r.append((c.xf as Transform3D) * Vector3(x + u * w * (1.0 - 0.10 * sin(v * PI)) + 0.05 * n.get_noise_2d(v * 3.0, 4.0) + 0.06 * (v - 0.5), p.y + maxf(0.0, wave) * (0.35 if v > 0.65 else 1.0), p.x - absf(wave) * (1.0 if v > 0.6 else 0.0)))
		rows.append(r)
	rows.reverse()                       # _sheet quer as fileiras no sentido de +z
	_sheet(c.mb, rows, mat)


## Folha de pano a partir de fileiras de pontos, lisa, com a frente sempre do lado de cima.
static func _sheet(mb: MeshBatch, rows: Array, mat: Material) -> void:
	var s: Dictionary = mb._s(mat)
	var base: int = s["v"].size()
	var nr := rows.size()
	var np: int = (rows[0] as PackedVector3Array).size()
	for k in nr:
		var r: PackedVector3Array = rows[k]
		var ra: PackedVector3Array = rows[maxi(k - 1, 0)]
		var rb: PackedVector3Array = rows[mini(k + 1, nr - 1)]
		for i in np:
			mb._vert(s, r[i], (rb[i] - ra[i]).cross(r[mini(i + 1, np - 1)] - r[maxi(i - 1, 0)]).normalized(), Color.WHITE)
	for k in nr - 1:
		for i in np - 1:
			var a := base + k * np + i
			var facing: Vector3 = s["n"][a] + s["n"][a + np + 1]
			mb._tri_idx(s, a, a + 1, a + np + 1, facing)
			mb._tri_idx(s, a, a + np + 1, a + np, facing)


static func _tube(c: Dictionary, pts: Array, r: float, mat: Material, col := Color.WHITE, segs := 8) -> void:
	var pv := PackedVector3Array()
	var rr := PackedFloat32Array()
	for p: Vector3 in pts:
		pv.append((c.xf as Transform3D) * p)
		rr.append(r)
	(c.mb as MeshBatch).tube(pv, rr, mat, col, segs)


## Planta de vaso. Folha que passaria da parede encosta nela e dobra, como numa casa de verdade.
static func _folhagem(c: Dictionary) -> void:
	var mb: MeshBatch = c.mb
	var s: Dictionary = mb._s(Plants.leaf())
	var from: int = (s["v"] as PackedVector3Array).size()
	Plants.pot(mb, c.xf, c.rng, _m(c, "vaso"))
	var plan: OfficeLayout = c.casa.layout
	var o: Vector3 = (c.xf as Transform3D).origin
	var room := plan.room_at(o)
	var lim: Array = []                         # [eixo, sentido, distância até a parede]
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		for k in 30:
			var r := plan.room_at(o + d * k * 0.05)
			if r != room and plan._edge_kind(room, r) != "":
				lim.append([d, k * 0.05 - 0.12])
				break
	if lim.is_empty():
		return
	var v: PackedVector3Array = s["v"]
	for i in range(from, v.size()):
		for l: Array in lim:
			var out := (v[i] - o).dot(l[0]) - float(l[1]) + 0.06
			if out > 0.0:
				# os últimos centímetros se espremem contra a parede e a folha sobe um pouco
				v[i] += (l[0] as Vector3) * (0.06 * (1.0 - exp(-out / 0.06)) - out) + Vector3.UP * out * 0.35
	s["v"] = v


static func _bottle(c: Dictionary, x: float, y: float, z: float, col: Color, h := 0.3, cell := -1) -> void:
	var glass := _s({"p": "liso", "a": "#ffffff", "r": 0.08, "bump": 0, "v": 0})
	_cyl(c, x, y, z, 0.036, 0.036, h * 0.62, glass, col, 14)
	_cyl(c, x, y + h * 0.62, z, 0.036, 0.013, h * 0.14, glass, col, 14)
	_cyl(c, x, y + h * 0.76, z, 0.013, 0.013, h * 0.17, glass, col, 10)
	_cyl(c, x, y + h * 0.91, z, 0.0155, 0.0155, h * 0.09, _s("#ffffff"), col.darkened(0.45), 10)
	if cell >= 0:
		_label_round(c, x, y + h * 0.13, z, 0.0366, h * 0.40, cell)


## Rótulos: folha de 8 x 5 desenhada por tools/reality/rotulos.py. `cell` = linha * 8 + coluna.
static func _label_mat(c: Dictionary) -> Material:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_rotulo.gdshader")
	m.set_shader_parameter("folha", load("res://assets/reality/objetos/rotulos.webp"))
	return c.casa.shared("rotulo", m)


static func _label_uv(cell: int, u: float, v: float) -> Vector2:
	return Vector2((float(cell % 8) + lerpf(0.015, 0.985, u)) / 8.0, (float(cell / 8) + lerpf(0.015, 0.985, v)) / 5.0)


static func _label_round(c: Dictionary, x: float, y: float, z: float, r: float, h: float, cell: int) -> void:
	## Papel em volta da frente do pote (220 graus). A frente é +z.
	var xf: Transform3D = c.xf
	var m := _label_mat(c)
	const N := 9
	for k in N:
		var a := deg_to_rad(lerpf(-110.0, 110.0, float(k) / N))
		var b := deg_to_rad(lerpf(-110.0, 110.0, float(k + 1) / N))
		var pa := Vector3(x + sin(a) * r, y, z + cos(a) * r)
		var pb := Vector3(x + sin(b) * r, y, z + cos(b) * r)
		var up := Vector3(0, h, 0)
		var u0 := float(k) / N
		var u1 := float(k + 1) / N
		(c.mb as MeshBatch).quad(xf * pa, xf * pb, xf * (pb + up), xf * (pa + up), (xf.basis * Vector3(sin((a + b) * 0.5), 0, cos((a + b) * 0.5))).normalized(), m, Color.WHITE,
			PackedVector2Array([_label_uv(cell, u0, 1.0), _label_uv(cell, u1, 1.0), _label_uv(cell, u1, 0.0), _label_uv(cell, u0, 0.0)]))


static func _label_flat(c: Dictionary, x: float, y: float, z: float, w: float, h: float, cell: int) -> void:
	## Frente da caixa ou do saco; (x, y) é o meio.
	var xf: Transform3D = c.xf
	var q := Vector3(w * 0.5, h * 0.5, 0)
	var o := Vector3(x, y, z)
	(c.mb as MeshBatch).quad(xf * (o + Vector3(-q.x, -q.y, 0)), xf * (o + Vector3(q.x, -q.y, 0)), xf * (o + q), xf * (o + Vector3(-q.x, q.y, 0)), xf.basis.z.normalized(), _label_mat(c), Color.WHITE,
		PackedVector2Array([_label_uv(cell, 0, 1), _label_uv(cell, 1, 1), _label_uv(cell, 1, 0), _label_uv(cell, 0, 0)]))


static func _books(c: Dictionary, x0: float, y: float, z: float, w: float) -> void:
	var rng: RandomNumberGenerator = c.rng
	var x := x0
	while x < x0 + w - 0.04:
		var t := rng.randf_range(0.02, 0.045)
		var h := rng.randf_range(0.17, 0.26)
		_box(c, x + t * 0.5, y + h * 0.5, z, Vector3(t * 0.94, h, 0.16), _s("#ffffff"), _cl(ROUPAS[rng.randi() % ROUPAS.size()]))
		x += t


static func _chair(c: Dictionary, x: float, z: float, yaw: float, fab: Material, pe: Material, seat := 0.46) -> void:
	## Cadeira de jantar com concha curva. Quem senta olha para +z depois do giro.
	var base := (c.xf as Transform3D) * Transform3D(Basis(UP, yaw), Vector3(x, 0, z))
	var mb: MeshBatch = c.mb
	for sx: float in [-1, 1]:
		for sz: float in [-1, 1]:
			mb.tube(PackedVector3Array([base * Vector3(sx * 0.21, 0, sz * 0.2), base * Vector3(sx * 0.16, seat - 0.03, sz * 0.15)]), PackedFloat32Array([0.011, 0.015]), pe, Color.WHITE, 7)
	mb.rbox(base * Transform3D(Basis.IDENTITY, Vector3(0, seat - 0.015, 0)), Vector3(0.46, 0.07, 0.45), 0.03, fab, Color.WHITE, 3)
	for k in 5:
		var a := (k - 2) * 0.42
		var p := Vector3(sin(a) * 0.235, seat + 0.23, -cos(a) * 0.235 + 0.015)
		mb.rbox(base * Transform3D(Basis(UP, -a) * Basis(Vector3.RIGHT, -0.1), p), Vector3(0.118, 0.40, 0.045), 0.02, fab, Color.WHITE, 2)


static func _stool(c: Dictionary, x: float, z: float, yaw: float, seat: float) -> void:
	var fab := _m(c, "assento", "couro_caramelo")
	var pe := _m(c, "pe", "latao_escovado")
	_cyl(c, x, 0, z, 0.21, 0.2, 0.018, pe, Color.WHITE, 20)
	_cyl(c, x, 0.018, z, 0.022, 0.022, seat - 0.06, pe)
	var ring := []
	for k in 17:
		var a := TAU * k / 16.0
		ring.append(Vector3(x + cos(a) * 0.17, seat * 0.38, z + sin(a) * 0.17))
	_tube(c, ring, 0.009, pe, Color.WHITE, 6)
	_cyl(c, x, seat - 0.06, z, 0.17, 0.185, 0.05, fab, Color.WHITE, 20)
	(c.mb as MeshBatch).sphere(_t(c, x, seat - 0.012, z), Vector3(0.186, 0.022, 0.186), fab, Color.WHITE, 4, 20, 0.0, 1.0)
	var b := Basis(UP, yaw)
	for k in 5:
		var a := (k - 2) * 0.35
		var p := Vector3(x, seat + 0.13, z) + b * Vector3(sin(a) * 0.19, 0, -cos(a) * 0.19)
		(c.mb as MeshBatch).rbox((c.xf as Transform3D) * Transform3D(b * Basis(UP, -a), p), Vector3(0.075, 0.2, 0.03), 0.013, fab, Color.WHITE, 2)


## Produtos de cuidado em cima da bancada: frasco com bomba, pote de creme, perfume, copo de pincéis e batom.
static func _toiletries(c: Dictionary, y: float, x0: float, z: float, n: int, dir := 1.0) -> void:
	var rng: RandomNumberGenerator = c.rng
	var x := x0
	var kinds := [0, 1, 2, 3, 4]
	for k in n:
		var t: int = kinds.pop_at(rng.randi() % kinds.size())
		var dz := z + rng.randf_range(-0.03, 0.05)
		match t:
			0:
				var i := rng.randi() % 4
				var col := _cl(["#d98bb0", "#7fc0aa", "#eab38f", "#f0b45a"][i])
				_cyl(c, x, y, dz, 0.029, 0.029, 0.125, _s("#ffffff"), col, 18)
				_cyl(c, x, y + 0.125, dz, 0.029, 0.012, 0.012, _s("#ffffff"), col, 18)
				_cyl(c, x, y + 0.137, dz, 0.011, 0.011, 0.022, _s("#ffffff"), Color.WHITE, 12)
				_box(c, x, y + 0.165, dz + 0.012, Vector3(0.016, 0.009, 0.042), _s("#ffffff"))
				_label_round(c, x, y + 0.022, dz, 0.0296, 0.082, 32 + i)
			1:
				_cyl(c, x, y, dz, 0.034, 0.036, 0.034, _s("#ffffff"), _cl("#f6eee4"), 20)
				_cyl(c, x, y + 0.034, dz, 0.037, 0.037, 0.016, _s("latao_escovado"), Color.WHITE, 20)
			2:
				_rbox(c, x, y + 0.036, dz, Vector3(0.056, 0.072, 0.026), 0.006, _s({"p": "liso", "a": "#ffffff", "r": 0.06, "bump": 0, "v": 0}), _cl(["#d9a35a", "#c98a9a", "#a9c4cf"][rng.randi() % 3]))
				_cyl(c, x, y + 0.072, dz, 0.011, 0.011, 0.024, _s("latao_escovado"), Color.WHITE, 14)
				_label_flat(c, x, y + 0.032, dz + 0.0133, 0.034, 0.034, 39)
			3:
				_cyl(c, x, y, dz, 0.032, 0.036, 0.085, _s("vaso_ceramica"), Color(2.2, 2.0, 1.8), 18)
				for b in 5:
					var a := b * 1.26
					var tip := Vector3(x + sin(a) * 0.034, y + 0.17 + 0.012 * (b % 3), dz + cos(a) * 0.034)
					_tube(c, [Vector3(x + sin(a) * 0.012, y + 0.07, dz + cos(a) * 0.012), tip], 0.0035, _s("metal_preto"))
					(c.mb as MeshBatch).sphere(_t(c, tip.x, tip.y + 0.012, tip.z), Vector3(0.010, 0.019, 0.010), _s({"p": "tecido", "a": "#ffffff", "s": 0.2}), _cl(["#6b4a3a", "#caa58a", "#2b2424"][b % 3]), 6, 10)
			_:
				for b in 3:
					var lx := x + (b - 1) * 0.026
					_cyl(c, lx, y, dz + 0.01 * (b % 2), 0.0095, 0.0095, 0.034, _s("metal_preto"), Color.WHITE, 12)
					_cyl(c, lx, y + 0.034, dz + 0.01 * (b % 2), 0.0075, 0.0075, 0.014, _s("latao_escovado"), Color.WHITE, 12)
					_cyl(c, lx, y + 0.048, dz + 0.01 * (b % 2), 0.0062, 0.0035, 0.014, _s("#ffffff"), _cl(["#b3203c", "#a8505a", "#7a2434"][b]), 12)
		x += dir * rng.randf_range(0.088, 0.115)


const CAIXAS := ["#f6b52c", "#f3e3c2", "#e6d3ae", "#214f9a", "#f4efd8", "#7a4a2c", "#e8486a", "#1f7bc0"]
const SACOS := ["#fbfaf4", "#f4e6cd", "#3a1f16", "#f3f7fb", "#f8efd9", "#eef4f8", "#f6d14a", "#e9c88f"]
const GARRAFAS := ["#4c6420", "#a8712e", "#3a1846", "#a32416", "#24100b", "#bcd8e4", "#9a1a34", "#c07a16"]


static func _shelf_goods(c: Dictionary, y: float, x0: float, x1: float, z: float) -> void:
	## Compra do mês: cada produto vem em um, dois ou três iguais, um pouco tortos, como quem guardou com pressa.
	var rng: RandomNumberGenerator = c.rng
	var x := x0
	while x < x1 - 0.1:
		var k := rng.randi() % 9
		var i := rng.randi() % 8
		var n := 1 + rng.randi() % 3
		if k == 8:
			_rbox(c, x + 0.12, y + 0.07, z, Vector3(0.22, 0.14, 0.2), 0.02, _s("palha"))
			for q in 4:
				(c.mb as MeshBatch).sphere(_t(c, x + 0.06 + 0.04 * q, y + 0.15, z + (q % 2) * 0.06 - 0.03), Vector3.ONE * 0.036, _s("#ffffff"), _cl("#e8912c") if q % 2 else _cl("#b6322a"), 6, 10)
			x += 0.27
			continue
		for q in n:
			if x > x1 - 0.1:
				break
			var dz := z + rng.randf_range(-0.03, 0.03)
			if k < 3:
				var two := rng.randf() < 0.45
				for lv in (2 if two else 1):
					_cyl(c, x + 0.05, y + lv * 0.112, dz, 0.044, 0.044, 0.11, _s("aluminio"), Color.WHITE, 18)
					_label_round(c, x + 0.05, y + 0.006 + lv * 0.112, dz, 0.0446, 0.098, i)
				x += 0.098
			elif k < 5:
				_box(c, x + 0.075, y + 0.12, dz, Vector3(0.145, 0.24, 0.07), _s("#ffffff"), _cl(CAIXAS[i]))
				_label_flat(c, x + 0.075, y + 0.12, dz + 0.0356, 0.143, 0.238, 8 + i)
				x += 0.156
			elif k < 6:
				_bottle(c, x + 0.045, y, dz, _cl(GARRAFAS[i]), 0.29, 16 + i)
				x += 0.086
			else:
				_rbox(c, x + 0.08, y + 0.095, dz, Vector3(0.15, 0.19, 0.10), 0.028, _s("#ffffff"), _cl(SACOS[i]))
				_label_flat(c, x + 0.08, y + 0.094, dz + 0.0508, 0.104, 0.144, 24 + i)
				x += 0.162
		x += rng.randf_range(0.004, 0.05)


# ------------------------------------------------------------------ quartos

static func _cama(c: Dictionary) -> void:
	var w := float(c.f.def.larg)
	var rng: RandomNumberGenerator = c.rng
	var mb: MeshBatch = c.mb
	var colcha := _m(c, "colcha")
	_rbox(c, 0, 0.19, 0, Vector3(w, 0.22, 2.08), 0.025, _m(c, "base"))
	_box(c, 0, 0.05, 0, Vector3(w - 0.16, 0.1, 1.9), _s("metal_preto"))
	_rbox(c, 0, 0.41, 0.01, Vector3(w - 0.03, 0.24, 2.0), 0.07, _m(c, "colchao"), Color.WHITE, 0.0)
	# cabeceira estofada em gomos verticais
	var gomos := maxi(3, roundi(w / 0.26))
	var alt := 1.25 if c.f.def.get("king", false) else 0.92
	for k in gomos:
		var x := -w * 0.5 + w * (k + 0.5) / gomos
		_rbox(c, x, alt * 0.5 + 0.08, -1.02, Vector3(w / gomos - 0.006, alt, 0.1), 0.04, _m(c, "cabeceira"))
	# colcha, manta no pé e o lençol dobrado por cima, cada pano com o próprio caimento
	_drape(c, w + 0.05, -0.42, 1.06, 0.566, rng.randf_range(0.20, 0.25), colcha)
	_drape(c, w + 0.075, 0.46 + rng.randf_range(-0.05, 0.03), 0.90, 0.580, rng.randf_range(0.17, 0.27), _m(c, "manta"), false, 0.009)
	_drape(c, w + 0.07, -0.50, -0.24 + rng.randf_range(-0.03, 0.02), 0.582, rng.randf_range(0.10, 0.17), _m(c, "travesseiro"), false, 0.010)
	var heads := 2 if w > 1.3 else 1
	for k in heads:
		var x := (k - (heads - 1) * 0.5) * w * 0.48
		var flat := _t(c, x, 0.615, -0.74, rng.randf_range(-0.1, 0.1), -PI * 0.5 + rng.randf_range(0.10, 0.24))
		_stuffed(c, flat, Vector3(minf(0.68, w * 0.42 + 0.22), 0.46, 0.19), _m(c, "travesseiro"))
		_pillow(c, x + rng.randf_range(-0.05, 0.05), 0.73, -0.52, 0.38, _m(c, "manta"), rng.randf_range(-0.3, 0.3), -0.75)


static func _criado(c: Dictionary) -> void:
	_rbox(c, 0, 0.29, 0, Vector3(0.38, 0.34, 0.34), 0.015, _m(c, "corpo"))
	_box(c, 0, 0.30, 0.172, Vector3(0.34, 0.012, 0.006), _s("metal_preto"))
	for sx: float in [-0.15, 0.15]:
		for sz: float in [-0.13, 0.13]:
			_cyl(c, sx, 0, sz, 0.01, 0.014, 0.13, _s("latao_escovado"), Color.WHITE, 8)
	_cyl(c, 0, 0.46, -0.03, 0.055, 0.03, 0.1, _s("vaso_ceramica"), Color(1.7, 1.2, 0.9), 14)
	_cyl(c, 0, 0.56, -0.03, 0.095, 0.075, 0.13, _m(c, "luz"), Color.WHITE, 18)
	c.casa.lamp(_t(c, 0, 0.78, 0.05).origin, Color("#ffb46a"), 0.42, 1.9, "abajur")


static func _guarda_roupa(c: Dictionary) -> void:
	var corpo := _m(c, "corpo")
	_box(c, 0, 1.12, -0.27, Vector3(2.0, 2.24, 0.03), _m(c, "interno"))
	for x: float in [-0.985, -0.33, 0.33, 0.985]:
		_box(c, x, 1.12, 0, Vector3(0.03, 2.24, 0.56), corpo)
	for y: float in [0.05, 2.24]:
		_box(c, 0, y, 0, Vector3(2.0, 0.05, 0.56), corpo)
	for k in 2:   # duas portas fechadas à esquerda, vão aberto com roupas à direita
		_rbox(c, -0.657 + k * 0.656, 1.14, 0.285, Vector3(0.645, 2.1, 0.022), 0.006, corpo)
		_box(c, -0.657 + k * 0.656 + (0.27 if k == 0 else -0.27), 1.15, 0.302, Vector3(0.014, 0.5, 0.016), _s("latao_escovado"))
	_hcyl(c, 0.657, 1.98, 0, 0.013, 0.63, _s("latao_escovado"))
	var rng: RandomNumberGenerator = c.rng
	for k in 9:
		var h := rng.randf_range(0.6, 0.95)
		_rbox(c, 0.39 + k * 0.067, 1.93 - h * 0.5, 0.02, Vector3(0.045, h, 0.4), 0.018, _s({"p": "tecido", "a": "#ffffff", "s": 0.4}), _cl(ROUPAS[rng.randi() % ROUPAS.size()]), rng.randf_range(-0.08, 0.08))
	for y: float in [0.42, 0.78]:
		_box(c, 0.657, y, 0, Vector3(0.63, 0.025, 0.5), corpo)
		for k in 3:
			_rbox(c, 0.45 + k * 0.2, y + 0.075, 0.02, Vector3(0.17, 0.12, 0.3), 0.025, _s({"p": "tecido", "a": "#ffffff", "s": 0.4}), _cl(ROUPAS[rng.randi() % ROUPAS.size()]))
	_rbox(c, -0.4, 2.39, 0, Vector3(0.75, 0.24, 0.42), 0.05, _s("couro_caramelo"))   # mala em cima


static func _penteadeira(c: Dictionary) -> void:
	_rbox(c, 0, 0.75, 0, Vector3(1.3, 0.05, 0.5), 0.012, _m(c, "corpo"))
	for sx: float in [-0.45, 0.45]:
		_rbox(c, sx, 0.61, -0.01, Vector3(0.36, 0.22, 0.44), 0.01, _m(c, "corpo"))
		_box(c, sx, 0.61, 0.215, Vector3(0.1, 0.014, 0.014), _s("latao_escovado"))
		_cyl(c, sx * 1.3, 0, 0.18, 0.012, 0.016, 0.5, _s("latao_escovado"), Color.WHITE, 8)
		_cyl(c, sx * 1.3, 0, -0.18, 0.012, 0.016, 0.5, _s("latao_escovado"), Color.WHITE, 8)
	var w := _w(c)
	_rbox(w, 0, 1.42, -0.235, Vector3(1.0, 1.12, 0.035), 0.012, Mats.surface("latao_escovado", 1))
	c.casa.mirror(_t(c, 0, 1.42, -0.212), Vector2(0.84, 0.98))
	for k in 5:
		for sx: float in [-0.46, 0.46]:
			(w.mb as MeshBatch).sphere(_t(c, sx, 1.02 + k * 0.2, -0.205), Vector3.ONE * 0.026, _glow("#ffdcae", 2.6, 1), Color.WHITE, 6, 10)
	var rng: RandomNumberGenerator = c.rng
	for side: float in [-1, 1]:
		_toiletries(c, 0.775, side * 0.50, rng.randf_range(-0.10, -0.04), rng.randi_range(3, 4), -side)
	c.casa.lamp(_t(c, 0, 1.6, 0.25).origin, Color("#ffd9ae"), 0.5, 2.4, "abajur")


# ------------------------------------------------------------------ estofados

static func _sofa_u(c: Dictionary) -> void:
	var fab := _m(c, "estofado")
	var al := [_m(c, "almofada1"), _m(c, "almofada2"), _m(c, "almofada3")]
	# bases
	_rbox(c, 0, 0.19, 1.86, Vector3(8.1, 0.22, 0.86), 0.04, fab)
	for sx: float in [-1, 1]:
		_rbox(c, sx * 3.665, 0.19, -0.37, Vector3(0.83, 0.22, 3.6), 0.04, fab)
		_box(c, sx * 3.66, 0.045, -0.35, Vector3(0.7, 0.09, 3.4), _s("metal_preto"))
	_box(c, 0, 0.045, 1.85, Vector3(7.9, 0.09, 0.7), _s("metal_preto"))
	# assentos soltos
	for k in 7:
		_plush(c, -2.76 + k * 0.92, 0.365, 1.76, Vector3(0.905, 0.17, 0.72), fab)
	for sx: float in [-1, 1]:
		_plush(c, sx * 3.62, 0.365, 1.80, Vector3(0.80, 0.17, 0.80), fab)
		for k in 4:
			_plush(c, sx * 3.59, 0.365, -1.71 + k * 0.905, Vector3(0.70, 0.17, 0.89), fab)
		_rbox(c, sx * 3.665, 0.38, -2.18, Vector3(0.83, 0.50, 0.14), 0.05, fab)   # braço da ponta
		for k in 5:
			_plush(c, sx * 4.0, 0.60, -1.72 + k * 0.905, Vector3(0.2, 0.52, 0.89), fab)
	for k in 9:
		_plush(c, -3.6 + k * 0.9, 0.60, 2.2, Vector3(0.89, 0.52, 0.2), fab)
	# almofadas em grupos
	var rng: RandomNumberGenerator = c.rng
	for x: float in [-3.45, -3.1, -1.9, -0.45, -0.12, 1.2, 2.55, 3.15, 3.5]:
		_pillow(c, x, 0.66, 2.02, rng.randf_range(0.40, 0.48), al[rng.randi() % 3], rng.randf_range(-0.25, 0.25) + PI, -0.35)
	for sx: float in [-1, 1]:
		for z: float in [-1.75, -0.55, 0.6]:
			_pillow(c, sx * 3.83, 0.66, z + rng.randf_range(-0.1, 0.1), rng.randf_range(0.40, 0.46), al[rng.randi() % 3], -sx * PI * 0.5 + rng.randf_range(-0.2, 0.2), -0.35)
	_throw(c, 2.0, 0.62, [Vector2(2.02, 0.80), Vector2(2.0, 0.62), Vector2(1.96, 0.50), Vector2(1.86, 0.474), Vector2(1.7, 0.476), Vector2(1.55, 0.474), Vector2(1.43, 0.462), Vector2(1.375, 0.43),
		Vector2(1.36, 0.36), Vector2(1.355, 0.28), Vector2(1.35, 0.20), Vector2(1.345, 0.15)], al[2])


static func _sofa_reto(c: Dictionary, ext: bool) -> void:
	var fab := _m(c, "estofado")
	var w := 2.3
	if ext:
		var wood := _m(c, "corpo")
		_box(c, 0, 0.2, -0.03, Vector3(w, 0.06, 0.8), wood)
		for sx: float in [-1, 1]:
			_box(c, sx * (w * 0.5 - 0.03), 0.3, -0.03, Vector3(0.06, 0.6, 0.8), wood)
		for k in 4:
			_box(c, 0, 0.36 + k * 0.11, -0.41, Vector3(w, 0.08, 0.03), wood)
	else:
		_rbox(c, 0, 0.19, -0.03, Vector3(w, 0.2, 0.84), 0.04, fab)
		_box(c, 0, 0.045, -0.03, Vector3(w - 0.2, 0.09, 0.7), _s("metal_preto"))
		for sx: float in [-1, 1]:
			_rbox(c, sx * (w * 0.5 - 0.075), 0.38, -0.03, Vector3(0.15, 0.42, 0.84), 0.06, fab)
	for k in 3:
		_plush(c, -0.67 + k * 0.67, 0.355, 0.03, Vector3(0.655, 0.16, 0.7), fab)
		_plush(c, -0.67 + k * 0.67, 0.62, -0.31, Vector3(0.655, 0.46, 0.17), fab, 0.0, -0.12)
	var rng: RandomNumberGenerator = c.rng
	for x: float in [-0.8, 0.82]:
		_pillow(c, x, 0.62, -0.13, 0.42, _m(c, "almofada1"), rng.randf_range(-0.3, 0.3), -0.35)


static func _poltrona_r(c: Dictionary) -> void:
	var fab := _m(c, "estofado")
	_cyl(c, 0, 0, 0, 0.27, 0.26, 0.03, _m(c, "pe"), Color.WHITE, 24)
	_cyl(c, 0, 0.03, 0, 0.04, 0.04, 0.18, _m(c, "pe"))
	_cyl(c, 0, 0.2, 0, 0.33, 0.37, 0.13, fab, Color.WHITE, 24)
	_plush(c, 0, 0.375, 0.04, Vector3(0.6, 0.13, 0.6), fab)
	for k in 13:   # concha contínua: encosto alto no centro, braço nas pontas
		var a := (k - 6) * 0.285
		var hh := lerpf(0.30, 0.62, pow(maxf(0.0, cos(a * 0.92)), 1.3))
		(c.mb as MeshBatch).rbox(_t(c, sin(a) * 0.385, 0.24 + hh * 0.5, -cos(a) * 0.36, -a, -0.06), Vector3(0.135, hh, 0.09), 0.04, fab, Color.WHITE, 3)
	_pillow(c, 0, 0.60, -0.2, 0.36, _s({"p": "tecido", "a": "#f3e3c8", "s": 0.4}), 0.1, -0.35)


static func _pufe(c: Dictionary) -> void:
	var fab := _m(c, "estofado")
	var h := 0.4
	var prof: Array[Vector2] = []
	for k in 13:   # perfil de superelipse: pufe redondo e estufado
		var t := k / 12.0 * 2.0 - 1.0
		prof.append(Vector2(0.20 + 0.11 * pow(maxf(0.0, 1.0 - pow(absf(t), 2.6)), 0.5), h * (t * 0.5 + 0.5)))
	for k in 12:
		(c.mb as MeshBatch).cyl(_t(c, 0, prof[k].y, 0), prof[k].x, prof[k + 1].x, prof[k + 1].y - prof[k].y, fab, Color.WHITE, 28, k == 11)
	(c.mb as MeshBatch).sphere(_t(c, 0, h, 0), Vector3(0.2, 0.03, 0.2), fab, Color.WHITE, 4, 28, 0.0, 1.0)
	for k in 8:   # costuras
		var a := TAU * k / 8.0
		var pts := []
		for q in prof:
			pts.append(Vector3(cos(a) * (q.x + 0.001), q.y, sin(a) * (q.x + 0.001)))
		_tube(c, pts, 0.004, fab, Color(0.6, 0.6, 0.6), 4)
	(c.mb as MeshBatch).sphere(_t(c, 0, h + 0.028, 0), Vector3(0.028, 0.01, 0.028), fab, Color(0.6, 0.6, 0.6), 4, 10)


static func _mesa_centro_r(c: Dictionary) -> void:
	var t := _m(c, "tampo")
	for d: Array in [[-0.2, 0.0, 0.52, 0.36], [0.44, 0.22, 0.34, 0.27], [0.42, -0.36, 0.26, 0.44]]:
		_cyl(c, d[0], d[3] - 0.035, d[1], d[2], d[2], 0.035, t, Color.WHITE, 36)
		_cyl(c, d[0], d[3] - 0.05, d[1], d[2] * 0.97, d[2] * 0.97, 0.015, _m(c, "pe"), Color.WHITE, 36)
		_cyl(c, d[0], 0, d[1], d[2] * 0.42, d[2] * 0.30, d[3] - 0.05, _m(c, "pe"), Color.WHITE, 24)
	_cyl(c, -0.3, 0.36, 0.05, 0.1, 0.17, 0.07, _s("vaso_ceramica"), Color(2.4, 1.2, 0.7), 20)
	for k in 5:
		var a := k * 1.3
		(c.mb as MeshBatch).sphere(_t(c, -0.3 + cos(a) * 0.075, 0.44, 0.05 + sin(a) * 0.075), Vector3.ONE * 0.042, _s("#ffffff"), [_cl("#e8912c"), _cl("#8fae2e"), _cl("#c33a2a")][k % 3], 6, 10)
	_box(c, 0.03, 0.372, -0.2, Vector3(0.22, 0.02, 0.3), _s("#ffffff"), _cl("#1f7a78"), 0.3)
	_box(c, 0.03, 0.39, -0.2, Vector3(0.19, 0.016, 0.27), _s("#ffffff"), _cl("#f2a33a"), 0.1)
	_mug(c, 0.5, 0.25, 0.27, _cl("#e4573d"))


static func _mesa_canto(c: Dictionary) -> void:
	_cyl(c, 0, 0.5, 0, 0.25, 0.25, 0.03, _m(c, "tampo"), Color.WHITE, 28)
	_cyl(c, 0, 0.02, 0, 0.015, 0.015, 0.49, _m(c, "pe"))
	_cyl(c, 0, 0, 0, 0.17, 0.16, 0.02, _m(c, "pe"), Color.WHITE, 24)
	_cyl(c, 0, 0.53, 0, 0.05, 0.035, 0.16, _s("vaso_ceramica"), Color(1.4, 1.9, 1.8), 14)
	Plants.tuft(c.mb, _t(c, 0, 0.68, 0), c.rng, 9, 0.24, Color("#4d8a3c"))


static func _rack(c: Dictionary) -> void:
	_rbox(c, 0, 0.30, 0, Vector3(4.4, 0.32, 0.42), 0.012, _m(c, "corpo"))
	_box(c, 0, 0.125, 0.02, Vector3(4.2, 0.012, 0.36), _m(c, "luz"))
	_box(c, 0, 0.06, -0.02, Vector3(4.0, 0.12, 0.3), _s("metal_preto"))
	for k in 3:
		_box(c, -1.1 + k * 1.1, 0.30, 0.212, Vector3(0.006, 0.3, 0.006), _s("metal_preto"))
	for sx: float in [-1.8, 1.75]:
		_books(c, sx - 0.2, 0.46, -0.02, 0.36)
	(c.mb as MeshBatch).sphere(_t(c, 1.2, 0.58, 0.02), Vector3(0.12, 0.12, 0.12), _s("latao_escovado"), Color.WHITE, 12, 20)


static func _tapete_r(c: Dictionary) -> void:
	var t: Array = c.f.tam if (c.f.tam as Array).size() >= 2 else [2.0, 1.4]
	var w := float(t[0])
	var d := float(t[1])
	_rbox(c, 0, 0.006, 0, Vector3(w, 0.012, d), 0.004, _m(c, "faixa"))
	_box(c, 0, 0.0125, 0, Vector3(w - 0.28, 0.004, d - 0.28), _m(c, "tapete"))
	var step := 0.62
	for i in int((w - 0.6) / step):
		var x := -((int((w - 0.6) / step) - 1) * step) * 0.5 + i * step
		for sz: float in [-1, 1]:
			_box(c, x, 0.0133, sz * (d * 0.5 - 0.3), Vector3(0.2, 0.004, 0.2), _m(c, "faixa"), Color.WHITE, PI * 0.25)


static func _estante_r(c: Dictionary) -> void:
	var corpo := _m(c, "corpo")
	for x: float in [-0.785, 0, 0.785]:
		_box(c, x, 0.95, 0, Vector3(0.03, 1.9, 0.34), corpo)
	for k in 6:
		_box(c, 0, 0.05 + k * 0.365, 0, Vector3(1.6, 0.03, 0.34), corpo)
	for k in 5:
		var y := 0.066 + k * 0.365
		_shelf_goods(c, y, -0.75, -0.05, 0)
		if k % 2 == 0:
			_books(c, 0.04, y, 0, 0.5)
		else:
			for j in 4:
				_cyl(c, 0.18 + j * 0.17, y, 0.02, 0.05, 0.07, 0.08, _s("loucas"), _cl(ROUPAS[(j * 3 + k) % 10]).lightened(0.25), 14)


static func _quadro(c: Dictionary) -> void:
	## Arte geométrica original, sorteada pela posição.
	var w := maxf(0.6, float(c.p.get("larg", 1.2)))
	var h := float(c.p.get("alt", 0.9))
	var rng: RandomNumberGenerator = c.rng
	var k := _w(c)
	_box(k, 0, 1.62, 0.02, Vector3(w + 0.07, h + 0.07, 0.035), _wm(c, "moldura"))
	var pal: Array = [["#f3e3c8", "#e4573d", "#1f7a78", "#f2a33a"], ["#1f5f66", "#f2a33a", "#f3e3c8", "#e4573d"], ["#f2b84b", "#5a1f4d", "#e4573d", "#f3e3c8"]][rng.randi() % 3]
	_box(k, 0, 1.62, 0.036, Vector3(w, h, 0.006), Mats.surface("#ffffff", 1), _cl(pal[0]))
	var b := Basis(Vector3.RIGHT, PI * 0.5)
	for i in 6:
		var r := rng.randf_range(0.09, 0.26) * minf(1.0, h)
		var x := rng.randf_range(-w * 0.5 + r, w * 0.5 - r)
		var y := 1.62 + rng.randf_range(-h * 0.5 + r, h * 0.5 - r)
		if i % 2 == 0:
			(k.mb as MeshBatch).cyl(c.xf * Transform3D(b, Vector3(x, y, 0.038 + i * 0.0016)), r, r, 0.003, Mats.surface("#ffffff", 1), _cl(pal[1 + i % 3]), 28)
		else:
			(k.mb as MeshBatch).box(c.xf * Transform3D(Basis(Vector3.BACK, rng.randf() * 0.8), Vector3(x, y, 0.040 + i * 0.0016)), Vector3(r * 0.5, r * 1.4, 0.003), Mats.surface("#ffffff", 1), _cl(pal[1 + i % 3]))


static func _espelho(c: Dictionary) -> void:
	var w := float(c.f.larg) if float(c.f.larg) > 0 else float(c.f.def.larg)
	var h := float(c.f.def.alt)
	var y := 0.12 + h * 0.5
	_rbox(_w(c), 0, y, 0.01, Vector3(w + 0.06, h + 0.06, 0.03), 0.01, _wm(c, "moldura"))
	c.casa.mirror(_t(c, 0, y, 0.029), Vector2(w, h))


static func _telao(c: Dictionary) -> void:
	var k := _w(c)
	var slat := Mats.surface("ripado_madeira", 1)
	for i in 46:   # painel ripado atrás do telão
		_box(k, -2.93 + i * 0.13, 1.5, 0.0, Vector3(0.07, 2.98, 0.05), slat, Color.WHITE * (0.86 + 0.07 * (i % 3)))
	_box(k, 0, 1.5, -0.022, Vector3(5.98, 2.98, 0.012), Mats.surface("metal_preto", 1))
	_rbox(k, 0, 1.68, 0.06, Vector3(3.98, 2.27, 0.07), 0.012, _wm(c, "moldura"))
	for s: Array in [[0, 2.83, 4.06, 0.022], [0, 0.53, 4.06, 0.022], [-2.02, 1.68, 0.022, 2.32], [2.02, 1.68, 0.022, 2.32]]:
		_box(k, s[0], s[1], 0.045, Vector3(s[2], s[3], 0.03), _glow("#ff7a3c", 2.4, 1))
	c.casa.big_screen(_t(c, 0, 1.68, 0.098), Vector2(3.88, 2.18))


# ------------------------------------------------------------------ cozinha e jantar

static func _geladeira_r(c: Dictionary) -> void:
	var a := _m(c, "corpo")
	_rbox(c, 0, 0.95, -0.02, Vector3(0.94, 1.86, 0.66), 0.02, _s("metal_grafite"))
	for sx: float in [-1, 1]:
		_rbox(c, sx * 0.236, 1.22, 0.33, Vector3(0.462, 1.28, 0.05), 0.014, a)
		_box(c, sx * 0.035, 1.2, 0.385, Vector3(0.018, 0.75, 0.022), _s("aluminio"))
	_rbox(c, 0, 0.32, 0.33, Vector3(0.934, 0.46, 0.05), 0.014, a)
	_box(c, 0, 0.49, 0.385, Vector3(0.6, 0.018, 0.022), _s("aluminio"))
	_box(c, 0.24, 1.38, 0.357, Vector3(0.18, 0.26, 0.004), _s("tela_desligada"))
	_box(c, 0.24, 1.46, 0.36, Vector3(0.12, 0.03, 0.002), _glow("#8fe0ff", 1.2))
	var rng: RandomNumberGenerator = c.rng
	for k in 7:
		_box(c, rng.randf_range(-0.4, -0.1), rng.randf_range(1.2, 1.75), 0.357, Vector3(0.055, 0.05, 0.004), _s("#ffffff"), _cl(ROUPAS[k]), rng.randf_range(-0.1, 0.1))


static func _torre(c: Dictionary) -> void:
	_rbox(c, 0, 1.1, 0, Vector3(0.66, 2.2, 0.64), 0.008, _m(c, "corpo"))
	for y: float in [0.95, 1.52]:
		_rbox(c, 0, y, 0.325, Vector3(0.6, 0.5, 0.02), 0.01, _m(c, "vidro"))
		_box(c, 0, y + 0.2, 0.365, Vector3(0.46, 0.018, 0.022), _s("aluminio"))
		_box(c, 0, y - 0.05, 0.337, Vector3(0.42, 0.2, 0.002), _glow("#7a3a14", 0.10))
	for y: float in [0.35, 2.0]:
		_box(c, 0, y, 0.323, Vector3(0.62, 0.004 if y > 1 else 0.005, 0.004), _s("metal_preto"))
		_box(c, 0, y, 0.334, Vector3(0.18, 0.014, 0.018), _s("latao_escovado"))


static func _counter(c: Dictionary, w: float) -> void:
	_box(c, 0, 0.05, -0.02, Vector3(w - 0.06, 0.1, 0.52), _s("metal_preto"))
	_box(c, 0, 0.48, 0, Vector3(w, 0.78, 0.6), _m(c, "corpo"))
	_rbox(c, 0, 0.89, 0.01, Vector3(w + 0.02, 0.045, 0.64), 0.008, _m(c, "pedra"))
	var n := roundi(w / 0.55)
	for k in n:
		var x := -w * 0.5 + w * (k + 0.5) / n
		_rbox(c, x, 0.49, 0.305, Vector3(w / n - 0.012, 0.74, 0.018), 0.005, _m(c, "corpo"), Color(1.06, 1.06, 1.06))
		_box(c, x, 0.80, 0.325, Vector3(0.2, 0.013, 0.018), _s("latao_escovado"))


static func _bancada_fogao(c: Dictionary) -> void:
	_counter(c, 3.8)
	var k := _w(c)
	var rng: RandomNumberGenerator = c.rng
	_box(k, 0, 1.22, -0.312, Vector3(3.8, 0.62, 0.012), c.casa.clean({"p": "ceramica", "a": "#f2b35a", "b": "#fbf0dc", "s": 0.1, "r": 0.2}, 1))
	for x: float in [-1.35, 1.0, 1.55]:
		_rbox(k, x, 1.95, -0.14, Vector3(0.54 if x > 0 else 1.05, 0.72, 0.34), 0.008, _wm(c, "aereo"))
		_box(k, x, 1.575, -0.12, Vector3(0.5 if x > 0 else 1.0, 0.012, 0.05), _glow("#ffd9a0", 2.2, 1))
	# coifa e cooktop
	_rbox(k, 0, 1.70, -0.09, Vector3(0.9, 0.09, 0.44), 0.01, Mats.surface("aluminio_branco", 1))
	_rbox(k, 0, 2.32, -0.18, Vector3(0.3, 1.2, 0.26), 0.01, Mats.surface("aluminio_branco", 1))
	_rbox(c, 0, 0.917, 0, Vector3(0.88, 0.012, 0.5), 0.004, _s("vidro_escuro"))
	for x: float in [-0.29, 0.0, 0.29]:
		for z: float in [-0.12, 0.13]:
			_cyl(c, x, 0.922, z, 0.075, 0.07, 0.012, _s("metal_preto"), Color.WHITE, 16)
	_cyl(c, -0.29, 0.936, -0.12, 0.12, 0.12, 0.14, _m(c, "metal"), Color.WHITE, 22)
	_cyl(c, 0.29, 0.936, 0.10, 0.13, 0.145, 0.045, _s("metal_preto"), Color.WHITE, 22)
	_tube(c, [Vector3(0.36, 0.965, 0.21), Vector3(0.47, 0.985, 0.36)], 0.012, _s("metal_preto"))
	# objetos
	_rbox(c, -1.55, 1.03, -0.08, Vector3(0.22, 0.23, 0.3), 0.04, _s("#e4573d"))   # torradeira
	_cyl(c, -1.12, 0.912, -0.16, 0.055, 0.065, 0.16, _s("vaso_ceramica"), Color(2, 1.6, 1.2), 14)
	for i in 4:
		_tube(c, [Vector3(-1.12 + i * 0.014, 1.0, -0.16), Vector3(-1.16 + i * 0.03, 1.24, -0.17 + 0.01 * i)], 0.008, _s("mesa_carvalho"))
	for i in 4:
		_bottle(c, 0.75 + i * 0.1, 0.912, -0.2, _cl(GARRAFAS[[0, 7, 3, 1][i]]), rng.randf_range(0.24, 0.32), 16 + [0, 7, 3, 1][i])
	_rbox(c, 1.45, 0.93, 0.02, Vector3(0.42, 0.03, 0.28), 0.008, _s("mesa_carvalho"))
	c.casa.lamp(_t(c, 0, 1.45, 0.1).origin, Color("#ffd9a0"), 0.6, 2.6, "abajur")


static func _faucet(c: Dictionary, x: float, y: float, z: float, h := 0.3) -> void:
	var pts := [Vector3(x, y, z)]
	for k in 9:
		var a := PI * k / 8.0
		pts.append(Vector3(x, y + h + sin(a) * 0.07, z + 0.07 - cos(a) * 0.07))
	pts.append(Vector3(x, y + h - 0.07, z + 0.14))
	_tube(c, pts, 0.012, _m(c, "metal", "inox"), Color.WHITE, 10)
	_cyl(c, x + 0.07, y, z, 0.014, 0.011, 0.07, _m(c, "metal", "inox"))


static func _bancada_pia_r(c: Dictionary) -> void:
	_counter(c, 4.8)
	for x: float in [-0.55, 0.55]:
		_rbox(c, x, 0.905, 0.02, Vector3(0.72, 0.022, 0.44), 0.008, _m(c, "metal"))
		_box(c, x, 0.9135, 0.02, Vector3(0.64, 0.006, 0.36), _s({"p": "liso", "a": "#5d6265", "r": 0.3, "m": 0.7}))
		_faucet(c, x, 0.912, -0.21)
	# escorredor com pratos, detergente, plantas de tempero
	for k in 7:
		var b := Basis(Vector3.BACK, PI * 0.5 - 0.2)
		(c.mb as MeshBatch).cyl(c.xf * Transform3D(b, Vector3(1.25 + k * 0.05, 1.04, 0)), 0.12, 0.12, 0.009, _s("loucas"), Color.WHITE, 22)
	_box(c, 1.4, 0.922, 0, Vector3(0.5, 0.016, 0.32), _s("aluminio"))
	_bottle(c, 1.03, 0.912, -0.2, _cl("#8fd13f"), 0.22)
	for k in 3:
		var x := -2.05 + k * 0.28
		_cyl(c, x, 0.912, -0.14, 0.06, 0.075, 0.12, _s("vaso_ceramica"), Color(2.6, 1.3, 0.8), 14)
		Plants.tuft(c.mb, _t(c, x, 1.03, -0.14), c.rng, 14, 0.2, [Color("#3f8a35"), Color("#6b9a45"), Color("#4d7d4a")][k])


static func _ilha(c: Dictionary) -> void:
	_box(c, 0, 0.44, -0.08, Vector3(2.84, 0.86, 0.72), _m(c, "corpo"))
	_box(c, 0, 0.05, -0.08, Vector3(2.8, 0.1, 0.66), _s("metal_preto"))
	for k in 29:
		_box(c, -1.4 + k * 0.1, 0.47, 0.295, Vector3(0.05, 0.78, 0.03), _m(c, "corpo"), Color.WHITE * (0.85 + 0.08 * (k % 3)))
	_rbox(c, 0, 0.90, 0, Vector3(3.0, 0.06, 1.0), 0.014, _m(c, "pedra"))
	for sx: float in [-1, 1]:
		_rbox(c, sx * 1.47, 0.44, 0, Vector3(0.06, 0.88, 1.0), 0.014, _m(c, "pedra"))
	for v: Dictionary in _vagas(c, "sentar"):
		_stool(c, v.p[0], v.p[1], PI, 0.68)
	# preparo: tábua, frutas, tigela
	_rbox(c, -0.75, 0.945, -0.2, Vector3(0.5, 0.03, 0.32), 0.01, _s("mesa_carvalho"))
	for k in 4:
		(c.mb as MeshBatch).sphere(_t(c, -0.88 + k * 0.07, 0.985, -0.2 + (k % 2) * 0.05), Vector3.ONE * 0.034, _s("#ffffff"), _cl("#d8402c"), 6, 10)
	_cyl(c, 0.55, 0.93, -0.05, 0.09, 0.19, 0.1, _s("loucas"), _cl("#1f9a8f"), 24)
	for k in 7:
		var a := k * 0.9
		(c.mb as MeshBatch).sphere(_t(c, 0.55 + cos(a) * 0.09 * (1 if k else 0), 1.035 + (0.04 if k == 0 else 0.0), -0.05 + sin(a) * 0.09 * (1 if k else 0)), Vector3.ONE * 0.048, _s("#ffffff"), [_cl("#e8912c"), _cl("#b9c33a"), _cl("#c33a2a")][k % 3], 7, 12)


static func _mesa_jantar(c: Dictionary) -> void:
	_rbox(c, 0, 0.745, 0, Vector3(5.3, 0.055, 1.2), 0.024, _m(c, "tampo"))
	for x: float in [-1.75, 0, 1.75]:
		for sx: float in [-1, 1]:
			_tube(c, [Vector3(x - 0.12, 0, sx * 0.42), Vector3(x, 0.72, sx * 0.12)], 0.026, _m(c, "pe"))
			_tube(c, [Vector3(x + 0.12, 0, sx * 0.42), Vector3(x, 0.72, sx * 0.12)], 0.026, _m(c, "pe"))
		_box(c, x, 0.715, 0, Vector3(0.5, 0.012, 0.7), _m(c, "pe"))
	var n := 0
	for v: Dictionary in _vagas(c, "comer"):
		_chair(c, v.p[0], v.p[1], deg_to_rad(float(v.giro)), _m(c, "cadeira") if n % 4 < 2 else _m(c, "cadeira2"), _m(c, "pe"))
		n += 1
		# lugar posto
		var to := Vector3(v.p[0], 0, v.p[1])
		var q := Vector3(clampf(to.x, -2.36, 2.36), 0.773, clampf(to.z, -0.38, 0.38))
		_cyl(c, q.x, q.y, q.z, 0.17, 0.17, 0.004, _s("palha"), Color.WHITE, 24)
		_cyl(c, q.x, q.y + 0.004, q.z, 0.09, 0.128, 0.014, _s("loucas"), Color.WHITE, 24)
		_cyl(c, q.x + 0.16 * signf(q.z + 0.01), q.y, q.z - 0.13 * signf(q.z), 0.028, 0.034, 0.11, _s("loucas"), _cl("#8fd0cc"), 12)
	_rbox(c, 0, 0.775, 0, Vector3(4.4, 0.005, 0.26), 0.002, _s({"p": "tecido", "a": "#1f7a78", "s": 0.4}))
	for x: float in [-1.4, 0.0, 1.4]:
		_cyl(c, x, 0.778, 0, 0.06, 0.085, 0.17, _s("vaso_ceramica"), Color(2.6, 1.4, 0.8), 18)
		Plants.flowers(c.mb, _t(c, x, 0.93, 0), c.rng, 9, 0.24)
	for x: float in [-0.7, 0.7]:
		_cyl(c, x, 0.778, 0, 0.11, 0.17, 0.06, _s("loucas"), _cl("#f2a33a"), 24)


static func _aparador_r(c: Dictionary) -> void:
	_rbox(c, 0, 0.5, 0, Vector3(2.2, 0.62, 0.46), 0.012, _m(c, "corpo"))
	for k in 4:
		_rbox(c, -0.82 + k * 0.547, 0.5, 0.232, Vector3(0.53, 0.56, 0.016), 0.006, _m(c, "corpo"), Color(1.12, 1.12, 1.12))
		_cyl(c, -0.82 + k * 0.547, 0.62, 0.24, 0.014, 0.014, 0.012, _s("latao_escovado"))
	for sx: float in [-0.95, 0.95]:
		for sz: float in [-0.16, 0.16]:
			_cyl(c, sx, 0, sz, 0.014, 0.02, 0.2, _s("latao_escovado"), Color.WHITE, 8)
	_rbox(c, -0.4, 0.98, -0.02, Vector3(0.26, 0.34, 0.3), 0.03, _s("#e4573d"))   # cafeteira
	_box(c, -0.4, 0.95, 0.14, Vector3(0.16, 0.12, 0.03), _s("metal_preto"))
	for k in 6:
		_cyl(c, 0.1 + (k % 3) * 0.1, 0.81, -0.05 + (k / 3) * 0.1, 0.036, 0.04, 0.08, _s("loucas"), _cl(ROUPAS[k]).lightened(0.2), 12)
	_cyl(c, 0.8, 0.81, 0, 0.07, 0.09, 0.26, _s("vaso_ceramica"), Color(1.2, 2.0, 1.9), 18)
	Plants.flowers(c.mb, _t(c, 0.8, 1.05, 0), c.rng, 12, 0.36)


static func _pendente_r(c: Dictionary) -> void:
	var y := float(c.p.get("alt", 1.95))
	var o: MeshBatch = c.over
	var luz := _m(c, "luz")
	o.cyl(_t(c, 0, y + 0.2, 0), 0.004, 0.004, c.h - y - 0.2, _s("metal_preto"), Color.WHITE, 6)
	o.cyl(_t(c, 0, y, 0), 0.19, 0.05, 0.2, _s("palha"), Color.WHITE, 24, false)
	o.cyl(_t(c, 0, y + 0.001, 0), 0.185, 0.046, 0.196, _glow("#ffce8a", 0.8), Color.WHITE, 24, false)
	o.sphere(_t(c, 0, y + 0.05, 0), Vector3.ONE * 0.045, luz, Color.WHITE, 8, 12)
	c.casa.spot(_t(c, 0, y, 0).origin, Color("#ffc890"), 1.9, 2.6, 62.0, "pendente")


# ------------------------------------------------------------------ banheiro, serviço, despensa

static func _box_banho(c: Dictionary) -> void:
	var metal := _m(c, "metal")
	_rbox(c, 0, 0.03, 0, Vector3(1.14, 0.06, 1.14), 0.01, _m(c, "piso"))
	_cyl(c, 0, 0.061, 0, 0.05, 0.05, 0.003, _s("inox"))
	_box(c, 0, 0.5, -0.56, Vector3(1.1, 0.9, 0.02), c.casa.clean({"p": "ceramica", "a": "#e8674a", "b": "#f8e7d0", "s": 0.1, "r": 0.2}, 0))
	_box(_w(c), 0, 1.7, -0.56, Vector3(1.1, 1.5, 0.02), c.casa.clean({"p": "ceramica", "a": "#e8674a", "b": "#f8e7d0", "s": 0.1, "r": 0.2}, 1))
	var f := ShaderMaterial.new()
	f.shader = preload("res://assets/shaders/reality_fosco.gdshader")
	var frost: Material = c.casa.shared("fosco", f)
	for sx: float in [-1, 1]:
		_box(c, sx * 0.56, 1.03, 0, Vector3(0.012, 1.94, 1.1), frost)
	# porta de correr de vidro claro: na casa todo mundo toma banho de biquíni ou sunga
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.albedo_color = Color(0.80, 0.92, 0.93, 0.13)
	clear.roughness = 0.06
	clear.metallic_specular = 0.6
	clear.cull_mode = BaseMaterial3D.CULL_DISABLED
	var vidro: Material = c.casa.shared("box_claro", clear)
	_box(c, -0.27, 1.03, 0.555, Vector3(0.56, 1.94, 0.012), vidro)
	_box(c, 0.27, 1.03, 0.578, Vector3(0.56, 1.94, 0.012), vidro)
	_cyl(c, 0, 2.12, 0.0, 0.10, 0.075, 0.03, metal, Color.WHITE, 26)
	_tube(c, [Vector3(0, 2.0, -0.54), Vector3(0, 2.17, -0.48), Vector3(0, 2.18, -0.2), Vector3(0, 2.14, 0.0)], 0.012, metal)
	_rbox(c, 0.38, 1.18, -0.49, Vector3(0.26, 0.02, 0.12), 0.006, metal)
	_cyl(c, 0.32, 1.19, -0.49, 0.026, 0.026, 0.16, _s("#ff7a9c"), Color.WHITE, 14)
	_cyl(c, 0.43, 1.19, -0.49, 0.022, 0.028, 0.19, _s("#8ad0e8"), Color.WHITE, 14)
	for p: Vector3 in [Vector3(-0.56, 0, 0.565), Vector3(0.56, 0, 0.565), Vector3(-0.56, 0, -0.55), Vector3(0.56, 0, -0.55)]:
		_box(c, p.x, 1.03, p.z, Vector3(0.025, 1.98, 0.03), metal)
	for z: float in [-0.55, 0.567]:
		_box(c, 0, 2.02, z, Vector3(1.14, 0.03, 0.035), metal)
	for sx: float in [-0.56, 0.56]:
		_box(c, sx, 2.02, 0, Vector3(0.03, 0.03, 1.12), metal)
	_box(c, 0.05, 1.05, 0.605, Vector3(0.016, 0.36, 0.018), metal)


## Ducha coletiva do jardim: deque, parede de azulejo com olhos da marca, três chuveiros e ganchos com toalha.
static func _ducha(c: Dictionary) -> void:
	var metal := _m(c, "metal")
	var deck := _m(c, "deck")
	for k in 15:
		_rbox(c, -1.31 + k * 0.187, 0.035, 0.42, Vector3(0.172, 0.05, 1.95), 0.008, deck)
	for z: float in [-0.45, 0.42, 1.30]:
		_box(c, 0, 0.012, z, Vector3(2.75, 0.024, 0.07), metal)
	var tile: Material = c.casa.clean({"p": "ceramica", "a": "#1f8f8a", "b": "#f4e6cf", "s": 0.1, "r": 0.18}, 0)
	_rbox(c, 0, 1.2, -0.53, Vector3(2.8, 2.4, 0.13), 0.015, tile)
	_rbox(c, 0, 2.42, -0.53, Vector3(2.88, 0.05, 0.19), 0.01, metal)
	for x: float in [-0.88, 0.0, 0.88]:
		_tube(c, [Vector3(x, 1.0, -0.45), Vector3(x, 2.12, -0.45), Vector3(x, 2.23, -0.36), Vector3(x, 2.25, -0.12), Vector3(x, 2.24, 0.06)], 0.013, metal)
		_cyl(c, x, 2.19, 0.09, 0.11, 0.085, 0.03, metal, Color.WHITE, 28)
		_cyl(c, x, 2.182, 0.09, 0.10, 0.10, 0.006, _s("inox"), Color.WHITE, 28)
		_hcyl(c, x, 1.05, -0.42, 0.03, 0.12, metal)
		_rbox(c, x + 0.26, 1.25, -0.41, Vector3(0.24, 0.02, 0.12), 0.006, metal)
		_cyl(c, x + 0.21, 1.26, -0.41, 0.026, 0.026, 0.15, _s("#ff7a9c"), Color.WHITE, 14)
		_cyl(c, x + 0.30, 1.26, -0.41, 0.022, 0.028, 0.18, _s("#ffd15a"), Color.WHITE, 14)
	for k in 3:
		_rbox(c, 1.44, 1.35, -0.25 + k * 0.42, Vector3(0.05, 0.62, 0.30), 0.02, _s(["#e4573d", "#f2a33a", "#29a0c0"][k]))
	_box(c, 1.46, 1.68, 0.17, Vector3(0.03, 0.03, 1.35), metal)
	_box(c, 1.46, 0.85, 0.82, Vector3(0.03, 1.7, 0.03), metal)
	c.casa.lamp(_t(c, 0, 2.3, 0.2).origin, Color("#ffd9a0"), 0.8, 3.4, "jardim")


static func _cabine_vaso(c: Dictionary) -> void:
	var d := _m(c, "divisoria")
	for sx: float in [-1, 1]:
		_box(c, sx * 0.63, 1.06, -0.02, Vector3(0.03, 1.92, 1.54), d)
	_box(c, -0.42, 1.06, 0.74, Vector3(0.40, 1.92, 0.03), d)
	# porta encostada, aberta para dentro
	(c.mb as MeshBatch).box(_t(c, 0.60, 1.06, 0.42, 0.10), Vector3(0.03, 1.86, 0.66), d, Color(1.1, 1.1, 1.1))
	_cyl(c, 0.55, 1.0, 0.16, 0.012, 0.012, 0.12, _m(c, "metal"))
	var l := _m(c, "loucas")
	var mb: MeshBatch = c.mb
	_cyl(c, 0, 0, -0.30, 0.13, 0.17, 0.24, l, Color.WHITE, 20)
	mb.sphere(_t(c, 0, 0.40, -0.28), Vector3(0.19, 0.20, 0.26), l, Color.WHITE, 8, 24, -1.0, 0.0)
	mb.sphere(_t(c, 0, 0.40, -0.28), Vector3(0.20, 0.022, 0.27), l, Color(0.97, 0.97, 0.97), 5, 24)
	_rbox(c, 0, 0.55, -0.62, Vector3(0.42, 0.36, 0.17), 0.03, l)
	_rbox(c, 0, 0.74, -0.62, Vector3(0.44, 0.03, 0.19), 0.012, l)
	_cyl(c, 0, 0.755, -0.62, 0.025, 0.025, 0.008, _m(c, "metal"))
	_hcyl(c, -0.57, 0.75, -0.2, 0.05, 0.11, _s("#ffffff"))
	var f := ShaderMaterial.new()
	f.shader = preload("res://assets/shaders/reality_fosco.gdshader")
	_box(c, 0, 2.03, -0.02, Vector3(1.29, 0.012, 1.55), c.casa.shared("fosco", f))


static func _pias(c: Dictionary) -> void:
	_rbox(c, 0, 0.62, 0, Vector3(3.3, 0.42, 0.5), 0.01, _m(c, "corpo"))
	for k in 6:
		_box(c, -1.375 + k * 0.55, 0.62, 0.254, Vector3(0.53, 0.38, 0.012), _m(c, "corpo"), Color(1.1, 1.1, 1.1))
	_rbox(c, 0, 0.855, 0, Vector3(3.34, 0.05, 0.56), 0.012, _m(c, "pedra"))
	for v: Dictionary in _vagas(c, "pia"):
		var x := float(v.p[0])
		_cyl(c, x, 0.88, 0.03, 0.15, 0.205, 0.11, _m(c, "loucas"), Color.WHITE, 28)
		_cyl(c, x, 0.9905, 0.03, 0.185, 0.185, 0.001, _s("#c9dede"), Color.WHITE, 28)
		_faucet(c, x, 0.88, -0.2, 0.22)
		_toiletries(c, 0.88, x - 0.30, -0.13, 2, -1.0)
		_cyl(c, x + 0.33, 0.88, 0, 0.03, 0.035, 0.1, _s("#ffffff"), _cl("#1f7a78"), 12)
		for i in 4:
			_tube(c, [Vector3(x + 0.33, 0.95, 0), Vector3(x + 0.31 + i * 0.015, 1.07, -0.02 + i * 0.012)], 0.005, _s("#ffffff"), _cl(ROUPAS[i * 2]))
	var k := _w(c)
	_rbox(k, 0, 1.62, -0.29, Vector3(3.3, 1.12, 0.03), 0.01, Mats.surface("latao_escovado", 1))
	c.casa.mirror(_t(c, 0, 1.62, -0.272), Vector2(3.22, 1.04))
	_box(k, 0, 2.24, -0.24, Vector3(3.2, 0.04, 0.09), _glow("#ffe6c0", 2.2, 1))
	for x: float in [-0.9, 0.9]:
		c.casa.lamp(_t(c, x, 1.9, 0.15).origin, Color("#ffe2bc"), 0.8, 3.0, "abajur")


static func _toalheiro(c: Dictionary) -> void:
	var rng: RandomNumberGenerator = c.rng
	for x: float in [-0.58, 0.58]:
		_box(c, x, 0.8, 0, Vector3(0.03, 1.6, 0.36), _m(c, "corpo"))
	for k in 4:
		_box(c, 0, 0.2 + k * 0.45, 0, Vector3(1.16, 0.03, 0.36), _m(c, "corpo"))
		if k == 3:
			break
		for j in 4:
			var b := Basis(Vector3.RIGHT, PI * 0.5)
			for i in 2:
				(c.mb as MeshBatch).cyl(c.xf * Transform3D(b, Vector3(-0.42 + j * 0.28, 0.285 + k * 0.45 + i * 0.125, -0.15)), 0.066, 0.066, 0.3, _s({"p": "tecido", "a": "#ffffff", "s": 0.4}), _cl([ "#f3e3c8", "#e8674a", "#4fa3a5", "#f2b84b"][(j + k + rng.randi() % 2) % 4]), 14)


static func _banco(c: Dictionary) -> void:
	for k in 4:
		_rbox(c, 0, 0.43, -0.15 + k * 0.1, Vector3(1.4, 0.04, 0.085), 0.008, _m(c, "assento"))
	for sx: float in [-0.55, 0.55]:
		_box(c, sx, 0.205, 0, Vector3(0.04, 0.41, 0.34), _m(c, "pe"))


static func _lavadora(c: Dictionary) -> void:
	_rbox(c, 0, 0.44, 0, Vector3(0.62, 0.86, 0.6), 0.02, _m(c, "corpo"))
	var b := Basis(Vector3.RIGHT, PI * 0.5)
	var mb: MeshBatch = c.mb
	mb.cyl(c.xf * Transform3D(b, Vector3(0, 0.46, 0.295)), 0.215, 0.205, 0.03, _s("aluminio"), Color.WHITE, 32)
	mb.cyl(c.xf * Transform3D(b, Vector3(0, 0.46, 0.322)), 0.165, 0.15, 0.012, _m(c, "vidro"), Color.WHITE, 32)
	_box(c, 0, 0.80, 0.302, Vector3(0.58, 0.1, 0.008), _s("metal_preto"))
	_box(c, 0.08, 0.80, 0.308, Vector3(0.14, 0.05, 0.003), _glow("#6fe0ff", 1.0))
	mb.cyl(c.xf * Transform3D(b, Vector3(-0.17, 0.80, 0.305)), 0.032, 0.028, 0.025, _s("aluminio"), Color.WHITE, 16)
	if (c.rng as RandomNumberGenerator).randf() < 0.7:
		_rbox(c, 0, 0.99, 0, Vector3(0.44, 0.22, 0.34), 0.03, _s("palha"))
		for k in 4:
			mb.sphere(_t(c, -0.12 + k * 0.08, 1.1, (k % 2) * 0.1 - 0.05), Vector3(0.1, 0.05, 0.09), _s({"p": "tecido", "a": "#ffffff", "s": 0.4}), _cl(ROUPAS[(k * 3 + 1) % 10]), 6, 10)


static func _tanque(c: Dictionary) -> void:
	_box(c, 0, 0.35, -0.02, Vector3(0.96, 0.7, 0.5), _m(c, "corpo"))
	_rbox(c, 0, 0.80, 0, Vector3(1.0, 0.2, 0.58), 0.03, _m(c, "loucas"))
	_box(c, 0, 0.901, 0.02, Vector3(0.8, 0.003, 0.42), _s("#b9c4c6"))
	_faucet(c, 0, 0.9, -0.25, 0.16)
	for k in 3:
		_bottle(c, 0.32 + k * 0.08, 0.9, -0.22, [_cl("#6a4aa8"), _cl("#cfe0ea"), _cl("#4b86d0")][k], 0.24, 36 + k)


static func _varal(c: Dictionary) -> void:
	var m := _m(c, "metal")
	for sx: float in [-0.75, 0.75]:
		_tube(c, [Vector3(sx, 0, -0.28), Vector3(sx, 0.95, 0.2)], 0.012, m)
		_tube(c, [Vector3(sx, 0, 0.28), Vector3(sx, 0.95, -0.2)], 0.012, m)
	var rng: RandomNumberGenerator = c.rng
	for k in 5:
		var z := -0.24 + k * 0.12
		_hcyl(c, 0, 0.95, z, 0.006, 1.5, m)
		if k % 2 == 0:
			for j in 3:
				var h := rng.randf_range(0.28, 0.5)
				_box(c, -0.48 + j * 0.47 + rng.randf_range(-0.04, 0.04), 0.955 - h * 0.5, z + 0.008, Vector3(0.38, h, 0.012), _s({"p": "tecido", "a": "#ffffff", "s": 0.4}), _cl(ROUPAS[rng.randi() % ROUPAS.size()]))


static func _prateleira(c: Dictionary) -> void:
	for sx: float in [-0.98, 0.98]:
		for sz: float in [-0.21, 0.21]:
			_box(c, sx, 1.0, sz, Vector3(0.03, 2.0, 0.03), _m(c, "metal"))
	for k in 5:
		var y := 0.18 + k * 0.42
		_box(c, 0, y, 0, Vector3(1.98, 0.03, 0.46), _m(c, "corpo"))
		_shelf_goods(c, y + 0.015, -0.92, 0.92, 0.06)
	var rng: RandomNumberGenerator = c.rng
	_rbox(c, rng.randf_range(-0.5, 0.5), 0.09, 0.0, Vector3(0.6, 0.16, 0.4), 0.02, _s("palha"))


static func _limpeza(c: Dictionary) -> void:
	_cyl(c, 0, 0, 0, 0.12, 0.15, 0.26, _m(c, "balde"), Color.WHITE, 20)
	_cyl(c, 0, 0.2, 0, 0.135, 0.135, 0.003, _s("#bfe3ea"), Color.WHITE, 20)
	_tube(c, [Vector3(0.0, 0.1, 0.02), Vector3(-0.12, 1.3, -0.12)], 0.012, _m(c, "cabo"))
	_tube(c, [Vector3(0.2, 0.16, -0.1), Vector3(0.06, 1.35, -0.16)], 0.012, _s("#e4573d"))
	_rbox(c, 0.21, 0.09, -0.1, Vector3(0.28, 0.16, 0.06), 0.015, _s("palha"))


# ------------------------------------------------------------------ confessionário

static func _trono(c: Dictionary) -> void:
	var fab := _m(c, "estofado")
	_cyl(c, 0, 0, 0, 0.62, 0.6, 0.06, _s("metal_preto"), Color.WHITE, 40)
	_cyl(c, 0, 0.02, 0, 0.625, 0.625, 0.015, _glow("#ff5a4a", 2.4), Color.WHITE, 40)
	_rbox(c, 0, 0.27, -0.02, Vector3(0.96, 0.24, 0.8), 0.06, fab)
	_rbox(c, 0, 0.42, 0.04, Vector3(0.64, 0.14, 0.66), 0.06, fab)
	for sx: float in [-1, 1]:
		_rbox(c, sx * 0.42, 0.46, -0.02, Vector3(0.17, 0.36, 0.78), 0.075, fab)
	for k in 11:   # encosto alto em leque, gomos encostados
		var a := (k - 5) * 0.118
		var hh := 1.04 - a * a * 0.75
		(c.mb as MeshBatch).rbox(_t(c, sin(a) * 0.62, 0.36 + hh * 0.5, -0.36 + (1.0 - cos(a)) * 0.35, -a * 0.6, -0.10, -a * 0.35), Vector3(0.115, hh, 0.12), 0.05, fab, Color.WHITE, 3)
	for k in 3:
		(c.mb as MeshBatch).sphere(_t(c, (k - 1) * 0.16, 0.95, -0.335), Vector3.ONE * 0.014, _m(c, "pe"), Color.WHITE, 5, 8)
	_pillow(c, 0.2, 0.62, -0.18, 0.34, _s({"p": "tecido", "a": "#f2a33a", "s": 0.4}), 0.3, -0.4)


static func _cenario_conf(c: Dictionary) -> void:
	var k := _w(c)
	var cort := _wm(c, "cortina")
	for i in 40:   # cortina plissada
		var x := -1.9 + i * 0.0974
		(k.mb as MeshBatch).cyl(_t(c, x, 0.02, 0.04 + 0.02 * (i % 2)), 0.056, 0.05, 2.9, cort, Color.WHITE * (0.85 + 0.15 * (i % 2)), 8, false)
	c.casa.eye(c.xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.95, 0.16)), 0.62, "#ff3b63", "#ffd15a")
	c.casa.spot(_t(c, 1.1, 2.7, 3.0).origin, Color("#ffd9bc"), 3.2, 4.6, 34.0, "conf", _t(c, 0, 0.9, 1.8).origin)
	c.casa.spot(_t(c, -1.4, 2.6, 0.9).origin, Color("#ff3b63"), 2.6, 3.6, 40.0, "conf", _t(c, 0, 0.9, 1.9).origin)


static func _camera_estudio(c: Dictionary) -> void:
	var m := _m(c, "corpo")
	for k in 3:
		var a := TAU * k / 3.0
		_tube(c, [Vector3(sin(a) * 0.3, 0, cos(a) * 0.3), Vector3(0, 0.95, 0)], 0.014, m)
	_cyl(c, 0, 0.9, 0, 0.03, 0.03, 0.35, m)
	_rbox(c, 0, 1.36, -0.05, Vector3(0.17, 0.2, 0.42), 0.02, m)
	var b := Basis(Vector3.RIGHT, PI * 0.5)
	(c.mb as MeshBatch).cyl(c.xf * Transform3D(b, Vector3(0, 1.36, 0.15)), 0.065, 0.085, 0.2, m, Color.WHITE, 20)
	(c.mb as MeshBatch).cyl(c.xf * Transform3D(b, Vector3(0, 1.36, 0.351)), 0.07, 0.07, 0.003, _s("vidro_escuro"), Color.WHITE, 20)
	(c.mb as MeshBatch).sphere(_t(c, 0.05, 1.475, 0.1), Vector3.ONE * 0.012, _glow("#ff2a2a", 4.0), Color.WHITE, 5, 8)


# ------------------------------------------------------------------ academia

static func _esteira(c: Dictionary) -> void:
	var m := _m(c, "corpo")
	_rbox(c, 0, 0.09, 0, Vector3(0.82, 0.13, 1.85), 0.03, m)
	_box(c, 0, 0.158, -0.08, Vector3(0.54, 0.012, 1.6), _m(c, "lona"))
	for sx: float in [-1, 1]:
		_box(c, sx * 0.34, 0.16, -0.08, Vector3(0.09, 0.016, 1.6), _m(c, "cor"))
		_tube(c, [Vector3(sx * 0.37, 0.12, 0.72), Vector3(sx * 0.36, 1.12, 0.84)], 0.03, m)
		_tube(c, [Vector3(sx * 0.36, 0.96, 0.8), Vector3(sx * 0.35, 0.96, 0.32)], 0.02, m)
	(c.mb as MeshBatch).rbox(_t(c, 0, 1.2, 0.86, 0, 0.45), Vector3(0.78, 0.36, 0.05), 0.02, m, Color.WHITE, 2)
	(c.mb as MeshBatch).box(_t(c, 0, 1.21, 0.832, 0, 0.45), Vector3(0.5, 0.24, 0.004), _glow("#ff8a4d", 0.9))


static func _bicicleta(c: Dictionary) -> void:
	var m := _m(c, "corpo")
	for z: float in [-0.5, 0.5]:
		_box(c, 0, 0.03, z, Vector3(0.52, 0.06, 0.08), m)
	_box(c, 0, 0.12, 0, Vector3(0.08, 0.1, 1.0), m)
	var b := Basis(Vector3.BACK, PI * 0.5)
	(c.mb as MeshBatch).cyl(c.xf * Transform3D(b, Vector3(0.03, 0.42, 0.33)), 0.25, 0.25, 0.06, _m(c, "cor"), Color.WHITE, 30)
	(c.mb as MeshBatch).cyl(c.xf * Transform3D(b, Vector3(0.045, 0.42, 0.33)), 0.19, 0.19, 0.09, m, Color.WHITE, 30)
	_tube(c, [Vector3(0, 0.15, -0.1), Vector3(0, 0.92, -0.26)], 0.028, m)
	_tube(c, [Vector3(0, 0.15, 0.12), Vector3(0, 1.08, 0.3)], 0.028, m)
	(c.mb as MeshBatch).sphere(_t(c, 0, 0.95, -0.27), Vector3(0.12, 0.05, 0.15), _s("couro_preto"), Color.WHITE, 8, 14)
	_hcyl(c, 0, 1.1, 0.33, 0.016, 0.5, m)
	for sx: float in [-0.24, 0.24]:
		_tube(c, [Vector3(sx, 1.1, 0.33), Vector3(sx, 1.12, 0.5)], 0.016, m)
	_rbox(c, 0, 1.2, 0.36, Vector3(0.24, 0.16, 0.03), 0.01, m)
	_box(c, 0, 1.2, 0.343, Vector3(0.18, 0.1, 0.002), _glow("#6fe0ff", 0.9))


static func _plate(c: Dictionary, x: float, y: float, z: float, r: float, t: float, col := Color.WHITE) -> void:
	_hcyl(c, x, y, z, r, t, _m(c, "peso"), true, col)


static func _supino(c: Dictionary) -> void:
	var m := _m(c, "corpo")
	_rbox(c, 0, 0.45, 0, Vector3(0.3, 0.09, 1.25), 0.03, _m(c, "estofado"))
	for z: float in [-0.5, 0.5]:
		_box(c, 0, 0.21, z, Vector3(0.06, 0.4, 0.06), m)
		_box(c, 0, 0.03, z, Vector3(0.5, 0.05, 0.07), m)
	_box(c, 0, 0.2, 0, Vector3(0.05, 0.05, 1.0), m)
	for sx: float in [-0.48, 0.48]:
		_box(c, sx, 0.5, -0.6, Vector3(0.06, 1.0, 0.06), m)
		_box(c, sx, 0.03, -0.6, Vector3(0.07, 0.05, 0.3), m)
	_hcyl(c, 0, 1.04, -0.58, 0.014, 1.46, _s("aluminio"))
	for sx: float in [-1, 1]:
		_plate(c, sx * 0.62, 1.04, -0.58, 0.2, 0.04)
		_plate(c, sx * 0.67, 1.04, -0.58, 0.16, 0.03, Color(3.0, 0.9, 0.5))


static func _halteres(c: Dictionary) -> void:
	var m := _m(c, "corpo")
	for sx: float in [-0.86, 0.86]:
		_box(c, sx, 0.4, 0, Vector3(0.05, 0.8, 0.46), m)
	for k in 3:
		(c.mb as MeshBatch).box(_t(c, 0, 0.22 + k * 0.27, 0.05 - k * 0.07, 0, 0.3), Vector3(1.72, 0.025, 0.2), m)
		for j in 5:
			var x := -0.68 + j * 0.34
			var r := 0.055 + 0.008 * (2 - k)
			var y := 0.30 + k * 0.27
			var z := 0.05 - k * 0.07
			_hcyl(c, x, y, z, 0.013, 0.2, _s("aluminio"))
			for sx: float in [-0.085, 0.085]:
				_hcyl(c, x + sx, y, z, r, 0.06, _m(c, "peso") if (j + k) % 3 else _m(c, "cor"))


static func _saco(c: Dictionary) -> void:
	var m := _m(c, "metal")
	_box(c, 0, 0.03, -0.1, Vector3(0.7, 0.05, 0.6), m)
	_box(c, 0, 1.15, -0.34, Vector3(0.07, 2.25, 0.07), m)
	_box(c, 0, 2.25, -0.16, Vector3(0.06, 0.06, 0.42), m)
	_cyl(c, 0, 1.95, 0, 0.005, 0.005, 0.3, m)
	_cyl(c, 0, 0.75, 0, 0.17, 0.17, 1.15, _m(c, "corpo"), Color.WHITE, 24)
	(c.mb as MeshBatch).sphere(_t(c, 0, 1.9, 0), Vector3(0.17, 0.06, 0.17), _m(c, "corpo"), Color.WHITE, 5, 24, 0.0, 1.0)
	_cyl(c, 0, 1.5, 0, 0.173, 0.173, 0.1, _s("#f25c3a"), Color.WHITE, 24)


# ------------------------------------------------------------------ varanda e jardim

static func _mesa_jogo(c: Dictionary) -> void:
	_cyl(c, 0, 0.71, 0, 0.56, 0.58, 0.045, _m(c, "borda"), Color.WHITE, 40)
	_cyl(c, 0, 0.7555, 0, 0.49, 0.49, 0.003, _m(c, "tampo"), Color.WHITE, 40)
	_cyl(c, 0, 0.03, 0, 0.06, 0.05, 0.68, _m(c, "pe"))
	_cyl(c, 0, 0, 0, 0.32, 0.28, 0.03, _m(c, "pe"), Color.WHITE, 28)
	for v: Dictionary in _vagas(c, "jogo"):
		_chair(c, v.p[0], v.p[1], deg_to_rad(float(v.giro)), _m(c, "cadeira"), _m(c, "pe"))
	var rng: RandomNumberGenerator = c.rng
	for k in 14:
		_box(c, rng.randf_range(-0.3, 0.3), 0.7595 + k * 0.0004, rng.randf_range(-0.3, 0.3), Vector3(0.062, 0.0008, 0.088), _s("#ffffff"), _cl("#fdfaf2") if k % 3 else _cl("#b6322a"), rng.randf() * TAU)
	for k in 4:
		_cyl(c, 0.12 * cos(k * 1.6), 0.759, 0.12 * sin(k * 1.6), 0.02, 0.02, 0.012 + 0.008 * k, _s("#ffffff"), _cl(ROUPAS[k]), 14)


static func _rede(c: Dictionary) -> void:
	for sx: float in [-1, 1]:
		_cyl(c, sx * 1.42, 0, 0, 0.075, 0.06, 1.75, _m(c, "poste"), Color.WHITE, 12)
	var mb: MeshBatch = c.mb
	var pano := _m(c, "pano")
	var n := 18
	var m := 8
	var pt := func(i: int, k: int) -> Vector3:
		var u := float(i) / n * 2.0 - 1.0
		var v := float(k) / m * 2.0 - 1.0
		var y := 0.50 + 0.72 * pow(absf(u), 2.2) + 0.22 * v * v * (1.0 - u * u)
		return Vector3(u * 1.12, y, v * 0.46 * sqrt(maxf(0.0, 1.0 - pow(absf(u), 3.0) * 0.96)))
	for i in n:
		for k in m:
			var a: Vector3 = pt.call(i, k)
			var b: Vector3 = pt.call(i + 1, k)
			var d: Vector3 = pt.call(i, k + 1)
			var e: Vector3 = pt.call(i + 1, k + 1)
			var nn := (d - a).cross(b - a)
			if nn.length_squared() < 1e-9:
				nn = Vector3.UP
			nn = (c.xf as Transform3D).basis * nn.normalized()
			var col := Color.WHITE if (k / 2) % 2 == 0 else Color(0.55, 0.42, 0.35)
			var off := nn * 0.006
			mb.quad(c.xf * a + off, c.xf * b + off, c.xf * e + off, c.xf * d + off, nn, pano, col)
			mb.quad(c.xf * a - off, c.xf * b - off, c.xf * e - off, c.xf * d - off, -nn, pano, col)
	for sx: float in [-1, 1]:
		for k in 5:
			_tube(c, [Vector3(sx * 1.10, 1.17, (k - 2) * 0.05), Vector3(sx * 1.38, 1.52, 0)], 0.005, _s("palha"), Color.WHITE, 4)


static func _fogueira(c: Dictionary) -> void:
	var pedra := _m(c, "pedra")
	_cyl(c, 0, 0, 0, 0.42, 0.42, 0.3, pedra, Color.WHITE, 28)
	_cyl(c, 0, 0.3, 0, 0.45, 0.45, 0.04, _s("marmore_travertino"), Color.WHITE, 28)
	_cyl(c, 0, 0.3405, 0, 0.33, 0.33, 0.002, _s("metal_preto"), Color.WHITE, 28)
	for k in 9:
		var a := k * 2.4
		(c.mb as MeshBatch).sphere(_t(c, cos(a) * 0.17, 0.36, sin(a) * 0.17, a), Vector3(0.07, 0.045, 0.06), _glow("#ff6a1f", 0.9) if k % 2 else _s("metal_preto"), Color.WHITE, 5, 8)
	c.casa.fire(_t(c, 0, 0.36, 0).origin)
	# dois bancos em arco, com almofadas
	var mb: MeshBatch = c.mb
	for lado in 2:
		var a0 := (-0.98 if lado == 0 else PI - 0.98)
		for k in 14:
			var a := a0 + 1.96 * (k + 0.5) / 14.0
			var xf := (c.xf as Transform3D) * Transform3D(Basis(UP, a + PI), Vector3(sin(a) * 1.5, 0, cos(a) * 1.5))
			mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.17, 0)), Vector3(0.228, 0.34, 0.5), _m(c, "madeira"), Color.WHITE * (0.9 + 0.05 * (k % 3)))
			mb.rbox(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.38, 0)), Vector3(0.222, 0.09, 0.5), 0.02, _m(c, "estofado"), Color.WHITE, 2)
			mb.rbox(xf * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.6, -0.27)), Vector3(0.246, 0.42, 0.09), 0.03, _m(c, "estofado"), Color.WHITE, 2)


static func _espreguicadeira(c: Dictionary) -> void:
	var w := _m(c, "corpo")
	for sx: float in [-0.32, 0.32]:
		_box(c, sx, 0.27, 0, Vector3(0.05, 0.07, 1.96), w)
		for z: float in [-0.75, 0.8]:
			_box(c, sx, 0.13, z, Vector3(0.05, 0.26, 0.06), w)
	for k in 12:
		_box(c, 0, 0.31, -0.2 + k * 0.1, Vector3(0.66, 0.02, 0.07), w)
	_rbox(c, 0, 0.355, 0.36, Vector3(0.62, 0.075, 1.2), 0.03, _m(c, "estofado"))
	_rbox(c, 0, 0.435, -0.58, Vector3(0.62, 0.075, 0.78), 0.03, _m(c, "estofado"), Color.WHITE, 0.0, 0.22)
	_rbox(c, 0, 0.396, 0.52, Vector3(0.64, 0.012, 0.62), 0.004, _m(c, "toalha"))
	_hcyl(c, 0, 0.565, -0.84, 0.055, 0.44, _m(c, "toalha"))


static func _guarda_sol(c: Dictionary) -> void:
	_cyl(c, 0, 0, 0, 0.24, 0.22, 0.07, _s("soco_pedra"), Color.WHITE, 20)
	# haste lateral: o pé fica no muro e a copa pende para o lado da piscina, sem atravessar a parede
	const OX := -0.82
	_cyl(c, 0, 0.05, 0, 0.028, 0.026, 2.55, _m(c, "pe"))
	_tube(c, [Vector3(0.0, 2.52, 0), Vector3(-0.14, 2.70, 0), Vector3(-0.42, 2.78, 0), Vector3(OX, 2.76, 0)], 0.02, _m(c, "pe"))
	_tube(c, [Vector3(0.0, 1.95, 0), Vector3(-0.42, 2.76, 0)], 0.012, _s("metal_preto"))
	_cyl(c, OX, 2.5, 0, 0.018, 0.018, 0.28, _m(c, "pe"))
	var mb: MeshBatch = c.leaf_solid
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		var p0: Vector3 = c.xf * Vector3(OX, 2.6, 0)
		var p1: Vector3 = c.xf * Vector3(OX + cos(a) * 1.2, 2.12, sin(a) * 1.2)
		var p2: Vector3 = c.xf * Vector3(OX + cos(b) * 1.2, 2.12, sin(b) * 1.2)
		var n := (p1 - p0).cross(p2 - p0).normalized()
		if n.y < 0:
			n = -n
		var col := Color("#e4573d") if k % 2 else Color("#f6ecd8")
		mb.tri(p0, p1, p2, n, Plants.cloth(), Color(col, 0.0))
		var d := Vector3.DOWN * 0.14
		mb.quad(p1, p2, p2 + d, p1 + d, (n * Vector3(1, 0, 1)).normalized(), Plants.cloth(), Color(col, 0.15))


static func _canteiro(c: Dictionary) -> void:
	var w := 2.4
	_box(c, 0, 0.17, 0, Vector3(w - 0.06, 0.34, 0.52), _m(c, "terra"))
	for sz: float in [-0.28, 0.28]:
		for k in 3:
			_box(c, 0, 0.07 + k * 0.125, sz, Vector3(w, 0.115, 0.035), _m(c, "borda"))
	for sx: float in [-1.19, 1.19]:
		_box(c, sx, 0.19, 0, Vector3(0.035, 0.38, 0.58), _m(c, "borda"))
	for k in 6:
		var x := -1.0 + k * 0.4
		if k % 2:
			Plants.flowers(c.mb, _t(c, x, 0.34, 0), c.rng, 16, 0.42)
		else:
			Plants.tuft(c.mb, _t(c, x, 0.34, 0), c.rng, 18, 0.55, Color("#4f9140"))


static func _holofote(c: Dictionary) -> void:
	## Torre de luz de estúdio.
	var m := _m(c, "corpo")
	var h := 5.4
	for p: Vector2 in [Vector2(-0.13, -0.13), Vector2(0.13, -0.13), Vector2(0, 0.13)]:
		_cyl(c, p.x, 0, p.y, 0.02, 0.02, h, m, Color.WHITE, 6)
	for k in 13:
		var y := k * 0.42
		_tube(c, [Vector3(-0.13, y, -0.13), Vector3(0.13, y + 0.2, -0.13), Vector3(0, y + 0.42, 0.13)], 0.009, m, Color.WHITE, 4)
	var alvo: Vector3 = c.casa.flood_target(c.xf.origin)
	var dir: Vector3 = (alvo - (c.xf.origin + Vector3.UP * h)).normalized()
	var side: Vector3 = dir.cross(UP).normalized()
	for k in 4:
		var o: Vector3 = c.xf.origin + Vector3.UP * (h - 0.28 * (k / 2)) + side * ((k % 2) * 0.62 - 0.31)
		var b := Basis.looking_at(dir)
		(c.mb as MeshBatch).rbox(Transform3D(b, o), Vector3(0.52, 0.24, 0.14), 0.02, m)
		(c.mb as MeshBatch).box(Transform3D(b, o + dir * 0.073), Vector3(0.46, 0.18, 0.004), c.casa.night_glow("#fff2d8", 5.0))
	c.casa.flood(c.xf.origin + Vector3.UP * h + dir * 0.4, alvo)


static func _poste(c: Dictionary) -> void:
	_cyl(c, 0, 0, 0, 0.05, 0.045, 0.7, _m(c, "corpo"), Color.WHITE, 12)
	_cyl(c, 0, 0.7, 0, 0.06, 0.06, 0.13, c.casa.night_glow("#ffc27a", 3.2), Color.WHITE, 14)
	_cyl(c, 0, 0.83, 0, 0.085, 0.07, 0.03, _m(c, "corpo"), Color.WHITE, 14)
	c.casa.lamp(_t(c, 0, 0.95, 0).origin, Color("#ffb866"), 1.5, 4.6, "jardim")


# ------------------------------------------------------------------ festas

static func _truss(c: Dictionary, a: Vector3, b: Vector3, m: Material, mb: MeshBatch) -> void:
	var d := (b - a).normalized()
	var s := d.cross(UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * 0.13
	var t := d.cross(s).normalized() * 0.13
	var len_ := a.distance_to(b)
	var r := PackedFloat32Array([0.022, 0.022])
	for o: Vector3 in [s + t, s - t, -s + t, -s - t]:
		mb.tube(PackedVector3Array([c.xf * (a + o), c.xf * (b + o)]), r, m, Color.WHITE, 6)
	var n := maxi(1, roundi(len_ / 0.4))
	var r2 := PackedFloat32Array([0.01, 0.01])
	for k in n:
		var p := a + d * (len_ * k / n)
		var q := a + d * (len_ * (k + 1) / n)
		mb.tube(PackedVector3Array([c.xf * (p + s + t), c.xf * (q + s - t)]), r2, m, Color.WHITE, 4)
		mb.tube(PackedVector3Array([c.xf * (p - s + t), c.xf * (q - s - t)]), r2, m, Color.WHITE, 4)
		mb.tube(PackedVector3Array([c.xf * (p + s + t), c.xf * (q - s + t)]), r2, m, Color.WHITE, 4)


static func _trelica(c: Dictionary) -> void:
	var m := _m(c, "metal")
	var h := 4.2
	var px := 4.45
	var pz := 3.95
	for sx: float in [-1, 1]:
		for sz: float in [-1, 1]:
			_truss(c, Vector3(sx * px, 0, sz * pz), Vector3(sx * px, h, sz * pz), m, c.mb)
			_box(c, sx * px, 0.03, sz * pz, Vector3(0.36, 0.05, 0.36), m)
	var o: MeshBatch = c.mb
	for sz: float in [-1, 1]:
		_truss(c, Vector3(-px, h, sz * pz), Vector3(px, h, sz * pz), m, o)
	for sx: float in [-1, 1]:
		_truss(c, Vector3(sx * px, h, -pz), Vector3(sx * px, h, pz), m, o)
	_truss(c, Vector3(-px, h, 0), Vector3(px, h, 0), m, o)
	c.casa.party_rig(c.xf, px, pz, h)


static func _dj(c: Dictionary) -> void:
	var preto := _m(c, "corpo")
	var luz := _m(c, "luz")
	_rbox(c, 0, 0.5, 0.2, Vector3(1.9, 1.0, 0.5), 0.02, preto)
	for k in 9:   # frente facetada com filetes de luz
		_box(c, -0.84 + k * 0.21, 0.5, 0.455, Vector3(0.018, 0.86, 0.012), luz)
	_rbox(c, 0, 1.01, 0.1, Vector3(2.0, 0.04, 0.8), 0.01, preto)
	for sx: float in [-0.55, 0.55]:
		_rbox(c, sx, 1.055, 0.05, Vector3(0.42, 0.05, 0.42), 0.01, _s("metal_grafite"))
		_cyl(c, sx, 1.08, 0.05, 0.16, 0.155, 0.018, _s("aluminio"), Color.WHITE, 32)
		_cyl(c, sx, 1.098, 0.05, 0.05, 0.05, 0.003, luz, Color.WHITE, 20)
	_rbox(c, 0, 1.06, 0.05, Vector3(0.34, 0.06, 0.42), 0.01, _s("metal_grafite"))
	for k in 12:
		_cyl(c, -0.12 + (k % 4) * 0.08, 1.09, -0.08 + (k / 4) * 0.09, 0.012, 0.01, 0.016, _s("#ffffff"), _cl(ROUPAS[k % 10]), 10)
	for sx: float in [-1, 1]:   # pilhas de caixas de som
		for k in 2:
			_rbox(c, sx * 1.85, 0.42 + k * 0.84, 0.05, Vector3(0.86, 0.82, 0.86), 0.02, preto)
			var b := Basis(Vector3.RIGHT, PI * 0.5)
			for q: Array in [[0.0, -0.06, 0.29], [0.0, 0.30, 0.07]]:
				(c.mb as MeshBatch).cyl(c.xf * Transform3D(b, Vector3(sx * 1.85, 0.42 + k * 0.84 + q[1], 0.478)), q[2], q[2], 0.012, _s("metal_grafite"), Color.WHITE, 28)
				(c.mb as MeshBatch).cyl(c.xf * Transform3D(b, Vector3(sx * 1.85, 0.42 + k * 0.84 + q[1], 0.488)), q[2] * 0.8, q[2] * 0.35, 0.008, _s("piso_borracha"), Color.WHITE, 28)
	c.casa.neon(c.xf * Transform3D(Basis.IDENTITY, Vector3(0, 2.75, -1.55)), "VIGIADOS", "#ff4fd0", 0.5, false)
	for sx: float in [-1.9, 1.9]:
		_box(c, sx, 1.5, -1.62, Vector3(0.05, 3.0, 0.05), preto)
	_box(c, 0, 2.55, -1.62, Vector3(3.85, 0.05, 0.05), preto)


static func _bar(c: Dictionary) -> void:
	var corpo := _m(c, "corpo")
	_box(c, 0, 0.52, 0.02, Vector3(4.7, 1.04, 0.46), _s("metal_preto"))
	for k in 47:
		_box(c, -2.3 + k * 0.1, 0.52, 0.26, Vector3(0.055, 1.0, 0.03), corpo, Color.WHITE * (0.85 + 0.08 * (k % 3)))
	_rbox(c, 0, 1.06, 0.03, Vector3(4.86, 0.05, 0.72), 0.012, _m(c, "pedra"))
	_box(c, 0, 1.025, 0.345, Vector3(4.7, 0.018, 0.018), _m(c, "luz"))
	_box(c, 0, 0.04, 0.29, Vector3(4.7, 0.018, 0.018), _m(c, "luz"))
	for v: Dictionary in _vagas(c, "bar"):
		if v.tag == "bar":
			_stool(c, v.p[0], v.p[1], PI, 0.72)
	# estante de garrafas atrás, com prateleiras acesas
	var rng: RandomNumberGenerator = c.rng
	_box(c, 0, 1.15, -1.49, Vector3(4.8, 2.3, 0.04), _s("metal_preto"))
	for k in 4:
		var y := 0.9 + k * 0.42
		_box(c, 0, y, -1.34, Vector3(4.7, 0.03, 0.26), _s("mesa_carvalho"))
		_box(c, 0, y - 0.02, -1.215, Vector3(4.7, 0.012, 0.012), _m(c, "luz"))
		if k < 3:
			var x := -2.25
			while x < 2.2:
				if rng.randf() < 0.8:
					_bottle(c, x, y + 0.015, -1.34, Color.from_hsv(rng.randf(), rng.randf_range(0.4, 0.9), rng.randf_range(0.3, 0.9)), rng.randf_range(0.25, 0.34))
				x += 0.105
	_rbox(c, 0, 0.45, -1.33, Vector3(4.7, 0.86, 0.3), 0.01, corpo)
	for k in 5:
		var x := -1.7 + k * 0.8 + rng.randf_range(-0.1, 0.1)
		_cyl(c, x, 1.085, 0.12, 0.03, 0.036, 0.12, _s("loucas"), Color.from_hsv(k * 0.17, 0.7, 0.95), 12)
	c.casa.lamp(_t(c, -1.2, 1.7, -0.8).origin, Color("#ff7ad8"), 1.0, 3.6, "neon")
	c.casa.lamp(_t(c, 1.2, 1.7, -0.8).origin, Color("#ffb070"), 1.0, 3.6, "neon")


# ------------------------------------------------------------------ provas

static func _posto(c: Dictionary) -> void:
	_cyl(c, 0, 0, 0, 0.56, 0.52, 0.05, _m(c, "base"), Color.WHITE, 32)
	_cyl(c, 0, 0.05, 0, 0.47, 0.47, 0.004, _m(c, "luz"), Color.WHITE, 32)
	_cyl(c, 0, 0.05, 0, 0.42, 0.42, 0.008, _s({"p": "cimento", "a": "#e8e2d6", "r": 0.5}), Color.WHITE, 32)


static func _portal(c: Dictionary) -> void:
	var m := _m(c, "metal")
	for sx: float in [-1, 1]:
		_truss(c, Vector3(sx * 4.35, 0, 0), Vector3(sx * 4.35, 4.0, 0), m, c.mb)
		_box(c, sx * 4.35, 0.04, 0, Vector3(0.5, 0.07, 0.9), _s("metal_preto"))
	_truss(c, Vector3(-4.35, 4.0, 0), Vector3(4.35, 4.0, 0), m, c.mb)
	_rbox(c, 0, 3.55, 0.0, Vector3(5.4, 0.78, 0.12), 0.03, _m(c, "painel"))
	for z: float in [-0.075, 0.075]:
		_box(c, 0, 3.97, z, Vector3(5.4, 0.03, 0.02), _m(c, "luz"))
		_box(c, 0, 3.13, z, Vector3(5.4, 0.03, 0.02), _m(c, "luz"))
	c.casa.neon(c.xf * Transform3D(Basis.IDENTITY, Vector3(0, 3.55, 0.08)), "ÁREA DE PROVAS", "#fff0c8", 0.42, false)
	c.casa.neon(c.xf * Transform3D(Basis(UP, PI), Vector3(0, 3.55, -0.08)), "ÁREA DE PROVAS", "#fff0c8", 0.42, false)


static func _led_prova(c: Dictionary) -> void:
	_rbox(c, 0, 1.75, -0.12, Vector3(5.8, 3.3, 0.16), 0.02, _m(c, "metal"))
	for sx: float in [-2.2, 0, 2.2]:
		_box(c, sx, 0.1, -0.05, Vector3(0.12, 0.2, 0.5), _m(c, "metal"))
	c.casa.led_wall(_t(c, 0, 1.75, -0.036), Vector2(5.6, 3.1))


static func _blocos(c: Dictionary) -> void:
	for b: Array in [[-0.45, 0.25, 0, 0.5, "a"], [0.1, 0.25, 0.05, 0.5, "b"], [0.6, 0.2, -0.1, 0.4, "c"], [-0.18, 0.72, 0, 0.44, "c"], [0.35, 0.70, 0, 0.40, "a"], [0.05, 1.12, 0.02, 0.36, "b"]]:
		_rbox(c, b[0], b[1], b[2], Vector3.ONE * float(b[3]), 0.04, _m(c, b[4]), Color.WHITE, float(b[0]) * 0.8)


static func _pulpito(c: Dictionary) -> void:
	_rbox(c, 0, 0.55, 0, Vector3(0.6, 1.1, 0.36), 0.03, _m(c, "corpo"))
	(c.mb as MeshBatch).rbox(_t(c, 0, 1.13, 0, 0, 0.18), Vector3(0.7, 0.05, 0.48), 0.015, _m(c, "corpo"))
	_box(c, 0, 0.6, 0.183, Vector3(0.36, 0.02, 0.006), _m(c, "luz"))
	_box(c, 0, 0.72, 0.183, Vector3(0.36, 0.02, 0.006), _m(c, "luz"))
