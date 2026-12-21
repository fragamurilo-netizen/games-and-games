class_name Furniture
extends RefCounted
## Geometria dos móveis. Cada "forma" de data/moveis.json tem uma função aqui que desenha o móvel
## no MeshBatch do escritório, no espaço do móvel (frente = +z, chão = y 0), com os materiais da
## receita (papéis "tampo", "cadeira"...). Nada de malha importada: tudo sai de caixas arredondadas,
## cilindros e perfis, com os pequenos objetos de uso (monitor, caneca, papel, livros) que fazem um
## escritório parecer habitado. Os detalhes variam por móvel com uma semente da posição.

const UP := Vector3.UP
const Identity = preload("res://scripts/office/office_identity.gd")
const WALL_FORMS := ["quadro_parede", "tv_parede", "logo_parede", "quadro_branco"]

static var _leaf_cache: Dictionary = {}


static func build(mb: MeshBatch, f: Dictionary, ctx: Dictionary) -> void:
	var forma: String = f.get("forma", "")
	var xf: Transform3D = f["xf"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%.2f|%.2f" % [forma, xf.origin.x, xf.origin.z])
	var c := {"mb": mb, "f": f, "xf": xf, "rng": rng, "h": float(ctx.get("altura", 3.0)), "ctx": ctx}
	if f.get("recipe", "") == "carro":
		var car := preload("res://scripts/home/home_car.gd").new()
		car.build(xf)
		var parent: Node3D = ctx.get("home_car_parent")
		if parent != null:
			parent.add_child(car)
			ctx["home_car"] = car
		else:
			car.bake_into(mb)
			car.free()
		return
	match forma:
		"estacao": _estacao(c, false)
		"baia": _estacao(c, true)
		"mesa_diretor": _mesa_diretor(c)
		"mesa_reuniao": _mesa_reuniao(c)
		"sofa": _sofa(c, 3)
		"poltrona": _poltrona(c)
		"puff": _puff(c)
		"mesa_centro": _mesa_centro(c)
		"estante": _estante(c)
		"frigobar": _frigobar(c)
		"planta": _planta(c, 1.0)
		"planta_mesa": _planta(c, 0.35)
		"tapete": _tapete(c)
		"quadro_parede": _quadro_parede(c)
		"tv_parede": _tv_parede(c)
		"logo_parede": _logo_parede(c)
		"quadro_branco": _quadro_branco(c, false)
		"quadro_branco_pe": _quadro_branco(c, true)
		"aparador": _aparador(c)
		"rack_servidor": _rack_servidor(c)
		"arquivo": _arquivo(c)
		"bancada_pia": _bancada_pia(c)
		"cabine": _cabine(c)
		"balcao_recepcao": _balcao_recepcao(c)
		"sinuca": _sinuca(c)
		"rack_tv": _rack_tv(c)
		"bancada_copa": _bancada_copa(c)
		"geladeira": _geladeira(c)
		"mesa_redonda": _mesa_redonda(c)
		"bebedouro": _bebedouro(c)
		"impressora": _impressora(c)
		"armario_baixo": _armario_baixo(c)
		"coluna": _coluna(c)
		"arvore": _arvore(c)
		"jardineira": _jardineira(c)
		"fliperama": _fliperama(c)
		"cesta": _cesta(c)
		"luminaria_pendente": _pendente(c)
		"caixas": _caixas(c)
		_:
			push_warning("forma de móvel sem desenho: " + forma)


# ------------------------------------------------------------------ móvel feito só de dados

static func _caixas(c: Dictionary) -> void:
	if c.f.get("recipe") == "chuveiro":
		# A cabine completa, com fechamento opaco, vem de HomeShower.
		return
	if c.f.get("recipe") == "vaso_sanitario":
		_vaso_casa(c)
		return
	## Móvel simples descrito na receita: "caixas" = [[x, y, z, larg, alt, prof, papel], ...].
	## Serve para pôr objetos novos (casa, carro, cama) no jogo sem código; a frente de arte pode
	## trocar depois por uma forma desenhada.
	var def: Dictionary = (c["f"] as Dictionary)["def"]
	for b: Array in def.get("caixas", []):
		if b.size() < 7:
			continue
		var size := Vector3(float(b[3]), float(b[4]), float(b[5]))
		var r := minf(0.03, minf(size.x, minf(size.y, size.z)) * 0.2)
		_rbox(c, float(b[0]), float(b[1]), float(b[2]), size, r, _m(c, str(b[6])))


# ------------------------------------------------------------------ utilidades

static func _t(c: Dictionary, x: float, y: float, z: float, yaw := 0.0, pitch := 0.0, roll := 0.0) -> Transform3D:
	var b := Basis(UP, yaw)
	if pitch != 0.0:
		b = b * Basis(Vector3.RIGHT, pitch)
	if roll != 0.0:
		b = b * Basis(Vector3.BACK, roll)
	return (c["xf"] as Transform3D) * Transform3D(b, Vector3(x, y, z))


static func _m(c: Dictionary, role: String, fallback := "mesa_branca") -> Material:
	var mats: Dictionary = (c["f"] as Dictionary).get("mat", {})
	return Mats.surface(mats.get(role, fallback), 1 if c.f.get("forma", "") in WALL_FORMS else 0)


static func _s(name: Variant) -> Material:
	return Mats.surface(name)


static func _box(c: Dictionary, x: float, y: float, z: float, size: Vector3, mat: Material, col := Color.WHITE, yaw := 0.0) -> void:
	(c["mb"] as MeshBatch).box(_t(c, x, y, z, yaw), size, mat, col)


static func _rbox(c: Dictionary, x: float, y: float, z: float, size: Vector3, r: float, mat: Material, col := Color.WHITE, yaw := 0.0, pitch := 0.0) -> void:
	(c["mb"] as MeshBatch).rbox(_t(c, x, y, z, yaw, pitch), size, r, mat, col)


static func _cyl(c: Dictionary, x: float, y: float, z: float, r0: float, r1: float, h: float, mat: Material, col := Color.WHITE, segs := 14) -> void:
	(c["mb"] as MeshBatch).cyl(_t(c, x, y, z), r0, r1, h, mat, col, segs)


static func _hcyl(c: Dictionary, x: float, y: float, z: float, r: float, length: float, mat: Material, along_x := true, col := Color.WHITE) -> void:
	## Cilindro deitado, centrado em (x, y, z).
	var b := Basis(Vector3.BACK, -PI * 0.5) if along_x else Basis(Vector3.RIGHT, PI * 0.5)
	var o := Vector3(x, y, z) - (b * Vector3(0, length * 0.5, 0))
	(c["mb"] as MeshBatch).cyl((c["xf"] as Transform3D) * Transform3D(b, o), r, r, length, mat, col, 12)


static func _vagas(c: Dictionary, prefix := "") -> Array:
	var out: Array = []
	for v: Dictionary in ((c["f"] as Dictionary)["def"] as Dictionary).get("vagas", []):
		if prefix == "" or str(v.get("tag", "")).begins_with(prefix):
			out.append(v)
	return out


static func _tint(rng: RandomNumberGenerator, base: Color, amount := 0.08) -> Color:
	return Color(clampf(base.r + rng.randf_range(-amount, amount), 0, 1), clampf(base.g + rng.randf_range(-amount, amount), 0, 1), clampf(base.b + rng.randf_range(-amount, amount), 0, 1))


# ------------------------------------------------------------------ cadeiras

static func _seat_part(c: Dictionary, v: Dictionary) -> Dictionary:
	var pos := Vector3(v.p[0], 0, v.p[1])
	var away := Basis(Vector3.UP, _yaw_for(v)) * Vector3.FORWARD * 0.14
	return _part(c, "chair", pos, away, 0.12)


static func _office_chair(c: Dictionary, x: float, z: float, yaw: float, fab: Material, exec := false) -> void:
	## Cadeira giratória. Pessoa olhando para -z local (encosto em +z). yaw gira no espaço do móvel.
	var mb: MeshBatch = c["mb"]
	var metal := _s("metal_preto")
	var base := (c["xf"] as Transform3D) * Transform3D(Basis(UP, yaw), Vector3(x, 0, z + 0.04))
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		var d := Vector3(sin(a), 0, cos(a))
		mb.box(base * Transform3D(Basis(UP, a) * Basis(Vector3.RIGHT, 0.12), d * 0.15 + Vector3(0, 0.085, 0)), Vector3(0.045, 0.03, 0.3), metal)
		mb.sphere(base * Transform3D(Basis.IDENTITY, d * 0.29 + Vector3(0, 0.03, 0)), Vector3(0.028, 0.028, 0.028), metal, Color.WHITE, 4, 8)
	mb.cyl(base * Transform3D(Basis.IDENTITY, Vector3(0, 0.08, 0)), 0.045, 0.03, 0.08, metal)
	mb.cyl(base * Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0)), 0.024, 0.024, 0.3, _s("aluminio"))
	mb.box(base * Transform3D(Basis.IDENTITY, Vector3(0, 0.42, 0)), Vector3(0.3, 0.04, 0.3), metal)
	mb.rbox(base * Transform3D(Basis.IDENTITY, Vector3(0, 0.475, 0)), Vector3(0.5, 0.085, 0.48), 0.035, fab, Color.WHITE, 3)
	var back_h := 0.72 if exec else 0.5
	mb.box(base * Transform3D(Basis(Vector3.RIGHT, -0.08), Vector3(0, 0.56, 0.25)), Vector3(0.06, 0.22, 0.03), metal)
	mb.rbox(base * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.58 + back_h * 0.5, 0.27)), Vector3(0.46, back_h, 0.075), 0.035, fab, Color.WHITE, 3)
	if exec:
		mb.rbox(base * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.6 + back_h + 0.08, 0.31)), Vector3(0.28, 0.14, 0.07), 0.03, fab, Color.WHITE, 3)
	for sx: float in [-0.27, 0.27]:
		mb.box(base * Transform3D(Basis.IDENTITY, Vector3(sx, 0.56, 0.05)), Vector3(0.03, 0.18, 0.04), metal)
		mb.rbox(base * Transform3D(Basis.IDENTITY, Vector3(sx, 0.66, 0.02)), Vector3(0.065, 0.035, 0.26), 0.014, metal)


static func _side_chair(c: Dictionary, x: float, z: float, yaw: float, fab: Material, frame: Material, wood := false) -> void:
	## Cadeira fixa de quatro pés (reunião, visita, refeitório). Encosto em +z local.
	var mb: MeshBatch = c["mb"]
	var base := (c["xf"] as Transform3D) * Transform3D(Basis(UP, yaw), Vector3(x, 0, z + 0.05))
	var leg_r := 0.018 if not wood else 0.022
	for lx: float in [-0.2, 0.2]:
		for lz: float in [-0.19, 0.19]:
			mb.cyl(base * Transform3D(Basis.IDENTITY, Vector3(lx, 0, lz)), leg_r, leg_r * 0.8, 0.44, frame, Color.WHITE, 8)
	mb.rbox(base * Transform3D(Basis.IDENTITY, Vector3(0, 0.46, 0)), Vector3(0.46, 0.06, 0.44), 0.025, fab, Color.WHITE, 2)
	for lx: float in [-0.2, 0.2]:
		mb.cyl(base * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(lx, 0.46, 0.2)), leg_r, leg_r, 0.42, frame, Color.WHITE, 8)
	mb.rbox(base * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.78, 0.24)), Vector3(0.46, 0.24, 0.05), 0.022, fab, Color.WHITE, 2)


