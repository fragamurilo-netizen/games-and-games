extends "res://scripts/reality/view/house_kit.gd"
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
		"r_colchonete": _colchonete_r(c)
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


## Almofada solta sobre o estofado: quinas em ponta, vivo na costura e pano com trama.
static func _pillow(c: Dictionary, x: float, y: float, z: float, s: float, cor: Color, tecido := LINHO, yaw := 0.0, tilt := -0.3) -> void:
	_stuffed(c, _t(c, x, y, z, yaw, tilt), Vector3(s, s, s * 0.36), cor, tecido, 4.0, 0.46, 0.09, 1.0, 0.0045)


## Almofada ou travesseiro estufado, deitado no plano xy de `xf`: as quinas espicham, o meio dos lados recolhe
## para a costura e o pano enruga perto dela.
static func _stuffed(c: Dictionary, xf: Transform3D, size: Vector3, cor: Color, tecido: int, box := 4.0, edge := 0.46, pinch := 0.09, crease := 1.0, vivo := 0.0) -> void:
	const N := 13
	var n := FastNoiseLite.new()
	n.seed = (c.rng as RandomNumberGenerator).randi()
	n.frequency = 1.1
	var mat := _pano(c)
	for side: float in [1.0, -1.0]:
		var p := PackedVector3Array()
		var cols := PackedColorArray()
		var uvs := PackedVector2Array()
		for k in N + 1:
			var v := sin((float(k) / N - 0.5) * PI)            # mais pontos perto da costura
			for i in N + 1:
				var u := sin((float(i) / N - 0.5) * PI)
				var fat := pow(maxf(0.0, (1.0 - pow(absf(u), box)) * (1.0 - pow(absf(v), box))), edge)
				var dobra := n.get_noise_2d(u * 4.5 + side * 9.0, v * 4.5)
				# prega que sai da quina e do meio da costura para dentro
				var prega := sin(atan2(v, u) * 13.0 + side) * (1.0 - fat) * fat
				var bump := n.get_noise_3d(u * 1.6, v * 1.6, side) * 0.16 * (1.0 - fat * 0.5) + dobra * 0.06 + prega * 0.13
				var q := Vector3(u * (1.0 - pinch * (1.0 - v * v)), v * (1.0 - pinch * (1.0 - u * u)), side * fat * (1.0 + bump * crease)) * size * 0.5
				p.append(xf * q)
				cols.append(_pc(cor, tecido, clampf(0.62 + 0.5 * fat + bump * 0.5, 0.5, 1.0)))
				uvs.append(Vector2(q.x, q.y))
		_grade(c.mb, p, N + 1, N + 1, false, mat, cols, uvs, side)
	if vivo > 0.0:
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		for i in 33:
			var a := TAU * i / 32.0
			var d := Vector2(cos(a), sin(a))
			d /= maxf(absf(d.x), absf(d.y))
			pts.append(xf * Vector3(d.x * (1.0 - pinch * (1.0 - d.y * d.y)) * size.x * 0.5, d.y * (1.0 - pinch * (1.0 - d.x * d.x)) * size.y * 0.5, 0))
			rr.append(vivo)
		(c.mb as MeshBatch).tube(pts, rr, mat, _pf(cor.darkened(0.15), tecido, 0.95), 5)


## Pano estendido sobre a cama: acompanha a quina arredondada, cai dos lados com pregas e, no pé, a ponta sobra.
## `z0`..`z1` é o trecho coberto no comprimento; `foot` diz se ele cai também no pé da cama.
static func _drape(c: Dictionary, w: float, z0: float, z1: float, top: float, drop: float, cor: Color, tecido: int, foot := true, puff := 0.012) -> void:
	const R := 0.06                          # raio da quina do colchão com a colcha por cima
	var n := FastNoiseLite.new()
	n.seed = (c.rng as RandomNumberGenerator).randi()
	n.frequency = 1.0
	var reach := R * PI * 0.5 + drop         # quanto pano passa da borda
	var hx := w * 0.5 - R
	var hz := z1 - (R if foot else 0.0)
	var along: Array = []
	var nz := maxi(3, roundi((hz - z0) / 0.075))
	for k in nz + 1:
		along.append(lerpf(z0, hz, float(k) / nz))
	if foot:
		for k in 8:
			along.append(hz + reach * (k + 1) / 8.0)
	var across: Array = []
	for k in 9:
		across.append(-hx - reach * (1.0 - k / 9.0))
	var nx := maxi(6, roundi(hx * 2.0 / 0.075))
	for k in nx + 1:
		across.append(lerpf(-hx, hx, float(k) / nx))
	for k in 9:
		across.append(hx + reach * (k + 1) / 9.0)
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for b: float in along:
		for a: float in across:
			var o := Vector2(signf(a) * maxf(0.0, absf(a) - hx), maxf(0.0, b - hz) if foot else 0.0)
			var q := o.length()
			var d := o / q if q > 0.0001 else Vector2.ZERO
			var arc := minf(q / R, PI * 0.5)
			var fall := maxf(0.0, q - R * PI * 0.5)
			var hang := smoothstep(0.0, 1.0, fall / maxf(drop, 0.01))
			# prega: corre pela borda e só abre perto da barra
			var run := (b if absf(d.x) > 0.7 else a) * 9.0 + (d.x + d.y * 2.0) * 3.0
			var dobra := sin(run + 2.2 * n.get_noise_2d(run * 0.35, d.x * 5.0)) * 0.5 + n.get_noise_2d(run * 0.9, 7.0)
			var out := R * sin(arc) + 0.02 * hang + dobra * 0.028 * hang
			var y := top - R * (1.0 - cos(arc)) - fall * (1.0 - 0.10 * hang)
			var flat := 1.0 - clampf(q / (R * 1.5), 0.0, 1.0)
			var amassa := n.get_noise_2d(a * 2.6, b * 2.6) * 1.5 + n.get_noise_2d(a * 7.0 + 31.0, b * 7.0) * 0.55
			y += puff * flat * amassa
			p.append((c.xf as Transform3D) * Vector3(clampf(a, -hx, hx) + d.x * out, maxf(y, 0.085), (minf(b, hz) if foot else b) + d.y * out))
			cols.append(_pc(cor, tecido, clampf(1.0 - 0.28 * hang * (0.5 - dobra * 0.6) + amassa * 0.10 * flat, 0.45, 1.0)))
			uvs.append(Vector2(a, b))
	_grade(c.mb, p, along.size(), across.size(), false, _pano(c), cols, uvs, -1.0)
	# barra: bainha dobrada em volta de tudo o que pende
	var np := across.size()
	var nr := along.size()
	var barra := PackedVector3Array()
	for k in nr:
		barra.append(p[k * np])
	if foot:
		for i in range(1, np):
			barra.append(p[(nr - 1) * np + i])
		for k in range(nr - 2, -1, -1):
			barra.append(p[k * np + np - 1])
	var rr := PackedFloat32Array()
	rr.resize(barra.size())
	rr.fill(0.0055)
	(c.mb as MeshBatch).tube(barra, rr, _pano(c), _pc(cor.darkened(0.10), ALGODAO, 0.9), 5)
	if not foot:
		for e in 2:
			var outra := PackedVector3Array()
			for i in np:
				outra.append(p[(nr - 1 if e == 0 else 0) * np + i])
			var r2 := PackedFloat32Array()
			r2.resize(np)
			r2.fill(0.0055)
			(c.mb as MeshBatch).tube(outra, r2, _pano(c), _pc(cor.darkened(0.10), ALGODAO, 0.95), 5)
		var lado := PackedVector3Array()
		for k in nr:
			lado.append(p[k * np + np - 1])
		rr.resize(nr)
		(c.mb as MeshBatch).tube(lado, rr, _pano(c), _pc(cor.darkened(0.10), ALGODAO, 0.9), 5)


## Manta de tricô largada sobre o sofá: segue o caminho (z, y), desce torta e termina em franja.
static func _throw(c: Dictionary, x: float, w: float, path: Array, cor: Color) -> void:
	var n := FastNoiseLite.new()
	n.seed = (c.rng as RandomNumberGenerator).randi()
	n.frequency = 1.0
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	const M := 21
	var comp := 0.0
	for k in path.size():
		var pt: Vector2 = path[k]
		if k > 0:
			comp += pt.distance_to(path[k - 1])
		var v := float(k) / (path.size() - 1)
		for i in M:
			var u := float(i) / (M - 1) - 0.5
			var wave := (n.get_noise_2d(u * 6.0, v * 1.2) + 0.5 * n.get_noise_2d(u * 15.0, 9.0 + v * 2.0)) * 0.035
			p.append((c.xf as Transform3D) * Vector3(x + u * w * (1.0 - 0.10 * sin(v * PI)) + 0.05 * n.get_noise_2d(v * 3.0, 4.0) + 0.06 * (v - 0.5), pt.y + 0.006 + maxf(0.0, wave) * (0.35 if v > 0.65 else 1.0), pt.x - absf(wave) * (1.0 if v > 0.6 else 0.0)))
			cols.append(_pc(cor, TRICO, clampf(0.92 + wave * 9.0, 0.62, 1.0)))
			uvs.append(Vector2(u * w, comp))
	_grade(c.mb, p, path.size(), M, false, _pano(c), cols, uvs, 1.0)
	var fim := (path.size() - 1) * M
	var xf: Transform3D = c.xf
	for i in range(0, M * 2 - 1):
		var a := p[fim + i / 2].lerp(p[fim + mini(i / 2 + 1, M - 1)], 0.5 * (i % 2))
		(c.mb as MeshBatch).tube(PackedVector3Array([a, a + xf.basis * Vector3(n.get_noise_1d(i * 3.0) * 0.02, -0.055, 0.004)]), PackedFloat32Array([0.0035, 0.0022]), _pano(c), _pf(cor, LA, 0.85), 4)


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
	c = _mi(c)
	var tipo := 0
	if cell >= 0:
		tipo = {16: 1, 17: 1, 18: 0, 19: 2, 20: 2, 21: 3, 22: 1, 23: 1}.get(cell, 3)
	else:
		tipo = (c.rng as RandomNumberGenerator).randi() % 3
	_garrafa(c, _t(c, x, y, z), col.linear_to_srgb(), h, tipo, cell)


static func _label_flat(c: Dictionary, x: float, y: float, z: float, w: float, h: float, cell: int) -> void:
	## Frente da caixa ou do saco; (x, y) é o meio.
	var xf: Transform3D = c.xf
	var q := Vector3(w * 0.5, h * 0.5, 0)
	var o := Vector3(x, y, z)
	(c.mb as MeshBatch).quad(xf * (o + Vector3(-q.x, -q.y, 0)), xf * (o + Vector3(q.x, -q.y, 0)), xf * (o + q), xf * (o + Vector3(-q.x, q.y, 0)), xf.basis.z.normalized(), _label_mat(c), Color.WHITE,
		PackedVector2Array([_label_uv(cell, 0, 1), _label_uv(cell, 1, 1), _label_uv(cell, 1, 0), _label_uv(cell, 0, 0)]))


## Livros de capa dura: lombada arredondada, miolo de papel, um ou outro inclinado.
static func _books(c: Dictionary, x0: float, y: float, z: float, w: float) -> void:
	c = _mi(c)
	var rng: RandomNumberGenerator = c.rng
	var x := x0
	var capa := _s({"p": "tecido", "a": "#ffffff", "s": 0.3, "bump": 0.2})
	while x < x0 + w - 0.05:
		var t := rng.randf_range(0.018, 0.044)
		var h := rng.randf_range(0.18, 0.265)
		var d := rng.randf_range(0.125, 0.17)
		var cor := _cl(ROUPAS[rng.randi() % ROUPAS.size()]).lerp(_cl("#8a7a66"), rng.randf_range(0.15, 0.5))
		var tomba := rng.randf_range(-0.10, 0.0) if rng.randf() < 0.18 else 0.0
		var xf := _t(c, x + t * 0.5, y + h * 0.5, z, 0.0, 0.0, tomba)
		var mb: MeshBatch = c.mb
		for s: float in [-1, 1]:
			mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(s * (t * 0.47 - 0.0012), 0, 0)), Vector3(0.0026, h, d), capa, cor)
		mb.rbox(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, d * 0.5 - 0.001)), Vector3(t * 0.96, h, 0.008), 0.0035, capa, cor, 1)
		mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, -0.001, -0.004)), Vector3(t * 0.84, h - 0.008, d - 0.012), _s("#efe6d2"))
		if rng.randf() < 0.6:
			mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, h * rng.randf_range(0.18, 0.32), d * 0.5 + 0.0032)), Vector3(t * 0.7, h * 0.12, 0.0008), _s("#ffffff"), _cl(["#e8d9a8", "#f4efe2", "#2a2622"][rng.randi() % 3]))
		x += t + 0.0015 + absf(tomba) * 0.16


## Cadeira de jantar: concha inteira estofada, com vivo na beirada, costura no meio e pé afilado com sapata.
## Quem senta olha para +z depois do giro.
static func _chair(c: Dictionary, x: float, z: float, yaw: float, cor: Color, tecido: int, pe: Material, seat := 0.46) -> void:
	var base := (c.xf as Transform3D) * Transform3D(Basis(UP, yaw), Vector3(x, 0, z))
	var mb: MeshBatch = c.mb
	var pano := _pano(c)
	for sx: float in [-1, 1]:
		for sz: float in [-1, 1]:
			mb.tube(PackedVector3Array([base * Vector3(sx * 0.215, 0.006, sz * 0.205), base * Vector3(sx * 0.155, seat - 0.055, sz * 0.145)]), PackedFloat32Array([0.0095, 0.0150]), pe, Color.WHITE, 8)
			mb.cyl(base * Transform3D(Basis.IDENTITY, Vector3(sx * 0.215, 0, sz * 0.205)), 0.012, 0.012, 0.008, _s("metal_preto"), Color.WHITE, 8)
		mb.tube(PackedVector3Array([base * Vector3(sx * 0.158, seat - 0.05, -0.15), base * Vector3(sx * 0.158, seat - 0.05, 0.15)]), PackedFloat32Array([0.010, 0.010]), pe, Color.WHITE, 6)
	var d := c.duplicate()
	d.xf = base
	_coxim(d, base * Transform3D(Basis.IDENTITY, Vector3(0, seat - 0.022, 0.012)), Vector3(0.455, 0.075, 0.44), cor, tecido, {"rosca": 0.10, "estufo": 0.30, "vivo": 0.004, "funda": 0.008})
	# concha do encosto: grade em arco, com espessura
	const NA := 13
	const NH := 6
	for face: float in [1.0, -1.0]:
		var p := PackedVector3Array()
		var cols := PackedColorArray()
		var uvs := PackedVector2Array()
		for k in NH + 1:
			var v := float(k) / NH
			for i in NA:
				var u := float(i) / (NA - 1) * 2.0 - 1.0
				var a := u * 1.12
				var alto := lerpf(0.02, 0.415 - 0.085 * pow(absf(u), 3.0), v)
				var r := 0.225 + v * 0.030 + face * -0.016 * sqrt(maxf(0.0, 1.0 - pow(absf(u), 6.0))) * sqrt(maxf(0.0, 1.0 - pow(absf(v * 2.0 - 1.0), 8.0)))
				var gomo := 0.004 * absf(sin(u * PI * 1.5)) * (1.0 if face > 0.0 else 0.0)
				p.append(base * Vector3(sin(a) * (r - gomo), seat + alto, -cos(a) * (r - gomo) + 0.012))
				cols.append(_pc(cor, tecido, (0.72 + 0.28 * smoothstep(0.0, 0.25, v)) * (1.0 - 0.25 * exp(-pow((absf(u) - 0.667) / 0.03, 2.0)) * (1.0 if face > 0.0 else 0.0))))
				uvs.append(Vector2(u * 0.26, alto))
		_grade(mb, p, NH + 1, NA, false, pano, cols, uvs, -face)
	var borda := PackedVector3Array()
	for k in 5:
		borda.append(base * _aro(-1.0, k / 4.0, seat))
	for i in range(1, NA - 1):
		borda.append(base * _aro(float(i) / (NA - 1) * 2.0 - 1.0, 1.0, seat))
	for k in 5:
		borda.append(base * _aro(1.0, 1.0 - k / 4.0, seat))
	var rr := PackedFloat32Array()
	rr.resize(borda.size())
	rr.fill(0.006)
	mb.tube(borda, rr, pano, _pc(cor.darkened(0.14), tecido, 0.95), 6)


## Banqueta giratória: base de disco, coluna com pistão, apoio de pé, assento estofado com vivo e encosto baixo.
static func _stool(c: Dictionary, x: float, z: float, yaw: float, seat: float) -> void:
	var pe := _m(c, "pe", "latao_escovado")
	var cor := _hexcor(c, "assento", "#a8683c")
	if c.f.mat.has("assento") and c.f.mat["assento"] is String:
		cor = Color("#9c5f38")
	_torno(c, _t(c, x, 0, z), [Vector2(0.001, 0.0), Vector2(0.205, 0.0), Vector2(0.210, 0.004), Vector2(0.205, 0.010), Vector2(0.12, 0.016), Vector2(0.045, 0.024), Vector2(0.034, 0.05), Vector2(0.027, 0.06), Vector2(0.027, seat * 0.55), Vector2(0.027, seat * 0.55), Vector2(0.019, seat * 0.55), Vector2(0.019, seat - 0.10), Vector2(0.075, seat - 0.066)], pe, Color.WHITE, 28)
	var ring := []
	for k in 25:
		var a := TAU * k / 24.0
		ring.append(Vector3(x + cos(a) * 0.165, seat * 0.38, z + sin(a) * 0.165))
	_tube(c, ring, 0.0085, pe, Color.WHITE, 7)
	for k in 3:
		var a := TAU * k / 3.0 + yaw
		_tube(c, [Vector3(x, seat * 0.38, z), Vector3(x + cos(a) * 0.165, seat * 0.38, z + sin(a) * 0.165)], 0.006, pe, Color.WHITE, 6)
	var couro := _s({"p": "couro", "a": "#9c5f38", "r": 0.42})
	var pesp := _cl("#6e4024")
	_torno(c, _t(c, x, seat - 0.066, z), [Vector2(0.001, 0.0), Vector2(0.165, 0.0), Vector2(0.182, 0.010), Vector2(0.186, 0.026), Vector2(0.181, 0.040), Vector2(0.165, 0.052), Vector2(0.10, 0.060), Vector2(0.001, 0.056)], couro, Color.WHITE, 26)
	var costura := []
	for k in 25:
		var a := TAU * k / 24.0
		costura.append(Vector3(x + cos(a) * 0.180, seat - 0.0255, z + sin(a) * 0.180))
	_tube(c, costura, 0.0042, couro, Color(0.62, 0.58, 0.55), 5)
	var b := Basis(UP, yaw)
	var o := Vector3(x, 0, z)
	for face: float in [1.0, -1.0]:
		var p := PackedVector3Array()
		var cols := PackedColorArray()
		for k in 6:
			var v := k / 5.0
			for i in 13:
				var u := i / 12.0 * 2.0 - 1.0
				var a := u * 0.98
				var r := 0.196 + v * 0.012 - face * 0.014 * sqrt(maxf(0.0, 1.0 - pow(absf(u), 6.0))) * sqrt(maxf(0.0, 1.0 - pow(absf(v * 2.0 - 1.0), 6.0)))
				p.append((c.xf as Transform3D) * (o + b * Vector3(sin(a) * r, seat + 0.050 + v * (0.185 - 0.05 * absf(u)), -cos(a) * r)))
				cols.append(Color.WHITE)
		_grade(c.mb, p, 6, 13, false, couro, cols, PackedVector2Array(), -face)
	for s: float in [-1, 1]:
		_tube(c, [o + b * Vector3(s * 0.07, seat - 0.05, -0.15), o + b * Vector3(s * 0.075, seat - 0.02, -0.196), o + b * Vector3(s * 0.075, seat + 0.09, -0.199)], 0.0075, pe, Color.WHITE, 7)


## Produtos de cuidado em cima da bancada: frasco com bomba, pote de creme, perfume, copo de pincéis e batom.
static func _toiletries(c: Dictionary, y: float, x0: float, z: float, n: int, dir := 1.0) -> void:
	c = _mi(c)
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
	c = _mi(c)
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
	var colcha := _hexcor(c, "colcha")
	var manta := _hexcor(c, "manta")
	var lencol := _hexcor(c, "travesseiro")
	var cab := _hexcor(c, "cabeceira")
	var base := _m(c, "base")
	# estrado: quadro com folga entre as tábuas, pés recuados
	for sx: float in [-1, 1]:
		_rbox(c, sx * (w * 0.5 - 0.016), 0.20, 0, Vector3(0.032, 0.20, 2.08), 0.006, base)
		for z: float in [-0.88, 0.90]:
			_cyl(c, sx * (w * 0.5 - 0.10), 0, z, 0.020, 0.028, 0.10, _s("metal_preto"), Color.WHITE, 12)
	_rbox(c, 0, 0.20, 1.024, Vector3(w - 0.066, 0.20, 0.032), 0.006, base)
	_box(c, 0, 0.20, 1.008, Vector3(w - 0.07, 0.17, 0.004), _s("metal_preto"))
	_box(c, 0, 0.19, 0, Vector3(w - 0.07, 0.18, 2.0), _s("metal_preto"))
	# colchão com vivo em cima e embaixo
	_coxim(c, _t(c, 0, 0.41, 0.01), Vector3(w - 0.03, 0.24, 2.0), Color("#ece6da"), ALGODAO, {"estufo": 0.10, "rosca": 0.09, "funda": 0.0, "vivo": 0.007, "baixo": false})
	# cabeceira estofada: gomos verticais com costura funda, régua de madeira em volta
	var gomos := maxi(3, roundi(w / 0.21))
	var alt := 1.25 if c.f.def.get("king", false) else 0.92
	_rbox(c, 0, alt * 0.5 + 0.08, -1.052, Vector3(w + 0.03, alt + 0.03, 0.03), 0.008, base)
	for k in gomos:
		var x := -w * 0.5 + w * (k + 0.5) / gomos
		_coxim(c, _t(c, x, alt * 0.5 + 0.08, -1.004) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), Vector3(w / gomos - 0.002, 0.078, alt), cab, VELUDO, {"estufo": 0.34, "rosca": 0.03, "funda": 0.0, "vivo": 0.0, "baixo": false})
	# colcha matelassê, manta tecida no pé e o lençol dobrado por cima, cada pano com o próprio caimento
	_drape(c, w + 0.05, -0.42, 1.06, 0.566, rng.randf_range(0.20, 0.25), colcha, MATELASSE)
	_drape(c, w + 0.075, 0.46 + rng.randf_range(-0.05, 0.03), 0.90, 0.580, rng.randf_range(0.17, 0.27), manta, LISTRA, false, 0.009)
	_drape(c, w + 0.07, -0.50, -0.24 + rng.randf_range(-0.03, 0.02), 0.582, rng.randf_range(0.10, 0.17), lencol, ALGODAO, false, 0.010)
	var heads := 2 if w > 1.3 else 1
	for k in heads:
		var x := (k - (heads - 1) * 0.5) * w * 0.48
		var flat := _t(c, x, 0.615, -0.74, rng.randf_range(-0.1, 0.1), -PI * 0.5 + rng.randf_range(0.10, 0.24))
		_stuffed(c, flat, Vector3(minf(0.68, w * 0.42 + 0.22), 0.46, 0.19), lencol, ALGODAO, 4.0, 0.46, 0.06, 1.3, 0.003)
		_pillow(c, x + rng.randf_range(-0.05, 0.05), 0.73, -0.52, 0.38, manta, [LINHO, LA, VELUDO][rng.randi() % 3], rng.randf_range(-0.3, 0.3), -0.75)


static func _criado(c: Dictionary) -> void:
	var corpo := _m(c, "corpo")
	for sx: float in [-0.181, 0.181]:
		_rbox(c, sx, 0.29, 0, Vector3(0.018, 0.34, 0.34), 0.004, corpo)
	for y: float in [0.129, 0.451]:
		_rbox(c, 0, y, 0, Vector3(0.38, 0.018, 0.35), 0.004, corpo)
	_box(c, 0, 0.29, -0.01, Vector3(0.345, 0.306, 0.30), _s("metal_preto"))
	for k in 2:
		_frente(c, 0, 0.212 + k * 0.155, 0.160, 0.342, 0.152, corpo)
		_puxador(c, 0, 0.212 + k * 0.155 + 0.030, 0.169, 0.10, _s("latao_escovado"), false, 0.0042)
	for sx: float in [-0.15, 0.15]:
		for sz: float in [-0.13, 0.13]:
			_cyl(c, sx, 0, sz, 0.008, 0.013, 0.122, _s("latao_escovado"), Color.WHITE, 10)
	# abajur de cerâmica com cúpula de tecido aberta em cima
	var cer := _s("vaso_ceramica")
	_torno(c, _t(c, 0, 0.46, -0.03), [Vector2(0.001, 0.0), Vector2(0.042, 0.0), Vector2(0.056, 0.018), Vector2(0.058, 0.040), Vector2(0.040, 0.072), Vector2(0.016, 0.092), Vector2(0.012, 0.115)], cer, Color(1.7, 1.2, 0.9), 20)
	_torno(c, _t(c, 0, 0.56, -0.03), [Vector2(0.098, 0.0), Vector2(0.074, 0.13), Vector2(0.074, 0.13), Vector2(0.071, 0.13), Vector2(0.095, 0.0)], _m(c, "luz"), Color.WHITE, 24)
	for y: float in [0.0, 0.13]:
		_torno(c, _t(c, 0, 0.56 + y - 0.003, -0.03), [Vector2(0.0985 if y < 0.1 else 0.0745, 0.0), Vector2(0.0995 if y < 0.1 else 0.0755, 0.003), Vector2(0.0985 if y < 0.1 else 0.0745, 0.006)], _s("latao_escovado"), Color.WHITE, 24)
	c.casa.lamp(_t(c, 0, 0.78, 0.05).origin, Color("#ffb46a"), 0.42, 1.9, "abajur")
	# o que cada um deixa ali
	var rng: RandomNumberGenerator = c.rng
	match rng.randi() % 4:
		0:
			_copo(c, _t(c, 0.12, 0.46, 0.09), 0.115, 0.031, "#cfe2ea", 0.45)
		1:
			var x := 0.0
			for k in 2:
				var y := 0.462 + k * 0.026
				_rbox(c, 0.10 + x, y + 0.011, 0.08, Vector3(0.12, 0.022, 0.17), 0.003, _s({"p": "tecido", "a": "#ffffff", "s": 0.3, "bump": 0.2}), _cl(["#7a3a30", "#2f5a62"][k]), 0.2 + k * 0.3)
				x -= 0.006
		2:
			_cyl(c, 0.12, 0.46, 0.09, 0.022, 0.022, 0.006, _s("inox"), Color.WHITE, 16)
			_cyl(c, -0.12, 0.46, 0.10, 0.024, 0.024, 0.045, _s(LOUCA), _cl("#f0d8dc"), 18)
			_cyl(c, -0.12, 0.505, 0.10, 0.025, 0.025, 0.014, _s("latao_escovado"), Color.WHITE, 18)
		_:
			var t := PackedVector3Array()
			var rr := PackedFloat32Array()
			for k in 20:
				var a := k * 0.7
				t.append(_t(c, 0.10 + cos(a) * (0.02 + k * 0.0014), 0.466 + 0.002 * (k % 3), 0.09 + sin(a) * (0.02 + k * 0.0014)).origin)
				rr.append(0.0035)
			(c.mb as MeshBatch).tube(t, rr, _s("#ffffff"), _cl("#20303a"), 5)


static func _guarda_roupa(c: Dictionary) -> void:
	var corpo := _m(c, "corpo")
	var lat := _s("latao_escovado")
	_box(c, 0, 1.12, -0.27, Vector3(2.0, 2.24, 0.03), _m(c, "interno"))
	for x: float in [-0.985, -0.33, 0.33, 0.985]:
		_rbox(c, x, 1.12, 0, Vector3(0.03, 2.24, 0.56), 0.003, corpo)
	_rbox(c, 0, 0.035, -0.015, Vector3(1.94, 0.07, 0.50), 0.003, _s("metal_preto"))
	for y: float in [0.085, 2.24]:
		_rbox(c, 0, y, 0, Vector3(2.0, 0.03, 0.57), 0.004, corpo)
	_box(c, -0.657, 1.14, 0.262, Vector3(0.62, 2.1, 0.01), _s("metal_preto"))
	_box(c, 0.0, 1.14, 0.262, Vector3(0.62, 2.1, 0.01), _s("metal_preto"))
	for k in 2:   # duas portas fechadas à esquerda, vão aberto com roupas à direita
		_frente(c, -0.657 + k * 0.656, 1.163, 0.287, 0.652, 2.11, corpo, true)
		_puxador(c, -0.657 + k * 0.656 + (0.29 if k == 0 else -0.29), 1.12, 0.297, 0.36, lat, true, 0.0065)
		for y: float in [0.35, 1.95]:
			_cyl(c, -0.657 + k * 0.656 + (-0.322 if k == 0 else 0.322), y, 0.297, 0.006, 0.006, 0.07, lat, Color.WHITE, 8)
	_hcyl(c, 0.657, 1.98, 0, 0.013, 0.63, lat)
	var rng: RandomNumberGenerator = c.rng
	for k in 9:
		var h := rng.randf_range(0.6, 0.95)
		_cabide(c, 0.39 + k * 0.067, 1.98, 0.0, h, Color(ROUPAS[rng.randi() % ROUPAS.size()]), rng.randf_range(-0.10, 0.10))
	for y: float in [0.42, 0.78]:
		_rbox(c, 0.657, y, 0, Vector3(0.63, 0.022, 0.52), 0.003, corpo)
		for k in 3:
			for i in 3:
				_dobrada(c, _t(c, 0.45 + k * 0.205, y + 0.012 + i * 0.038, 0.03, rng.randf_range(-0.05, 0.05)), Vector3(0.18, 0.036, 0.28), Color(ROUPAS[rng.randi() % ROUPAS.size()]))
	for k in 3:   # sapatos embaixo
		_sapatos(c, 0.46 + k * 0.2, 0.10, 0.08, Color(["#ece6da", "#2a2a30", "#a8432f"][k]))
	# mala em cima: casco com nervuras, zíper e alça
	var mala := _s({"p": "couro", "a": "#8a4f2c", "r": 0.45})
	_rbox(c, -0.4, 2.39, 0, Vector3(0.75, 0.24, 0.42), 0.05, mala)
	_box(c, -0.4, 2.39, 0.0, Vector3(0.756, 0.012, 0.426), _s("metal_preto"))
	_tube(c, [Vector3(-0.50, 2.40, 0.212), Vector3(-0.49, 2.40, 0.245), Vector3(-0.31, 2.40, 0.245), Vector3(-0.30, 2.40, 0.212)], 0.010, _s("couro_preto"))
	for s: float in [-0.24, 0.24]:
		_box(c, -0.4 + s, 2.42, 0.214, Vector3(0.04, 0.05, 0.008), lat)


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
	var cor := _hexcor(c, "estofado").lerp(Color("#3a5552"), 0.18)
	var al := [_hexcor(c, "almofada1"), _hexcor(c, "almofada2"), _hexcor(c, "almofada3")]
	var preto := _s("metal_preto")
	# bases em módulos, cada um com sua folga; rodapé recuado
	for k in 9:
		_corpo(c, -3.6 + k * 0.9, 0.19, 1.86, Vector3(0.896, 0.22, 0.86), 0.028, cor, LINHO, 0.86)
	for sx: float in [-1, 1]:
		for k in 4:
			_corpo(c, sx * 3.665, 0.19, -1.72 + k * 0.9 + (-0.0), Vector3(0.83, 0.22, 0.896), 0.028, cor, LINHO, 0.86)
		_box(c, sx * 3.66, 0.045, -0.35, Vector3(0.7, 0.09, 3.4), preto)
		_fio(c, [Vector3(sx * 4.081, 0.235, -2.16), Vector3(sx * 4.081, 0.235, 2.28)], 0.0045, cor.darkened(0.15), LINHO)
	_box(c, 0, 0.045, 1.85, Vector3(7.9, 0.09, 0.7), preto)
	_fio(c, [Vector3(-4.05, 0.235, 2.291), Vector3(4.05, 0.235, 2.291)], 0.0045, cor.darkened(0.15), LINHO)
	# assentos soltos
	for k in 7:
		_plush(c, -2.76 + k * 0.92, 0.372, 1.76, Vector3(0.912, 0.18, 0.74), cor, LINHO, 0.0, 0.0, {"funda": 0.022})
	for sx: float in [-1, 1]:
		_plush(c, sx * 3.62, 0.372, 1.80, Vector3(0.80, 0.18, 0.80), cor, LINHO)
		for k in 4:
			_plush(c, sx * 3.59, 0.372, -1.71 + k * 0.905, Vector3(0.72, 0.18, 0.897), cor, LINHO, 0.0, 0.0, {"funda": 0.022})
		# braço da ponta: caixa macia com vivo contornando a frente
		_corpo(c, sx * 3.665, 0.38, -2.18, Vector3(0.83, 0.50, 0.15), 0.055, cor, LINHO, 0.95)
		_fio(c, [Vector3(sx * 3.665 - 0.40, 0.16, -2.252), Vector3(sx * 3.665 - 0.40, 0.58, -2.252), Vector3(sx * 3.665 - 0.36, 0.622, -2.246), Vector3(sx * 3.665 + 0.36, 0.622, -2.246), Vector3(sx * 3.665 + 0.40, 0.58, -2.252), Vector3(sx * 3.665 + 0.40, 0.16, -2.252)], 0.005, cor.darkened(0.15), LINHO)
		for k in 5:
			_plush(c, sx * 3.982, 0.60, -1.72 + k * 0.905, Vector3(0.21, 0.54, 0.897), cor, LINHO, 0.0, 0.0, {"vira": sx > 0.0, "funda": 0.0, "estufo": 0.26})
			_corpo(c, sx * 4.072, 0.51, -1.72 + k * 0.905, Vector3(0.066, 0.68, 0.900), 0.03, cor, LINHO, 0.9)
	for k in 9:
		_plush(c, -3.6 + k * 0.9, 0.60, 2.180, Vector3(0.892, 0.54, 0.21), cor, LINHO, PI, 0.0, {"funda": 0.0, "estufo": 0.26})
		_corpo(c, -3.6 + k * 0.9, 0.51, 2.272, Vector3(0.898, 0.68, 0.066), 0.03, cor, LINHO, 0.9)
	# almofadas em grupos
	var rng: RandomNumberGenerator = c.rng
	var tec := [VELUDO, LA, LINHO]
	for x: float in [-3.45, -3.1, -1.9, -0.45, -0.12, 1.2, 2.55, 3.15, 3.5]:
		_pillow(c, x, 0.66, 2.0, rng.randf_range(0.40, 0.48), al[rng.randi() % 3], tec[rng.randi() % 3], rng.randf_range(-0.25, 0.25) + PI, -0.35)
	for sx: float in [-1, 1]:
		for z: float in [-1.75, -0.55, 0.6]:
			_pillow(c, sx * 3.81, 0.66, z + rng.randf_range(-0.1, 0.1), rng.randf_range(0.40, 0.46), al[rng.randi() % 3], tec[rng.randi() % 3], -sx * PI * 0.5 + rng.randf_range(-0.2, 0.2), -0.35)
	_throw(c, 2.0, 0.62, [Vector2(2.06, 0.87), Vector2(2.01, 0.72), Vector2(1.99, 0.60), Vector2(1.95, 0.505), Vector2(1.86, 0.478), Vector2(1.7, 0.476), Vector2(1.55, 0.474), Vector2(1.43, 0.462), Vector2(1.375, 0.43),
		Vector2(1.36, 0.36), Vector2(1.355, 0.28), Vector2(1.35, 0.20), Vector2(1.345, 0.15)], al[2])


static func _sofa_reto(c: Dictionary, ext: bool) -> void:
	var cor := _hexcor(c, "estofado")
	var w := 2.3
	if ext:
		var wood := _m(c, "corpo")
		_rbox(c, 0, 0.24, 0.335, Vector3(w - 0.09, 0.075, 0.032), 0.006, wood)
		_rbox(c, 0, 0.24, -0.395, Vector3(w - 0.09, 0.075, 0.032), 0.006, wood)
		for k in 7:
			_rbox(c, 0, 0.255, -0.33 + k * 0.10, Vector3(w - 0.09, 0.018, 0.075), 0.004, wood)
		for sx: float in [-1, 1]:
			var x := sx * (w * 0.5 - 0.03)
			for z: float in [-0.39, 0.33]:
				_rbox(c, x, 0.29, z, Vector3(0.055, 0.58, 0.055), 0.008, wood)
			_rbox(c, x, 0.592, -0.03, Vector3(0.085, 0.026, 0.82), 0.009, wood)
			_rbox(c, x, 0.24, -0.03, Vector3(0.032, 0.07, 0.68), 0.006, wood)
			_rbox(c, x, 0.42, -0.03, Vector3(0.022, 0.05, 0.68), 0.006, wood)
		for k in 4:
			_rbox(c, 0, 0.37 + k * 0.105, -0.405, Vector3(w - 0.09, 0.072, 0.022), 0.007, wood)
	else:
		_corpo(c, 0, 0.19, -0.03, Vector3(w, 0.2, 0.84), 0.035, cor, LINHO, 0.86)
		for sx: float in [-1, 1]:
			for z: float in [-0.36, 0.30]:
				_cyl(c, sx * (w * 0.5 - 0.12), 0, z, 0.013, 0.021, 0.10, _m(c, "pe", "metal_preto"), Color.WHITE, 12)
			_plush(c, sx * (w * 0.5 - 0.075), 0.40, -0.03, Vector3(0.155, 0.42, 0.84), cor, LINHO, 0.0, 0.0, {"vira": sx > 0.0, "funda": 0.0, "estufo": 0.24, "rosca": 0.07})
			_corpo(c, sx * (w * 0.5 - 0.034), 0.375, -0.03, Vector3(0.09, 0.42, 0.835), 0.04, cor, LINHO, 0.9)
		_corpo(c, 0, 0.47, -0.425, Vector3(w - 0.02, 0.60, 0.05), 0.022, cor, LINHO, 0.9)
	for k in 3:
		_plush(c, -0.67 + k * 0.67, 0.355, 0.03, Vector3(0.664, 0.17, 0.72), cor, LINHO, 0.0, 0.0, {"funda": 0.018})
		_plush(c, -0.67 + k * 0.67, 0.62, -0.30, Vector3(0.66, 0.47, 0.19), cor, LINHO, 0.0, -0.12, {"funda": 0.0, "estufo": 0.28})
	var rng: RandomNumberGenerator = c.rng
	for x: float in [-0.8, 0.82]:
		_pillow(c, x, 0.62, -0.11, 0.42, _hexcor(c, "almofada1"), LA if x < 0.0 else LINHO, rng.randf_range(-0.3, 0.3), -0.35)


## Poltrona de concha: encosto e braços numa peça só, com gomos verticais costurados, sobre base giratória.
static func _poltrona_r(c: Dictionary) -> void:
	var cor := _hexcor(c, "estofado")
	var pe := _m(c, "pe")
	_torno(c, _t(c, 0, 0, 0), [Vector2(0.001, 0.0), Vector2(0.262, 0.0), Vector2(0.268, 0.006), Vector2(0.262, 0.014), Vector2(0.10, 0.024), Vector2(0.040, 0.040), Vector2(0.036, 0.20)], pe, Color.WHITE, 32)
	_torno(c, _t(c, 0, 0, 0), [Vector2(0.001, 0.185), Vector2(0.26, 0.19), Vector2(0.345, 0.225), Vector2(0.372, 0.275), Vector2(0.372, 0.335)], _pano(c), _pc(cor, VELUDO, 0.8), 32)
	_coxim(c, _t(c, 0, 0.380, 0.05), Vector3(0.60, 0.135, 0.60), cor, VELUDO, {"rosca": 0.20, "estufo": 0.26, "funda": 0.016})
	const NA := 49
	const NH := 7
	for face: float in [1.0, -1.0]:
		var p := PackedVector3Array()
		var cols := PackedColorArray()
		var uvs := PackedVector2Array()
		for k in NH + 1:
			var v := float(k) / NH
			for i in NA:
				p.append((c.xf as Transform3D) * _concha(float(i) / (NA - 1), v, face))
				var g := absf(sin(float(i) / (NA - 1) * PI * 12.0))
				cols.append(_pc(cor, VELUDO, (0.55 + 0.45 * pow(g, 0.5)) * lerpf(0.7, 1.0, smoothstep(0.0, 0.3, v))))
				uvs.append(Vector2(float(i) / NA, v))
		_grade(c.mb, p, NH + 1, NA, false, _pano(c), cols, uvs, -face)
	var borda: Array = []
	for i in NA:
		borda.append(_concha(float(i) / (NA - 1), 1.0, 0.0))
	_fio(c, borda, 0.034, cor, VELUDO, 1.0)
	for s in 2:
		_fio(c, [_concha(float(s), 0.0, 0.0), _concha(float(s), 0.5, 0.0), _concha(float(s), 1.0, 0.0)], 0.034, cor, VELUDO, 0.9)
		(c.mb as MeshBatch).sphere(_t(c, 0, 0, 0) * Transform3D(Basis.IDENTITY, _concha(float(s), 1.0, 0.0)), Vector3.ONE * 0.034, _pano(c), _pc(cor, VELUDO), 5, 10)
	_pillow(c, 0, 0.60, -0.17, 0.36, Color("#f0e2c8"), LA, 0.1, -0.35)


static func _pufe(c: Dictionary) -> void:
	var cor := _hexcor(c, "estofado")
	const H := 0.4
	const N := 48
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var perfil: Array = []
	for k in 15:   # perfil de superelipse: pufe redondo e estufado, com a tampa afundada no botão
		var t := k / 14.0 * 2.0 - 1.0
		perfil.append(Vector2(0.20 + 0.11 * pow(maxf(0.0, 1.0 - pow(absf(t), 2.6)), 0.5), H * (t * 0.5 + 0.5)))
	for q: Vector2 in [Vector2(0.155, H + 0.022), Vector2(0.09, H + 0.024), Vector2(0.035, H + 0.008), Vector2(0.002, H)]:
		perfil.append(q)
	for k in perfil.size():
		var q: Vector2 = perfil[k]
		for i in N:
			var a := TAU * i / N
			var g := pow(absf(sin(a * 4.0)), 0.45)             # oito gomos
			var r := q.x * (0.945 + 0.065 * g)
			p.append((c.xf as Transform3D) * Vector3(cos(a) * r, q.y, sin(a) * r))
			cols.append(_pc(cor, LA, (0.5 + 0.5 * g) * (0.55 + 0.45 * smoothstep(0.0, 0.25, q.y / H)) * (0.7 if k == perfil.size() - 2 else 1.0)))
			uvs.append(Vector2(a * 0.3, q.y))
	_grade(c.mb, p, perfil.size(), N, true, _pano(c), cols, uvs, -1.0)
	for k in 8:   # costuras
		var a := TAU * k / 8.0
		var pts := []
		for q: Vector2 in perfil.slice(0, perfil.size() - 1):
			pts.append(Vector3(cos(a) * q.x * 0.949, q.y, sin(a) * q.x * 0.949))
		_fio(c, pts, 0.0045, cor.darkened(0.2), LA, 0.8)
	(c.mb as MeshBatch).sphere(_t(c, 0, H + 0.010, 0), Vector3(0.024, 0.010, 0.024), _pano(c), _pc(cor.darkened(0.15), LA), 4, 12)


static func _mesa_centro_r(c: Dictionary) -> void:
	var pedra: Material = c.casa.stone("#d8c8ae")
	for d: Array in [[-0.2, 0.0, 0.52, 0.36], [0.44, 0.22, 0.34, 0.27], [0.42, -0.36, 0.26, 0.44]]:
		var r := float(d[2])
		var h := float(d[3])
		_torno(c, _t(c, d[0], h - 0.036, d[1]), [Vector2(0.001, 0.0), Vector2(r - 0.022, 0.0), Vector2(r - 0.003, 0.018), Vector2(r, 0.028), Vector2(r - 0.004, 0.034), Vector2(r - 0.009, 0.036), Vector2(0.001, 0.036)], pedra, Color.WHITE, 48)
		_torno(c, _t(c, d[0], 0, d[1]), [Vector2(0.001, 0.0), Vector2(r * 0.50, 0.0), Vector2(r * 0.51, 0.006), Vector2(r * 0.44, h * 0.45), Vector2(r * 0.52, h - 0.036)], _m(c, "pe"), Color.WHITE, 36)
	# fruteira, livros, caneca, controle
	var fr := _t(c, -0.3, 0.36, 0.05)
	_tigela(c, fr, 0.155, 0.075, Color("#c8643a"))
	for k in 5:
		var a := k * 1.257
		_fruta(c, fr * Transform3D(Basis(UP, a), Vector3(cos(a) * 0.080, 0.022, sin(a) * 0.080)), [1, 0, 2, 0, 1][k])
	_fruta(c, fr * Transform3D(Basis(UP, 0.6), Vector3(0.01, 0.070, 0.0)), 3)
	var capa := _s({"p": "tecido", "a": "#ffffff", "s": 0.3, "bump": 0.2})
	for q: Array in [[0.373, 0.22, 0.30, "#1f6a68", 0.3], [0.396, 0.19, 0.27, "#d08a34", 0.1]]:
		_box(c, 0.03, q[0], -0.2, Vector3(float(q[1]) - 0.008, 0.017, float(q[2]) - 0.008), _s("#efe6d2"), Color.WHITE, q[4])
		for y: float in [-0.0095, 0.0095]:
			_box(c, 0.03, float(q[0]) + y, -0.2, Vector3(q[1], 0.0025, q[2]), capa, _cl(q[3]), q[4])
	_caneca(c, _t(c, 0.5, 0.27, 0.25, 0.9), Color("#d9583f"))
	_rbox(c, 0.33, 0.278, 0.30, Vector3(0.045, 0.016, 0.17), 0.006, _s("metal_preto"), Color.WHITE, 0.5)
	for k in 8:
		_cyl(c, 0.33 + sin(0.5) * (k / 2 * 0.026 - 0.05) + (k % 2 - 0.5) * 0.018, 0.286, 0.30 + cos(0.5) * (k / 2 * 0.026 - 0.05), 0.0045, 0.0045, 0.0022, _s("#9a9a9a"), Color.WHITE, 8)