static func _yaw_for(v: Dictionary) -> float:
	## Rotação da cadeira para quem senta olhando para "giro".
	return deg_to_rad(float(v.get("giro", 0)) - 180.0)


# ------------------------------------------------------------------ objetos de mesa

static func _monitor(c: Dictionary, x: float, z: float, y: float, yaw := 0.0, w := 0.6) -> void:
	var metal := _s("metal_preto")
	var b := _t(c, x, y, z, yaw)
	var mb: MeshBatch = c["mb"]
	mb.rbox(b * Transform3D(Basis.IDENTITY, Vector3(0, 0.008, 0)), Vector3(0.24, 0.016, 0.18), 0.006, metal)
	mb.box(b * Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0, 0.15, -0.04)), Vector3(0.05, 0.28, 0.025), metal)
	var hh := w * 0.56
	mb.rbox(b * Transform3D(Basis.IDENTITY, Vector3(0, 0.12 + hh * 0.5 + 0.06, -0.02)), Vector3(w, hh, 0.028), 0.008, metal)
	# Uma quad com UV por tela; o shader desenha a interface sem dezenas de peças.
	var sw := (w - 0.025) * 0.5
	var sh := (hh - 0.03) * 0.5
	var center := Vector3(0, 0.12 + hh * 0.5 + 0.065, -0.0044)
	register_interaction(c, "", b * center, b.basis, Vector2(sw, sh))
	var style := int(c.ctx.get("identity", {}).get("display", 0))
	# O monitor auxiliar recebe indicadores. Na mesa dupla o principal continua
	# com o aplicativo da empresa, inclusive ao interagir com a segunda tela.
	var desk := str(c.f.get("id", ""))
	var auxiliary := x > 0.0 if c.get("dual_monitor", false) else posmod(hash(desk), 4) == 0
	if auxiliary or desk in ["mesa_ti", "recepcao"]:
		style = 3
	_display(mb, b, center, sw, sh, style)


static func _display(mb: MeshBatch, b: Transform3D, center: Vector3, sw: float, sh: float, style: int) -> void:
	mb.quad(b * (center + Vector3(-sw, -sh, 0)), b * (center + Vector3(sw, -sh, 0)),
		b * (center + Vector3(sw, sh, 0)), b * (center + Vector3(-sw, sh, 0)),
		b.basis * Vector3.BACK, Mats.office_display(style), Color.WHITE,
		PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))


static func _laptop(c: Dictionary, x: float, z: float, y: float, yaw := 0.0) -> void:
	var mb: MeshBatch = c["mb"]
	var al := _s("aluminio")
	var b := _t(c, x, y, z, yaw)
	mb.rbox(b * Transform3D(Basis.IDENTITY, Vector3(0, 0.008, 0)), Vector3(0.33, 0.016, 0.23), 0.006, al)
	mb.box(b * Transform3D(Basis.IDENTITY, Vector3(0, 0.017, 0.02)), Vector3(0.29, 0.002, 0.1), _s("metal_preto"))
	var lid := b * Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.016, -0.11))
	mb.rbox(lid * Transform3D(Basis.IDENTITY, Vector3(0, 0.11, 0)), Vector3(0.33, 0.22, 0.008), 0.004, al)
	_display(mb, lid, Vector3(0, 0.11, 0.005), 0.15, 0.095, 3)


static func register_interaction(c: Dictionary, item: String, position: Vector3, orientation := Basis.IDENTITY, radii := Vector2.ZERO) -> void:
	var desk := str((c["f"] as Dictionary).get("id", ""))
	var context: Dictionary = c["ctx"]
	if desk != "" and context.has("desk_targets"):
		var targets: Array = context["desk_targets"]
		targets.append({"desk": desk, "item": item, "position": position, "basis": orientation, "radii": radii})


static func _part(c: Dictionary, motion: String, pivot: Vector3, travel := Vector3.ZERO, angle := 0.0) -> Dictionary:
	# O editor e as salas fora do escritório também usam estas receitas.
	var objects: OfficeObjects = c.ctx.get("objects")
	return objects.part(c, motion, pivot, travel, angle) if objects != null else c


static func _handle(c: Dictionary, at: Vector3, side := -1) -> void:
	if c.has("part_data"):
		c.ctx.objects.register_handle(c, at, side)


static func _keyboard(c: Dictionary, x: float, z: float, y: float, yaw := 0.0) -> void:
	var dark := _s("metal_preto")
	_rbox(c, x, y + 0.01, z, Vector3(0.42, 0.02, 0.13), 0.006, dark, Color.WHITE, yaw)
	var keys := _s("plastico_branco_fosco")
	var base := _t(c, x, y + 0.023, z, yaw)
	for row in 5:
		for col in 16:
			if row == 4 and col in [5, 6, 7, 8, 9]:
				continue
			var wide := row == 4 and col == 4
			var pt := Vector3((col - 7.5 + (2.5 if wide else 0.0)) * 0.0245, 0, (row - 2) * 0.022)
			var cap := Vector3(0.144 if wide else 0.022, 0.008, 0.019)
			(c.mb as MeshBatch).box(base.translated_local(pt), cap, keys, Color(0.24, 0.26, 0.29) if col < 13 else Color(0.34, 0.36, 0.39))
	(c.mb as MeshBatch).tube(PackedVector3Array([base * Vector3(0, 0, -0.06), base * Vector3(0, -0.019, -0.12), base * Vector3(0.12, -0.018, -0.21), base * Vector3(0.13, -0.02, -0.35)]), PackedFloat32Array([0.002, 0.002, 0.002, 0.002]), dark, Color.WHITE, 6)
	var mx := x + cos(yaw) * 0.3
	var mz := z - sin(yaw) * 0.3
	(c["mb"] as MeshBatch).sphere(_t(c, mx, y + 0.005, mz, yaw), Vector3(0.032, 0.02, 0.055), dark, Color.WHITE, 4, 10, 0.0, 1.0)


static func _mug(c: Dictionary, x: float, z: float, y: float, col: Color) -> void:
	_cyl(c, x, y, z, 0.04, 0.042, 0.095, _s("loucas"), col, 12)
	_cyl(c, x, y + 0.085, z, 0.034, 0.034, 0.002, _s({"p": "liso", "a": "#3a2414", "r": 0.15}), Color.WHITE, 10)
	_box(c, x + 0.05, y + 0.05, z, Vector3(0.016, 0.05, 0.01), _s("loucas"), col)


static func _papers(c: Dictionary, x: float, z: float, y: float, n: int, rng: RandomNumberGenerator) -> void:
	for k in n:
		_box(c, x + rng.randf_range(-0.02, 0.02), y + 0.002 + k * 0.003, z + rng.randf_range(-0.02, 0.02), Vector3(0.21, 0.002, 0.297), _s("papelada"), _tint(rng, Color(0.97, 0.97, 0.95), 0.03), rng.randf_range(-0.25, 0.25))


static func _binder_row(c: Dictionary, x0: float, z: float, y: float, n: int, rng: RandomNumberGenerator, yaw := 0.0) -> void:
	var cols := [Color(0.16, 0.25, 0.42), Color(0.55, 0.12, 0.12), Color(0.15, 0.36, 0.22), Color(0.18, 0.18, 0.2), Color(0.7, 0.55, 0.18)]
	var dx := 0.065
	for k in n:
		var cc: Color = cols[rng.randi() % cols.size()]
		var off := Vector3(x0 + k * dx, 0, 0).rotated(UP, yaw)
		_box(c, off.x, y + 0.16, z + off.z, Vector3(0.055, 0.32, 0.28), _s({"p": "liso", "a": "#ffffff", "r": 0.45}), cc, yaw)


static func _small_plant(c: Dictionary, x: float, z: float, y: float, rng: RandomNumberGenerator) -> void:
	_cyl(c, x, y, z, 0.05, 0.065, 0.11, _s("vaso_ceramica"), _tint(rng, Color.WHITE, 0.1), 12)
	_cyl(c, x, y + 0.1, z, 0.058, 0.058, 0.008, _s("terra_vaso_escura"), Color.WHITE, 10)
	_leaves(c, x, y + 0.1, z, 0.18, 9, rng, 0.08)


static func _leaves(c: Dictionary, x: float, y: float, z: float, height: float, n: int, rng: RandomNumberGenerator, spread: float) -> void:
	## Tufos de folhas alongadas saindo de um ponto, curvando para fora.
	var mb: MeshBatch = c["mb"]
	var leaf := _s({"p": "liso", "a": "#ffffff", "r": 0.55})
	for k in n:
		var a := rng.randf() * TAU
		var tilt := rng.randf_range(0.25, 0.9)
		var ln := height * rng.randf_range(0.6, 1.0)
		var w := ln * rng.randf_range(0.16, 0.26)
		var green := Color(0.2, 0.42, 0.16).lerp(Color(0.38, 0.6, 0.24), rng.randf())
		var stem := _t(c, x, y, z, a)
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		var segs := 5
		for s in segs + 1:
			var t := float(s) / segs
			var bend := tilt + t * t * 0.9
			pts.append(stem * Vector3(0, ln * t * cos(bend * 0.6), ln * t * sin(bend) * 0.8 + spread * t))
			rad.append(w * sin(PI * clampf(t * 0.9 + 0.08, 0, 1)) * 0.5 + 0.002)
		mb.tube(pts, rad, leaf, green, 4)


# ------------------------------------------------------------------ mesas de trabalho

static func _estacao(c: Dictionary, baia: bool) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	var tampo := _m(c, "tampo")
	var pe := _m(c, "pe", "metal_preto")
	var biombo := _m(c, "biombo", "feltro_biombo")
	var w := 1.16 if baia else 1.4
	var d := 0.72 if baia else 0.75
	var zc := -0.04
	_rbox(c, 0, 0.735, zc, Vector3(w, 0.03, d), 0.008, tampo)
	# pés em painel (laterais) e travessa
	for sx: float in [-1.0, 1.0]:
		_box(c, sx * (w * 0.5 - 0.04), 0.36, zc, Vector3(0.04, 0.72, d - 0.1), pe)
		_box(c, sx * (w * 0.5 - 0.04), 0.012, zc, Vector3(0.06, 0.024, d - 0.04), pe)
	_box(c, 0, 0.62, zc - d * 0.5 + 0.08, Vector3(w - 0.1, 0.1, 0.02), pe)
	# gaveteiro sobre rodinhas
	var gx := w * 0.5 - 0.3
	_rbox(c, gx, 0.31, -0.12, Vector3(0.4, 0.56, 0.5), 0.01, _s("plastico_branco_fosco"), Color(0.86, 0.87, 0.88))
	for k in 3:
		_box(c, gx, 0.17 + k * 0.17, 0.135, Vector3(0.12, 0.012, 0.012), pe)
	# divisória (biombo) atrás; na baia também dos lados
	var bh := 0.52 if baia else 0.42
	_rbox(c, 0, 0.75 + bh * 0.5, -0.41, Vector3(w, bh, 0.035), 0.012, biombo)
	_box(c, 0, 0.75 + bh + 0.005, -0.41, Vector3(w, 0.012, 0.04), _s("aluminio"))
	if baia:
		Identity.end_caps(c.mb, c.f, c.ctx.get("identity", {}))
		for sx: float in [-1.0, 1.0]:
			_rbox(c, sx * (w * 0.5 + 0.015), 0.62, -0.06, Vector3(0.035, 1.24, 0.74), 0.012, biombo)
			_box(c, sx * (w * 0.5 + 0.015), 1.245, -0.06, Vector3(0.04, 0.012, 0.74), _s("aluminio"))
	# monitor(es), teclado, objetos pessoais
	var two := not baia and rng.randf() < 0.45
	c["dual_monitor"] = two
	if two:
		_monitor(c, -0.3, -0.25, 0.75, 0.15, 0.52)
		_monitor(c, 0.3, -0.25, 0.75, -0.15, 0.52)
	else:
		_monitor(c, 0, -0.25, 0.75, 0.0, 0.6 if not baia else 0.5)
	_keyboard(c, 0, 0.08, 0.75)
	if baia:
		# headset no gancho e roteiro de atendimento
		var hs := _s("metal_preto")
		(c["mb"] as MeshBatch).tube(PackedVector3Array([_t(c, -0.42, 0.76, -0.2).origin, _t(c, -0.42, 0.95, -0.2).origin, _t(c, -0.3, 0.95, -0.2).origin, _t(c, -0.3, 0.8, -0.2).origin]), PackedFloat32Array([0.008, 0.008, 0.008, 0.008]), hs, Color.WHITE, 6)
		_cyl(c, -0.42, 0.76, -0.2, 0.035, 0.035, 0.02, hs)
		_papers(c, 0.36, 0.1, 0.75, 2, rng)
	var donos: Dictionary = (c["ctx"] as Dictionary).get("donos", {})
	var fid := str((c["f"] as Dictionary).get("id", ""))
	if c.ctx.has("stations") and fid != "":
		# Guarde só o necessário para redesenhar os objetos dessa pessoa.
		# A cadeira, as telas e a mesa continuam na geometria fixa.
		c.ctx.stations[fid] = {"f": c.f, "dual_monitor": two, "state": rng.state, "baia": baia}
	elif donos.has(fid):
		# mesa de alguém: as coisas dela (gostos, manias, bicho, filhos)
		DeskProps.draw(c, donos[fid], baia)
	elif not donos.is_empty():
		DeskProps.vacant(c, baia)
	elif not baia:
		if rng.randf() < 0.7:
			_mug(c, 0.5, -0.05, 0.75, [Color.WHITE, Color(0.85, 0.3, 0.25), Color(0.2, 0.3, 0.5), Color(0.95, 0.8, 0.3)][rng.randi() % 4])
		if rng.randf() < 0.6:
			_papers(c, -0.5, 0.05, 0.75, rng.randi_range(1, 5), rng)
		if rng.randf() < 0.35:
			_small_plant(c, -0.58, -0.28, 0.75, rng)
		elif rng.randf() < 0.5:
			# porta-retrato
			_box(c, -0.55, 0.82, -0.28, Vector3(0.13, 0.17, 0.012), _s("moldura_preta"), Color.WHITE, 0.4)
		if rng.randf() < 0.3:
			_box(c, 0.45, 0.76, 0.15, Vector3(0.075, 0.012, 0.15), _s("metal_preto"), Color.WHITE, 0.3)   # celular
	# cadeira
	for v: Dictionary in _vagas(c, "trabalhar"):
		var p: Array = v["p"]
		_office_chair(_seat_part(c, v), float(p[0]), float(p[1]), _yaw_for(v), _m(c, "cadeira", "tecido_cadeira"))


static func _mesa_diretor(c: Dictionary) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	var wood := _m(c, "tampo", "nogueira_movel")
	var body := _m(c, "pe", "nogueira_movel")
	_rbox(c, 0, 0.745, 0, Vector3(2.0, 0.05, 0.96), 0.012, wood)
	# painel frontal (lado das visitas, -z) e laterais cheias
	_rbox(c, 0, 0.38, -0.42, Vector3(1.96, 0.7, 0.04), 0.01, body)
	for sx: float in [-1.0, 1.0]:
		_rbox(c, sx * 0.97, 0.36, 0, Vector3(0.06, 0.72, 0.94), 0.01, body)
	# gaveteiro embutido à direita, puxadores de metal
	_box(c, 0.62, 0.36, 0.05, Vector3(0.6, 0.68, 0.78), body)
	for k in 3:
		_box(c, 0.62, 0.15 + k * 0.22, 0.445, Vector3(0.2, 0.014, 0.014), _s("metal_preto"))
	# filete de couro no tampo
	_box(c, 0, 0.771, 0.18, Vector3(0.9, 0.004, 0.45), _s("couro_preto"))
	_monitor(c, -0.35, -0.2, 0.77, 0.25, 0.68)
	_keyboard(c, -0.1, 0.15, 0.77)
	_laptop(c, 0.45, 0.05, 0.77, -0.3)
	# luminária de mesa
	var met := _s("metal_preto")
	_cyl(c, 0.8, 0.77, -0.25, 0.08, 0.08, 0.02, met)
	(c["mb"] as MeshBatch).tube(PackedVector3Array([_t(c, 0.8, 0.79, -0.25).origin, _t(c, 0.78, 1.15, -0.2).origin, _t(c, 0.6, 1.2, -0.05).origin]), PackedFloat32Array([0.01, 0.01, 0.01]), met, Color.WHITE, 6)
	_cyl(c, 0.6, 1.12, -0.05, 0.08, 0.03, 0.1, met)
	_cyl(c, 0.6, 1.115, -0.05, 0.06, 0.06, 0.004, Mats.emissive(Color(1.0, 0.88, 0.7), 2.0))
	# porta-canetas, pasta de couro, documentos, porta-retrato
	_cyl(c, -0.8, 0.77, -0.3, 0.035, 0.035, 0.1, _s("couro_preto"))
	for k in 3:
		_cyl(c, -0.8 + (k - 1) * 0.012, 0.8, -0.3, 0.004, 0.004, 0.12, _s("metal_preto"), [Color(0.1, 0.2, 0.6), Color.WHITE, Color(0.7, 0.1, 0.1)][k], 6)
	_papers(c, 0.1, -0.25, 0.77, 3, rng)
	if c.ctx.has("stations") and str(c.f.id).begins_with("mesa_socio_"):
		c.ctx.stations[c.f.id] = {"f": c.f, "dual_monitor": false, "state": rng.state, "baia": false, "executive": true}
	else:
		_box(c, -0.75, 0.86, -0.35, Vector3(0.18, 0.15, 0.012), _s("moldura_preta"), Color.WHITE, 0.5)
		_mug(c, 0.25, 0.25, 0.77, Color(0.95, 0.95, 0.93))
	for v: Dictionary in _vagas(c, "chefe"):
		var p: Array = v["p"]
		_office_chair(_seat_part(c, v), float(p[0]), float(p[1]), _yaw_for(v), _m(c, "cadeira", "couro_preto"), true)
	for v: Dictionary in _vagas(c, "visita_chefe"):
		var p: Array = v["p"]
		_side_chair(c, float(p[0]), float(p[1]), _yaw_for(v), _m(c, "visita", "couro_caramelo"), _s("metal_preto"))


static func _mesa_reuniao(c: Dictionary) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	var tampo := _m(c, "tampo", "nogueira_movel")
	var pe := _m(c, "pe", "metal_grafite")
	_rbox(c, 0, 0.745, 0, Vector3(4.0, 0.05, 1.3), 0.05, tampo)
	for sx: float in [-1.2, 1.2]:
		_rbox(c, sx, 0.36, 0, Vector3(0.12, 0.7, 0.8), 0.02, pe)
		_rbox(c, sx, 0.015, 0, Vector3(0.5, 0.03, 0.9), 0.01, pe)
	# caixa de tomadas no centro, viva-voz, garrafas e copos
	_box(c, 0, 0.774, 0, Vector3(0.3, 0.006, 0.1), _s("aluminio"))
	_cyl(c, 0.9, 0.77, 0, 0.11, 0.09, 0.04, _s("metal_preto"))
	for k in 3:
		var gx := -1.4 + k * 1.1
		_cyl(c, gx, 0.77, 0.1, 0.035, 0.035, 0.22, Mats.glass(Color(0.7, 0.85, 0.9), 0.3))
		_cyl(c, gx, 0.99, 0.1, 0.018, 0.018, 0.03, _s("metal_preto"))
	for v: Dictionary in _vagas(c, "reuniao"):
		var p: Array = v["p"]
		_office_chair(_seat_part(c, v), float(p[0]), float(p[1]), _yaw_for(v), _m(c, "cadeira", "tecido_cadeira"))
		if rng.randf() < 0.4:
			var zz := float(p[1]) * 0.55
			_papers(c, float(p[0]), zz, 0.77, rng.randi_range(1, 3), rng)


static func _mesa_redonda(c: Dictionary) -> void:
	var tampo := _m(c, "tampo", "mesa_carvalho")
	var pe := _m(c, "pe", "metal_preto")
	_cyl(c, 0, 0.72, 0, 0.55, 0.55, 0.035, tampo, Color.WHITE, 28)
	_cyl(c, 0, 0.0, 0, 0.28, 0.24, 0.03, pe, Color.WHITE, 20)
	_cyl(c, 0, 0.03, 0, 0.045, 0.045, 0.69, pe)
	_cyl(c, 0.1, 0.755, 0.05, 0.06, 0.04, 0.05, _s("loucas"))
	for v: Dictionary in _vagas(c, "comer"):
		var p: Array = v["p"]
		_side_chair(c, float(p[0]), float(p[1]), _yaw_for(v), _m(c, "cadeira", "tecido_azul_petroleo"), _s("metal_preto"))


# ------------------------------------------------------------------ estofados

static func _sofa(c: Dictionary, seats: int) -> void:
	var fab := _m(c, "estofado", "tecido_cinza_sofa")
	var pe := _m(c, "pe", "metal_preto")
	var w := 2.1
	var sw := (w - 0.3) / seats
	_rbox(c, 0, 0.27, 0, Vector3(w, 0.2, 0.86), 0.04, fab)
	for k in seats:
		var x := -w * 0.5 + 0.15 + sw * (k + 0.5)
		_rbox(c, x, 0.42, 0.05, Vector3(sw - 0.02, 0.13, 0.66), 0.05, fab, Color(0.97, 0.97, 0.97))
		_rbox(c, x, 0.68, -0.3, Vector3(sw - 0.03, 0.42, 0.2), 0.07, fab, Color(0.96, 0.96, 0.96), 0.0, -0.18)
	_rbox(c, 0, 0.58, -0.38, Vector3(w, 0.55, 0.12), 0.04, fab)
	for sx: float in [-1.0, 1.0]:
		_rbox(c, sx * (w * 0.5 - 0.075), 0.45, 0, Vector3(0.15, 0.36, 0.86), 0.05, fab)
		for sz: float in [-0.35, 0.35]:
			_cyl(c, sx * (w * 0.5 - 0.08), 0, sz, 0.02, 0.015, 0.17, pe, Color.WHITE, 8)
	# almofada decorativa
	var rng: RandomNumberGenerator = c["rng"]
	_rbox(c, -w * 0.5 + 0.38, 0.62, -0.18, Vector3(0.4, 0.38, 0.12), 0.06, _s("tecido_mostarda_sofa"), _tint(rng, Color.WHITE, 0.2), 0.3, -0.3)