static func _mesa_canto(c: Dictionary) -> void:
	_torno(c, _t(c, 0, 0.497, 0), [Vector2(0.001, 0.0), Vector2(0.225, 0.0), Vector2(0.246, 0.012), Vector2(0.250, 0.022), Vector2(0.246, 0.030), Vector2(0.240, 0.033), Vector2(0.001, 0.033)], _m(c, "tampo"), Color.WHITE, 36)
	_torno(c, _t(c, 0, 0, 0), [Vector2(0.001, 0.0), Vector2(0.168, 0.0), Vector2(0.172, 0.005), Vector2(0.165, 0.011), Vector2(0.03, 0.018), Vector2(0.014, 0.034), Vector2(0.013, 0.46), Vector2(0.05, 0.497)], _m(c, "pe"), Color.WHITE, 28)
	_torno(c, _t(c, -0.06, 0.53, -0.05), [Vector2(0.001, 0.0), Vector2(0.036, 0.0), Vector2(0.050, 0.02), Vector2(0.054, 0.07), Vector2(0.046, 0.12), Vector2(0.034, 0.15), Vector2(0.037, 0.162), Vector2(0.033, 0.162), Vector2(0.030, 0.150), Vector2(0.001, 0.140)], _s("vaso_ceramica"), Color(1.4, 1.9, 1.8), 22)
	Plants.tuft(c.mb, _t(c, -0.06, 0.68, -0.05), c.rng, 11, 0.24, Color("#4d8a3c"))
	var rng: RandomNumberGenerator = c.rng
	if rng.randf() < 0.5:
		_caneca(c, _t(c, 0.12, 0.53, 0.08, rng.randf() * 6.0), Color(ROUPAS[rng.randi() % 5]).lerp(Color("#d8cfc0"), 0.4))
	else:
		_copo(c, _t(c, 0.12, 0.53, 0.08), 0.12, 0.033, "#d9812a", 0.4)


static func _rack(c: Dictionary) -> void:
	var corpo := _m(c, "corpo")
	for y: float in [0.452, 0.148]:
		_rbox(c, 0, y, 0, Vector3(4.4, 0.022, 0.42), 0.005, corpo)
	for k in 5:
		_rbox(c, -2.189 + k * 1.0945, 0.30, -0.01, Vector3(0.022, 0.284, 0.40), 0.003, corpo)
	_box(c, 0, 0.30, -0.02, Vector3(4.36, 0.28, 0.36), _s("metal_preto"))
	for k in 4:
		_frente(c, -1.642 + k * 1.0945, 0.30, 0.198, 1.07, 0.278, corpo)
		_box(c, -1.642 + k * 1.0945, 0.434, 0.208, Vector3(0.22, 0.006, 0.016), _s("latao_escovado"))
	_box(c, 0, 0.125, 0.02, Vector3(4.2, 0.012, 0.36), _m(c, "luz"))
	_box(c, 0, 0.06, -0.02, Vector3(4.0, 0.12, 0.3), _s("metal_preto"))
	for sx: float in [-1.8, 1.75]:
		_books(c, sx - 0.2, 0.463, -0.02, 0.36)
	_torno(c, _t(c, 1.2, 0.463, 0.02), [Vector2(0.001, 0.0), Vector2(0.05, 0.0), Vector2(0.10, 0.03), Vector2(0.12, 0.09), Vector2(0.105, 0.15), Vector2(0.06, 0.19), Vector2(0.035, 0.24), Vector2(0.042, 0.26), Vector2(0.036, 0.26), Vector2(0.028, 0.24)], _s("latao_escovado"), Color.WHITE, 30)
	_rbox(c, 0.1, 0.487, 0.0, Vector3(0.95, 0.05, 0.10), 0.02, _s("metal_preto"))      # barra de som
	for k in 24:
		_cyl(c, -0.34 + k * 0.038, 0.487, 0.0497, 0.004, 0.004, 0.001, _s("metal_grafite"), Color.WHITE, 5)


static func _tapete_r(c: Dictionary) -> void:
	var t: Array = c.f.tam if (c.f.tam as Array).size() >= 2 else [2.0, 1.4]
	var w := float(t[0])
	var d := float(t[1])
	var xf: Transform3D = c.xf
	var ca := _hexcor(c, "tapete")
	var cb := _hexcor(c, "faixa")
	var kilim := w * d < 8.0
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_pano.gdshader")
	var base: ShaderMaterial = _pano(c)
	for k: String in ["linho", "linho_n", "la", "la_n"]:
		m.set_shader_parameter(k, base.get_shader_parameter(k))
	m.set_shader_parameter("tapete", Vector2(w, d) * 0.5)
	m.set_shader_parameter("tap_a", ca.lerp(Color("#e6dac4"), 0.35))
	m.set_shader_parameter("tap_b", cb.lerp(Color("#5a4a40"), 0.12))
	m.set_shader_parameter("tap_c", cb.darkened(0.55) if kilim else Color("#3a2c26").lerp(cb, 0.25))
	m.set_shader_parameter("tap_tipo", 1 if kilim else 0)
	var mat: Material = c.casa.shared("tapete%.1f%.1f%s%s" % [w, d, ca.to_html(), cb.to_html()], m)
	var n := FastNoiseLite.new()
	n.seed = (c.rng as RandomNumberGenerator).randi()
	var nx := roundi(w / 0.35)
	var nz := roundi(d / 0.35)
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for j in nz + 3:
		var z := clampf((j - 1.0) / nz, 0.0, 1.0) * d - d * 0.5
		for i in nx + 3:
			var x := clampf((i - 1.0) / nx, 0.0, 1.0) * w - w * 0.5
			var fora := j == 0 or j == nz + 2 or i == 0 or i == nx + 2
			# a borda nunca assenta por inteiro
			var y := 0.0 if fora else 0.013 + 0.0025 * n.get_noise_2d(x * 60.0, z * 60.0)
			p.append(xf * Vector3(x + (0.004 * signf(x) if i in [0, nx + 2] else 0.0), y, z + (0.004 * signf(z) if j in [0, nz + 2] else 0.0)))
			cols.append(Color.WHITE)
			uvs.append(Vector2(x, z))
	_grade(c.mb, p, nz + 3, nx + 3, false, mat, cols, uvs, -1.0)
	# franja nas pontas curtas
	var cr := ca.lerp(Color("#e6dac4"), 0.4)
	var alongx := d >= w
	var comp := w if alongx else d
	var q := int(comp / 0.032)
	var rng: RandomNumberGenerator = c.rng
	for e: float in [-1, 1]:
		for k in q:
			var u := (k + 0.5) / q * comp - comp * 0.5
			var l := rng.randf_range(0.050, 0.072)
			var tor := rng.randf_range(-0.012, 0.012)
			var a := Vector3(u, 0.009, e * d * 0.5) if alongx else Vector3(e * w * 0.5, 0.009, u)
			var b := a + (Vector3(tor, -0.005, e * l) if alongx else Vector3(e * l, -0.005, tor))
			(c.mb as MeshBatch).tube(PackedVector3Array([xf * a, xf * b]), PackedFloat32Array([0.0038, 0.0062]), _pano(c), _pc(cr, LA, 0.9), 4)


## Prateleiras da sala de estar: compra do mês de um lado, livros, vasos e louça do outro.
static func _estante_r(c: Dictionary) -> void:
	var corpo := _m(c, "corpo")
	for x: float in [-0.785, 0, 0.785]:
		_rbox(c, x, 0.95, 0, Vector3(0.028, 1.9, 0.34), 0.003, corpo)
	_box(c, 0, 0.95, -0.165, Vector3(1.56, 1.86, 0.006), corpo, Color(0.7, 0.7, 0.7))
	for k in 6:
		_rbox(c, 0, 0.05 + k * 0.365, 0.002, Vector3(1.56, 0.026, 0.335), 0.003, corpo)
	_box(c, 0, 0.02, 0.10, Vector3(1.54, 0.04, 0.02), _s("metal_preto"))
	# de um lado a comida e a louça do VIP, do outro as do básico; a placa no alto diz de quem é
	_placa(c, _t(c, -0.395, 1.985, 0.02), "VIP", Color("#1f5a55"), Color("#e9c36a"), 0.62)
	_placa(c, _t(c, 0.395, 1.985, 0.02), "BÁSICO", Color("#d8cdb6"), Color("#a13c2a"), 0.62)
	var ouro := _s("latao_escovado")
	var agata := _s({"p": "liso", "a": "#ffffff", "r": 0.18, "bump": 0, "v": 0.2})
	for k in 5:
		var y := 0.064 + k * 0.365
		match k:
			0:
				for j in 4:      # adega deitada
					for i in (3 if j % 2 == 0 else 2):
						var gx := -0.62 + i * 0.22 + (0.11 if j % 2 else 0.0)
						_garrafa(c, _t(c, gx, y + 0.045 + j * 0.068, -0.13) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), Color(["#27401f", "#3a1420", "#5a4416"][(i + j) % 3]), 0.29, 0)
			1:
				_shelf_goods(c, y, -0.75, -0.42, 0)
				for j in 2:      # massa e grãos em pote de vidro com tampa de latão
					var px := -0.31 + j * 0.15
					_torno(c, _t(c, px, y, 0.02), [Vector2(0.001, 0.004), Vector2(0.050, 0.004), Vector2(0.050, 0.15), Vector2(0.001, 0.15)], _s({"p": "carpete", "a": "#ffffff", "s": 0.12, "bump": 0.8}), _cl(["#dcae5c", "#7a3a24"][j]), 18)
					_torno(c, _t(c, px, y, 0.02), [Vector2(0.001, 0.0), Vector2(0.056, 0.0), Vector2(0.058, 0.01), Vector2(0.058, 0.19), Vector2(0.050, 0.205)], _vidro(c), Color(0.92, 0.97, 0.98, 0.14), 20)
					_cyl(c, px, y + 0.203, 0.02, 0.053, 0.053, 0.022, ouro, Color.WHITE, 20)
			2:
				for i in 6:      # louça branca de borda dourada
					_prato(c, _t(c, -0.60, y + i * 0.010, 0.0), 0.128, Color("#fbf8f0"))
				_torno(c, _t(c, -0.60, y + 0.050, 0.0), [Vector2(0.1290, 0.0165), Vector2(0.1265, 0.0195), Vector2(0.1235, 0.0165)], ouro, Color.WHITE, 32)
				for j in 6:
					_taca(c, _t(c, -0.40 + (j % 3) * 0.095, y, -0.06 + (j / 3) * 0.11))
			3:
				_shelf_goods(c, y, -0.75, -0.05, 0)
			_:
				_torno(c, _t(c, -0.62, y, 0.0), [Vector2(0.001, 0.0), Vector2(0.10, 0.0), Vector2(0.105, 0.012), Vector2(0.105, 0.095), Vector2(0.098, 0.10), Vector2(0.001, 0.10)], _s({"p": "liso", "a": "#ffffff", "r": 0.5, "bump": 0, "v": 0.2}), _cl("#e6c04a"), 28)     # queijo inteiro
				for i in 4:
					_fruta(c, _t(c, -0.44 + (i % 2) * 0.075, y + 0.002, -0.04 + (i / 2) * 0.075, i * 1.0), [1, 0, 2, 0][i])
				_books(c, -0.27, y, 0, 0.20)
		match k:
			0:
				for j in 2:      # sacos de arroz e feijão de cinco quilos
					for i in 3:
						_rbox(c, 0.20 + j * 0.33, y + 0.045 + i * 0.080, 0.0, Vector3(0.29, 0.082, 0.24), 0.034, _s({"p": "tecido", "a": "#ffffff", "s": 0.3, "bump": 0.2, "r": 0.6}), _cl(["#efe6cf", "#b0523a"][j]) * (1.0 - 0.05 * i), 0.05 * (i - 1))
						_label_flat(c, 0.20 + j * 0.33, y + 0.045 + i * 0.080, 0.1212, 0.12, 0.066, 24 + j * 2)
			1:
				for j in 5:      # lata repetida, tudo igual
					for i in 2:
						_cyl(c, 0.10 + j * 0.135, y + i * 0.112, 0.02, 0.046, 0.046, 0.11, _s("aluminio"), Color.WHITE, 18)
						_label_round(c, 0.10 + j * 0.135, y + 0.006 + i * 0.112, 0.02, 0.0466, 0.098, 2)
			2:
				for i in 9:      # prato de ágata azul lascado na borda
					_prato(c, _t(c, 0.20, y + i * 0.009, 0.0, i * 0.7), 0.118, Color("#dfe6e6"))
				_torno(c, _t(c, 0.20, y + 0.072, 0.0), [Vector2(0.119, 0.0160), Vector2(0.1165, 0.0190), Vector2(0.1130, 0.0162)], agata, _cl("#24406e"), 30)
				for j in 6:
					_caneca(c, _t(c, 0.42 + (j % 3) * 0.115, y, -0.06 + (j / 3) * 0.12, j * 1.3), Color("#dfe6e6") if j % 2 else Color("#3a5f8f"), "")
			3:
				for j in 3:      # caixa de ovos e café em saco
					_rbox(c, 0.20, y + 0.032 + j * 0.052, 0.0, Vector3(0.28, 0.048, 0.24), 0.010, _s({"p": "reboco", "a": "#a9a091", "bump": 1.0, "r": 0.95}))
				for j in 8:
					(c.mb as MeshBatch).sphere(_t(c, 0.10 + (j % 4) * 0.066, y + 0.175, -0.045 + (j / 4) * 0.08), Vector3(0.022, 0.029, 0.022), _s({"p": "liso", "a": "#ffffff", "r": 0.55, "bump": 0, "v": 0.2}), _cl("#d9a27a"), 7, 12)
				for j in 2:
					_rbox(c, 0.46 + j * 0.17, y + 0.095, 0.0, Vector3(0.15, 0.19, 0.10), 0.026, _s("#ffffff"), _cl(SACOS[2]))
					_label_flat(c, 0.46 + j * 0.17, y + 0.094, 0.0508, 0.104, 0.144, 26)
			_:
				_panela(c, _t(c, 0.24, y, 0.0), 0.125, 0.15, false)
				for j in 3:
					_tigela(c, _t(c, 0.55, y + j * 0.018, 0.0), 0.09, 0.058, Color("#8a5a3c"))


## Placa de identificação esmaltada com a letra pintada.
static func _placa(c: Dictionary, xf: Transform3D, texto: String, fundo: Color, letra: Color, larg := 0.6, tam := 0.095) -> void:
	var mb: MeshBatch = c.mb
	mb.rbox(xf, Vector3(larg, tam * 1.75, 0.018), 0.006, _s("latao_escovado"), Color.WHITE, 1)
	mb.rbox(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.003)), Vector3(larg - 0.022, tam * 1.75 - 0.022, 0.018), 0.004, _s(LOUCA), fundo.srgb_to_linear(), 1)
	c.casa.letters(xf * Transform3D(Basis.IDENTITY, Vector3(0, -tam * 0.02, 0.0128)), texto, tam, letra)


## Quadro com moldura em perfil, passe-partout e tela pintada: arte geométrica original, sorteada pela posição.
static func _quadro(c: Dictionary) -> void:
	var w := maxf(0.6, float(c.p.get("larg", 1.2)))
	var h := float(c.p.get("alt", 0.9))
	var rng: RandomNumberGenerator = c.rng
	var k := _w(c)
	var mb: MeshBatch = k.mb
	var mold := _wm(c, "moldura")
	const F := 0.030
	for s: float in [-1, 1]:
		mb.rbox(_t(c, s * (w * 0.5 + F * 0.5), 1.62, 0.022), Vector3(F, h + F * 2.0, 0.044), 0.005, mold, Color.WHITE, 1)
		mb.rbox(_t(c, 0, 1.62 + s * (h * 0.5 + F * 0.5), 0.022), Vector3(w, F, 0.044), 0.005, mold, Color.WHITE, 1)
	var pal: Array = [["#eaddc4", "#c9553c", "#2a6a68", "#dd9a3c"], ["#27555b", "#dd9a3c", "#eaddc4", "#c9553c"], ["#e2ae4e", "#542447", "#c9553c", "#eaddc4"]][rng.randi() % 3]
	var branco := Mats.surface({"p": "liso", "a": "#ffffff", "r": 0.85, "bump": 0, "v": 0.4}, 1)
	var tela := Mats.surface({"p": "tecido", "a": "#ffffff", "s": 0.6, "bump": 0.4, "v": 0.5}, 1)
	_box(k, 0, 1.62, 0.012, Vector3(w, h, 0.006), branco, _cl("#f2ece0"))
	const PP := 0.085
	var tw := w - PP * 2.0
	var th := h - PP * 2.0
	_box(k, 0, 1.62, 0.016, Vector3(tw, th, 0.006), tela, _cl(pal[0]))
	var b := Basis(Vector3.RIGHT, PI * 0.5)
	for i in 6:
		var r := rng.randf_range(0.09, 0.26) * minf(1.0, h) * 0.85
		var x := rng.randf_range(-tw * 0.5 + r, tw * 0.5 - r)
		var y := 1.62 + rng.randf_range(-th * 0.5 + r, th * 0.5 - r)
		if i % 2 == 0:
			mb.cyl(c.xf * Transform3D(b, Vector3(x, y, 0.018 + i * 0.0012)), r, r, 0.0018, tela, _cl(pal[1 + i % 3]), 36)
		else:
			mb.box(c.xf * Transform3D(Basis(Vector3.BACK, rng.randf() * 0.8), Vector3(x, y, 0.019 + i * 0.0012)), Vector3(r * 0.5, r * 1.4, 0.0018), tela, _cl(pal[1 + i % 3]))
	# foco de galeria preso em cima
	mb.tube(PackedVector3Array([_t(c, 0, 1.62 + h * 0.5 + 0.02, 0.03).origin, _t(c, 0, 1.62 + h * 0.5 + 0.10, 0.10).origin, _t(c, 0, 1.62 + h * 0.5 + 0.09, 0.155).origin]), PackedFloat32Array([0.005, 0.005, 0.005]), Mats.surface("latao_escovado", 1), Color.WHITE, 7)
	mb.cyl(_t(c, -0.13, 1.62 + h * 0.5 + 0.085, 0.16) * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO), 0.014, 0.014, 0.26, Mats.surface("latao_escovado", 1), Color.WHITE, 12)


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
	var preto := _s("metal_preto")
	_rbox(c, 0, 0.97, -0.03, Vector3(0.94, 1.82, 0.62), 0.012, _s("metal_grafite"))
	_box(c, 0, 0.035, 0.0, Vector3(0.90, 0.07, 0.56), preto)
	for k in 12:     # grade da ventilação
		_box(c, -0.40 + k * 0.073, 0.035, 0.283, Vector3(0.05, 0.035, 0.004), _s("metal_grafite"))
	_box(c, 0, 0.97, 0.288, Vector3(0.925, 1.79, 0.014), preto)          # borracha da porta
	for sx: float in [-1, 1]:
		_rbox(c, sx * 0.236, 1.225, 0.328, Vector3(0.464, 1.29, 0.062), 0.016, a, Color.WHITE)
		(c.mb as MeshBatch).rbox(_t(c, sx * 0.040, 1.20, 0.402), Vector3(0.022, 0.86, 0.018), 0.008, _s("aluminio"), Color.WHITE, 2)
		for y: float in [0.80, 1.60]:
			_cyl(c, sx * 0.040, y - 0.008, 0.375, 0.007, 0.007, 0.016, _s("aluminio"), Color.WHITE, 8)
			_box(c, sx * 0.040, y, 0.377, Vector3(0.014, 0.022, 0.040), _s("aluminio"))
	for k in 2:
		_rbox(c, 0, 0.205 + k * 0.248, 0.328, Vector3(0.936, 0.242, 0.062), 0.016, a)
		(c.mb as MeshBatch).rbox(_t(c, 0, 0.285 + k * 0.248, 0.402), Vector3(0.70, 0.022, 0.018), 0.008, _s("aluminio"), Color.WHITE, 2)
		for sx: float in [-0.30, 0.30]:
			_box(c, sx, 0.285 + k * 0.248, 0.377, Vector3(0.022, 0.014, 0.040), _s("aluminio"))
	# água e gelo na porta: nicho fundo, bica e bandeja
	_rbox(c, 0.24, 1.38, 0.3585, Vector3(0.20, 0.31, 0.006), 0.002, preto)
	_box(c, 0.24, 1.335, 0.3625, Vector3(0.165, 0.20, 0.002), _s("tela_desligada"))
	_cyl(c, 0.24, 1.40, 0.368, 0.010, 0.013, 0.03, _s("aluminio"), Color.WHITE, 10)
	_rbox(c, 0.24, 1.243, 0.374, Vector3(0.16, 0.010, 0.030), 0.003, _s("aluminio"))
	_box(c, 0.24, 1.495, 0.3625, Vector3(0.12, 0.026, 0.002), _glow("#8fe0ff", 1.2))
	_placa(c, _t(c, -0.24, 1.80, 0.360), "VIP", Color("#1f5a55"), Color("#e9c36a"), 0.26, 0.055)
	_placa(c, _t(c, 0.24, 1.80, 0.360), "BÁSICO", Color("#d8cdb6"), Color("#a13c2a"), 0.30, 0.055)
	# ímãs, lista de compras e foto
	var rng: RandomNumberGenerator = c.rng
	_box(c, -0.24, 1.50, 0.3598, Vector3(0.15, 0.21, 0.001), _s("#ffffff"), _cl("#f4eedd"), 0.0)
	for k in 9:
		_box(c, -0.245 + rng.randf_range(-0.012, 0.0), 1.575 - k * 0.018, 0.3605, Vector3(rng.randf_range(0.06, 0.12), 0.0032, 0.0004), _s("#33343c"))
	for k in 6:
		var x := [-0.24, -0.36, -0.12, -0.38, -0.30, -0.15][k] as float
		var y := [1.615, 1.40, 1.36, 1.68, 1.25, 1.72][k] as float
		(c.mb as MeshBatch).cyl(_t(c, x, y, 0.3592) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.016, 0.013, 0.007, _s(LOUCA), _cl(ROUPAS[k]), 14)


static func _torre(c: Dictionary) -> void:
	var corpo := _m(c, "corpo")
	var inox := _s("aluminio")
	_rbox(c, 0, 1.14, -0.012, Vector3(0.66, 2.12, 0.60), 0.004, corpo)
	_box(c, 0, 0.04, -0.03, Vector3(0.62, 0.08, 0.52), _s("metal_preto"))
	_box(c, 0, 1.14, 0.2895, Vector3(0.64, 2.10, 0.004), _s("metal_preto"))
	_frente(c, 0, 0.385, 0.303, 0.655, 0.59, corpo)
	_puxador(c, 0, 0.60, 0.312, 0.30, _s("latao_escovado"))
	_frente(c, 0, 2.02, 0.303, 0.655, 0.36, corpo)
	_puxador(c, 0, 1.89, 0.312, 0.30, _s("latao_escovado"))
	for y: float in [0.95, 1.52]:       # forno e micro-ondas de embutir
		var alto := y > 1.2
		_rbox(c, 0, y, 0.312, Vector3(0.60, 0.54, 0.034), 0.005, _s("inox"))
		_box(c, 0, y + 0.215, 0.3305, Vector3(0.575, 0.085, 0.002), _m(c, "vidro"))
		_box(c, 0, y + 0.215, 0.3322, Vector3(0.10, 0.026, 0.001), _glow("#ffb46a", 1.1))
		for s: float in [-0.21, 0.21]:
			(c.mb as MeshBatch).cyl(_t(c, s, y + 0.215, 0.331) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.021, 0.018, 0.022, inox, Color.WHITE, 20)
			_box(c, s, y + 0.226, 0.3535, Vector3(0.003, 0.012, 0.001), _s("#f4f4f4"))
		# porta: vidro escuro com janela funda, prateleira e resistência ao fundo
		_rbox(c, 0, y - 0.045, 0.334, Vector3(0.575, 0.41, 0.012), 0.004, _m(c, "vidro"))
		_box(c, 0, y - 0.075, 0.3408, Vector3(0.42, 0.24, 0.001), _s({"p": "liso", "a": "#241a15" if not alto else "#15181b", "r": 0.07, "bump": 0, "v": 0}))
		for k in 3:
			_box(c, 0, y - 0.15 + k * 0.06, 0.3416, Vector3(0.40, 0.0022, 0.0006), _s({"p": "liso", "a": "#6b6259", "r": 0.3, "m": 0.6, "bump": 0, "v": 0}))
		(c.mb as MeshBatch).tube(PackedVector3Array([_t(c, -0.25, y + 0.125, 0.386).origin, _t(c, 0.25, y + 0.125, 0.386).origin]), PackedFloat32Array([0.011, 0.011]), inox, Color.WHITE, 12)
		for s: float in [-0.21, 0.21]:
			_box(c, s, y + 0.125, 0.362, Vector3(0.018, 0.014, 0.046), inox)