static func _poltrona(c: Dictionary) -> void:
	var fab := _m(c, "estofado", "couro_caramelo")
	var pe := _m(c, "pe", "nogueira_movel")
	_rbox(c, 0, 0.3, 0, Vector3(0.82, 0.22, 0.8), 0.04, fab)
	_rbox(c, 0, 0.44, 0.06, Vector3(0.56, 0.12, 0.6), 0.05, fab)
	_rbox(c, 0, 0.72, -0.32, Vector3(0.8, 0.6, 0.16), 0.06, fab, Color.WHITE, 0.0, -0.15)
	for sx: float in [-1.0, 1.0]:
		_rbox(c, sx * 0.34, 0.52, 0, Vector3(0.13, 0.26, 0.78), 0.05, fab)
		for sz: float in [-0.32, 0.32]:
			_cyl(c, sx * 0.33, 0, sz, 0.025, 0.018, 0.2, pe, Color.WHITE, 8)


static func _puff(c: Dictionary) -> void:
	_cyl(c, 0, 0.02, 0, 0.27, 0.27, 0.38, _m(c, "estofado", "tecido_mostarda_sofa"), Color.WHITE, 22)
	(c["mb"] as MeshBatch).sphere(_t(c, 0, 0.4, 0), Vector3(0.27, 0.035, 0.27), _m(c, "estofado", "tecido_mostarda_sofa"), Color.WHITE, 4, 22, 0.0, 1.0)


static func _mesa_centro(c: Dictionary) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	_rbox(c, 0, 0.4, 0, Vector3(1.1, 0.04, 0.6), 0.015, _m(c, "tampo", "nogueira_movel"))
	_rbox(c, 0, 0.12, 0, Vector3(1.0, 0.02, 0.5), 0.008, _m(c, "tampo", "nogueira_movel"))
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.25, 0.25]:
			_box(c, sx, 0.2, sz, Vector3(0.03, 0.4, 0.03), _m(c, "pe", "metal_preto"))
	for k in rng.randi_range(1, 3):
		_box(c, -0.25 + rng.randf_range(-0.05, 0.05), 0.425 + k * 0.006, 0.05, Vector3(0.22, 0.005, 0.29), _s({"p": "liso", "a": "#ffffff", "r": 0.3}), _tint(rng, Color(0.7, 0.5, 0.4), 0.3), rng.randf_range(-0.4, 0.4))
	_small_plant(c, 0.3, -0.05, 0.42, rng)


# ------------------------------------------------------------------ armários e prateleiras

static func _estante(c: Dictionary) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	var body := _m(c, "corpo", "nogueira_movel")
	var book_m := _s({"p": "liso", "a": "#ffffff", "r": 0.6})
	var w := 1.8
	var h := 2.1
	for sx: float in [-1.0, 1.0]:
		_box(c, sx * (w * 0.5 - 0.015), h * 0.5, 0, Vector3(0.03, h, 0.4), body)
	_box(c, 0, h * 0.5, -0.19, Vector3(w, h, 0.02), body)
	_box(c, 0, h * 0.5, 0, Vector3(0.025, h, 0.38), body)
	var shelves := [0.06, 0.48, 0.9, 1.32, 1.74, 2.08]
	for y: float in shelves:
		_box(c, 0, y, 0, Vector3(w, 0.03, 0.4), body)
	var cols := [Color(0.48, 0.16, 0.13), Color(0.13, 0.22, 0.38), Color(0.15, 0.3, 0.2), Color(0.82, 0.76, 0.62), Color(0.18, 0.17, 0.17), Color(0.62, 0.45, 0.2), Color(0.9, 0.88, 0.85)]
	for si in shelves.size() - 1:
		var y0: float = shelves[si] + 0.015
		for half: float in [-1.0, 1.0]:
			var x := half * 0.015 + (0.025 if half > 0 else -w * 0.5 + 0.045)
			var end := w * 0.5 - 0.04 if half > 0 else -0.03
			if rng.randf() < 0.25:
				# objeto decorativo no lugar dos livros
				var cx := (x + end) * 0.5
				if rng.randf() < 0.5:
					_cyl(c, cx, y0, 0, 0.07, 0.05, 0.22, _s("vaso_ceramica"), _tint(rng, Color.WHITE, 0.25), 14)
				else:
					(c["mb"] as MeshBatch).sphere(_t(c, cx, y0 + 0.08, 0), Vector3(0.08, 0.08, 0.08), _s("logo_cobre"), Color.WHITE, 6, 12)
				continue
			while x < end - 0.03:
				var bw := rng.randf_range(0.022, 0.05)
				var bh := rng.randf_range(0.2, 0.34)
				if rng.randf() < 0.06:
					x += 0.08
					continue
				_box(c, x + bw * 0.5, y0 + bh * 0.5, 0.02, Vector3(bw, bh, rng.randf_range(0.18, 0.25)), book_m, _tint(rng, cols[rng.randi() % cols.size()], 0.05))
				x += bw + 0.002
	_box(c, 0, h + 0.01, 0, Vector3(w + 0.02, 0.02, 0.42), body)


static func _armario_baixo(c: Dictionary) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	var body := _m(c, "corpo", "mesa_branca")
	var pux := _m(c, "puxador", "metal_preto")
	_rbox(c, 0, 0.39, 0, Vector3(1.8, 0.72, 0.46), 0.008, body)
	_box(c, 0, 0.02, 0.01, Vector3(1.76, 0.04, 0.42), _s("metal_preto"))
	for k in 4:
		var x := -0.675 + k * 0.45
		var front := _part(c, "drawer", Vector3.ZERO, Vector3(0, 0, 0.27)) if k == 1 else c
		if k == 1:
			_handle(front, Vector3(x - 0.18, 0.55, 0.24), 1)
			_box(front, x, 0.12, 0.06, Vector3(0.425, 0.02, 0.34), body)
			for j in 4:
				_box(front, x, 0.15 + j * 0.055, 0.06, Vector3(0.31, 0.05, 0.26), _s("papelada"))
		_box(front, x, 0.4, 0.232, Vector3(0.44, 0.66, 0.006), body, Color(0.95, 0.95, 0.95))
		_box(front, x + (0.18 if k % 2 == 0 else -0.18), 0.55, 0.24, Vector3(0.012, 0.16, 0.012), pux)
	_binder_row(c, -0.8, 0.0, 0.75, rng.randi_range(4, 8), rng)
	_small_plant(c, 0.6, 0.0, 0.75, rng)


static func _aparador(c: Dictionary) -> void:
	var body := _m(c, "corpo", "nogueira_movel")
	_rbox(c, 0, 0.45, 0, Vector3(1.6, 0.7, 0.46), 0.01, body)
	for k in 4:
		_box(c, -0.6 + k * 0.4, 0.45, 0.232, Vector3(0.39, 0.6, 0.006), body, Color(0.92, 0.92, 0.92))
	for sx: float in [-0.7, 0.7]:
		for sz: float in [-0.18, 0.18]:
			_cyl(c, sx, 0, sz, 0.02, 0.015, 0.1, _s("metal_preto"), Color.WHITE, 8)
	# garrafas térmicas, xícaras, bandeja
	_cyl(c, -0.45, 0.8, 0, 0.07, 0.07, 0.3, _s("inox"))
	_cyl(c, -0.25, 0.8, 0, 0.07, 0.07, 0.3, _s("metal_preto"))
	_box(c, 0.2, 0.805, 0.0, Vector3(0.45, 0.01, 0.3), _s("inox"))
	for k in 6:
		_cyl(c, 0.05 + (k % 3) * 0.12, 0.81, -0.07 + (k / 3) * 0.13, 0.03, 0.033, 0.06, _s("loucas"), Color.WHITE, 10)
	_small_plant(c, 0.6, 0.0, 0.8, c["rng"])


static func _arquivo(c: Dictionary) -> void:
	var body := _m(c, "corpo", "metal_grafite")
	for side: float in [-1.0, 1.0]:
		_rbox(c, side * 0.24, 0.66, 0, Vector3(0.02, 1.32, 0.64), 0.004, body)
	_rbox(c, 0, 1.31, 0, Vector3(0.50, 0.02, 0.64), 0.004, body)
	_box(c, 0, 0.66, -0.31, Vector3(0.48, 1.32, 0.02), body)
	for k in 4:
		var y := 0.18 + k * 0.32
		var drawer := _part(c, "drawer", Vector3.ZERO, Vector3(0, 0, 0.32)) if k == 2 else c
		_rbox(drawer, 0, y, 0.31, Vector3(0.456, 0.307, 0.023), 0.005, body)
		_rbox(drawer, 0, y + 0.08, 0.348, Vector3(0.16, 0.017, 0.02), 0.004, _s("aluminio"))
		for side: float in [-1.0, 1.0]:
			_box(drawer, side * 0.074, y + 0.08, 0.334, Vector3(0.012, 0.014, 0.03), _s("aluminio"))
		_box(drawer, 0, y + 0.03, 0.323, Vector3(0.08, 0.04, 0.003), _s("papelada"))
		if k == 2:
			_handle(drawer, Vector3(0, y + 0.08, 0.348))
			_box(drawer, 0, y - 0.138, 0, Vector3(0.43, 0.02, 0.6), body)
			for side: float in [-1.0, 1.0]:
				_box(drawer, side * 0.21, y - 0.044, 0, Vector3(0.012, 0.19, 0.6), body)
			for n in 12:
				var tint := Color("e7be74") if n % 3 else Color("77acb4")
				_box(drawer, 0, y, 0.27 - 0.038 * n, Vector3(0.39, 0.25, 0.025), _s("papelada"), tint)
				_box(drawer, (n % 3 - 1) * 0.11, y + 0.125, 0.27 - 0.038 * n, Vector3(0.1, 0.022, 0.02), _s("papelada"), tint)