## Bancada de cozinha: corpo, rodapé recuado, frentes com folga e puxador de barra, tampo contínuo de pedra.
## `gav` diz em quais módulos a frente vira três gavetas.
static func _counter(c: Dictionary, w: float, gav: Array = [1, 4]) -> void:
	var corpo := _m(c, "corpo")
	var pedra: Material = c.casa.stone("#dcd3c4")
	_box(c, 0, 0.05, -0.04, Vector3(w - 0.06, 0.1, 0.50), _s("metal_preto"))
	_box(c, 0, 0.48, -0.012, Vector3(w, 0.78, 0.57), corpo)
	_box(c, 0, 0.485, 0.2745, Vector3(w - 0.03, 0.75, 0.004), _s("metal_preto"))
	_rbox(c, 0, 0.8925, 0.01, Vector3(w + 0.02, 0.040, 0.645), 0.006, pedra, Color.WHITE)
	var n := roundi(w / 0.55)
	var m := w / n
	for k in n:
		var x := -w * 0.5 + m * (k + 0.5)
		if k in gav:
			for q: Array in [[0.775, 0.165], [0.565, 0.24], [0.270, 0.335]]:
				_frente(c, x, q[0], 0.292, m, q[1], corpo, false, Color(1.05, 1.05, 1.05))
				_puxador(c, x, float(q[0]) + float(q[1]) * 0.5 - 0.045, 0.301, 0.24, _s("latao_escovado"))
		else:
			_frente(c, x, 0.485, 0.292, m, 0.765, corpo, false, Color(1.05, 1.05, 1.05))
			_puxador(c, x + (m * 0.5 - 0.055) * (1.0 if k % 2 == 0 else -1.0), 0.70, 0.301, 0.22, _s("latao_escovado"), true)


static func _bancada_fogao(c: Dictionary) -> void:
	_counter(c, 3.8, [1, 4])
	var k := _w(c)
	var kmb: MeshBatch = k.mb
	var rng: RandomNumberGenerator = c.rng
	_box(k, 0, 1.22, -0.312, Vector3(3.8, 0.62, 0.012), c.casa.clean({"p": "ceramica", "a": "#e0a552", "b": "#f3e8d4", "s": 0.1, "r": 0.16}, 1))
	var aereo := _wm(c, "aereo")
	var lat := Mats.surface("latao_escovado", 1)
	for q: Array in [[-1.35, 1.05, 2], [1.0, 0.54, 1], [1.55, 0.54, 1]]:
		var x := float(q[0])
		var w := float(q[1])
		_rbox(k, x, 1.95, -0.155, Vector3(w, 0.72, 0.31), 0.003, aereo, Color(0.86, 0.86, 0.86))
		for i in int(q[2]):
			var fw := w / int(q[2])
			_frente(c, x + (i - (int(q[2]) - 1) * 0.5) * fw, 1.95, 0.0105, fw, 0.72, aereo, false, Color.WHITE, kmb)
			_puxador(c, x + (i - (int(q[2]) - 1) * 0.5) * fw + (fw * 0.5 - 0.045) * (1.0 if i == 0 else -1.0), 1.71, 0.020, 0.15, lat, true, 0.005, kmb)
		_box(k, x, 1.586, -0.12, Vector3(w - 0.05, 0.006, 0.030), _glow("#ffd9a0", 2.2, 1))
	# coifa: gola em tronco de pirâmide, filtro e botões
	var inox := Mats.surface("inox", 1)
	_rbox(k, 0, 1.665, -0.09, Vector3(0.90, 0.055, 0.46), 0.006, inox)
	kmb.extrude(_t(c, 0, 0, -0.19), PackedVector2Array([Vector2(-0.44, 1.692), Vector2(0.44, 1.692), Vector2(0.15, 1.86), Vector2(-0.15, 1.86)]), 0.24, inox, Color.WHITE, 0.004)
	_rbox(k, 0, 2.42, -0.18, Vector3(0.29, 1.14, 0.25), 0.006, inox)
	for s: float in [-0.21, 0.21]:
		_box(k, s, 1.6365, -0.09, Vector3(0.38, 0.003, 0.38), Mats.surface("metal_grafite", 1))
		for i in 9:
			_box(k, s - 0.17 + i * 0.0425, 1.634, -0.09, Vector3(0.010, 0.004, 0.36), Mats.surface("aluminio", 1))
	for i in 4:
		kmb.cyl(_t(c, -0.045 + i * 0.03, 1.665, 0.140) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.007, 0.007, 0.004, lat, Color.WHITE, 10)
	# cooktop a gás: mesa de vidro, queimadores, grelha de ferro e botões
	var preto := _s("metal_preto")
	_rbox(c, 0, 0.9165, 0, Vector3(0.90, 0.010, 0.52), 0.004, _s("vidro_escuro"))
	for x: float in [-0.29, 0.0, 0.29]:
		for z: float in ([-0.12, 0.13] if x != 0.0 else [0.0]):
			var r := 0.05 if x == 0.0 else 0.036
			_torno(c, _t(c, x, 0.9215, z), [Vector2(r * 1.5, 0.0), Vector2(r * 1.35, 0.004), Vector2(r, 0.005), Vector2(r, 0.012), Vector2(r, 0.012), Vector2(r * 0.86, 0.013), Vector2(r * 0.80, 0.018), Vector2(0.001, 0.019)], _s("aluminio"), Color(0.5, 0.5, 0.5), 20)
		# grelha: quadro e quatro dedos por boca
		for sz: float in [-0.225, 0.225]:
			_box(c, x, 0.945, sz, Vector3(0.272, 0.008, 0.009), preto)
		for sx: float in [-0.132, 0.132]:
			_box(c, x + sx, 0.945, 0.0, Vector3(0.009, 0.008, 0.45), preto)
			for sz: float in [-0.22, 0.22]:
				_box(c, x + sx, 0.932, sz, Vector3(0.010, 0.022, 0.010), preto)
		for z: float in ([-0.12, 0.13] if x != 0.0 else [0.0]):
			for q in 4:
				var a := PI * 0.5 * q
				_box(c, x + cos(a) * 0.082, 0.947, z + sin(a) * 0.082, Vector3(0.092, 0.009, 0.008), preto, Color.WHITE, -a)
	for i in 5:
		_torno(c, _t(c, -0.16 + i * 0.08, 0.9215, 0.232), [Vector2(0.018, 0.0), Vector2(0.018, 0.004), Vector2(0.014, 0.005), Vector2(0.012, 0.020), Vector2(0.001, 0.021)], _s("aluminio"), Color.WHITE, 16)
	_panela(c, _t(c, -0.29, 0.951, -0.12), 0.115, 0.13, true)
	# frigideira de ferro com cabo
	_torno(c, _t(c, 0.29, 0.951, 0.10), [Vector2(0.001, 0.0), Vector2(0.105, 0.0), Vector2(0.115, 0.006), Vector2(0.138, 0.040), Vector2(0.140, 0.043), Vector2(0.135, 0.042), Vector2(0.112, 0.009), Vector2(0.001, 0.008)], preto, Color.WHITE, 30)
	_tube(c, [Vector3(0.355, 0.985, 0.20), Vector3(0.40, 0.998, 0.27), Vector3(0.46, 1.000, 0.36)], 0.010, _s("madeira_ripada"), Color.WHITE, 8)
	# torradeira: casco boleado, duas fendas, alavanca e pão
	_torradeira(c, _t(c, -1.55, 0.912, -0.08))
	# utensílios no pote
	_torno(c, _t(c, -1.12, 0.912, -0.16), [Vector2(0.001, 0.0), Vector2(0.052, 0.0), Vector2(0.060, 0.02), Vector2(0.062, 0.14), Vector2(0.066, 0.155), Vector2(0.060, 0.155), Vector2(0.056, 0.14), Vector2(0.050, 0.02)], _s("vaso_ceramica"), Color(2.6, 2.3, 1.9), 24)
	for i in 5:
		var a := i * 1.3
		var ponta := Vector3(-1.12 + cos(a) * 0.055, 1.21 + 0.02 * (i % 3), -0.16 + sin(a) * 0.045)
		var mad := _s("mesa_carvalho") if i % 2 == 0 else _s("inox")
		_tube(c, [Vector3(-1.12 + cos(a) * 0.02, 0.94, -0.16 + sin(a) * 0.02), ponta], 0.0055, mad, Color.WHITE, 7)
		if i < 3:
			(c.mb as MeshBatch).sphere(_t(c, ponta.x, ponta.y + 0.022, ponta.z, a), Vector3(0.026, 0.036, 0.008), mad, Color.WHITE, 6, 12)
		else:
			(c.mb as MeshBatch).rbox(_t(c, ponta.x, ponta.y + 0.03, ponta.z, a), Vector3(0.055, 0.075, 0.004), 0.0018, mad, Color.WHITE, 1)
	for i in 4:
		_bottle(c, 0.75 + i * 0.1, 0.912, -0.2, _cl(GARRAFAS[[0, 7, 3, 1][i]]), rng.randf_range(0.24, 0.32), 16 + [0, 7, 3, 1][i])
	# tábua com faca e alho
	_rbox(c, 1.45, 0.925, 0.02, Vector3(0.42, 0.026, 0.28), 0.008, _s("mesa_carvalho"))
	_faca(c, _t(c, 1.55, 0.939, 0.03, 0.25))
	for i in 3:
		_fruta(c, _t(c, 1.32 + i * 0.066, 0.938, 0.0 + (i % 2) * 0.05), 4)
	# faqueiro
	_rbox(c, 1.12, 1.02, -0.20, Vector3(0.12, 0.21, 0.16), 0.012, _s("nogueira_movel"), Color.WHITE, 0.0, -0.18)
	for i in 5:
		_rbox(c, 1.08 + (i % 3) * 0.038, 1.155 - (i / 3) * 0.012, -0.222 + (i / 3) * 0.055, Vector3(0.018, 0.085, 0.024), 0.006, preto, Color.WHITE, 0.0, -0.18)
	c.casa.lamp(_t(c, 0, 1.45, 0.1).origin, Color("#ffd9a0"), 0.6, 2.6, "abajur")


static func _faucet(c: Dictionary, x: float, y: float, z: float, h := 0.3) -> void:
	var m := _m(c, "metal", "inox")
	_torno(c, _t(c, x, y, z), [Vector2(0.027, 0.0), Vector2(0.027, 0.005), Vector2(0.018, 0.008), Vector2(0.017, 0.050), Vector2(0.012, 0.056)], m, Color.WHITE, 18)
	var pts := [Vector3(x, y + 0.04, z)]
	for k in 11:
		var a := PI * k / 10.0
		pts.append(Vector3(x, y + h + sin(a) * 0.07, z + 0.07 - cos(a) * 0.07))
	pts.append(Vector3(x, y + h - 0.05, z + 0.14))
	_tube(c, pts, 0.0105, m, Color.WHITE, 12)
	_cyl(c, x, y + h - 0.075, z + 0.14, 0.013, 0.0125, 0.03, m, Color.WHITE, 14)
	_tube(c, [Vector3(x + 0.015, y + 0.034, z), Vector3(x + 0.045, y + 0.038, z), Vector3(x + 0.085, y + 0.062, z + 0.01)], 0.0055, m, Color.WHITE, 8)


static func _bancada_pia_r(c: Dictionary) -> void:
	_counter(c, 4.8, [0, 6])
	var inox := _m(c, "metal")
	for x: float in [-0.55, 0.55]:
		# cuba embutida: aro, paredes que descem escuras, ralo
		for sx: float in [-1, 1]:
			_rbox(c, x + sx * 0.335, 0.9155, 0.02, Vector3(0.030, 0.008, 0.44), 0.003, inox)
			_rbox(c, x, 0.9155, 0.02 + sx * 0.205, Vector3(0.64, 0.008, 0.030), 0.003, inox)
		_box(c, x, 0.9135, 0.02, Vector3(0.65, 0.002, 0.385), _s({"p": "liso", "a": "#6d7275", "r": 0.28, "m": 0.7}))
		_box(c, x, 0.9148, 0.02, Vector3(0.54, 0.001, 0.28), _s({"p": "liso", "a": "#55595c", "r": 0.24, "m": 0.75}))
		_cyl(c, x, 0.9150, 0.02, 0.040, 0.040, 0.0015, inox, Color.WHITE, 20)
		_cyl(c, x, 0.9160, 0.02, 0.026, 0.026, 0.001, _s("metal_preto"), Color.WHITE, 16)
		_faucet(c, x, 0.912, -0.21)
	# escorredor de arame com pratos em pé, copos e talheres
	var ar := _s("aluminio")
	_rbox(c, 1.42, 0.918, 0, Vector3(0.52, 0.010, 0.34), 0.004, ar)
	for sz: float in [-0.155, 0.155]:
		for y: float in [0.945, 1.005]:
			_tube(c, [Vector3(1.17, y, sz), Vector3(1.67, y, sz)], 0.003, ar, Color.WHITE, 5)
	for k in 14:
		var x := 1.17 + k * 0.0385
		_tube(c, [Vector3(x, 1.005, -0.155), Vector3(x, 0.932, -0.145), Vector3(x, 0.932, 0.145), Vector3(x, 1.005, 0.155)], 0.0022, ar, Color.WHITE, 4)
	for k in 7:
		_prato(c, _t(c, 1.215 + k * 0.0385, 1.055, 0, 0.0, 0.0, PI * 0.5 - 0.10), 0.122, [Color("#f6f3ec"), Color("#e9efe9")][k % 2])
	for k in 3:
		_copo(c, _t(c, 1.545 + (k % 2) * 0.075, 1.05, -0.08 + k * 0.075, 0.0, PI), 0.115, 0.032)
	# detergente, esponja e pano na beirada
	_bottle(c, 1.03, 0.912, -0.2, _cl("#8fd13f"), 0.22, 21)
	_rbox(c, -0.02, 0.927, -0.16, Vector3(0.11, 0.028, 0.07), 0.006, _s({"p": "reboco", "a": "#e8c23a", "bump": 1.0}), Color.WHITE, 0.2)
	_rbox(c, -0.02, 0.944, -0.16, Vector3(0.11, 0.008, 0.07), 0.003, _s({"p": "carpete", "a": "#3f7a3a", "s": 0.2}), Color.WHITE, 0.2)
	_pano_pendurado(c, _t(c, 0.0, 0.89, 0.338), 0.30, 0.34, Color("#e8dcc4"), LISTRA)
	for k in 3:
		var x := -2.05 + k * 0.28
		_torno(c, _t(c, x, 0.912, -0.14), [Vector2(0.001, 0.0), Vector2(0.054, 0.0), Vector2(0.072, 0.10), Vector2(0.078, 0.10), Vector2(0.080, 0.125), Vector2(0.073, 0.125), Vector2(0.068, 0.108), Vector2(0.001, 0.106)], _s("vaso_ceramica"), Color(2.6, 1.3, 0.8), 22)
		_cyl(c, x, 1.012, -0.14, 0.066, 0.066, 0.004, _s("terra_vaso_escura"), Color.WHITE, 16)
		Plants.tuft(c.mb, _t(c, x, 1.03, -0.14), c.rng, 18, 0.2, [Color("#3f8a35"), Color("#6b9a45"), Color("#4d7d4a")][k])
	_panela(c, _t(c, 2.05, 0.912, -0.06), 0.13, 0.10, false)


static func _ilha(c: Dictionary) -> void:
	var corpo := _m(c, "corpo")
	var pedra: Material = c.casa.stone("#dcd3c4")
	_box(c, 0, 0.47, -0.08, Vector3(2.84, 0.80, 0.70), corpo)
	_box(c, 0, 0.05, -0.08, Vector3(2.8, 0.1, 0.62), _s("metal_preto"))
	for k in 57:      # ripado em meia-cana na frente das banquetas
		_rbox(c, -1.4 + k * 0.05, 0.47, 0.280, Vector3(0.034, 0.79, 0.030), 0.012, corpo, Color.WHITE * (0.88 + 0.06 * (k % 3)))
	# lado do cozinheiro: gavetões e porta
	_box(c, 0, 0.485, -0.4345, Vector3(2.8, 0.76, 0.004), _s("metal_preto"))
	var d := c.duplicate()
	d.xf = (c.xf as Transform3D) * Transform3D(Basis(UP, PI), Vector3.ZERO)
	for k in 4:
		var x := -1.05 + k * 0.70
		for q: Array in ([[0.72, 0.29], [0.34, 0.45]] if k in [0, 3] else [[0.485, 0.76]]):
			_frente(d, x, q[0], 0.448, 0.70, q[1], corpo)
			_puxador(d, x, float(q[0]) + float(q[1]) * 0.5 - 0.05, 0.457, 0.32, _s("latao_escovado"))
	# tampo e cascata: a mesma pedra em meia-esquadria, sem emenda aparente
	_rbox(c, 0, 0.90, 0, Vector3(3.0, 0.06, 1.0), 0.007, pedra, Color.WHITE)
	for sx: float in [-1, 1]:
		_rbox(c, sx * 1.47, 0.436, 0, Vector3(0.06, 0.872, 1.0), 0.007, pedra, Color.WHITE)
	for v: Dictionary in _vagas(c, "sentar"):
		_stool(c, v.p[0], v.p[1], PI, 0.68)
	# preparo: tábua, faca, tomates; fruteira; garrafa e taças; livro de receita aberto
	_rbox(c, -0.75, 0.944, -0.2, Vector3(0.5, 0.028, 0.32), 0.009, _s("mesa_carvalho"))
	_faca(c, _t(c, -0.60, 0.959, -0.18, 0.3))
	# ponta VIP: tábua de queijo e uva, vinho aberto e taça; ponta básica: marmita, café coado e caneca de ágata
	_torno(c, _t(c, 1.18, 0.93, -0.22), [Vector2(0.001, 0.0), Vector2(0.165, 0.0), Vector2(0.168, 0.006), Vector2(0.165, 0.018), Vector2(0.001, 0.018)], _s("nogueira_movel"), Color.WHITE, 32)
	for k in 5:
		(c.mb as MeshBatch).rbox(_t(c, 1.10 + k * 0.022, 0.963, -0.27 + 0.012 * k, 0.35), Vector3(0.012, 0.030, 0.060), 0.003, _s(LOUCA), _cl("#ecc75a"), 1)
	for k in 16:
		(c.mb as MeshBatch).sphere(_t(c, 1.235 + 0.030 * sin(k * 2.4) * (1.0 - k / 24.0), 0.958 + 0.0032 * k, -0.18 + 0.045 * cos(k * 2.4) * (1.0 - k / 24.0)), Vector3.ONE * 0.0115, _s({"p": "liso", "a": "#ffffff", "r": 0.25, "bump": 0, "v": 0}), _cl("#4a1f3e") * (0.8 + 0.1 * (k % 4)), 6, 10)
	_garrafa(c, _t(c, 1.36, 0.93, 0.05), Color("#2a1420"), 0.30, 0, 18)
	_taca(c, _t(c, 1.20, 0.93, 0.10), "#5a1224")
	_caneca(c, _t(c, -1.18, 0.93, 0.06, 0.6), Color("#dfe6e6"))
	_torno(c, _t(c, -1.32, 0.93, -0.10), [Vector2(0.001, 0.0), Vector2(0.062, 0.0), Vector2(0.066, 0.01), Vector2(0.050, 0.17), Vector2(0.056, 0.20), Vector2(0.050, 0.20), Vector2(0.044, 0.17)], _s(LOUCA), _cl("#3a5f8f"), 24)
	_prato(c, _t(c, -1.18, 0.93, -0.30), 0.115, Color("#dfe6e6"))
	for k in 2:
		(c.mb as MeshBatch).sphere(_t(c, -1.21 + k * 0.065, 0.965, -0.30, k * 0.6), Vector3(0.048, 0.026, 0.030), _s({"p": "couro", "a": "#c08240", "r": 0.72}), Color.WHITE, 7, 12)
	for k in 4:
		_fruta(c, _t(c, -0.90 + k * 0.072, 0.958, -0.22 + (k % 2) * 0.07, k * 1.0), 4)
	for k in 6:
		_cyl(c, -0.70 + k * 0.012, 0.9585 + k * 0.0012, -0.27, 0.031, 0.031, 0.0045, _s(LOUCA), _cl("#c8362a"), 16)
	var fr := _t(c, 0.55, 0.93, -0.05)
	_tigela(c, fr, 0.19, 0.095, Color("#2f8a82"))
	for k in 7:
		var a := k * 1.047
		_fruta(c, fr * Transform3D(Basis(UP, a), Vector3(cos(a) * (0.105 if k < 6 else 0.0), 0.030 if k < 6 else 0.055, sin(a) * (0.105 if k < 6 else 0.0))), [1, 0, 1, 2, 0, 2, 0][k])
	_fruta(c, fr * Transform3D(Basis(UP, 0.7), Vector3(0, 0.082, 0.02)), 3)
	_copo(c, _t(c, 1.05, 0.93, 0.18), 0.125, 0.034, "#d98a2a", 0.35)


static func _mesa_jantar(c: Dictionary) -> void:
	var tampo := _m(c, "tampo")
	for k in 5:      # tampo de pranchas com quebra-canto
		_rbox(c, 0, 0.752, -0.48 + k * 0.24, Vector3(5.3, 0.042, 0.2385), 0.005, tampo, Color.WHITE * (0.92 + 0.04 * ((k * 3) % 4)))
	for s: float in [-1, 1]:
		_rbox(c, 0, 0.700, s * 0.44, Vector3(4.7, 0.06, 0.025), 0.004, tampo, Color(0.8, 0.8, 0.8))
	for x: float in [-1.75, 0, 1.75]:
		for sx: float in [-1, 1]:
			_tube(c, [Vector3(x - 0.12, 0, sx * 0.42), Vector3(x, 0.72, sx * 0.12)], 0.024, _m(c, "pe"), Color.WHITE, 12)
			_tube(c, [Vector3(x + 0.12, 0, sx * 0.42), Vector3(x, 0.72, sx * 0.12)], 0.024, _m(c, "pe"), Color.WHITE, 12)
		_box(c, x, 0.725, 0, Vector3(0.5, 0.010, 0.7), _m(c, "pe"))
	var c1 := _hexcor(c, "cadeira").lerp(Color("#8a5a48"), 0.18)
	var c2 := _hexcor(c, "cadeira2")
	var rng: RandomNumberGenerator = c.rng
	var n := 0
	for v: Dictionary in _vagas(c, "comer"):
		_chair(c, v.p[0], v.p[1], deg_to_rad(float(v.giro)), c1 if n % 4 < 2 else c2, LA if n % 4 < 2 else LINHO, _m(c, "pe"))
		n += 1
		# lugar posto: jogo americano, prato raso e fundo, talheres, guardanapo e copo
		var to := Vector3(v.p[0], 0, v.p[1])
		var q := Vector3(clampf(to.x, -2.36, 2.36), 0.773, clampf(to.z, -0.38, 0.38))
		var yaw := deg_to_rad(float(v.giro)) + PI
		var xf := _t(c, q.x, q.y, q.z, yaw)
		_torno(c, xf, [Vector2(0.182, 0.0), Vector2(0.182, 0.003), Vector2(0.176, 0.0045), Vector2(0.001, 0.0045)], _s("palha"), Color.WHITE, 28)
		for r: float in [0.06, 0.10, 0.14, 0.17]:
			_torno(c, xf, [Vector2(r + 0.004, 0.0045), Vector2(r, 0.0062), Vector2(r - 0.004, 0.0045)], _s("palha"), Color(0.8, 0.8, 0.8), 24)
		_prato(c, xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.005, 0)), 0.130)
		if n % 3 != 0:
			_prato(c, xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.013, 0)), 0.098, Color("#dfe9e4") if n % 2 else Color("#f0e6d2"), 0.026)
		_talheres(c, xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.0045, 0)), 0.155)
		(c.mb as MeshBatch).rbox(xf * Transform3D(Basis(UP, 0.05), Vector3(0.212, 0.005, 0.02)), Vector3(0.075, 0.010, 0.16), 0.004, _pano(c), _pc(Color("#dfd2b8"), ALGODAO), 1)
		_copo(c, xf * Transform3D(Basis.IDENTITY, Vector3(-0.155, 0.0, -0.13 + rng.randf_range(-0.02, 0.02))), 0.115, 0.034, "" if n % 3 else "#cfe4ec", 0.55, Color(0.72, 0.90, 0.88, 0.22))
	# caminho de mesa com a ponta caída dos dois lados
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for k in 25:
		var u := (k / 24.0 - 0.5) * 4.4
		for i in 5:
			var w := (i / 4.0 - 0.5) * 0.27
			p.append(_t(c, u, 0.7755 + 0.0016 * sin(u * 9.0 + i), w).origin)
			cols.append(_pc(Color("#2f6f6c"), LISTRA, 0.95))
			uvs.append(Vector2(w, u))
	_grade(c.mb, p, 25, 5, false, _pano(c), cols, uvs, 1.0)
	for x: float in [-1.4, 0.0, 1.4]:
		_torno(c, _t(c, x, 0.777, 0), [Vector2(0.001, 0.0), Vector2(0.050, 0.0), Vector2(0.074, 0.035), Vector2(0.076, 0.075), Vector2(0.052, 0.125), Vector2(0.044, 0.150), Vector2(0.052, 0.168), Vector2(0.047, 0.168), Vector2(0.039, 0.150)], _s("vaso_ceramica"), Color(2.6, 1.4, 0.8), 24)
		Plants.flowers(c.mb, _t(c, x, 0.93, 0), c.rng, 9, 0.24)
	# travessas: pão na cesta e salada
	for x: float in [-0.7, 0.7]:
		if x < 0.0:
			_torno(c, _t(c, x, 0.777, 0), [Vector2(0.001, 0.0), Vector2(0.105, 0.0), Vector2(0.142, 0.055), Vector2(0.147, 0.062), Vector2(0.136, 0.060), Vector2(0.100, 0.010), Vector2(0.001, 0.010)], _s("palha"), Color.WHITE, 24)
			for k in 6:
				var a := k * 1.047
				(c.mb as MeshBatch).sphere(_t(c, x + cos(a) * 0.065, 0.820 + (0.022 if k % 3 == 0 else 0.0), sin(a) * 0.060, a), Vector3(0.050, 0.030, 0.034), _s({"p": "couro", "a": "#c08240", "r": 0.72}), Color.WHITE * (0.85 + 0.08 * (k % 3)), 7, 12)
		else:
			_tigela(c, _t(c, x, 0.777, 0), 0.155, 0.078, Color("#d9973a"))
			Plants.tuft(c.mb, _t(c, x, 0.800, 0), c.rng, 16, 0.10, Color("#6a9a3a"))
			for k in 6:
				var a := k * 1.047
				(c.mb as MeshBatch).sphere(_t(c, x + cos(a) * 0.075, 0.842, sin(a) * 0.075), Vector3.ONE * 0.015, _s(LOUCA), _cl("#c8321f"), 6, 10)


## Aparador do café: máquina de espresso, moedor de pote, canecas penduradas no trilho, flores.
static func _aparador_r(c: Dictionary) -> void:
	var corpo := _m(c, "corpo")
	_box(c, 0, 0.5, -0.01, Vector3(2.17, 0.59, 0.42), _s("metal_preto"))
	for y: float in [0.200, 0.800]:
		_rbox(c, 0, y, 0, Vector3(2.2, 0.020, 0.46), 0.004, corpo)
	for x: float in [-1.09, 1.09]:
		_rbox(c, x, 0.5, 0, Vector3(0.020, 0.60, 0.46), 0.004, corpo)
	for k in 4:
		_frente(c, -0.807 + k * 0.538, 0.5, 0.214, 0.536, 0.575, corpo, true)
		_torno(c, _t(c, -0.807 + k * 0.538 + (0.225 if k % 2 == 0 else -0.225), 0.52, 0.223) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), [Vector2(0.006, 0.0), Vector2(0.006, 0.012), Vector2(0.014, 0.018), Vector2(0.013, 0.024), Vector2(0.001, 0.026)], _s("latao_escovado"), Color.WHITE, 16)
	for sx: float in [-0.95, 0.95]:
		for sz: float in [-0.16, 0.16]:
			_cyl(c, sx, 0, sz, 0.010, 0.018, 0.19, _s("latao_escovado"), Color.WHITE, 12)
	# máquina de café
	var verm := _s({"p": "liso", "a": "#b9432c", "r": 0.24, "bump": 0, "v": 0.1})
	var inox := _s("inox")
	_rbox(c, -0.4, 0.825, 0.0, Vector3(0.28, 0.030, 0.33), 0.008, inox)
	_rbox(c, -0.4, 0.985, -0.085, Vector3(0.27, 0.30, 0.15), 0.018, verm)
	_rbox(c, -0.4, 1.09, 0.0, Vector3(0.27, 0.10, 0.31), 0.018, verm)
	for k in 7:
		_box(c, -0.505 + k * 0.035, 0.8415, 0.075, Vector3(0.022, 0.002, 0.15), _s("metal_preto"))
	_cyl(c, -0.4, 1.005, 0.075, 0.034, 0.036, 0.036, inox, Color.WHITE, 22)
	_tube(c, [Vector3(-0.4, 1.012, 0.10), Vector3(-0.4, 1.006, 0.21)], 0.011, _s("metal_preto"), Color.WHITE, 8)
	_cyl(c, -0.4, 0.985, 0.075, 0.009, 0.012, 0.02, inox, Color.WHITE, 10)
	_tube(c, [Vector3(-0.285, 1.05, 0.09), Vector3(-0.275, 0.98, 0.12), Vector3(-0.285, 0.90, 0.11)], 0.004, inox, Color.WHITE, 6)
	for k in 3:
		(c.mb as MeshBatch).cyl(_t(c, -0.46 + k * 0.06, 1.095, 0.155) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.012, 0.011, 0.008, inox, Color.WHITE, 14)
	_caneca(c, _t(c, -0.4, 0.842, 0.075, 0.6), Color("#efe9dd"))
	for k in 6:
		_caneca(c, _t(c, 0.10 + (k % 3) * 0.115, 0.81, -0.06 + (k / 3) * 0.125, k * 0.9), Color(ROUPAS[k]).lerp(Color("#e6ddcc"), 0.35), "")
	for k in 3:       # potes de café, açúcar e chá com tampa de madeira
		var x := -0.78 + k * 0.105 - 0.08
		_torno(c, _t(c, x, 0.81, -0.06), [Vector2(0.001, 0.0), Vector2(0.040, 0.0), Vector2(0.043, 0.004), Vector2(0.043, 0.115)], _s(LOUCA), _cl("#efe9dd"), 20)
		_torno(c, _t(c, x, 0.925, -0.06), [Vector2(0.045, 0.0), Vector2(0.045, 0.016), Vector2(0.040, 0.019), Vector2(0.001, 0.019)], _s("mesa_carvalho"), Color.WHITE, 20)
	_torno(c, _t(c, 0.8, 0.81, 0), [Vector2(0.001, 0.0), Vector2(0.060, 0.0), Vector2(0.085, 0.05), Vector2(0.088, 0.12), Vector2(0.060, 0.20), Vector2(0.048, 0.235), Vector2(0.056, 0.255), Vector2(0.050, 0.255), Vector2(0.042, 0.235)], _s("vaso_ceramica"), Color(1.2, 2.0, 1.9), 26)
	Plants.flowers(c.mb, _t(c, 0.8, 1.05, 0), c.rng, 12, 0.36)


## Pendente de palha trançada: aros, cúpula fina de dois lados, soquete e canopla no forro.
static func _pendente_r(c: Dictionary) -> void:
	var y := float(c.p.get("alt", 1.95))
	var o: MeshBatch = c.over
	var luz := _m(c, "luz")
	var preto := _s("metal_preto")
	o.cyl(_t(c, 0, y + 0.2, 0), 0.0028, 0.0028, c.h - y - 0.2, preto, Color.WHITE, 6)
	_torno(c, _t(c, 0, c.h - 0.026, 0), [Vector2(0.004, 0.0), Vector2(0.048, 0.004), Vector2(0.055, 0.012), Vector2(0.055, 0.026)], preto, Color.WHITE, 20, o)
	var palha := _s({"p": "palha", "base": "palha", "s": 1.2})
	palha = _s("palha")
	_torno(c, _t(c, 0, y, 0), [Vector2(0.192, 0.0), Vector2(0.176, 0.045), Vector2(0.140, 0.105), Vector2(0.088, 0.165), Vector2(0.044, 0.200)], palha, Color.WHITE, 32, o)
	_torno(c, _t(c, 0, y, 0), [Vector2(0.040, 0.197), Vector2(0.084, 0.162), Vector2(0.136, 0.102), Vector2(0.172, 0.044), Vector2(0.188, 0.0)], _glow("#ffce8a", 0.8), Color.WHITE, 32, o)
	for q: Array in [[0.192, 0.0, 0.0055], [0.177, 0.045, 0.003], [0.141, 0.105, 0.003], [0.089, 0.165, 0.003], [0.044, 0.200, 0.005]]:
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		for k in 33:
			var a := TAU * k / 32.0
			pts.append(_t(c, cos(a) * float(q[0]), y + float(q[1]), sin(a) * float(q[0])).origin)
			rr.append(q[2])
		o.tube(pts, rr, palha, Color(0.72, 0.72, 0.72), 5)
	for k in 32:       # varetas da trama
		var a := TAU * k / 32.0
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		for q: Vector2 in [Vector2(0.193, 0.0), Vector2(0.1775, 0.045), Vector2(0.1415, 0.105), Vector2(0.0895, 0.165), Vector2(0.0455, 0.200)]:
			pts.append(_t(c, cos(a) * q.x, y + q.y, sin(a) * q.x).origin)
			rr.append(0.0022)
		o.tube(pts, rr, palha, Color(0.80, 0.80, 0.80), 4)
	o.cyl(_t(c, 0, y + 0.115, 0), 0.018, 0.022, 0.09, preto, Color.WHITE, 12)
	o.sphere(_t(c, 0, y + 0.080, 0), Vector3(0.034, 0.040, 0.034), luz, Color.WHITE, 8, 14)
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
	for sx: float in [-0.05, 0.05]:
		_rbox(c, 0.05, 1.05 + sx * 3.2, 0.597, Vector3(0.022, 0.022, 0.020), 0.004, metal)
	_tapetinho(c, 0.0, 0.98, 0.72, 0.46, Color(["#d9785c", "#e6b45c", "#2f7f7a"][(c.rng as RandomNumberGenerator).randi() % 3]))
	# pastilhas de sabonete, esponja e toalha jogada no trilho
	_pano_pendurado(c, _t(c, -0.28, 2.040, 0.570), 0.46, 0.70, Color(["#d0694e", "#efe4cf", "#5b9a9b"][(c.rng as RandomNumberGenerator).randi() % 3]), LA)


## Tapete de banho felpudo, com barra.
static func _tapetinho(c: Dictionary, x: float, z: float, w: float, d: float, cor: Color) -> void:
	_rbox(c, x, 0.009, z, Vector3(w, 0.016, d), 0.007, _pano(c), _pc(cor, LA, 0.92))
	for k in 2:
		_rbox(c, x, 0.0125, z + (k * 2 - 1) * (d * 0.5 - 0.055), Vector3(w - 0.03, 0.014, 0.020), 0.006, _pano(c), _pc(cor.darkened(0.25), LA))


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
	# cabine de banheiro coletivo: painéis suspensos em sapatas, travessa no alto, porta com folga, dobradiça e trinco
	var d := _m(c, "divisoria")
	var inox := _m(c, "metal")
	var mb: MeshBatch = c.mb
	for sx: float in [-1, 1]:
		_rbox(c, sx * 0.63, 1.08, -0.02, Vector3(0.030, 1.80, 1.50), 0.006, d)
		for z: float in [-0.62, 0.62]:
			_cyl(c, sx * 0.63, 0, z, 0.030, 0.012, 0.012, inox, Color.WHITE, 14)
			_cyl(c, sx * 0.63, 0.01, z, 0.011, 0.011, 0.18, inox, Color.WHITE, 10)
		_rbox(c, sx * 0.565, 1.08, 0.735, Vector3(0.15, 1.80, 0.030), 0.006, d)
	_rbox(c, 0, 2.005, 0.735, Vector3(1.29, 0.045, 0.042), 0.006, inox)
	for sx: float in [-0.63, 0.63]:
		_rbox(c, sx, 1.995, -0.02, Vector3(0.036, 0.030, 1.50), 0.006, inox)
	# porta encostada, aberta para dentro
	mb.rbox(_t(c, 0.545, 1.08, 0.36), Vector3(0.028, 1.78, 0.70), 0.006, d, Color(1.12, 1.12, 1.12), 2)
	for y: float in [0.42, 1.08, 1.74]:
		_cyl(c, 0.530, y - 0.045, 0.712, 0.011, 0.011, 0.09, inox, Color.WHITE, 10)
	_rbox(c, 0.527, 1.05, 0.075, Vector3(0.010, 0.11, 0.045), 0.004, inox)
	mb.tube(PackedVector3Array([_t(c, 0.505, 1.02, 0.085).origin, _t(c, 0.490, 1.05, 0.085).origin, _t(c, 0.505, 1.08, 0.085).origin]), PackedFloat32Array([0.006, 0.006, 0.006]), inox, Color.WHITE, 8)
	var tq := _t(c, 0.520, 1.62, 0.36)
	mb.tube(PackedVector3Array([tq.origin, tq * Vector3(-0.045, -0.01, 0), tq * Vector3(-0.055, 0.025, 0)]), PackedFloat32Array([0.007, 0.006, 0.006]), inox, Color.WHITE, 8)
	# bacia com caixa acoplada: pé que afina, bojo ovalado, aba, assento e tampa erguida
	var l := _m(c, "loucas")
	var aneis: Array = []
	for q: Array in [[0.0, 0.115, 0.215, -0.34], [0.015, 0.120, 0.222, -0.34], [0.12, 0.105, 0.195, -0.35], [0.22, 0.125, 0.205, -0.33], [0.31, 0.172, 0.245, -0.29], [0.375, 0.186, 0.262, -0.28], [0.395, 0.186, 0.262, -0.28], [0.400, 0.172, 0.248, -0.28], [0.392, 0.142, 0.205, -0.26], [0.30, 0.105, 0.150, -0.26], [0.23, 0.045, 0.06, -0.28]]:
		var an := PackedVector3Array()
		for i in 28:
			var a := TAU * i / 28.0
			an.append(_t(c, 0, 0, 0) * Vector3(cos(a) * float(q[1]), q[0], float(q[3]) + sin(a) * float(q[2])))
		aneis.append(an)
	var pts := PackedVector3Array()
	for an: PackedVector3Array in aneis:
		pts.append_array(an)
	var cb := PackedColorArray()
	var ub := PackedVector2Array()
	cb.resize(pts.size())
	cb.fill(Color.WHITE)
	ub.resize(pts.size())
	_grade(mb, pts, aneis.size(), 28, true, l, cb, ub, -1.0)
	mb.cyl(_t(c, 0, 0.262, -0.27) * Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 1.0, 1.42)), Vector3.ZERO), 0.088, 0.088, 0.002, _s({"p": "liso", "a": "#cfe6ea", "r": 0.04, "bump": 0, "v": 0}), Color.WHITE, 20)
	var ass: Array = []
	for i in 29:
		var a := TAU * i / 28.0
		ass.append(Vector3(cos(a) * 0.158, 0.413, -0.275 + sin(a) * 0.228))
	_tube(c, ass, 0.021, l, Color(0.97, 0.97, 0.96), 8)
	mb.rbox(_t(c, 0, 0.625, -0.535, 0, -0.14), Vector3(0.36, 0.42, 0.018), 0.008, l, Color(0.97, 0.97, 0.96), 2)
	_rbox(c, 0, 0.60, -0.645, Vector3(0.40, 0.36, 0.165), 0.032, l)
	_rbox(c, 0, 0.794, -0.645, Vector3(0.42, 0.030, 0.182), 0.012, l)
	for sx: float in [-0.022, 0.022]:
		_cyl(c, sx, 0.808, -0.645, 0.019, 0.019, 0.007, inox, Color.WHITE, 16)
	# papel no suporte, rolos de reserva, lixeira de pedal e escova
	_hcyl(c, -0.555, 0.75, -0.2, 0.052, 0.10, _s({"p": "tecido", "a": "#fbf8f0", "s": 0.3, "bump": 0.2}))
	_hcyl(c, -0.555, 0.75, -0.2, 0.019, 0.104, _s("palha"))
	_tube(c, [Vector3(-0.612, 0.75, -0.2), Vector3(-0.49, 0.75, -0.2)], 0.007, inox)
	for k in 2:
		_cyl(c, 0.10, 0.809 + k * 0.10, -0.655, 0.052, 0.052, 0.098, _s({"p": "tecido", "a": "#fbf8f0", "s": 0.3, "bump": 0.2}), Color.WHITE, 20)
	_cyl(c, -0.44, 0.0, -0.54, 0.095, 0.105, 0.27, _s("aluminio"), Color.WHITE, 24)
	_torno(c, _t(c, -0.44, 0.27, -0.54), [Vector2(0.107, 0.0), Vector2(0.104, 0.014), Vector2(0.060, 0.030), Vector2(0.001, 0.034)], _s("metal_preto"), Color.WHITE, 24)
	_cyl(c, 0.42, 0.0, -0.62, 0.050, 0.045, 0.13, l, Color.WHITE, 18)
	_cyl(c, 0.42, 0.12, -0.62, 0.008, 0.008, 0.26, inox, Color.WHITE, 8)


static func _pias(c: Dictionary) -> void:
	var corpo := _m(c, "corpo")
	var pedra: Material = c.casa.stone("#dcd3c4")
	_box(c, 0, 0.62, -0.012, Vector3(3.28, 0.41, 0.47), corpo)
	_box(c, 0, 0.62, 0.2245, Vector3(3.26, 0.39, 0.003), _s("metal_preto"))
	for k in 6:
		_frente(c, -1.3667 + k * 0.5467, 0.62, 0.2365, 0.5467, 0.40, corpo)
		_box(c, -1.3667 + k * 0.5467, 0.808, 0.2475, Vector3(0.18, 0.006, 0.014), _s("latao_escovado"))
	_rbox(c, 0, 0.8575, 0, Vector3(3.34, 0.045, 0.56), 0.007, pedra, Color.WHITE)
	_rbox(c, 0, 0.915, -0.268, Vector3(3.34, 0.075, 0.020), 0.004, pedra, Color.WHITE)
	for v: Dictionary in _vagas(c, "pia"):
		var x := float(v.p[0])
		# cuba de apoio com fundo de verdade e ralo
		_torno(c, _t(c, x, 0.88, 0.03), [Vector2(0.001, 0.0), Vector2(0.135, 0.0), Vector2(0.150, 0.006), Vector2(0.190, 0.070), Vector2(0.206, 0.108), Vector2(0.204, 0.114), Vector2(0.196, 0.112), Vector2(0.178, 0.072), Vector2(0.130, 0.026), Vector2(0.05, 0.018), Vector2(0.001, 0.016)], _m(c, "loucas"), Color.WHITE, 40)
		_torno(c, _t(c, x, 0.8965, 0.03), [Vector2(0.022, 0.0), Vector2(0.022, 0.003), Vector2(0.016, 0.004), Vector2(0.001, 0.004)], _m(c, "metal"), Color.WHITE, 18)
		_faucet(c, x, 0.88, -0.2, 0.22)
		_toiletries(c, 0.88, x - 0.30, -0.13, 2, -1.0)
		# copo de escovas e pasta
		_copo(c, _t(c, x + 0.33, 0.88, 0), 0.095, 0.033, "", 0.5, Color(0.55, 0.82, 0.80, 0.35))
		for i in 4:
			var a := i * 1.5 + x
			var t := Vector3(x + 0.33 + cos(a) * 0.030, 1.045, sin(a) * 0.026)
			_tube(c, [Vector3(x + 0.33 - cos(a) * 0.018, 0.892, -sin(a) * 0.016), t], 0.0036, _s(LOUCA), _cl(ROUPAS[i * 2]), 6)
			_rbox(c, t.x, t.y + 0.004, t.z, Vector3(0.008, 0.026, 0.012), 0.002, _s(LOUCA), _cl("#f4f6f8"))
		_rbox(c, x + 0.24, 0.888, 0.13, Vector3(0.13, 0.016, 0.032), 0.007, _s(LOUCA), _cl("#e8eef4"), 0.5)
		_rbox(c, x - 0.24, 0.886, 0.13, Vector3(0.085, 0.012, 0.058), 0.005, _s(LOUCA), _cl("#efe0c0"), 0.2)      # sabonete
	for x: float in [-1.62, 0.525]:
		_dobrada(c, _t(c, x + 0.02, 0.88, 0.05), Vector3(0.0, 0.0, 0.0) + Vector3(0.10, 0.05, 0.16), Color("#efe4cf"), LA)
	var k := _w(c)
	var lat := Mats.surface("latao_escovado", 1)
	for s: float in [-1, 1]:
		_rbox(k, 0, 1.62 + s * 0.545, -0.285, Vector3(3.3, 0.030, 0.045), 0.006, lat)
		_rbox(k, s * 1.635, 1.62, -0.285, Vector3(0.030, 1.12, 0.045), 0.006, lat)
	_box(k, 0, 1.62, -0.292, Vector3(3.26, 1.08, 0.012), Mats.surface("metal_preto", 1))
	c.casa.mirror(_t(c, 0, 1.62, -0.272), Vector2(3.22, 1.04))
	_rbox(k, 0, 2.255, -0.245, Vector3(3.24, 0.022, 0.10), 0.006, lat)
	_box(k, 0, 2.240, -0.24, Vector3(3.2, 0.010, 0.075), _glow("#ffe6c0", 2.2, 1))
	for x: float in [-0.9, 0.9]:
		c.casa.lamp(_t(c, x, 1.9, 0.15).origin, Color("#ffe2bc"), 0.8, 3.0, "abajur")