static func _cold_storage(c: Dictionary, width: float, height: float, depth: float, body: Material) -> void:
	var lining := _s("plastico_branco_fosco")
	var half := width * 0.5
	var front := depth * 0.5
	for s: float in [-1.0, 1.0]:
		_rbox(c, s * (half - 0.017), height * 0.5, -0.02, Vector3(0.034, height, depth - 0.04), 0.008, body)
		_rbox(c, 0, height * 0.5 + s * (height * 0.5 - 0.018), -0.02, Vector3(width, 0.036, depth - 0.04), 0.008, body)
	_box(c, 0, height * 0.5, -front + 0.025, Vector3(width - 0.06, height - 0.05, 0.05), lining)
	var levels := 5 if height > 1.0 else 2
	for k in levels:
		var y := 0.1 + k * (height - 0.12) / levels
		_box(c, 0, y, -0.02, Vector3(width - 0.06, 0.014, depth - 0.11), lining)
		for j in 3:
			var x := (j - 1) * width * 0.22
			var color := [Color("3b8270"), Color("d8873d"), Color("78a5c2")][(j+k)%3] as Color
			_cyl(c, x, y + 0.01, 0.04, 0.039, 0.039, 0.145, lining, color)
			_cyl(c, x, y + 0.155, 0.04, 0.04, 0.014, 0.033, lining, color)
			_cyl(c, x, y + 0.188, 0.04, 0.016, 0.016, 0.022, _s("inox"))
			_cyl(c, x, y + 0.052, 0.04, 0.04, 0.04, 0.065, _s("papelada"))
	var doors := 2 if height > 1.0 else 1
	var w := width / doors
	for k in doors:
		var s := 1.0 if k == 0 else -1.0
		var x := s * (w * 0.5 - half)
		var door := _part(c, "door", Vector3(-s * half, 0, front - 0.02), Vector3.ZERO, -s * 1.24)
		var hx := x + s * (w * 0.5 - 0.05)
		_handle(door, Vector3(hx, height * 0.55, front + 0.058), 1 if doors == 2 and k == 0 else -1)
		_rbox(door, x, height * 0.5, front - 0.015, Vector3(w - 0.005, height - 0.012, 0.046), 0.012, body)
		_rbox(door, x, height * 0.5, front - 0.042, Vector3(w - 0.056, height - 0.09, 0.02), 0.008, lining)
		var grip := _s("metal_preto")
		_cyl(door, hx, height * 0.4, front + 0.058, 0.015, 0.015, height * 0.30, grip)
		for u: float in [0.41, 0.69]:
			_hcyl(door, hx, height * u, front + 0.034, 0.01, 0.056, grip, false)
		for v in 4:
			_box(door, x, 0.06 + v * 0.014, front + 0.01, Vector3(w * 0.54, 0.005, 0.004), grip)
		if height > 1.0 and k == 0:
			_cyl(door, x, 1.46, front + 0.02, 0.016, 0.016, 0.012, _s("metal_preto"))
			_box(door, x, 1.4, front + 0.012, Vector3(0.1, 0.13, 0.003), _s("papelada"), Color(1, 0.95, 0.6))
			for row in 5:
				_box(door, x, 1.426 - 0.014 * row, front + 0.015, Vector3(0.058 if row == 4 else 0.077, 0.002, 0.001), grip)
		elif height > 1.0:
			_rbox(door, x, 1.37, front + 0.017, Vector3(0.145, 0.087, 0.012), 0.004, grip)
			for dot in 4:
				_box(door, x - 0.042 + dot * 0.028, 1.365, front + 0.024, Vector3(0.012, 0.006, 0.002), Mats.emissive(Color("86dbf5"), 1.7))


static func _frigobar(c: Dictionary) -> void:
	_cold_storage(c, 0.52, 0.86, 0.52, _m(c, "corpo", "metal_grafite"))
	_rbox(c, -0.08, 1.0, 0, Vector3(0.22, 0.28, 0.32), 0.02, _s("metal_preto"))
	_box(c, -0.08, 0.92, 0.12, Vector3(0.12, 0.02, 0.1), _s("inox"))
	for k in 2:
		_cyl(c, 0.12 + k * 0.08, 0.86, -0.05, 0.035, 0.03, 0.3, Mats.glass(Color(0.35, 0.22, 0.1), 0.7))


static func _geladeira(c: Dictionary) -> void:
	_cold_storage(c, 0.76, 1.86, 0.7, _m(c, "corpo", "inox"))


static func _rack_servidor(c: Dictionary) -> void:
	var body := _m(c, "corpo", "metal_preto")
	_rbox(c, 0, 1.0, 0, Vector3(0.62, 2.0, 0.9), 0.01, body)
	var green := Mats.emissive(Color(0.25, 1.0, 0.45), 3.5)
	var blue := Mats.emissive(Color(0.3, 0.6, 1.0), 3.0)
	var amber := Mats.emissive(Color(1.0, 0.62, 0.15), 3.0)
	var rng: RandomNumberGenerator = c["rng"]
	for k in 14:
		var y := 0.2 + k * 0.12
		_box(c, 0, y, 0.452, Vector3(0.56, 0.1, 0.006), _s("metal_grafite"))
		for j in 6:
			var r := rng.randf()
			var m: Material = green if r < 0.6 else (blue if r < 0.85 else amber)
			_box(c, -0.24 + j * 0.018, y + 0.02, 0.457, Vector3(0.008, 0.008, 0.004), m)
		_box(c, 0.12, y, 0.456, Vector3(0.25, 0.06, 0.003), _s("metal_preto"), Color(0.6, 0.6, 0.6))
	var door := _part(c, "door", Vector3(-0.3, 0, 0.465), Vector3.ZERO, -1.12)
	_handle(door, Vector3(0.25, 1.12, 0.486))
	_rbox(door, 0.25, 1.12, 0.486, Vector3(0.024, 0.22, 0.03), 0.006, _s("inox"))
	_box(door, 0, 1.0, 0.465, Vector3(0.6, 1.96, 0.01), Mats.glass(Color(0.2, 0.25, 0.3), 0.25))


static func _impressora(c: Dictionary) -> void:
	var body := _m(c, "corpo", "plastico_branco_fosco")
	var dark := _s("metal_grafite")
	_rbox(c, 0, 0.32, 0, Vector3(0.64, 0.6, 0.56), 0.02, body, Color(0.9, 0.9, 0.9))
	for k in 3:
		_box(c, 0, 0.1 + k * 0.17, 0.282, Vector3(0.6, 0.004, 0.004), dark)
	_rbox(c, 0, 0.78, 0, Vector3(0.62, 0.32, 0.54), 0.02, body)
	_box(c, 0.05, 0.95, 0, Vector3(0.5, 0.03, 0.4), dark)
	_box(c, -0.04, 0.85, 0.275, Vector3(0.37, 0.036, 0.03), dark)
	_rbox(c, -0.04, 0.827, 0.365, Vector3(0.34, 0.012, 0.19), 0.004, dark)
	var page := _part(c, "paper", Vector3.ZERO, Vector3(0, 0.0, 0.225))
	_box(page, -0.04, 0.85, 0.134, Vector3(0.21, 0.002, 0.297), _s("papelada"))
	for k in 10:
		_box(page, -0.04, 0.852, 0.25 - k * 0.013, Vector3(0.15 if k > 0 else 0.09, 0.001, 0.003), dark)
	_rbox(c, 0.2, 1.0, 0.25, Vector3(0.2, 0.03, 0.12), 0.006, dark, Color.WHITE, 0.0, 0.5)
	_box(c, 0.2, 1.01, 0.26, Vector3(0.14, 0.002, 0.08), _s("tela_monitor"))


static func _bebedouro(c: Dictionary) -> void:
	var body := _m(c, "corpo", "plastico_branco_fosco")
	_rbox(c, 0, 0.5, 0, Vector3(0.32, 1.0, 0.32), 0.02, body)
	_box(c, 0, 0.72, 0.165, Vector3(0.18, 0.12, 0.02), _s("metal_grafite"))
	_box(c, -0.04, 0.76, 0.18, Vector3(0.02, 0.03, 0.02), Mats.emissive(Color(0.3, 0.55, 1.0), 2.0))
	_box(c, 0.04, 0.76, 0.18, Vector3(0.02, 0.03, 0.02), Mats.emissive(Color(1.0, 0.3, 0.25), 2.0))
	var water := Mats.glass(Color(0.5, 0.72, 0.95), 0.35)
	_cyl(c, 0, 1.0, 0, 0.13, 0.13, 0.36, water, Color.WHITE, 18)
	_cyl(c, 0, 1.36, 0, 0.13, 0.04, 0.06, water, Color.WHITE, 18)
	_box(c, 0, 0.54, 0.203, Vector3(0.25, 0.018, 0.13), _s("metal_grafite"))
	_cyl(c, -0.04, 0.55, 0.207, 0.027, 0.036, 0.084, _s("loucas"))
	_cyl(_part(c, "water", Vector3.ZERO), -0.04, 0.62, 0.206, 0.005, 0.008, 0.13, water)
	# copos descartáveis
	_cyl(c, 0.19, 0.6, 0, 0.035, 0.035, 0.3, _s("loucas"), Color(0.95, 0.95, 0.95), 10)


# ------------------------------------------------------------------ banheiro e copa

static func _vaso_casa(c: Dictionary) -> void:
	# As seções vão do pé ao aro. O tampo fechado respeita a altura do assento da planta.
	var mb: MeshBatch = c.mb
	var xf: Transform3D = c.xf
	var louca := _m(c, "loucas", "porcelana")
	var metal := _s("inox")
	var junta := _s("metal_preto")
	var perfil := [
		# altura, largura / 2, profundidade / 2, centro longitudinal
		Vector4(0.003,0.133,0.194,-0.047),Vector4(0.019,0.136,0.199,-0.046),
		Vector4(0.042,0.124,0.191,-0.048),Vector4(0.149,0.108,0.181,-0.059),
		Vector4(0.201,0.123,0.221,-0.014),Vector4(0.258,0.169,0.253,0.027),
		Vector4(0.302,0.183,0.264,0.039),Vector4(0.359,0.186,0.265,0.043),
		Vector4(0.372,0.181,0.261,0.043)]
	var rings := []
	for v: Vector4 in perfil:
		var ring := PackedVector3Array()
		for i in 32:
			var a := TAU * i/32.0
			ring.append(xf * Vector3(v.y*cos(a),v.x,v.w+v.z*sin(a)))
		rings.append(ring)
	mb.loft(rings, louca, true, true)
	mb.sphere(_t(c,0,0.001,-0.047),Vector3(0.137,0.008,0.199),louca,Color(0.38,0.42,0.41),4,32)
	_rbox(c,0.0,0.337,-0.175,Vector3(0.267,0.079,0.196),0.034,louca)
	_rbox(c,0.0,0.567,-0.217,Vector3(0.375,0.397,0.166),0.045,louca)
	_rbox(c,0.0,0.759,-0.217,Vector3(0.369,0.009,0.156),0.004,junta)
	_rbox(c,0.0,0.772,-0.217,Vector3(0.393,0.024,0.181),0.011,louca)
	_cyl(c,0.0,0.782,-0.217,0.035,0.031,0.008,metal,Color.WHITE,24)
	_cyl(c,0.0,0.790,-0.217,0.023,0.023,0.002,metal,Color(0.65,0.69,0.72),24)
	for x in [-0.072,0.072]:
		_hcyl(c,x,0.392,-0.091,0.015,0.053,metal)
	mb.sphere(_t(c,0,0.384,0.091),Vector3(0.179,0.013,0.218),louca,Color(0.88,0.91,0.93),6,32)
	mb.sphere(_t(c,0,0.397,0.091),Vector3(0.174,0.005,0.217),junta,Color.WHITE,4,32)
	mb.sphere(_t(c,0,0.409,0.091),Vector3(0.184,0.014,0.223),louca,Color.WHITE,6,32)
	# Suporte de papel na parede à esquerda, no alcance de quem usa o banheiro.
	_hcyl(c,-0.484,0.627,0.044,0.009,0.127,metal)
	_hcyl(c,-0.423,0.627,0.114,0.009,0.149,metal,false)
	_hcyl(c,-0.423,0.627,0.115,0.058,0.107,_s("papelada"),false)
	_box(c,-0.366,0.563,0.115,Vector3(0.002,0.128,0.106),_s("papelada"))