static func _toalheiro(c: Dictionary) -> void:
	var rng: RandomNumberGenerator = c.rng
	var corpo := _m(c, "corpo")
	for x: float in [-0.58, 0.58]:
		_rbox(c, x, 0.8, 0, Vector3(0.026, 1.6, 0.36), 0.004, corpo)
	_box(c, 0, 0.8, -0.172, Vector3(1.14, 1.56, 0.008), corpo, Color(0.72, 0.72, 0.72))
	for k in 4:
		_rbox(c, 0, 0.2 + k * 0.45, 0, Vector3(1.134, 0.024, 0.355), 0.004, corpo)
		if k == 3:
			break
		for j in 4:
			var cor := Color(["#efe4cf", "#d0694e", "#5b9a9b", "#dfae58"][(j + k + rng.randi() % 2) % 4])
			if (j + k) % 3 == 0:     # rolinhos
				for i in 3:
					var x := -0.42 + j * 0.28 + ([-0.062, 0.062, 0.0][i] as float)
					var xf := _t(c, x, 0.212 + k * 0.45 + 0.060 + (0.106 if i == 2 else 0.0), 0.0) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
					_torno(c, xf, [Vector2(0.001, -0.145), Vector2(0.046, -0.145), Vector2(0.060, -0.135), Vector2(0.061, 0.0), Vector2(0.060, 0.135), Vector2(0.046, 0.145), Vector2(0.034, 0.139), Vector2(0.026, 0.145), Vector2(0.014, 0.139), Vector2(0.001, 0.144)], _pano(c), _pc(cor, LA), 16)
			else:
				for i in 4:
					_dobrada(c, _t(c, -0.42 + j * 0.28, 0.212 + k * 0.45 + i * 0.056, 0.0, rng.randf_range(-0.03, 0.03)), Vector3(0.235, 0.054, 0.30), cor.lerp(Color("#efe4cf"), 0.5 if i % 2 else 0.0), LA)


static func _banco(c: Dictionary) -> void:
	for k in 4:
		_rbox(c, 0, 0.43, -0.15 + k * 0.1, Vector3(1.4, 0.04, 0.085), 0.008, _m(c, "assento"))
	for sx: float in [-0.55, 0.55]:
		_box(c, sx, 0.205, 0, Vector3(0.04, 0.41, 0.34), _m(c, "pe"))


static func _lavadora(c: Dictionary) -> void:
	var branco := _m(c, "corpo")
	_rbox(c, 0, 0.45, -0.005, Vector3(0.62, 0.83, 0.59), 0.012, branco)
	_rbox(c, 0, 0.872, 0.0, Vector3(0.624, 0.022, 0.61), 0.006, branco)
	for sx: float in [-0.26, 0.26]:
		for sz: float in [-0.24, 0.24]:
			_cyl(c, sx, 0, sz, 0.022, 0.018, 0.04, _s("metal_preto"), Color.WHITE, 10)
	_box(c, 0, 0.092, 0.2905, Vector3(0.60, 0.004, 0.002), _s("metal_preto"))
	_box(c, 0, 0.752, 0.2905, Vector3(0.61, 0.003, 0.002), _s("metal_preto"))
	var fr := _t(c, 0, 0.42, 0.288) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	_torno(c, fr, [Vector2(0.226, 0.0), Vector2(0.224, 0.016), Vector2(0.208, 0.034), Vector2(0.186, 0.038), Vector2(0.176, 0.030), Vector2(0.166, 0.012)], _s("aluminio"), Color.WHITE, 40)
	_torno(c, fr, [Vector2(0.168, 0.012), Vector2(0.150, 0.026), Vector2(0.10, 0.040), Vector2(0.001, 0.046)], _m(c, "vidro"), Color.WHITE, 32)
	_rbox(c, 0.205, 0.42, 0.330, Vector3(0.024, 0.10, 0.018), 0.007, _s("aluminio"))
	# painel: gaveta de sabão, seletor com marcas, visor e botões
	_rbox(c, -0.205, 0.812, 0.293, Vector3(0.16, 0.085, 0.010), 0.004, branco, Color(0.94, 0.94, 0.94))
	_box(c, -0.205, 0.780, 0.300, Vector3(0.11, 0.012, 0.003), _s("metal_grafite"))
	var bo := _t(c, 0.0, 0.812, 0.290) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	_torno(c, bo, [Vector2(0.034, 0.0), Vector2(0.034, 0.006), Vector2(0.030, 0.008), Vector2(0.028, 0.026), Vector2(0.001, 0.028)], _s("aluminio"), Color.WHITE, 26)
	for k in 12:
		var a := TAU * k / 12.0
		_box(c, cos(a) * 0.043, 0.812 + sin(a) * 0.043, 0.2905, Vector3(0.004, 0.004, 0.001), _s("#6a7076"))
	_rbox(c, 0.135, 0.812, 0.2915, Vector3(0.115, 0.048, 0.005), 0.002, _s("metal_preto"))
	_box(c, 0.135, 0.812, 0.2945, Vector3(0.075, 0.026, 0.001), _glow("#8fdcff", 0.8))
	for k in 3:
		(c.mb as MeshBatch).cyl(_t(c, 0.225 + k * 0.026, 0.812, 0.290) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.008, 0.008, 0.004, _s("aluminio"), Color.WHITE, 12)
	var rng: RandomNumberGenerator = c.rng
	if rng.randf() < 0.7:
		_cesto(c, _t(c, 0, 0.885, 0), 0.44, 0.33, 0.20)


static func _tanque(c: Dictionary) -> void:
	# armário com duas portas, cuba funda de louça e batedor frisado
	var corpo := _m(c, "corpo")
	var louca := _m(c, "loucas")
	_box(c, 0, 0.05, -0.04, Vector3(0.90, 0.10, 0.44), _s("metal_preto"))
	_rbox(c, 0, 0.40, -0.03, Vector3(0.96, 0.62, 0.50), 0.004, corpo)
	_box(c, 0, 0.40, 0.2205, Vector3(0.94, 0.60, 0.003), _s("metal_preto"))
	for sx: float in [-1, 1]:
		_frente(c, sx * 0.24, 0.40, 0.232, 0.476, 0.60, corpo, true)
		_puxador(c, sx * 0.045, 0.56, 0.242, 0.14, _m(c, "metal"), true)
	for sx: float in [-1, 1]:
		_rbox(c, sx * 0.475, 0.805, 0, Vector3(0.05, 0.19, 0.58), 0.018, louca)
	for sz: float in [-0.265, 0.265]:
		_rbox(c, 0, 0.805, sz, Vector3(1.0, 0.19, 0.05), 0.018, louca)
	_rbox(c, 0.02, 0.805, 0, Vector3(0.035, 0.18, 0.52), 0.012, louca)
	_box(c, 0, 0.725, 0, Vector3(0.94, 0.012, 0.52), louca, Color(0.80, 0.82, 0.82))
	_cyl(c, -0.23, 0.732, 0.0, 0.032, 0.032, 0.002, _s("inox"), Color.WHITE, 18)
	for k in 13:     # frisos do batedor
		(c.mb as MeshBatch).rbox(_t(c, 0.245, 0.765 + k * 0.0085, 0.20 - k * 0.034, 0, 0.24), Vector3(0.40, 0.020, 0.024), 0.009, louca, Color.WHITE, 2)
	_faucet(c, -0.23, 0.895, -0.262, 0.22)
	for k in 3:
		_bottle(c, 0.20 + k * 0.085, 0.900, -0.258, [_cl("#6a4aa8"), _cl("#cfe0ea"), _cl("#4b86d0")][k], 0.24, 36 + k)
	_rbox(c, -0.42, 0.912, 0.265, Vector3(0.085, 0.026, 0.052), 0.010, _s({"p": "liso", "a": "#7fae62", "r": 0.6, "bump": 0, "v": 0.2}), Color.WHITE, 0.2)
	_pano_pendurado(c, _t(c, 0.05, 0.902, 0.292), 0.26, 0.30, Color("#e9a05a"), LISTRA)


## Colchonete de treino: sulcos, borda selada e, na ponta, toalha dobrada e garrafa d'água.
static func _colchonete_r(c: Dictionary) -> void:
	var m := _m(c, "tapete")
	_rbox(c, 0, 0.010, 0, Vector3(0.70, 0.018, 1.80), 0.007, m, Color(0.62, 0.62, 0.62))
	for k in 24:
		_rbox(c, 0, 0.0145, -0.8625 + k * 0.075, Vector3(0.655, 0.016, 0.068), 0.006, m, Color.WHITE * (0.95 + 0.05 * (k % 2)))
	_dobrada(c, _t(c, 0.50, 0.002, -0.74, 0.25), Vector3(0.22, 0.055, 0.30), Color("#efe4cf"), LA)
	_garrafinha(c, _t(c, 0.47, 0.0, -0.44), Color("#e8743a"))


## Garrafa térmica de treino, com tampa e alça.
static func _garrafinha(c: Dictionary, xf: Transform3D, cor: Color) -> void:
	c = _mi(c)
	_torno(c, xf, [Vector2(0.001, 0.0), Vector2(0.033, 0.0), Vector2(0.036, 0.006), Vector2(0.036, 0.165), Vector2(0.026, 0.188), Vector2(0.024, 0.194)], _s(LOUCA), cor.srgb_to_linear(), 20)
	_torno(c, xf, [Vector2(0.027, 0.192), Vector2(0.028, 0.222), Vector2(0.020, 0.230), Vector2(0.001, 0.231)], _s("metal_preto"), Color.WHITE, 18)
	(c.mb as MeshBatch).tube(PackedVector3Array([xf * Vector3(-0.022, 0.226, 0), xf * Vector3(0, 0.258, 0), xf * Vector3(0.022, 0.226, 0)]), PackedFloat32Array([0.004, 0.004, 0.004]), _s("metal_preto"), Color.WHITE, 6)


static func _varal(c: Dictionary) -> void:
	var m := _m(c, "metal")
	for sx: float in [-0.75, 0.75]:
		_tube(c, [Vector3(sx, 0.01, -0.28), Vector3(sx, 0.95, 0.2)], 0.010, m)
		_tube(c, [Vector3(sx, 0.01, 0.28), Vector3(sx, 0.95, -0.2)], 0.010, m)
		_tube(c, [Vector3(sx, 0.95, -0.26), Vector3(sx, 0.95, 0.26)], 0.010, m)
		for sz: float in [-0.28, 0.28]:
			_cyl(c, sx, 0, sz, 0.013, 0.013, 0.03, _s("metal_preto"), Color.WHITE, 8)
	var rng: RandomNumberGenerator = c.rng
	for k in 5:
		var z := -0.24 + k * 0.12
		_hcyl(c, 0, 0.95, z, 0.004, 1.5, m)
		if k % 2 == 0:
			for j in 3:
				var h := rng.randf_range(0.28, 0.5)
				_pano_pendurado(c, _t(c, -0.48 + j * 0.47 + rng.randf_range(-0.04, 0.04), 0.954, z), rng.randf_range(0.30, 0.40), h, Color(ROUPAS[rng.randi() % ROUPAS.size()]).lerp(Color("#c9bda8"), 0.2), [ALGODAO, LA, ALGODAO][j])
				for s: float in [-0.10, 0.10]:
					_box(c, -0.48 + j * 0.47 + s, 0.957, z, Vector3(0.010, 0.050, 0.014), _s("mesa_carvalho"))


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
	var bal := _m(c, "balde")
	_torno(c, _t(c, 0, 0, 0), [Vector2(0.001, 0.0), Vector2(0.112, 0.0), Vector2(0.118, 0.008), Vector2(0.146, 0.245), Vector2(0.154, 0.250), Vector2(0.154, 0.262), Vector2(0.144, 0.262), Vector2(0.136, 0.20), Vector2(0.136, 0.20)], bal, Color.WHITE, 28)
	_cyl(c, 0, 0.197, 0, 0.134, 0.134, 0.003, _s("#bfe3ea"), Color.WHITE, 24)
	_tube(c, [Vector3(-0.150, 0.235, 0), Vector3(-0.166, 0.16, 0.08), Vector3(0, 0.10, 0.175), Vector3(0.166, 0.16, 0.08), Vector3(0.150, 0.235, 0)], 0.0035, _s("inox"), Color.WHITE, 6)
	_tube(c, [Vector3(0.0, 0.1, 0.02), Vector3(-0.12, 1.3, -0.12)], 0.011, _m(c, "cabo"), Color.WHITE, 10)
	# vassoura: cepa e cerdas em tufos
	_tube(c, [Vector3(0.2, 0.16, -0.1), Vector3(0.06, 1.35, -0.16)], 0.011, _s("#c8492f"), Color.WHITE, 10)
	_rbox(c, 0.21, 0.145, -0.1, Vector3(0.28, 0.035, 0.055), 0.010, _s("#c8492f"))
	for k in 15:
		for q in 2:
			_tube(c, [Vector3(0.085 + k * 0.018, 0.13, -0.112 + q * 0.024), Vector3(0.065 + k * 0.0207, 0.004, -0.124 + q * 0.048)], 0.0065, _s("palha"), Color.WHITE * (0.8 + 0.1 * (k % 3)), 4)


# ------------------------------------------------------------------ confessionário

static func _trono(c: Dictionary) -> void:
	var fab := _m(c, "estofado")
	var esc := Color(0.62, 0.55, 0.55)
	_torno(c, _t(c, 0, 0, 0), [Vector2(0.001, 0.0), Vector2(0.612, 0.0), Vector2(0.620, 0.012), Vector2(0.620, 0.012), Vector2(0.612, 0.040), Vector2(0.600, 0.060), Vector2(0.585, 0.064), Vector2(0.001, 0.064)], _s("metal_preto"), Color.WHITE, 48)
	_torno(c, _t(c, 0, 0, 0), [Vector2(0.622, 0.018), Vector2(0.626, 0.024), Vector2(0.622, 0.032)], _glow("#ff5a4a", 2.4), Color.WHITE, 48)
	for sx: float in [-0.38, 0.38]:
		for z: float in [-0.32, 0.28]:
			_torno(c, _t(c, sx, 0.062, z), [Vector2(0.014, 0.0), Vector2(0.020, 0.012), Vector2(0.032, 0.055), Vector2(0.026, 0.09)], _m(c, "pe"), Color.WHITE, 14)
	_rbox(c, 0, 0.275, -0.02, Vector3(0.96, 0.25, 0.8), 0.05, fab)
	(c.mb as MeshBatch).rbox(_t(c, 0, 0.425, 0.05), Vector3(0.66, 0.15, 0.68), 0.065, fab, Color.WHITE, 5)
	for y: float in [0.385, 0.466]:
		_tube(c, [Vector3(-0.27, y, 0.390), Vector3(0.27, y, 0.390)], 0.0055, fab, esc, 6)
	for sx: float in [-1, 1]:
		(c.mb as MeshBatch).rbox(_t(c, sx * 0.42, 0.46, -0.02), Vector3(0.17, 0.36, 0.78), 0.082, fab, Color.WHITE, 5)
		# tachas de latão na frente do braço
		for k in 9:
			var a := lerpf(-0.2, PI + 0.2, k / 8.0)
			(c.mb as MeshBatch).sphere(_t(c, sx * 0.42 + cos(a) * 0.058, 0.545 + sin(a) * 0.052, 0.366), Vector3(0.008, 0.008, 0.005), _m(c, "pe"), Color.WHITE, 4, 8)
	for k in 11:   # encosto alto em leque, gomos encostados com fio na junta
		var a := (k - 5) * 0.118
		var hh := 1.04 - a * a * 0.75
		var xf := _t(c, sin(a) * 0.62, 0.36 + hh * 0.5, -0.36 + (1.0 - cos(a)) * 0.35, -a * 0.6, -0.10, -a * 0.35)
		(c.mb as MeshBatch).rbox(xf, Vector3(0.117, hh, 0.12), 0.055, fab, Color.WHITE, 4)
		if k < 10:
			(c.mb as MeshBatch).tube(PackedVector3Array([xf * Vector3(0.059, -hh * 0.5 + 0.1, 0.030), xf * Vector3(0.059, hh * 0.5 - 0.05, 0.030)]), PackedFloat32Array([0.005, 0.005]), fab, esc, 5)
	for r in 2:
		for k in 5 - r:
			(c.mb as MeshBatch).sphere(_t(c, (k - (4 - r) * 0.5) * 0.115, 0.98 - r * 0.20, -0.318 + r * 0.02), Vector3(0.015, 0.015, 0.009), _m(c, "pe"), Color.WHITE, 5, 10)
	_pillow(c, 0.2, 0.62, -0.18, 0.34, Color("#d9973a"), VELUDO, 0.3, -0.4)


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
	_torno(c, _t(c, 0, 0.71, 0), [Vector2(0.001, 0.0), Vector2(0.545, 0.0), Vector2(0.575, 0.012), Vector2(0.582, 0.028), Vector2(0.574, 0.044), Vector2(0.55, 0.050), Vector2(0.515, 0.050), Vector2(0.495, 0.044)], _m(c, "borda"), Color.WHITE, 48)
	_cyl(c, 0, 0.7535, 0, 0.497, 0.497, 0.003, _m(c, "tampo"), Color.WHITE, 48)
	_torno(c, _t(c, 0, 0, 0), [Vector2(0.001, 0.0), Vector2(0.312, 0.0), Vector2(0.320, 0.008), Vector2(0.310, 0.018), Vector2(0.12, 0.034), Vector2(0.058, 0.07), Vector2(0.046, 0.36), Vector2(0.058, 0.62), Vector2(0.16, 0.71)], _m(c, "pe"), Color.WHITE, 32)
	for v: Dictionary in _vagas(c, "jogo"):
		_chair(c, v.p[0], v.p[1], deg_to_rad(float(v.giro)), Color("#96603c"), VELUDO, _m(c, "pe"))
	var rng: RandomNumberGenerator = c.rng
	for k in 14:
		var xf := _t(c, rng.randf_range(-0.3, 0.3), 0.7575 + k * 0.0005, rng.randf_range(-0.3, 0.3), rng.randf() * TAU)
		(c.mb as MeshBatch).box(xf, Vector3(0.062, 0.0008, 0.088), _s("#ffffff"), _cl("#fbf6ea") if k % 3 else _cl("#a8332a"))
		if k % 3:
			(c.mb as MeshBatch).box(xf * Transform3D(Basis(UP, PI * 0.25), Vector3(0, 0.0005, 0)), Vector3(0.016, 0.0003, 0.016), _s("#ffffff"), _cl("#b3261e") if k % 2 else _cl("#1d1d22"))
	for k in 4:
		for i in 2 + k:
			_torno(c, _t(c, 0.12 * cos(k * 1.6) + rng.randf_range(-0.0015, 0.0015), 0.757 + i * 0.0042, 0.12 * sin(k * 1.6)), [Vector2(0.0195, 0.0), Vector2(0.0200, 0.002), Vector2(0.0195, 0.0038), Vector2(0.001, 0.0038)], _s(LOUCA), _cl(ROUPAS[k]) if i % 2 else _cl("#efe9dd"), 16)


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
	var mb: MeshBatch = c.mb
	var rng: RandomNumberGenerator = c.rng
	var pedra := _m(c, "pedra")
	# anel de pedra assentada: três fiadas de blocos irregulares
	_cyl(c, 0, 0, 0, 0.385, 0.385, 0.29, _s("metal_preto"), Color.WHITE, 24)
	for f in 3:
		for k in 13:
			var a := TAU * (k + 0.5 * (f % 2)) / 13.0
			mb.rbox(_t(c, sin(a) * 0.395, 0.05 + f * 0.098, cos(a) * 0.395, a) , Vector3(0.186 + rng.randf_range(-0.012, 0.004), 0.090, 0.085 + rng.randf_range(-0.01, 0.012)), 0.018, pedra, Color.WHITE * rng.randf_range(0.78, 1.12), 2)
	_torno(c, _t(c, 0, 0, 0), [Vector2(0.455, 0.298), Vector2(0.462, 0.306), Vector2(0.462, 0.332), Vector2(0.452, 0.342), Vector2(0.342, 0.342), Vector2(0.332, 0.334), Vector2(0.332, 0.27)], _s("marmore_travertino"), Color.WHITE, 40)
	_cyl(c, 0, 0.285, 0, 0.335, 0.335, 0.004, _s("terra_vaso_escura"), Color(0.5, 0.5, 0.5), 28)
	for k in 6:     # achas cruzadas com a ponta em brasa
		var a := k * 1.047 + 0.2
		mb.tube(PackedVector3Array([_t(c, cos(a) * 0.25, 0.31, sin(a) * 0.25).origin, _t(c, cos(a) * 0.12, 0.36, sin(a) * 0.12).origin, _t(c, -cos(a) * 0.03, 0.43, -sin(a) * 0.03).origin]), PackedFloat32Array([0.036, 0.034, 0.028]), _s("tronco"), Color(0.45, 0.40, 0.38), 8)
	for k in 11:
		var a := k * 2.4
		mb.sphere(_t(c, cos(a) * 0.17, 0.31, sin(a) * 0.17, a), Vector3(0.05, 0.030, 0.042), _glow("#ff6a1f", 0.9) if k % 2 else _s("metal_preto"), Color.WHITE, 5, 8)
	c.casa.fire(_t(c, 0, 0.36, 0).origin)
	# dois bancos em arco: ripa horizontal curva, pés, assento em módulos com vivo e almofadões de encosto
	var cor := _hexcor(c, "estofado").lerp(Color("#4a6a66"), 0.15)
	var mad := _m(c, "madeira")
	for lado in 2:
		var a0 := (-0.98 if lado == 0 else PI - 0.98)
		for f in 3:
			var pts := PackedVector3Array()
			for raio: float in [1.255, 1.745]:
				var p := PackedVector3Array()
				var cols := PackedColorArray()
				for q: float in [0.0, 1.0]:
					for k in 21:
						var a := a0 - 0.0 + 1.96 * k / 20.0
						p.append(_t(c, sin(a) * raio, 0.055 + f * 0.093 + q * 0.080, cos(a) * raio).origin)
						cols.append(Color.WHITE * (0.86 + 0.07 * f))
				_grade(mb, p, 2, 21, false, mad, cols, PackedVector2Array(), 1.0 if raio < 1.5 else -1.0)
		for k in 21:
			var a := a0 + 1.96 * k / 20.0
			if k % 5 == 0:
				mb.rbox(_t(c, sin(a) * 1.5, 0.165, cos(a) * 1.5, a), Vector3(0.05, 0.33, 0.478), 0.006, _s("metal_preto"), Color.WHITE, 1)
		for e: float in [0.0, 1.0]:
			var a := a0 + 1.96 * e
			for f in 3:
				mb.rbox(_t(c, sin(a) * 1.5, 0.095 + f * 0.093, cos(a) * 1.5, a), Vector3(0.024, 0.080, 0.50), 0.005, mad, Color.WHITE * (0.86 + 0.07 * f), 1)
		const M := 5
		for k in M:
			var a := a0 + 1.96 * (k + 0.5) / M
			var passo := 1.96 / M
			_coxim_arco(c, a, passo * 0.988, 1.245, 1.745, 0.330, 0.432, cor)
			var xf := _t(c, sin(a) * 1.70, 0.60, cos(a) * 1.70, a + PI)
			var d := c.duplicate()
			d.xf = xf
			_plush(d, 0, 0, 0, Vector3(1.70 * passo * 0.955, 0.40, 0.16), cor, LINHO, 0.0, -0.12, {"funda": 0.0, "estufo": 0.28})
		var viga := PackedVector3Array()
		var rr := PackedFloat32Array()
		for k in 21:
			var a := a0 + 1.96 * k / 20.0
			viga.append(_t(c, sin(a) * 1.80, 0.66, cos(a) * 1.80).origin)
			rr.append(0.020)
			if k % 5 == 0:
				mb.tube(PackedVector3Array([_t(c, sin(a) * 1.755, 0.10, cos(a) * 1.755).origin, _t(c, sin(a) * 1.80, 0.66, cos(a) * 1.80).origin]), PackedFloat32Array([0.018, 0.018]), _s("metal_preto"), Color.WHITE, 8)
		mb.tube(viga, rr, mad, Color.WHITE, 8)


static func _espreguicadeira(c: Dictionary) -> void:
	var w := _m(c, "corpo")
	for sx: float in [-0.32, 0.32]:
		_rbox(c, sx, 0.27, 0, Vector3(0.042, 0.075, 1.96), 0.010, w)
		for z: float in [-0.75, 0.8]:
			_rbox(c, sx, 0.13, z, Vector3(0.050, 0.26, 0.060), 0.010, w)
	for z: float in [-0.965, 0.965]:
		_rbox(c, 0, 0.27, z, Vector3(0.60, 0.065, 0.030), 0.006, w)
	for k in 13:
		_rbox(c, 0, 0.305, -0.26 + k * 0.1, Vector3(0.60, 0.018, 0.078), 0.005, w)
	for k in 7:       # encosto ripado que inclina junto
		_rbox(c, 0, 0.392 + (k - 3) * 0.0235, -0.58 - (k - 3) * 0.105, Vector3(0.58, 0.016, 0.075), 0.005, w, Color.WHITE, 0.0, 0.22)
	for sx: float in [-0.24, 0.24]:
		_tube(c, [Vector3(sx, 0.27, -0.70), Vector3(sx, 0.42, -0.82)], 0.010, _s("metal_grafite"), Color.WHITE, 8)
	var cor := _hexcor(c, "estofado")
	for k in 2:
		_coxim(c, _t(c, 0, 0.355, 0.06 + k * 0.602), Vector3(0.62, 0.082, 0.598), cor, LINHO, {"funda": 0.006, "estufo": 0.25, "botoes": [Vector2(-0.14, 0), Vector2(0.14, 0)]})
	_coxim(c, _t(c, 0, 0.440, -0.585, 0.0, 0.22), Vector3(0.62, 0.082, 0.78), cor, LINHO, {"funda": 0.004, "estufo": 0.25, "botoes": [Vector2(-0.14, 0.05), Vector2(0.14, 0.05)]})
	# toalha estendida com listra e outra enrolada na cabeceira
	var tc := _hexcor(c, "toalha")
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var n := FastNoiseLite.new()
	n.seed = (c.rng as RandomNumberGenerator).randi()
	n.frequency = 1.0
	for k in 11:
		for i in 13:
			var u := i / 12.0 - 0.5
			var x := u * 0.86
			var cai := maxf(0.0, absf(x) - 0.31)
			var y := 0.401 - cai * 1.0 + n.get_noise_2d(x * 9.0, k * 0.9) * 0.006
			p.append(_t(c, signf(x) * minf(absf(x), 0.318), y, 0.16 + k * 0.074 + n.get_noise_1d(i * 2.0) * 0.02).origin)
			cols.append(_pc(tc, LISTRA, 1.0 - cai * 2.0))
			uvs.append(Vector2(x, k * 0.074))
	_grade(c.mb, p, 11, 13, false, _pano(c), cols, uvs, -1.0)
	var rolo := _t(c, 0, 0.575, -0.84) * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
	_torno(c, rolo, [Vector2(0.001, -0.21), Vector2(0.040, -0.215), Vector2(0.054, -0.205), Vector2(0.056, 0.0), Vector2(0.054, 0.205), Vector2(0.040, 0.215), Vector2(0.030, 0.209), Vector2(0.018, 0.214), Vector2(0.001, 0.21)], _pano(c), _pc(tc, LA), 18)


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
	_box(c, 0, 0.52, 0.02, Vector3(4.7, 1.04, 0.44), _s("metal_preto"))
	for k in 71:
		_rbox(c, -2.31 + k * 0.066, 0.53, 0.252, Vector3(0.046, 0.96, 0.034), 0.014, corpo, Color.WHITE * (0.85 + 0.08 * (k % 3)))
	_rbox(c, 0, 1.06, 0.03, Vector3(4.86, 0.05, 0.72), 0.010, _m(c, "pedra"))
	_box(c, 0, 1.028, 0.345, Vector3(4.7, 0.010, 0.012), _m(c, "luz"))
	_box(c, 0, 0.04, 0.285, Vector3(4.7, 0.012, 0.012), _m(c, "luz"))
	var lat := _s("latao_escovado")
	_tube(c, [Vector3(-2.3, 0.20, 0.40), Vector3(2.3, 0.20, 0.40)], 0.018, lat, Color.WHITE, 10)      # apoio de pé
	for k in 6:
		_tube(c, [Vector3(-2.2 + k * 0.88, 0.20, 0.40), Vector3(-2.2 + k * 0.88, 0.20, 0.27)], 0.010, lat, Color.WHITE, 7)
	for v: Dictionary in _vagas(c, "bar"):
		if v.tag == "bar":
			_stool(c, v.p[0], v.p[1], PI, 0.72)
	# estante de garrafas atrás, com prateleiras acesas
	var rng: RandomNumberGenerator = c.rng
	_box(c, 0, 1.15, -1.49, Vector3(4.8, 2.3, 0.04), _s("metal_preto"))
	for k in 4:
		var y := 0.9 + k * 0.42
		_rbox(c, 0, y, -1.34, Vector3(4.7, 0.028, 0.26), 0.004, _s("mesa_carvalho"))
		_box(c, 0, y - 0.02, -1.215, Vector3(4.7, 0.008, 0.010), _m(c, "luz"))
		if k < 3:
			var x := -2.25
			while x < 2.2:
				var r := rng.randf()
				if r < 0.70:
					# mesma garrafa em duas ou três seguidas, como em bar de verdade
					var cor := Color(["#3d5a1e", "#8a5a1e", "#2c1230", "#b8d4dc", "#7a1428", "#c89a3a", "#1f4a5a", "#dfe6e0"][rng.randi() % 8])
					var h := rng.randf_range(0.26, 0.33)
					var tipo := rng.randi() % 3
					for i in 1 + rng.randi() % 3:
						if x < 2.25:
							_garrafa(c, _t(c, x, y + 0.014, -1.34 + rng.randf_range(-0.02, 0.02)), cor, h, tipo)
						x += 0.092
				elif r < 0.88:
					for i in 3:
						_taca(c, _t(c, x, y + 0.014, -1.33))
						x += 0.088
				else:
					x += 0.10
	for x: float in [-1.6, 0.0, 1.6]:
		_rbox(c, x, 1.55, -1.34, Vector3(0.028, 1.30, 0.26), 0.004, corpo)
	_rbox(c, 0, 0.45, -1.35, Vector3(4.7, 0.86, 0.28), 0.006, corpo)
	for k in 6:
		_frente(c, -1.958 + k * 0.7833, 0.46, -1.200, 0.78, 0.80, corpo)
		_puxador(c, -1.958 + k * 0.7833, 0.80, -1.191, 0.2, lat)
	# no balcão: drinques, coqueteleira, balde de gelo, limões e guardanapos
	for k in 5:
		var x := -1.7 + k * 0.8 + rng.randf_range(-0.1, 0.1)
		if k % 2:
			_taca(c, _t(c, x, 1.085, 0.12), ["#c8362a", "#e8912c"][k / 2])
		else:
			_copo(c, _t(c, x, 1.085, 0.12), 0.095, 0.040, ["#c86a1e", "#7fb83a", "#d8436a"][k / 2], 0.6)
	_torno(c, _t(c, 0.35, 1.085, -0.10), [Vector2(0.001, 0.0), Vector2(0.036, 0.0), Vector2(0.044, 0.13), Vector2(0.045, 0.14), Vector2(0.036, 0.17), Vector2(0.022, 0.19), Vector2(0.022, 0.215), Vector2(0.001, 0.218)], _s("inox"), Color.WHITE, 24)
	_torno(c, _t(c, -0.35, 1.085, -0.10), [Vector2(0.001, 0.0), Vector2(0.075, 0.0), Vector2(0.092, 0.15), Vector2(0.097, 0.155), Vector2(0.090, 0.155), Vector2(0.074, 0.02), Vector2(0.001, 0.02)], _s("inox"), Color.WHITE, 26)
	for k in 9:
		(c.mb as MeshBatch).rbox(_t(c, -0.35 + cos(k * 2.4) * 0.05, 1.205 + (k % 3) * 0.014, -0.10 + sin(k * 2.4) * 0.05, k * 1.1, k * 0.5), Vector3.ONE * 0.032, 0.006, _vidro(c), Color(0.92, 0.97, 1.0, 0.35), 1)
	_tigela(c, _t(c, 1.25, 1.085, -0.08), 0.085, 0.05, Color("#2b2d33"))
	for k in 5:
		_fruta(c, _t(c, 1.25 + cos(k * 1.26) * 0.040, 1.095, -0.08 + sin(k * 1.26) * 0.040, k * 1.0), 2)
	_rbox(c, 0.85, 1.105, -0.05, Vector3(0.13, 0.04, 0.13), 0.003, _s("#f2ece0"))
	c.casa.lamp(_t(c, -1.2, 1.7, -0.8).origin, Color("#ff7ad8"), 1.0, 3.6, "neon")
	c.casa.lamp(_t(c, 1.2, 1.7, -0.8).origin, Color("#ffb070"), 1.0, 3.6, "neon")


# ------------------------------------------------------------------ provas

static func _posto(c: Dictionary) -> void:
	# marca do competidor: base com anel de luz, piso de borracha em anéis e o número pintado
	var n := int(str(c.f.get("id", "posto0")).trim_prefix("posto"))
	var cor := _cl(["#d9573c", "#e0a53a", "#2f8a84", "#7a4a9a", "#d8d0c0"][n / 6 % 5])
	var borr := _s({"p": "carpete", "a": "#ffffff", "s": 0.25, "bump": 0.5, "r": 0.85})
	_cyl(c, 0, 0, 0, 0.56, 0.535, 0.046, _m(c, "base"), Color.WHITE, 40)
	_torno(c, _t(c, 0, 0, 0), [Vector2(0.505, 0.046), Vector2(0.500, 0.054), Vector2(0.474, 0.054), Vector2(0.470, 0.046)], _m(c, "luz"), Color.WHITE, 40)
	_cyl(c, 0, 0.044, 0, 0.468, 0.462, 0.011, borr, _cl("#23262c"), 40)
	_cyl(c, 0, 0.0545, 0, 0.40, 0.40, 0.0015, borr, cor, 40)
	_cyl(c, 0, 0.0555, 0, 0.30, 0.30, 0.0012, borr, _cl("#23262c"), 36)
	c.casa.letters(_t(c, 0, 0.0573, 0.13) * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), str(n + 1), 0.25, Color("#f4ecdc"))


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


static func _aro(u: float, v: float, seat: float) -> Vector3:
	var a := u * 1.12
	var r := 0.225 + v * 0.030
	return Vector3(sin(a) * r, seat + lerpf(0.02, 0.415 - 0.085 * pow(absf(u), 3.0), v), -cos(a) * r + 0.012)


## Peça no cabide: ombro caído, corpo com pregas e barra solta.
static func _cabide(c: Dictionary, x: float, y: float, z: float, h: float, cor: Color, yaw := 0.0) -> void:
	var xf := _t(c, x, y, z, yaw + PI * 0.5)
	var rng: RandomNumberGenerator = c.rng
	var fase := rng.randf() * 9.0
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	const N := 20
	for k in 7:
		var v := k / 6.0
		var hw := lerpf(0.035, 0.205, smoothstep(0.0, 0.16, v)) * (1.0 + 0.05 * v)
		for i in N:
			var a := TAU * i / N
			var pr := 0.007 * sin(a * 5.0 + fase) * v
			p.append(xf * Vector3(cos(a) * hw, -0.075 - v * h + 0.045 * (1.0 - smoothstep(0.0, 0.16, v)), sin(a) * (0.021 + pr)))
			cols.append(_pc(cor, ALGODAO, 0.62 + 0.38 * absf(cos(a * 2.5 + fase * 0.5))))
			uvs.append(Vector2(cos(a) * hw, v * h))
	_grade(c.mb, p, 7, N, true, _pano(c), cols, uvs, 1.0)
	(c.mb as MeshBatch).tube(PackedVector3Array([xf * Vector3(0, 0.012, 0), xf * Vector3(0.012, 0.0, 0), xf * Vector3(0, -0.04, 0)]), PackedFloat32Array([0.002, 0.002, 0.002]), _s("inox"), Color.WHITE, 5)


## Roupa ou toalha dobrada: folhas com a dobra redonda virada para a frente.
static func _dobrada(c: Dictionary, xf: Transform3D, s: Vector3, cor: Color, tecido := ALGODAO) -> void:
	c = _mi(c)
	var mb: MeshBatch = c.mb
	var n := 2
	for k in n:
		mb.rbox(xf * Transform3D(Basis.IDENTITY, Vector3(0, s.y * (k + 0.5) / n, 0)), Vector3(s.x * (1.0 - 0.02 * k), s.y / n - 0.0015, s.z * (1.0 - 0.02 * k)), s.y / n * 0.45, _pano(c), _pc(cor, tecido, 0.80 + 0.2 * k), 2)


static func _sapatos(c: Dictionary, x: float, y: float, z: float, cor: Color, yaw := 0.0) -> void:
	c = _mi(c)
	for s: float in [-1, 1]:
		var xf := _t(c, x, y, z, yaw) * Transform3D(Basis(UP, s * 0.06), Vector3(s * 0.045, 0, 0))
		var p := PackedVector3Array()
		var cols := PackedColorArray()
		for q: Array in [[0.0, 0.0, 1.0], [0.0, 0.016, 1.03], [1.0, 0.020, 0.97], [1.0, 0.045, 0.90], [1.0, 0.062, 0.62], [1.0, 0.058, 0.45]]:
			for i in 16:
				var a := TAU * i / 16.0
				var f := cos(a)
				var ponta := maxf(0.0, f)
				p.append(xf * Vector3(sin(a) * 0.041 * (1.0 - 0.15 * (1.0 - ponta)) * float(q[2]), float(q[1]) + (0.030 * maxf(0.0, -f) if float(q[1]) > 0.04 else 0.0) - (0.014 * ponta if float(q[1]) > 0.05 else 0.0), f * 0.128 * (float(q[2]) if f < 0.0 else 1.0 - (1.0 - float(q[2])) * 1.5)))
				cols.append(_cl("#efeae0") if q[0] == 0.0 else cor.srgb_to_linear())
		_grade(c.mb, p, 6, 16, true, _s({"p": "couro", "a": "#ffffff", "r": 0.5}), cols, PackedVector2Array(), 1.0)


static func _concha(u: float, v: float, face: float) -> Vector3:
	var a := (u - 0.5) * 3.45
	var hh := lerpf(0.27, 0.60, pow(maxf(0.0, cos(a * 0.92)), 1.3))
	var gomo := 0.016 * (pow(absf(sin(u * PI * 12.0)), 0.55)) if face > 0.0 else 0.006
	var r := 0.385 + v * 0.035 - face * (0.028 + gomo)
	return Vector3(sin(a) * r, 0.25 + hh * v, -cos(a) * (r - 0.02))


static func _faca(c: Dictionary, xf: Transform3D) -> void:
	c = _mi(c)
	(c.mb as MeshBatch).extrude(xf * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.002, 0)), PackedVector2Array([Vector2(-0.018, -0.02), Vector2(0.016, -0.02), Vector2(0.016, 0.12), Vector2(0.008, 0.16), Vector2(-0.004, 0.185), Vector2(-0.018, 0.12)]), 0.0018, _s("inox"))
	(c.mb as MeshBatch).rbox(xf * Transform3D(Basis.IDENTITY, Vector3(0.004, 0.008, 0.075)), Vector3(0.024, 0.016, 0.115), 0.006, _s("metal_preto"), Color.WHITE, 2)


static func _torradeira(c: Dictionary, xf: Transform3D) -> void:
	c = _mi(c)
	var mb: MeshBatch = c.mb
	var pint := _s({"p": "liso", "a": "#c8492f", "r": 0.22, "bump": 0, "v": 0.1})
	mb.rbox(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.112, 0)), Vector3(0.20, 0.185, 0.30), 0.045, pint, Color.WHITE, 4)
	mb.rbox(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.018, 0)), Vector3(0.19, 0.022, 0.29), 0.006, _s("metal_preto"), Color.WHITE, 1)
	mb.rbox(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.203, 0)), Vector3(0.115, 0.006, 0.23), 0.0025, _s("inox"), Color.WHITE, 1)
	for s: float in [-0.026, 0.026]:
		mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(s, 0.2065, 0)), Vector3(0.026, 0.0015, 0.19), _s("metal_preto"))
	mb.rbox(xf * Transform3D(Basis.IDENTITY, Vector3(-0.026, 0.218, 0)), Vector3(0.014, 0.05, 0.10), 0.006, _s({"p": "couro", "a": "#b9803c", "r": 0.9}), Color.WHITE, 2)
	mb.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0.1505)), Vector3(0.006, 0.09, 0.002), _s("metal_preto"))
	mb.rbox(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.145, 0.160)), Vector3(0.036, 0.014, 0.022), 0.005, _s("metal_preto"), Color.WHITE, 2)
	mb.cyl(xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.045, 0.06, 0.148)), 0.013, 0.011, 0.014, _s("inox"), Color.WHITE, 14)


## Pano dobrado sobre uma barra: a origem é a barra, a frente é +z.
static func _pano_pendurado(c: Dictionary, xf: Transform3D, w: float, h: float, cor: Color, tecido: int) -> void:
	var rng: RandomNumberGenerator = c.rng
	var fase := rng.randf() * 9.0
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	const N := 17
	var cam: Array = [Vector2(-h * 0.55, -0.006), Vector2(-h * 0.25, -0.006), Vector2(-0.01, -0.006), Vector2(0.008, 0.0), Vector2(-0.01, 0.012), Vector2(-h * 0.2, 0.015), Vector2(-h * 0.5, 0.017), Vector2(-h * 0.8, 0.019), Vector2(-h, 0.020)]
	var comp := 0.0
	for k in cam.size():
		var q: Vector2 = cam[k]
		if k > 0:
			comp += q.distance_to(cam[k - 1])
		var solto := clampf(-q.x / h, 0.0, 1.0)
		for i in N:
			var u := float(i) / (N - 1) - 0.5
			var onda := sin(u * 17.0 + fase + solto * 0.8) * 0.010 * solto
			p.append(xf * Vector3(u * w * (1.0 - 0.06 * solto * sin(fase)), q.x - 0.006 * absf(u) * sin(fase * 2.0), q.y + maxf(onda, -0.004) * (1.0 if q.y > 0.0 else 0.3)))
			cols.append(_pc(cor, tecido, clampf(0.86 + onda * 16.0, 0.6, 1.0)))
			uvs.append(Vector2(u * w, comp))
	_grade(c.mb, p, cam.size(), N, false, _pano(c), cols, uvs, -1.0)


## Cesto de vime com roupa amontoada.
static func _cesto(c: Dictionary, xf: Transform3D, w: float, d: float, h: float) -> void:
	var rng: RandomNumberGenerator = c.rng
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	const NN := 44
	for k in 8:
		var v := k / 7.0
		var pl := _contorno(w * lerpf(0.44, 0.5, v), d * lerpf(0.43, 0.5, v), 0.07, 8, 8)
		for i in pl.size():
			var tr := 0.0035 * (1.0 if (i / 2 + k) % 2 == 0 else -1.0)
			p.append(xf * Vector3(pl[i].x * (1.0 + tr * 5.0), h * v, pl[i].y * (1.0 + tr * 5.0)))
			cols.append(Color.WHITE * (0.95 if tr > 0.0 else 0.62))
	_grade(c.mb, p, 8, 44, true, _s("palha"), cols, PackedVector2Array(), -1.0)
	var pl2 := _contorno(w * 0.505, d * 0.505, 0.07, 8, 8)
	var aro := PackedVector3Array()
	var rr := PackedFloat32Array()
	for i in pl2.size() + 1:
		aro.append(xf * Vector3(pl2[i % pl2.size()].x, h, pl2[i % pl2.size()].y))
		rr.append(0.010)
	(c.mb as MeshBatch).tube(aro, rr, _s("palha"), Color(0.8, 0.8, 0.8), 6)
	for k in 5:
		_trouxa(c, xf * Transform3D(Basis(UP, rng.randf() * TAU), Vector3((k % 3 - 1) * w * 0.25, h - 0.015, (k / 3 - 0.4) * d * 0.35)), rng.randf_range(0.10, 0.14), Color(ROUPAS[(k * 3 + 1) % 10]).lerp(Color("#b8ab98"), 0.25))


## Pano amontoado: monte baixo cheio de dobra, que cai pela borda.
static func _trouxa(c: Dictionary, xf: Transform3D, r: float, cor: Color, alto := 0.55) -> void:
	var n := FastNoiseLite.new()
	n.seed = (c.rng as RandomNumberGenerator).randi()
	n.frequency = 1.0
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for k in 9:
		var v := k / 8.0
		for i in 22:
			var a := TAU * i / 22.0
			var d := Vector3(cos(a), 0, sin(a))
			var rug := absf(n.get_noise_3d(d.x * 3.2 + v * 2.0, d.z * 3.2, v * 3.0))
			var rr := r * (1.0 - v) * (0.86 + 0.5 * rug + 0.10 * sin(a * 3.0 + v * 4.0))
			p.append(xf * Vector3(d.x * rr, r * alto * sqrt(v) * (0.55 + 1.5 * rug), d.z * rr))
			cols.append(_pc(cor, ALGODAO, clampf(0.45 + 1.6 * rug + 0.25 * v, 0.4, 1.0)))
			uvs.append(Vector2(d.x, d.z) * rr)
	_grade(c.mb, p, 9, 22, true, _pano(c), cols, uvs, -1.0)