static func _bancada_pia(c: Dictionary) -> void:
	var pedra := _m(c, "pedra", "pedra_bancada")
	var louca := _m(c, "loucas", "loucas")
	var met := _m(c, "metal", "inox")
	_rbox(c, 0, 0.86, 0, Vector3(2.4, 0.04, 0.56), 0.008, pedra)
	_box(c, 0, 0.5, -0.12, Vector3(2.36, 0.66, 0.3), _s("ripado_madeira"))
	_box(c, 0, 1.0, -0.27, Vector3(2.4, 0.24, 0.02), pedra)
	for sx: float in [-0.6, 0.6]:
		# Cuba de apoio aberta: fundo, quatro bordas e ralo, sem disco tampando a pia.
		_rbox(c, sx, 0.905, 0.04, Vector3(0.43, 0.035, 0.33), 0.015, louca, Color(0.82, 0.84, 0.84))
		for side: float in [-1.0, 1.0]:
			_rbox(c, sx + side * 0.21, 0.96, 0.04, Vector3(0.035, 0.12, 0.35), 0.01, louca)
			_rbox(c, sx, 0.96, 0.04 + side * 0.16, Vector3(0.4, 0.12, 0.035), 0.01, louca)
		_cyl(c, sx, 0.924, 0.04, 0.022, 0.022, 0.003, met, Color.WHITE, 10)
		_cyl(c, sx, 0.88, -0.17, 0.018, 0.018, 0.24, met, Color.WHITE, 10)
		_hcyl(c, sx, 1.11, -0.09, 0.014, 0.16, met, false)
		var stream := _part(c, "tap", Vector3(sx, 1.11, -0.01))
		_cyl(stream, sx, 0.925, -0.01, 0.007, 0.005, 0.185, Mats.glass(Color(0.55, 0.83, 0.97), 0.65))
		_cyl(c, sx + 0.25, 0.88, -0.17, 0.03, 0.03, 0.16, _s("metal_preto"))   # saboneteira
	# espelho
	_box(c, 0, 1.55, -0.27, Vector3(2.2, 0.9, 0.012), _s({"p": "metal", "a": "#cfd6dc", "r": 0.04, "m": 1.0}))
	_box(c, 0, 1.55, -0.275, Vector3(2.24, 0.94, 0.01), _s("metal_preto"))


static func _cabine(c: Dictionary) -> void:
	var div := _m(c, "divisoria", "plastico_branco_fosco")
	var louca := _m(c, "loucas", "loucas")
	for sx: float in [-0.67, 0.67]:
		_box(c, sx, 1.1, -0.06, Vector3(0.03, 1.8, 1.32), div)
		_cyl(c, sx, 0, 0.55, 0.02, 0.02, 0.2, _s("inox"), Color.WHITE, 8)
	# A folha com dobradiça é instanciada pelo BathroomDoors.
	# vaso sanitário com caixa acoplada
	var mb: MeshBatch = c["mb"]
	_cyl(c, 0, 0, -0.38, 0.13, 0.17, 0.38, louca, Color.WHITE, 18)
	mb.sphere(_t(c, 0, 0.4, -0.32), Vector3(0.19, 0.04, 0.25), louca, Color.WHITE, 4, 18)
	_rbox(c, 0, 0.6, -0.63, Vector3(0.4, 0.38, 0.16), 0.03, louca)
	_box(c, 0, 0.8, -0.63, Vector3(0.06, 0.01, 0.04), _s("inox"))
	# papel higiênico
	_hcyl(c, 0.5, 0.65, -0.2, 0.055, 0.1, _s("papelada"))


static func _bancada_copa(c: Dictionary) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	var body := _m(c, "corpo", "mesa_branca")
	var pedra := _m(c, "pedra", "pedra_bancada")
	var met := _m(c, "metal", "inox")
	_box(c, 0, 0.45, 0, Vector3(3.2, 0.86, 0.6), body)
	for k in 8:
		var x := -1.4 + k * 0.4
		_box(c, x, 0.46, 0.302, Vector3(0.39, 0.78, 0.005), body, Color(0.95, 0.95, 0.95))
		_box(c, x + 0.15, 0.78, 0.31, Vector3(0.012, 0.012, 0.14), _s("metal_preto"), Color.WHITE, PI * 0.5)
	_rbox(c, 0, 0.9, 0, Vector3(3.24, 0.04, 0.64), 0.006, pedra)
	_box(c, 0, 1.2, -0.31, Vector3(3.2, 0.56, 0.02), _s("ladrilho_copa"))
	# armários superiores
	_box(c, 0, 1.85, -0.17, Vector3(3.2, 0.74, 0.34), body)
	for k in 8:
		_box(c, -1.4 + k * 0.4, 1.85, 0.002, Vector3(0.39, 0.7, 0.005), body, Color(0.96, 0.96, 0.96))
	# pia de inox e torneira gourmet
	_box(c, 0.4, 0.92, 0.0, Vector3(0.6, 0.004, 0.42), met)
	_box(c, 0.4, 0.85, 0.0, Vector3(0.55, 0.14, 0.38), _s("metal_grafite"))
	(c["mb"] as MeshBatch).tube(PackedVector3Array([_t(c, 0.4, 0.92, -0.24).origin, _t(c, 0.4, 1.3, -0.24).origin, _t(c, 0.4, 1.35, -0.12).origin, _t(c, 0.4, 1.2, -0.05).origin]), PackedFloat32Array([0.016, 0.016, 0.016, 0.014]), met, Color.WHITE, 8)
	var tap := _part(c, "tap", Vector3(0.4, 1.2, -0.05))
	_cyl(tap, 0.4, 0.925, -0.05, 0.007, 0.005, 0.275, Mats.glass(Color(0.55, 0.83, 0.97), 0.65))
	# cafeteira expresso, garrafa térmica, chaleira, micro-ondas, frutas
	_rbox(c, -1.0, 1.12, -0.08, Vector3(0.32, 0.4, 0.38), 0.02, _s("metal_preto"))
	_box(c, -1.0, 1.0, 0.1, Vector3(0.2, 0.02, 0.12), met)
	_rbox(c, -1, 1.23, 0.135, Vector3(0.22, 0.08, 0.13), 0.012, met)
	_cyl(c, -1, 1.16, 0.15, 0.014, 0.024, 0.035, met)
	_cyl(_part(c, "coffee", Vector3(-1, 1.16, 0.15)), -1, 1.08, 0.15, 0.004, 0.005, 0.08, _s("madeira_escura"), Color(0.36, 0.2, 0.09))
	_mug(_part(c, "mug", Vector3.ZERO), -1.0, 0.15, 1.01, Color.WHITE)
	_cyl(c, -0.4, 0.92, -0.1, 0.07, 0.07, 0.32, met)
	_cyl(c, -0.25, 0.92, -0.12, 0.08, 0.06, 0.2, _s("metal_preto"))
	_rbox(c, 1.15, 1.08, -0.08, Vector3(0.5, 0.3, 0.38), 0.015, _s("metal_grafite"))
	_box(c, 1.1, 1.08, 0.112, Vector3(0.34, 0.22, 0.003), Mats.glass(Color(0.1, 0.1, 0.1), 0.8))
	_box(c, 1.34, 1.08, 0.112, Vector3(0.08, 0.22, 0.003), _s("metal_preto"))
	_cyl(c, -0.7, 0.92, 0.12, 0.13, 0.09, 0.06, _s("ripado_madeira"), Color.WHITE, 16)
	for k in 4:
		(c["mb"] as MeshBatch).sphere(_t(c, -0.7 + rng.randf_range(-0.06, 0.06), 0.99, 0.12 + rng.randf_range(-0.06, 0.06)), Vector3.ONE * 0.04, _s({"p": "liso", "a": "#ffffff", "r": 0.3}), [Color(0.85, 0.1, 0.1), Color(0.95, 0.75, 0.1), Color(0.3, 0.6, 0.1)][k % 3], 5, 10)


static func _rack_tv(c: Dictionary) -> void:
	var body := _m(c, "corpo", "nogueira_movel")
	_rbox(c, 0, 0.28, 0, Vector3(1.8, 0.4, 0.4), 0.01, body)
	for sx: float in [-0.8, 0.8]:
		_cyl(c, sx, 0, 0, 0.02, 0.015, 0.08, _s("metal_preto"), Color.WHITE, 8)
	_box(c, 0.0, 0.28, 0.2, Vector3(0.6, 0.3, 0.006), _s("metal_grafite"))
	_box(_part(c, "screen", Vector3.ZERO), 0.45, 0.52, 0.127, Vector3(0.23, 0.007, 0.004), Mats.emissive(Color.CYAN, 2.0))
	_rbox(c, 0.45, 0.52, 0, Vector3(0.3, 0.07, 0.25), 0.01, _s("metal_preto"))   # videogame
	_rbox(c, -0.5, 0.53, 0, Vector3(0.9, 0.08, 0.1), 0.02, _s("metal_preto"))    # soundbar


static func _sinuca(c: Dictionary) -> void:
	## Mesa comprida em x.
	var rng: RandomNumberGenerator = c["rng"]
	var pano := _m(c, "pano", "pano_feltro_sinuca")
	var wood := _m(c, "corpo", "nogueira_movel")
	_rbox(c, 0, 0.62, 0, Vector3(2.6, 0.22, 1.44), 0.03, wood)
	_box(c, 0, 0.735, 0, Vector3(2.3, 0.02, 1.14), pano)
	for sz: float in [-0.62, 0.62]:
		_rbox(c, 0, 0.77, sz, Vector3(2.5, 0.07, 0.15), 0.02, wood)
		_box(c, 0, 0.76, sz * 0.9, Vector3(2.3, 0.05, 0.04), pano, Color(0.85, 0.85, 0.85))
	for sx: float in [-1.22, 1.22]:
		_rbox(c, sx, 0.77, 0, Vector3(0.15, 0.07, 1.3), 0.02, wood)
		_box(c, sx * 0.94, 0.76, 0, Vector3(0.04, 0.05, 1.14), pano, Color(0.85, 0.85, 0.85))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_rbox(c, sx * 1.1, 0.26, sz * 0.55, Vector3(0.14, 0.52, 0.14), 0.02, wood)
			_cyl(c, sx * 1.14, 0.735, sz * 0.56, 0.055, 0.055, 0.06, _s("metal_preto"), Color.WHITE, 12)
	for sz: float in [-1.0, 1.0]:
		_cyl(c, 0, 0.735, sz * 0.59, 0.05, 0.05, 0.06, _s("metal_preto"), Color.WHITE, 12)
	var ball := _s({"p": "liso", "a": "#ffffff", "r": 0.12})
	var cols := [Color(0.95, 0.8, 0.1), Color(0.1, 0.2, 0.7), Color(0.85, 0.1, 0.1), Color(0.4, 0.1, 0.5), Color(0.95, 0.45, 0.1), Color(0.1, 0.45, 0.2), Color(0.5, 0.1, 0.1), Color(0.05, 0.05, 0.05)]
	for k in 8:
		(c["mb"] as MeshBatch).sphere(_t(c, rng.randf_range(-0.9, 0.9), 0.773, rng.randf_range(-0.45, 0.45)), Vector3.ONE * 0.028, ball, cols[k], 5, 10)
	var cue := _part(c, "ball", Vector3.ZERO, Vector3(1.32, 0, -0.31))
	(cue.mb as MeshBatch).sphere(_t(cue, -0.6, 0.773, 0.1), Vector3.ONE * 0.028, ball, Color(0.97, 0.96, 0.92), 5, 10)