## Assento em fatia de arco, estufado, com vivo na beirada de cima.
static func _coxim_arco(c: Dictionary, a: float, abre: float, r0: float, r1: float, y0: float, y1: float, cor: Color) -> void:
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var rm := (r0 + r1) * 0.5
	var pl := _contorno(abre * rm * 0.5, (r1 - r0) * 0.5, 0.04, 6, 4)
	var hm := minf(abre * rm * 0.5, (r1 - r0) * 0.5)
	var ycost := lerpf(y0, y1, 0.70)
	for q: Array in [[0.0, y0, 0.45], [0.0, ycost, 0.75], [0.04, lerpf(ycost, y1, 0.45), 0.9], [0.14, lerpf(ycost, y1, 0.8), 1.0], [0.4, y1, 1.0], [0.96, y1 - 0.008, 1.0]]:
		for v: Vector2 in pl:
			var k := 1.0 - float(q[0]) * hm / maxf(absf(v.x), absf(v.y) * 1.0)
			var u := Vector2(signf(v.x) * maxf(0.0, absf(v.x) - float(q[0]) * hm), signf(v.y) * maxf(0.0, absf(v.y) - float(q[0]) * hm))
			var ang := a + u.x / rm
			var r := rm + u.y
			p.append(_t(c, sin(ang) * r, q[1], cos(ang) * r).origin)
			cols.append(_pc(cor, LINHO, q[2]))
			uvs.append(u)
	_grade(c.mb, p, 6, pl.size(), true, _pano(c), cols, uvs, -1.0)
	var pts: Array = []
	for i in pl.size() + 1:
		var v: Vector2 = pl[i % pl.size()]
		pts.append(Vector3(sin(a + v.x / rm) * (rm + v.y), ycost, cos(a + v.x / rm) * (rm + v.y)))
	_fio(c, pts, 0.0055, cor.darkened(0.14), LINHO, 0.95)


## Objetos presos na parede (usados por House._decor). A origem é a face da parede e a frente é +z.
static func decor(c: Dictionary, tipo: String, cor := "") -> void:
	var mb: MeshBatch = c.mb
	var rng: RandomNumberGenerator = c.rng
	var lat := Mats.surface("latao_escovado", 1)
	var mad := Mats.surface("mesa_carvalho", 1)
	var preto := Mats.surface("metal_preto", 1)
	var liso := Mats.surface({"p": "liso", "a": "#ffffff", "r": 0.4, "bump": 0, "v": 0.1}, 1)
	match tipo:
		"quadro": _quadro(c)
		"placa":
			var claro: bool = cor.begins_with("!")
			_placa(c, _t(c, 0, 1.75 if c.room == "W" else 2.25, 0.012), cor.trim_prefix("!"), Color("#d8cdb6") if claro else Color("#1f5a55"), Color("#a13c2a") if claro else Color("#f0e6d0"), 0.10 + 0.058 * cor.length(), 0.085)
		"no_ar":
			# caixa de luz do estúdio
			mb.rbox(_t(c, 0, 2.42, 0.045), Vector3(0.50, 0.19, 0.09), 0.012, preto, Color.WHITE, 2)
			mb.rbox(_t(c, 0, 2.42, 0.0905), Vector3(0.455, 0.145, 0.008), 0.004, _glow("#e0261e", 1.5, 1), Color.WHITE, 1)
			c.casa.letters(_t(c, 0, 2.42, 0.0955), "NO AR", 0.105, Color("#fff4ea"))
		"split":
			var br := Mats.surface({"p": "liso", "a": "#f3f1ea", "r": 0.32, "bump": 0, "v": 0.1}, 1)
			mb.rbox(_t(c, 0, 2.50, 0.105), Vector3(0.92, 0.285, 0.205), 0.045, br, Color.WHITE, 3)
			mb.box(_t(c, 0, 2.39, 0.190, 0, 0.55), Vector3(0.80, 0.055, 0.004), preto)
			for k in 2:
				mb.rbox(_t(c, 0, 2.402 - k * 0.026, 0.196 - k * 0.018, 0, 0.75), Vector3(0.80, 0.006, 0.034), 0.002, br, Color(0.92, 0.92, 0.92), 1)
			mb.box(_t(c, 0, 2.462, 0.2082), Vector3(0.88, 0.0025, 0.001), preto)
			mb.box(_t(c, 0.36, 2.49, 0.2085), Vector3(0.030, 0.010, 0.001), _glow("#7fe0a0", 1.0, 1))
		"escuta":
			# caixa da voz da produção: alto-falante, microfone e luz de atenção
			mb.rbox(_t(c, 0, 2.30, 0.030), Vector3(0.20, 0.29, 0.060), 0.016, preto, Color.WHITE, 2)
			var fa := _t(c, 0, 2.27, 0.060) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
			_torno(c, fa, [Vector2(0.076, 0.0), Vector2(0.074, 0.006), Vector2(0.066, 0.005), Vector2(0.050, -0.012), Vector2(0.024, -0.016), Vector2(0.020, -0.006), Vector2(0.001, -0.002)], Mats.surface("metal_grafite", 1), Color.WHITE, 28)
			mb.box(_t(c, 0, 2.40, 0.0605), Vector3(0.090, 0.012, 0.001), _glow("#ffb02e", 1.4, 1))
			mb.tube(PackedVector3Array([_t(c, 0, 2.155, 0.030).origin, _t(c, 0, 2.10, 0.045).origin, _t(c, 0, 2.06, 0.085).origin]), PackedFloat32Array([0.005, 0.005, 0.005]), preto, Color.WHITE, 6)
			mb.sphere(_t(c, 0, 2.05, 0.095), Vector3(0.016, 0.016, 0.022), Mats.surface("metal_grafite", 1), Color.WHITE, 6, 10)
		"monitores":
			# parede de monitores da produção: seis câmeras da casa em telas pequenas
			mb.rbox(_t(c, 0, 1.55, 0.025), Vector3(1.30, 0.84, 0.05), 0.010, preto, Color.WHITE, 1)
			for k in 6:
				var mx := -0.42 + (k % 3) * 0.42
				var my := 1.355 + (k / 3) * 0.39
				mb.rbox(_t(c, mx, my, 0.062), Vector3(0.395, 0.360, 0.05), 0.014, Mats.surface("metal_grafite", 1), Color.WHITE, 2)
				mb.box(_t(c, mx, my + 0.018, 0.0885), Vector3(0.345, 0.262, 0.001), _glow("#18303a", 0.55, 1))
				var tela := _glow("#5fb0b4", 0.55, 1)
				var tela2 := _glow("#2f5f68", 0.50, 1)
				# planta da imagem: chão em perspectiva, parede, móvel e uma pessoa em alguns
				mb.box(_t(c, mx, my - 0.066, 0.0892), Vector3(0.345, 0.094, 0.0004), tela2)
				mb.box(_t(c, mx - 0.09 + 0.05 * (k % 3), my - 0.036, 0.0895), Vector3(0.13 - 0.02 * (k % 2), 0.055, 0.0004), tela)
				if k % 2 == 0:
					mb.rbox(_t(c, mx + 0.07, my - 0.010, 0.0896), Vector3(0.034, 0.085, 0.0010), 0.0004, tela, Color.WHITE, 1)
					mb.cyl(_t(c, mx + 0.07, my + 0.050, 0.0892) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.015, 0.015, 0.0008, tela, Color.WHITE, 12)
				mb.box(_t(c, mx - 0.145, my + 0.125, 0.0897), Vector3(0.018, 0.010, 0.0004), _glow("#ff3a30", 1.6, 1))
				mb.box(_t(c, mx + 0.150, my - 0.150, 0.0885), Vector3(0.014, 0.006, 0.001), _glow("#7fe0a0", 1.0, 1))
		"tv":
			mb.rbox(_t(c, 0, 1.62, 0.030), Vector3(1.24, 0.72, 0.050), 0.010, preto, Color.WHITE, 2)
			c.casa.tv(_t(c, 0, 1.62, 0.0565), Vector2(1.19, 0.67))
		"escala":
			mb.rbox(_t(c, 0, 1.60, 0.012), Vector3(1.06, 0.76, 0.022), 0.006, Mats.surface("aluminio", 1), Color.WHITE, 1)
			mb.box(_t(c, 0, 1.60, 0.0236), Vector3(1.01, 0.71, 0.001), liso, _cl("#f5f4ee"))
			c.casa.letters(_t(c, 0, 1.885, 0.0246), "ESCALA DA SEMANA", 0.070, Color("#1f5a55"))
			var dias := ["S", "T", "Q", "Q", "S", "S", "D"]
			for k in 7:
				c.casa.letters(_t(c, -0.17 + k * 0.095, 1.80, 0.0246), dias[k], 0.050, Color("#33343c"))
			for k in 5:
				c.casa.letters(_t(c, -0.47, 1.725 - k * 0.092, 0.0246), ["louça", "banheiro", "lixo", "comida", "quintal"][k], 0.050, Color("#33343c"), false)
				mb.box(_t(c, 0, 1.772 - k * 0.092, 0.0243), Vector3(0.96, 0.0022, 0.0004), liso, _cl("#9aa0a4"))
				for q in 2:
					mb.cyl(_t(c, -0.17 + rng.randi_range(0, 6) * 0.095, 1.727 - k * 0.092, 0.024) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.020, 0.018, 0.008, liso, _cl(ROUPAS[rng.randi() % 7]), 14)
		"tabua":
			# tábua de passar pendurada e ferro no descanso
			var tb := PackedVector2Array()
			for i in 25:
				var a := PI * i / 24.0
				tb.append(Vector2(cos(a) * 0.17, 1.72 + sin(a) * 0.26))
			tb.append_array([Vector2(-0.19, 0.62), Vector2(-0.16, 0.56), Vector2(0.16, 0.56), Vector2(0.19, 0.62)])
			mb.extrude(_t(c, 0, 0, 0.045), tb, 0.030, _pano(c), _pc(Color("#4f8f92"), LISTRA), 0.006)
			for sx: float in [-1, 1]:
				mb.tube(PackedVector3Array([_t(c, sx * 0.10, 0.62, 0.035).origin, _t(c, -sx * 0.13, 1.60, 0.022).origin]), PackedFloat32Array([0.009, 0.009]), Mats.surface("aluminio", 1), Color.WHITE, 8)
			mb.rbox(_t(c, 0.46, 1.30, 0.07), Vector3(0.30, 0.020, 0.14), 0.004, mad, Color.WHITE, 1)
			mb.rbox(_t(c, 0.46, 1.330, 0.07), Vector3(0.21, 0.030, 0.10), 0.012, Mats.surface("inox", 1), Color.WHITE, 2)
			mb.rbox(_t(c, 0.45, 1.362, 0.07), Vector3(0.17, 0.040, 0.075), 0.018, liso, _cl("#2f7f7a"), 3)
			mb.tube(PackedVector3Array([_t(c, 0.38, 1.38, 0.07).origin, _t(c, 0.40, 1.43, 0.07).origin, _t(c, 0.50, 1.43, 0.07).origin, _t(c, 0.53, 1.375, 0.07).origin]), PackedFloat32Array([0.011, 0.012, 0.012, 0.010]), preto, Color.WHITE, 8)
		"cestos":
			for k in 2:      # clara e escura
				var xf := _t(c, -0.21 + k * 0.42, 0, 0.21)
				_cesto(c, xf, 0.36, 0.34, 0.52)
				_trouxa(c, xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.47, 0)), 0.15, Color(["#efe6d4", "#3a4a66"][k]))
		"treino":
			# kettlebells, bola e rolo encostados na parede
			for k in 4:
				var r := 0.075 + k * 0.012
				var kx := -0.55 + k * 0.24
				mb.sphere(_t(c, kx, r * 0.96, 0.16), Vector3(r, r * 0.96, r), liso, _cl(["#e8743a", "#2b2d33", "#e8743a", "#2b2d33"][k]), 10, 18)
				mb.tube(PackedVector3Array([_t(c, kx - r * 0.62, r * 1.55, 0.16).origin, _t(c, kx - r * 0.62, r * 2.35, 0.16).origin, _t(c, kx, r * 2.75, 0.16).origin, _t(c, kx + r * 0.62, r * 2.35, 0.16).origin, _t(c, kx + r * 0.62, r * 1.55, 0.16).origin]), PackedFloat32Array([0.014, 0.014, 0.015, 0.014, 0.014]), preto, Color.WHITE, 10)
		"chevrons":
			var n := 9
			for k in n:
				var cr := _cl(["#d9573c", "#e8b04a", "#efe4cf"][k % 3])
				for sy: float in [-1, 1]:
					mb.box(_t(c, -4.4 + k * 1.1, 1.15 + sy * 0.33, 0.004 + 0.0004 * sy, 0, 0, sy * 0.72), Vector3(0.30, 1.02, 0.004), Mats.surface({"p": "reboco", "a": "#ffffff", "s": 0.6, "bump": 0.4, "r": 0.8}, 1), cr)
			c.casa.letters(_t(c, 0, 2.36, 0.006), cor, 0.62, Color("#f0e6d0"))
		"chapeus":
			var palha := Mats.surface("palha", 1)
			for q: Array in [[-0.52, 1.72, 0.21, 0.0], [0.0, 1.95, 0.24, 0.3], [0.50, 1.66, 0.19, 0.8]]:
				var xf := _t(c, q[0], q[1], 0.018) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
				var r := float(q[2])
				var pr: Array = [Vector2(r, 0.004), Vector2(r * 1.01, 0.010), Vector2(r * 0.97, 0.014), Vector2(r * 0.52, 0.006), Vector2(r * 0.46, 0.010), Vector2(r * 0.43, 0.075), Vector2(r * 0.36, 0.105), Vector2(r * 0.20, 0.108), Vector2(0.001, 0.098)]
				_torno(c, xf, pr, palha, Color.WHITE * (1.0 - float(q[3]) * 0.4), 36)
				_torno(c, xf, [Vector2(r * 0.468, 0.012), Vector2(r * 0.462, 0.034)], liso, _cl(["#b8472f", "#2a5a58", "#3a2c26"][int(float(q[3]) * 3.0)]), 30)
		"tapecaria":
			# tear de parede: vara, listras tecidas e franja longa em ponta
			_hcyl(c, 0, 2.05, 0.035, 0.012, 0.86, mad)
			mb.tube(PackedVector3Array([_t(c, -0.40, 2.05, 0.035).origin, _t(c, 0, 2.26, 0.012).origin, _t(c, 0.40, 2.05, 0.035).origin]), PackedFloat32Array([0.003, 0.003, 0.003]), Mats.surface("palha", 1), Color.WHITE, 5)
			var p := PackedVector3Array()
			var cols := PackedColorArray()
			var uvs := PackedVector2Array()
			for k in 9:
				for i in 13:
					var u := i / 12.0 - 0.5
					p.append(_t(c, u * 0.72, 2.045 - k * 0.075, 0.034 + 0.006 * sin(u * 13.0 + k * 0.4)).origin)
					cols.append(_pc(Color(cor).lerp(Color("#cdbb9c"), 0.15), LISTRA, 0.95))
					uvs.append(Vector2(u * 0.72, k * 0.075))
			_grade(mb, p, 9, 13, false, _pano(c), cols, uvs, -1.0)
			for i in 37:
				var u := i / 36.0 - 0.5
				var l := 0.36 - absf(u) * 0.46
				mb.tube(PackedVector3Array([_t(c, u * 0.70, 1.45, 0.034).origin, _t(c, u * 0.70 + rng.randf_range(-0.006, 0.006), 1.45 - l * 0.5, 0.030).origin, _t(c, u * 0.70 + rng.randf_range(-0.01, 0.01), 1.45 - l, 0.026).origin]), PackedFloat32Array([0.0065, 0.006, 0.004]), _pano(c), _pc(Color("#e2d4b8"), LA, 0.75 + 0.25 * (i % 2)), 5)
		"cabideiro":
			mb.rbox(_t(c, 0, 1.72, 0.012), Vector3(0.92, 0.10, 0.022), 0.006, mad, Color.WHITE, 1)
			for k in 4:
				var x := -0.345 + k * 0.23
				mb.tube(PackedVector3Array([_t(c, x, 1.735, 0.02).origin, _t(c, x, 1.725, 0.065).origin, _t(c, x, 1.755, 0.085).origin]), PackedFloat32Array([0.007, 0.006, 0.006]), lat, Color.WHITE, 8)
				if k == 1:
					continue
				var cc := Color(["#c9583f", "", "#e2d6c0", "#3f6f73"][k])
				_pendurado(c, _t(c, x, 1.715, 0.062), [0.24, 0.0, 0.28, 0.22][k], [0.85, 0.0, 0.70, 0.95][k], cc, LA if k == 2 else ALGODAO)
		"prateleira":
			for y: float in [1.62, 1.98]:
				mb.rbox(_t(c, 0, y, 0.10), Vector3(0.95, 0.024, 0.19), 0.004, mad, Color.WHITE, 1)
				for s: float in [-0.36, 0.36]:
					mb.tube(PackedVector3Array([_t(c, s, y - 0.10, 0.008).origin, _t(c, s, y - 0.012, 0.012).origin, _t(c, s, y - 0.012, 0.165).origin]), PackedFloat32Array([0.006, 0.006, 0.006]), lat, Color.WHITE, 6)
			if c.room == "V":
				for k in 6:
					_bottle(c, -0.38 + k * 0.10, 1.632, 0.10, [_cl("#6a4aa8"), _cl("#cfe0ea"), _cl("#4b86d0")][k % 3], 0.25, 36 + k % 3)
				for k in 3:
					_dobrada(c, _t(c, 0.30, 1.632 + k * 0.05, 0.10), Vector3(0.26, 0.048, 0.16), Color(["#d0694e", "#efe4cf", "#5b9a9b"][k]), LA)
				_cesto(c, _t(c, -0.20, 1.992, 0.10), 0.38, 0.17, 0.13)
			else:
				_books(c, -0.45, 1.632, 0.10, 0.36)
				_torno(c, _t(c, 0.10, 1.632, 0.10), [Vector2(0.001, 0.0), Vector2(0.040, 0.0), Vector2(0.062, 0.04), Vector2(0.050, 0.10), Vector2(0.026, 0.14), Vector2(0.030, 0.17), Vector2(0.024, 0.17)], Mats.surface("vaso_ceramica", 1), Color(2.2, 1.3, 0.9), 22)
				for k in 3:     # porta-retratos
					var x := 0.25 + k * 0.085
					mb.rbox(_t(c, x, 1.70 + 0.01 * k, 0.07 + 0.02 * k, 0.2, -0.12), Vector3(0.10, 0.13, 0.010), 0.003, lat if k % 2 else preto, Color.WHITE, 1)
					mb.box(_t(c, x + 0.001, 1.70 + 0.01 * k, 0.0765 + 0.02 * k, 0.2, -0.12), Vector3(0.078, 0.108, 0.001), liso, _cl(["#d8b48c", "#8fb0b0", "#c88a6a"][k]))
				_torno(c, _t(c, -0.30, 1.992, 0.10), [Vector2(0.001, 0.0), Vector2(0.055, 0.0), Vector2(0.065, 0.09), Vector2(0.069, 0.10), Vector2(0.060, 0.10), Vector2(0.001, 0.088)], Mats.surface("vaso_ceramica", 1), Color(1.1, 1.8, 1.8), 22)
				Plants.trail(mb, _t(c, -0.30, 2.08, 0.10), rng)
				_books(c, 0.02, 1.992, 0.10, 0.26)
				_torno(c, _t(c, 0.40, 1.992, 0.10), [Vector2(0.001, 0.0), Vector2(0.036, 0.0), Vector2(0.038, 0.09), Vector2(0.036, 0.092), Vector2(0.001, 0.086)], liso, _cl("#e8dcc4"), 20)
		"relogio":
			var xf := _t(c, 0, 2.05, 0.0) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
			_torno(c, xf, [Vector2(0.165, 0.0), Vector2(0.168, 0.030), Vector2(0.162, 0.038), Vector2(0.152, 0.034), Vector2(0.150, 0.022)], preto, Color.WHITE, 40)
			_torno(c, xf, [Vector2(0.151, 0.022), Vector2(0.001, 0.022)], liso, _cl("#f2ece0"), 36)
			for k in 12:
				var a := TAU * k / 12.0
				mb.box(_t(c, sin(a) * 0.128, 2.05 + cos(a) * 0.128, 0.023, 0.0, 0.0, -a), Vector3(0.006 if k % 3 else 0.010, 0.022, 0.001), preto)
			mb.box(_t(c, 0.030, 2.076, 0.025, 0.0, 0.0, -0.85), Vector3(0.009, 0.080, 0.002), preto)
			mb.box(_t(c, -0.020, 2.106, 0.027, 0.0, 0.0, 0.18), Vector3(0.006, 0.118, 0.002), preto)
			_torno(c, xf, [Vector2(0.009, 0.024), Vector2(0.009, 0.031), Vector2(0.001, 0.032)], lat, Color.WHITE, 12)
		"lousa":
			for s: float in [-1, 1]:
				mb.rbox(_t(c, s * 0.41, 1.66, 0.014), Vector3(0.035, 1.10, 0.028), 0.005, mad, Color.WHITE, 1)
				mb.rbox(_t(c, 0, 1.66 + s * 0.535, 0.014), Vector3(0.785, 0.035, 0.028), 0.005, mad, Color.WHITE, 1)
			mb.box(_t(c, 0, 1.66, 0.008), Vector3(0.79, 1.04, 0.010), Mats.surface({"p": "cimento", "a": "#262b29", "r": 0.92}, 1))
			mb.rbox(_t(c, 0, 1.105, 0.045), Vector3(0.60, 0.012, 0.06), 0.003, mad, Color.WHITE, 1)
			for k in 3:
				mb.cyl(_t(c, -0.15 + k * 0.07, 1.117, 0.045) * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), 0.005, 0.005, 0.045, liso, _cl(["#f4f0e6", "#f0c24a", "#e58a9a"][k]), 8)
			c.casa.letters(_t(c, 0, 2.06, 0.016), "HOJE NA COZINHA", 0.085, Color("#f0c24a"))
			var y := 1.92
			for q: Array in [["VIP", "#8fd0c4"], ["filé, salada, vinho", "#efeae0"], ["BÁSICO", "#e58a7a"], ["arroz, feijão, ovo", "#efeae0"], ["louça: quem comeu lava!", "#cfc8ba"]]:
				var tit: bool = str(q[0]) == str(q[0]).to_upper()
				y -= 0.045 if tit else 0.0
				c.casa.letters(_t(c, 0, y, 0.016), q[0], 0.095 if tit else 0.068, Color(str(q[1])))
				y -= 0.115 if tit else 0.10


## Roupão ou toalha num gancho: franze no alto e abre em pregas até a barra.
static func _pendurado(c: Dictionary, xf: Transform3D, w: float, h: float, cor: Color, tecido: int) -> void:
	var fase := (c.rng as RandomNumberGenerator).randf() * 9.0
	var p := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	const N := 28
	for k in 11:
		var v := k / 10.0
		var larg := w * 0.5 * lerpf(0.12, 1.0, pow(smoothstep(0.0, 0.75, v), 0.7))
		for i in N:
			var a := TAU * i / N
			var pr := 1.0 + 0.55 * sin(a * 7.0 + fase) * smoothstep(0.0, 0.3, v)
			p.append(xf * Vector3(cos(a) * larg, 0.012 - v * h - 0.02 * sin(a * 2.0 + fase) * v, maxf(sin(a) * 0.036 * pr, -0.045) * lerpf(0.5, 1.0, v)))
			cols.append(_pc(cor, tecido, clampf(0.72 + 0.32 * sin(a * 7.0 + fase), 0.45, 1.0)))
			uvs.append(Vector2(cos(a) * larg, v * h))
	_grade(c.mb, p, 11, N, true, _pano(c), cols, uvs, 1.0)