# ------------------------------------------------------------------ recepção

static func _balcao_recepcao(c: Dictionary) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	var body := _m(c, "corpo", "ripado_madeira")
	var top := _m(c, "tampo", "pedra_bancada")
	Identity.reception(c.mb, c.xf, c.ctx.get("identity", {}))
	# frente alta (lado de quem chega, -z), mesa baixa atrás
	_box(c, 0, 0.55, -0.32, Vector3(2.5, 1.1, 0.08), body)
	_rbox(c, 0, 1.12, -0.25, Vector3(2.56, 0.04, 0.32), 0.008, top)
	for sx: float in [-1.0, 1.0]:
		_box(c, sx * 1.23, 0.55, -0.05, Vector3(0.04, 1.1, 0.6), body)
	_rbox(c, 0, 0.745, 0.04, Vector3(2.42, 0.03, 0.6), 0.008, _s("mesa_branca"))
	_box(c, 0, 0.03, -0.2, Vector3(2.46, 0.06, 0.4), _s("metal_preto"))
	# fita de luz embaixo do tampo
	_box(c, 0, 1.095, -0.39, Vector3(2.4, 0.012, 0.01), Mats.emissive(Color(1.0, 0.85, 0.6), 2.5))
	_monitor(c, 0.3, -0.12, 0.76, 0.0, 0.55)
	_keyboard(c, 0.3, 0.2, 0.76)
	if c.ctx.has("stations") and str(c.f.id) == "recepcao":
		c.ctx.stations[c.f.id] = {"f": c.f, "dual_monitor": false, "state": rng.state, "baia": false, "executive": true}
	# telefone, livro de visitas, flores, campainha
	_rbox(c, -0.4, 0.79, 0.05, Vector3(0.22, 0.06, 0.2), 0.02, _s("metal_preto"))
	_box(c, 0.6, 1.15, -0.25, Vector3(0.3, 0.02, 0.22), _s("couro_preto"))
	_cyl(c, -0.8, 1.14, -0.25, 0.06, 0.05, 0.2, Mats.glass(Color(0.7, 0.85, 0.9), 0.3))
	var flower := _s({"p": "liso", "a": "#ffffff", "r": 0.5})
	for k in 7:
		(c["mb"] as MeshBatch).sphere(_t(c, -0.8 + rng.randf_range(-0.07, 0.07), 1.38 + rng.randf_range(-0.03, 0.06), -0.25 + rng.randf_range(-0.07, 0.07)), Vector3.ONE * 0.035, flower, [Color(0.95, 0.95, 0.9), Color(0.95, 0.6, 0.7), Color(0.95, 0.8, 0.3)][k % 3], 4, 8)
	_leaves(c, -0.8, 1.32, -0.25, 0.14, 6, rng, 0.05)
	for v: Dictionary in _vagas(c, "trabalhar"):
		var p: Array = v["p"]
		_office_chair(_seat_part(c, v), float(p[0]), float(p[1]), _yaw_for(v), _m(c, "cadeira", "tecido_cadeira"))


# ------------------------------------------------------------------ parede

static func _quadro_parede(c: Dictionary) -> void:
	## Quadro abstrato colado na parede (frente +z).
	var rng: RandomNumberGenerator = c["rng"]
	var frame := _m(c, "moldura", "moldura_preta")
	var canvas := Mats.surface({"p": "tecido", "a": "#ffffff", "b": "#ece8e0", "s": 0.4, "r": 0.8}, 1)
	var w := rng.randf_range(0.9, 1.3)
	var h := w * rng.randf_range(0.6, 0.8)
	_box(c, 0, 1.6, 0.02, Vector3(w + 0.06, h + 0.06, 0.035), frame)
	_box(c, 0, 1.6, -0.008, Vector3(w * 0.6, h * 0.6, 0.024), frame)
	_box(c, 0, 1.6, 0.04, Vector3(w, h, 0.004), canvas, Color(0.95, 0.93, 0.9))
	var palette := [Color(0.85, 0.45, 0.25), Color(0.15, 0.25, 0.35), Color(0.9, 0.75, 0.35), Color(0.55, 0.65, 0.6), Color(0.65, 0.25, 0.25)]
	for k in rng.randi_range(3, 6):
		var bw := rng.randf_range(0.1, w * 0.45)
		var bh := rng.randf_range(0.1, h * 0.5)
		_box(c, rng.randf_range(-w * 0.5 + bw * 0.5, w * 0.5 - bw * 0.5), 1.6 + rng.randf_range(-h * 0.5 + bh * 0.5, h * 0.5 - bh * 0.5), 0.043 + k * 0.0005, Vector3(bw, bh, 0.002), canvas, palette[rng.randi() % palette.size()])


static func _tv_parede(c: Dictionary) -> void:
	_rbox(c, 0, 1.5, 0.03, Vector3(1.64, 0.94, 0.04), 0.008, _m(c, "moldura", "metal_preto"))
	var black := Mats.surface({"p":"liso", "a":"#10161e", "r":0.16}, 1)
	_box(c, 0, 1.51, 0.052, Vector3(1.58, 0.88, 0.003), black)
	for side: float in [-0.45, 0.45]:
		_box(c, side, 1.5, -0.036, Vector3(0.075, 0.48, 0.095), black)
	var screen := _part(c, "screen", Vector3.ZERO)
	_display(screen.mb, screen.xf, Vector3(0, 1.51, 0.056), 0.78, 0.43, 3)


static func _logo_parede(c: Dictionary) -> void:
	## Emblema de cobre; o nome da empresa entra como Label3D no OfficeBuilder.
	var logo := _m(c, "logo", "logo_cobre")
	var mb: MeshBatch = c["mb"]
	for k in 12:
		var a := TAU * k / 12.0
		mb.box(_t(c, sin(a) * 0.225, 1.976 + cos(a) * 0.225, 0.03, 0.0, 0.0, -a), Vector3(0.038, 0.107, 0.03), logo)
	_box(c, 0, 1.976, 0.03, Vector3(0.16, 0.16, 0.03), logo)
	var palette: Array = c.ctx.get("identity", {}).get("colors", ["#21393d"])
	var accent := Color(palette[0]).srgb_to_linear()
	_box(c, 0, 1.85, 0.013, Vector3(2.28, 0.845, 0.006), Mats.surface("pintura_painel", 1), accent)
	_box(c, 0, 1.85, -0.007, Vector3(2.4, 0.9, 0.034), Mats.surface("ripado_madeira", 1), Color(0.85, 0.85, 0.85))
	_box(c, 0, 1.415, 0.012, Vector3(2.2, 0.01, 0.012), Mats.surface({"p":"liso", "a":"#ffd5a0", "ec":"#ffd5a0", "e":2.0}, 1))


static func _quadro_branco(c: Dictionary, standing: bool) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	var lousa := _m(c, "lousa", "quadro_lousa")
	var frame := _m(c, "moldura", "aluminio")
	var y := 1.45
	var zf := 0.02
	if standing:
		y = 1.3
		zf = 0.0
		for sx: float in [-0.62, 0.62]:
			_box(c, sx, 0.9, 0, Vector3(0.04, 1.8, 0.04), frame)
			_box(c, sx, 0.04, 0, Vector3(0.06, 0.04, 0.5), frame)
			for sz: float in [-0.22, 0.22]:
				(c["mb"] as MeshBatch).sphere(_t(c, sx, 0.025, sz), Vector3.ONE * 0.025, _s("metal_preto"), Color.WHITE, 4, 8)
	else:
		_box(c, 0, y, -0.008, Vector3(1.52, 0.84, 0.047), frame)
	var w := 1.2 if standing else 1.8
	var h := 0.9 if standing else 1.1
	_box(c, 0, y, zf, Vector3(w + 0.04, h + 0.04, 0.025), frame)
	_box(c, 0, y, zf + 0.014, Vector3(w, h, 0.004), lousa)
	_box(c, 0, y - h * 0.5 - 0.03, zf + 0.04, Vector3(w * 0.6, 0.02, 0.06), frame)
	var board := _part(c, "ink", Vector3(-w * 0.45, 0, 0))
	# rabiscos de reunião: linhas, caixas e setas
	var ink := [Color(0.1, 0.2, 0.6), Color(0.1, 0.1, 0.1), Color(0.75, 0.12, 0.12), Color(0.1, 0.5, 0.2)]
	var ink_m := Mats.surface({"p": "liso", "a": "#ffffff", "r": 0.5}, 0 if standing else 1)
	for k in rng.randi_range(6, 12):
		var lw := rng.randf_range(0.08, w * 0.35)
		_box(board, rng.randf_range(-w * 0.4, w * 0.4 - lw * 0.5), y + rng.randf_range(-h * 0.4, h * 0.4), zf + 0.017, Vector3(lw, 0.008, 0.001), ink_m, ink[rng.randi() % ink.size()])
	for k in 3:
		var bx := rng.randf_range(-w * 0.35, w * 0.35)
		var by := y + rng.randf_range(-h * 0.3, h * 0.3)
		var col: Color = ink[rng.randi() % ink.size()]
		for e: Array in [[0, 0.06, 0.2, 0.006], [0, -0.06, 0.2, 0.006], [0.1, 0, 0.006, 0.12], [-0.1, 0, 0.006, 0.12]]:
			_box(board, bx + float(e[0]), by + float(e[1]), zf + 0.017, Vector3(float(e[2]), float(e[3]), 0.001), ink_m, col)
	for k in 4:
		_box(c, -w * 0.3 + k * 0.05, y - h * 0.5 - 0.01, zf + 0.04, Vector3(0.012, 0.012, 0.12), ink_m, ink[k], PI * 0.5)
	for k in rng.randi_range(2, 5):
		_box(c, w * 0.32 + rng.randf_range(-0.08, 0.08), y + h * 0.3 - k * 0.1, zf + 0.018, Vector3(0.075, 0.075, 0.001), ink_m, [Color(1, 0.92, 0.4), Color(1, 0.6, 0.75), Color(0.6, 0.9, 1.0)][k % 3])


# ------------------------------------------------------------------ plantas, tapete, estrutura

static func _planta(c: Dictionary, scale: float) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	var vaso := _m(c, "vaso", "vaso_ceramica")
	var terra := _m(c, "terra", "terra_vaso_escura")
	var r := 0.24 * scale + 0.04
	var vh := 0.52 * scale + 0.06
	_cyl(c, 0, 0, 0, r * 0.82, r, vh, vaso, _tint(rng, Color.WHITE, 0.08), 20)
	_cyl(c, 0, vh - 0.03, 0, r * 0.94, r * 0.94, 0.012, terra, Color.WHITE, 18)
	if scale >= 0.9 and rng.randf() < 0.5:
		# palmeira-ráfis: vários caules com tufos
		var mb: MeshBatch = c["mb"]
		for k in 5:
			var a := TAU * k / 5.0 + rng.randf()
			var top := Vector3(sin(a) * 0.12, vh + rng.randf_range(0.9, 1.4), cos(a) * 0.12)
			mb.tube(PackedVector3Array([_t(c, sin(a) * 0.04, vh - 0.02, cos(a) * 0.04).origin, _t(c, top.x, top.y, top.z).origin]), PackedFloat32Array([0.018, 0.012]), _s("ripado_madeira"), Color(0.6, 0.5, 0.35), 6)
			_leaves(c, top.x, top.y, top.z, 0.45, 9, rng, 0.05)
	else:
		_leaves(c, 0, vh - 0.02, 0, (1.25 if scale >= 0.9 else 0.35), int(26 * maxf(scale, 0.5)), rng, 0.18 * scale)


static func _tapete(c: Dictionary) -> void:
	var tam: Array = (c["f"] as Dictionary).get("tam", [2.0, 1.4])
	if tam.size() < 2:
		tam = [2.0, 1.4]
	var m := _m(c, "tapete", "tapete_chefe")
	_rbox(c, 0, 0.007, 0, Vector3(float(tam[0]), 0.014, float(tam[1])), 0.005, m)


## Árvore de interior num canteiro redondo com banco de madeira em volta.
static func _arvore(c: Dictionary) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	var mb: MeshBatch = c["mb"]
	var wood := _m(c, "banco", "mesa_carvalho")
	_cyl(c, 0, 0, 0, 0.62, 0.62, 0.40, _m(c, "vaso", "vaso_ceramica"), Color.WHITE, 32)
	_cyl(c, 0, 0.40, 0, 0.72, 0.72, 0.055, wood, Color.WHITE, 32)
	_cyl(c, 0, 0.44, 0, 0.43, 0.43, 0.03, _m(c, "terra", "terra_vaso_escura"), Color.WHITE, 24)
	var bark := _s("ripado_madeira")
	var fork := Vector3(0.03, 1.35, -0.02)
	mb.tube(PackedVector3Array([_t(c, 0, 0.4, 0).origin, _t(c, 0.05, 0.9, 0.03).origin, _t(c, fork.x, fork.y, fork.z).origin]), PackedFloat32Array([0.075, 0.055, 0.045]), bark, Color(0.55, 0.42, 0.32), 9)
	for k in 6:
		var a := TAU * k / 6.0 + rng.randf() * 0.5
		var tip := fork + Vector3(sin(a) * rng.randf_range(0.28, 0.5), rng.randf_range(0.25, 0.72), cos(a) * rng.randf_range(0.28, 0.5))
		mb.tube(PackedVector3Array([_t(c, fork.x, fork.y - 0.05, fork.z).origin, _t(c, tip.x, tip.y, tip.z).origin]), PackedFloat32Array([0.03, 0.01]), bark, Color(0.55, 0.42, 0.32), 6)
		_foliage(c, tip, 0.40, 34, rng)
	_foliage(c, fork + Vector3(0, 0.78, 0), 0.44, 40, rng)


## Copa: folhas pequenas de dupla face em volta de um ponto, mais escuras embaixo.
static func _foliage(c: Dictionary, center: Vector3, radius: float, count: int, rng: RandomNumberGenerator) -> void:
	var mb: MeshBatch = c["mb"]
	var mat := _s("pintura_painel")
	for i in count:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.75, 1), rng.randf_range(-1, 1)).normalized()
		var root := center + dir * radius * rng.randf_range(0.35, 0.85)
		var tip := root + (dir + Vector3(0, -0.35, 0)) * rng.randf_range(0.13, 0.2)
		var side := dir.cross(Vector3(rng.randf(), 1, rng.randf())).normalized() * 0.045
		var mid := (root + tip) * 0.5 + Vector3.UP * 0.015
		var xf := _t(c, 0, 0, 0)
		var n := xf.basis * side.cross(tip - root).normalized()
		if n.y < 0.0:
			n = -n
		var shade := Color("2c5a32").lerp(Color("86ad4f"), clampf((dir.y + 0.7) * 0.5 + rng.randf_range(-0.15, 0.2), 0, 1))
		mb.quad(xf * root, xf * (mid + side), xf * tip, xf * (mid - side), n, mat, shade)
		mb.quad(xf * (mid - side), xf * tip, xf * (mid + side), xf * root, -n, mat, shade.darkened(0.2))


## Canteiro comprido e baixo, para dividir áreas sem parede.
static func _jardineira(c: Dictionary) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	_rbox(c, 0, 0.24, 0, Vector3(1.8, 0.48, 0.4), 0.02, _m(c, "corpo", "mesa_carvalho"))
	_box(c, 0, 0.03, 0, Vector3(1.72, 0.06, 0.34), _s("metal_preto"))
	_box(c, 0, 0.482, 0, Vector3(1.7, 0.012, 0.31), _s("terra_vaso_escura"))
	for i in 7:
		_leaves(c, -0.75 + i * 0.25, 0.48, rng.randf_range(-0.05, 0.05), rng.randf_range(0.34, 0.6), 7, rng, 0.05)


static func _fliperama(c: Dictionary) -> void:
	var paint := _s("pintura_painel")
	var main: Color = [Color("c23b32"), Color("2d5fa6"), Color("6a3fa0")][int(absf(c.f.xf.origin.x * 10.0)) % 3]
	var dark := Color("17191d")
	for sx: float in [-0.33, 0.33]:
		_rbox(c, sx, 0.86, -0.06, Vector3(0.03, 1.72, 0.62), 0.012, paint, main)
	_rbox(c, 0, 0.42, -0.06, Vector3(0.64, 0.84, 0.54), 0.015, paint, dark)
	_box(c, 0, 0.45, 0.213, Vector3(0.3, 0.36, 0.01), paint, main.darkened(0.35))
	for sx: float in [-0.07, 0.07]:
		_box(c, sx, 0.52, 0.222, Vector3(0.045, 0.07, 0.01), _s({"p": "liso", "a": "#ff9d3a", "e": 1.8, "ec": "#ff8a2a"}))
	_rbox(c, 0, 0.93, 0.13, Vector3(0.63, 0.05, 0.34), 0.012, paint, dark, 0.0, 0.16)
	_box(c, 0, 1.2, -0.02, Vector3(0.63, 0.56, 0.1), paint, dark)
	_box(c, 0, 1.22, 0.034, Vector3(0.5, 0.40, 0.01), _s({"p": "liso", "a": "#10253f", "r": 0.08, "e": 0.9, "ec": "#1d5fae"}))
	# Um jogo de nave em blocos grandes, visível de longe.
	var bright := ["#ffd84a", "#ff5a4a", "#7dffb0"]
	for row in 3:
		for k in 5:
			_box(c, -0.17 + k * 0.085, 1.36 - row * 0.06, 0.041, Vector3(0.045, 0.028, 0.004), _s({"p": "liso", "a": bright[row], "e": 2.0, "ec": bright[row]}))
	_box(c, 0.05, 1.09, 0.041, Vector3(0.07, 0.03, 0.004), _s({"p": "liso", "a": "#ffffff", "e": 2.0, "ec": "#ffffff"}))
	_rbox(c, 0, 1.62, 0.09, Vector3(0.63, 0.19, 0.2), 0.012, _s({"p": "liso", "a": "#ffcf5a", "e": 1.5, "ec": "#ffb52e"}))
	_box(c, 0, 1.62, 0.193, Vector3(0.44, 0.07, 0.006), paint, main)
	_cyl(c, -0.17, 0.95, 0.15, 0.007, 0.007, 0.09, _s("metal_preto"), Color.WHITE, 8)
	(c["mb"] as MeshBatch).sphere(_t(c, -0.17, 1.055, 0.15), Vector3(0.022, 0.022, 0.022), paint, Color("e02d2d"))
	for k in 4:
		_cyl(c, 0.04 + (k % 2) * 0.075, 0.95, 0.11 + k / 2 * 0.07, 0.019, 0.019, 0.018, paint, [Color("ffd84a"), Color("45c46b"), Color("e02d2d"), Color("3f86e8")][k], 12)


static func _cesta(c: Dictionary) -> void:
	var paint := _s("pintura_painel")
	_rbox(c, 0, 0.07, -0.25, Vector3(0.7, 0.14, 0.5), 0.03, paint, Color("25292e"))
	_cyl(c, 0, 0.12, -0.25, 0.035, 0.035, 2.2, _s("metal_preto"), Color.WHITE, 12)
	_box(c, 0, 2.08, -0.13, Vector3(0.05, 0.05, 0.22), _s("metal_preto"))
	_rbox(c, 0, 2.2, 0.0, Vector3(0.94, 0.64, 0.03), 0.01, paint, Color("f6f3ea"))
	for v: Array in [[0.0, 2.31, 0.32, 0.02], [0.0, 2.09, 0.32, 0.02], [-0.16, 2.2, 0.02, 0.24], [0.16, 2.2, 0.02, 0.24]]:
		_box(c, v[0], v[1], 0.018, Vector3(v[2], v[3], 0.006), paint, Color("d8472f"))
	var ring := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in 21:
		var a := TAU * k / 20.0
		ring.append(_t(c, sin(a) * 0.19, 2.02, 0.23 + cos(a) * 0.19).origin)
		radii.append(0.01)
	(c["mb"] as MeshBatch).tube(ring, radii, paint, Color("e8592c"), 6)
	for k in 12:
		for s: float in [-1.0, 1.0]:
			var a := TAU * k / 12.0
			var b := a + s * 0.5
			(c["mb"] as MeshBatch).tube(PackedVector3Array([_t(c, sin(a) * 0.19, 2.02, 0.23 + cos(a) * 0.19).origin, _t(c, sin(b) * 0.11, 1.7, 0.23 + cos(b) * 0.11).origin]), PackedFloat32Array([0.004, 0.004]), paint, Color("f2efe6"), 4)
	(c["mb"] as MeshBatch).sphere(_t(c, 0.42, 0.12, 0.35), Vector3(0.12, 0.12, 0.12), _s("couro_caramelo"), Color(1.25, 0.78, 0.5), 12, 18)


static func _coluna(c: Dictionary) -> void:
	var h: float = c["h"]
	_box(c, 0, h * 0.5, 0, Vector3(0.5, h, 0.5), Mats.surface(c.f.mat.get("corpo", "tinta_gelo"), 2))
	_box(c, 0, 0.05, 0, Vector3(0.52, 0.1, 0.52), _s("rodape"))


static func _pendente(c: Dictionary) -> void:
	var h: float = c["h"]
	var y := h - 0.75
	var body := _m(c, "corpo", "metal_preto")
	_rbox(c, 0, y, 0, Vector3(2.6, 0.06, 0.22), 0.015, body)
	_box(_part(c, "lamp", Vector3(0, y, 0)), 0, y - 0.032, 0, Vector3(2.5, 0.006, 0.17), _m(c, "luz", "luz_painel"))
	for sx: float in [-1.0, 1.0]:
		_cyl(c, sx, y + 0.03, 0, 0.003, 0.003, 0.72, body, Color.WHITE, 4)
		_cyl(c, sx, h - 0.02, 0, 0.04, 0.04, 0.02, body, Color.WHITE, 10)
