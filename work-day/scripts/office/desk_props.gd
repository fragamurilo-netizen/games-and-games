class_name DeskProps
extends RefCounted
## Objetos pessoais em cima, embaixo e pendurados na mesa de cada funcionário. Saem do que a
## pessoa gosta, das manias e da vida dela (Employee.desk_items, mesa_estilo e vida), então a mesa
## de quem corre tem garrafa e tênis embaixo, a de quem torce tem flâmula no biombo, a de quem tem
## filho tem desenho pregado. Mesa sem dono fica vazia, só com o monitor desligado.
##
## Espaço da mesa (o mesmo do Furniture._estacao): tampo em y 0,75, frente para +z (onde a pessoa
## senta), monitor no fundo (z -0,25), teclado em z 0,08, biombo atrás em z -0,41.

const TOP := 0.75


# O retângulo cobre a base e as saliências de cada peça no tampo, em metros.
# O centro de clique também respeita a altura real, inclusive nas peças baixas.
const SIZES := {
	"livros": Vector3(0.23, 0.09, 0.27), "jornal": Vector3(0.30, 0.016, 0.22),
	"fone_grande": Vector3(0.28, 0.05, 0.21), "pote_marmita": Vector3(0.19, 0.08, 0.13),
	"suculentas": Vector3(0.23, 0.09, 0.08), "regador": Vector3(0.26, 0.12, 0.11),
	"foto_pet": Vector3(0.17, 0.17, 0.14), "garrafa_agua": Vector3(0.08, 0.23, 0.08),
	"garrafa_esporte": Vector3(0.08, 0.23, 0.08), "shaker": Vector3(0.10, 0.19, 0.10),
	"globo": Vector3(0.14, 0.19, 0.14), "calculadora": Vector3(0.12, 0.026, 0.17),
	"oculos_sol_mesa": Vector3(0.15, 0.012, 0.25), "terco": Vector3(0.14, 0.01, 0.20),
	"novelo": Vector3(0.11, 0.09, 0.21), "miniatura_carro": Vector3(0.13, 0.05, 0.14),
	"chaveiro": Vector3(0.09, 0.007, 0.08), "palheta": Vector3(0.08, 0.008, 0.06),
	"biscoitos": Vector3(0.15, 0.05, 0.21), "camera": Vector3(0.14, 0.10, 0.20),
	"copinhos": Vector3(0.15, 0.055, 0.12), "brinquedo_pet": Vector3(0.06, 0.06, 0.06),
}


static func _reserve_space(occupied: Array[Rect2], size: Vector2, hw: float) -> Vector2:
	# Primeiro as duas laterais. Deixa o apoio de punho livre na frente do teclado.
	var limit := hw - 0.015 - size.x * 0.5
	for row in 18:
		var z := -0.38 + size.y * 0.5 + row * 0.04
		if z + size.y * 0.5 > 0.31:
			break
		for side: float in [-1.0, 1.0]:
			for inset: float in [0.0, 0.16, 0.3]:
				var at := Vector2(side * (limit - inset), z)
				var area := Rect2(at - size * 0.5, size).grow(0.006)
				var fits := true
				for taken in occupied:
					if taken.intersects(area):
						fits = false
						break
				if fits:
					occupied.append(area)
					return at
	return Vector2.INF


static func draw(c: Dictionary, dono: Dictionary, baia: bool) -> void:
	var rng: RandomNumberGenerator = c["rng"]
	var hw := (1.16 if baia else 1.4) * 0.5
	var items: Array = (dono.get("itens", []) as Array).duplicate()
	var estilo := str(dono.get("estilo", ""))
	var occupied: Array[Rect2] = [
		Rect2(-0.23, -0.01, 0.46, 0.34), # teclado e mãos
		Rect2(0.24, -0.01, 0.11, 0.16), # mouse
	]
	var half_screen := 0.57 if c.get("dual_monitor", false) else 0.31
	occupied.append(Rect2(-half_screen, -0.40, half_screen * 2.0, 0.30))
	if baia:
		occupied.append(Rect2(-0.49, -0.28, 0.23, 0.17)) # suporte do headset
		occupied.append(Rect2(0.22, -0.08, 0.28, 0.36)) # roteiro de atendimento
	var wall_slots: Array = [-hw + 0.17, hw - 0.17]
	var floor_slots: Array = [Vector2(-hw + 0.3, -0.12), Vector2(-0.06, -0.2)]
	var pens := Vector2(-hw + 0.07 if baia else hw - 0.07, 0.25)
	_pen_cup(c, pens.x, pens.y, rng)
	occupied.append(Rect2(pens - Vector2(0.04, 0.04), Vector2(0.08, 0.08)))
	_bin(c, floor_slots.pop_front() as Vector2, rng)
	_cables(c, hw, baia, rng)
	if estilo == "baguncada":
		if not baia:
			var papers := _reserve_space(occupied, Vector2(0.32, 0.36), hw)
			if papers.is_finite():
				Furniture._papers(c, papers.x, papers.y, TOP, 6, rng)
		_post_its(c, hw, rng, 5)
	elif estilo == "arrumada" and not baia:
		_tray(c, -hw + 0.17, 0.10)
		occupied.append(Rect2(-hw + 0.04, -0.065, 0.26, 0.33))
	else:
		_post_its(c, hw, rng, rng.randi_range(0, 2))
	var cores: Array = dono.get("time_cores", [])
	# o mais pessoal primeiro: se faltar lugar, sobra a garrafa, não a foto do filho
	var first := ["foto_pet", "desenho_filho", "flamula_time", "caneca_time", "fotos_mural"]
	items.sort_custom(func(a: String, b: String) -> bool: return (first.find(a) if a in first else 99) < (first.find(b) if b in first else 99))
	var drawn := {}
	for it: String in items:
		if drawn.has(it) or not DeskInteractions.ITEM_LABELS.has(it):
			continue
		drawn[it] = true
		match it:
			"flamula_time", "fotos_mural", "cartao_postal", "versiculo", "desenho_filho", "post_its":
				if wall_slots.is_empty():
					continue
				var wx: float = wall_slots.pop_front()
				_on_panel(c, it, wx, cores, rng)
				_register(c, it, wx, 1.0, -0.388)
			"tenis_chao":
				if not floor_slots.is_empty():
					var shoe: Vector2 = floor_slots.pop_front()
					_sneakers(c, shoe, rng)
					_register(c, it, shoe.x, 0.06, shoe.y)
			_:
				var size: Vector3 = SIZES.get(it, Vector3(0.15, 0.10, 0.11))
				var p := _reserve_space(occupied, Vector2(size.x, size.z), hw)
				if not p.is_finite():
					continue
				_on_top(c, it, p, cores, dono, rng)
				_register(c, it, p.x, TOP + size.y * 0.5, p.y)
	if estilo == "baguncada":
		for k in 3:
			var paper := _reserve_space(occupied, Vector2(0.062, 0.06), hw)
			if paper.is_finite():
				_crumple(c, paper.x, paper.y, rng)
	if not baia and rng.randf() < 0.4:
		var phone := _reserve_space(occupied, Vector2(0.1, 0.17), hw)
		if phone.is_finite():
			Furniture._rbox(c, phone.x, TOP + 0.005, phone.y, Vector3(0.075, 0.01, 0.15), 0.004, Furniture._s("metal_preto"))
			Furniture._box(c, phone.x, TOP + 0.0105, phone.y, Vector3(0.068, 0.001, 0.135), _mat("#17262e", 0.1))
	# bolsa ou mochila no chão ao lado da cadeira
	if rng.randf() < 0.75:
		for v: Dictionary in Furniture._vagas(c, "trabalhar"):
			var vp: Array = v["p"]
			_bag(c, float(vp[0]) + 0.42, float(vp[1]) - 0.05, str(dono.get("sexo", "m")) == "f", rng)
			break


static func _register(c: Dictionary, item: String, x: float, y: float, z: float) -> void:
	if DeskInteractions.ITEM_LABELS.has(item):
		Furniture.register_interaction(c, item, Furniture._t(c, x, y, z).origin)


## Nas mesas dos sócios há notebook e luminária, e não há divisória.
static func executive(c: Dictionary, owner_data: Dictionary) -> void:
	var reception := str(c.f.id) == "recepcao"
	c.xf = c.xf.translated(Vector3.UP * (0.01 if reception else 0.02))
	var slots := [Vector2(-0.80, -0.07), Vector2(-0.71, 0.25), Vector2(0.81, 0.23)]
	if reception:
		slots = [Vector2(-0.82, 0.14), Vector2(0.85, 0.14)]
	for item: String in owner_data.get("itens", []):
		if slots.is_empty():
			break
		if not SIZES.has(item) or not DeskInteractions.ITEM_LABELS.has(item):
			continue
		var slot: Vector2 = slots.pop_front()
		_on_top(c, item, slot, owner_data.get("time_cores", []), owner_data, c.rng)
		_register(c, item, slot.x, TOP + SIZES[item].y * 0.5, slot.y)


static func vacant(c: Dictionary, baia: bool) -> void:
	## Mesa sem dono: nada pessoal, só um bloco de papel e a lixeira vazia.
	var hw := (1.16 if baia else 1.4) * 0.5
	Furniture._box(c, hw - 0.3, TOP + 0.006, 0.12, Vector3(0.15, 0.012, 0.21), Furniture._s("papelada"))
	_bin(c, Vector2(-hw + 0.3, -0.12), c["rng"])
	_cables(c, hw, baia, c["rng"])


# ------------------------------------------------------------------ itens

static func _cables(c: Dictionary, hw: float, baia: bool, rng: RandomNumberGenerator) -> void:
	## Cabos de verdade: do monitor e do teclado descem pela calha atrás do tampo até a régua no chão,
	## que vai à tomada de piso. A régua tem os plugues e o LED aceso.
	var previous_state := rng.state
	var mb: MeshBatch = c["mb"]
	var black := _mat("#151515", 0.55)
	var grey := _mat("#d9d9d4", 0.45)
	var zb := -0.33 if not baia else -0.3
	var strip := Vector2(hw - 0.32, zb + 0.02)
	# régua com 4 tomadas e 2 plugues, mais o fio até a tomada de piso
	mb.rbox(Furniture._t(c, strip.x, 0.022, strip.y), Vector3(0.3, 0.04, 0.055), 0.008, grey)
	for k in 2:
		mb.box(Furniture._t(c, strip.x - 0.09 + k * 0.07, 0.05, strip.y), Vector3(0.035, 0.03, 0.03), black)
	mb.box(Furniture._t(c, strip.x + 0.12, 0.043, strip.y + 0.015), Vector3(0.012, 0.004, 0.008), _mat("#ff3a2a", 0.3), Color(1, 0.3, 0.2))
	Furniture._box(c, hw - 0.08, 0.004, zb + 0.08, Vector3(0.12, 0.008, 0.12), _mat("#8c8c88", 0.35, 0.6))
	_wire(c, [Vector3(strip.x + 0.15, 0.02, strip.y), Vector3(hw - 0.12, 0.012, zb + 0.05), Vector3(hw - 0.08, 0.01, zb + 0.08)], 0.005, grey)
	# monitor: desce da base, passa pela calha (amarrado) e cai na régua
	var sag := rng.randf_range(0.02, 0.06)
	_wire(c, [Vector3(0.06, TOP + 0.03, -0.27), Vector3(0.1, TOP - 0.02, zb - 0.03), Vector3(0.14, TOP - 0.06, zb - 0.04),
		Vector3(0.16, 0.42 - sag, zb - 0.02), Vector3(strip.x - 0.12, 0.12, strip.y - 0.02), Vector3(strip.x - 0.09, 0.05, strip.y)], 0.0045, black)
	# teclado (às vezes sem fio: só o monitor)
	if rng.randf() < 0.6:
		_wire(c, [Vector3(-0.05, TOP + 0.01, 0.0), Vector3(-0.02, TOP + 0.005, -0.2), Vector3(0.12, TOP - 0.04, zb - 0.03),
			Vector3(0.2, 0.35, zb - 0.01), Vector3(strip.x - 0.02, 0.05, strip.y)], 0.0032, black)
	# amarra-cabos sob o tampo
	mb.box(Furniture._t(c, 0.14, TOP - 0.06, zb - 0.04), Vector3(0.03, 0.012, 0.03), _mat("#202020", 0.6))
	rng.state = previous_state


static func _wire(c: Dictionary, pts: Array, r: float, m: Material) -> void:
	var p := PackedVector3Array()
	var rad := PackedFloat32Array()
	# curva suave entre os pontos (Catmull-Rom), para o cabo cair e não dobrar em quina
	for i in pts.size() - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for k in 4:
			var t := k / 4.0
			var q := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)
			p.append(Furniture._t(c, q.x, q.y, q.z).origin)
			rad.append(r)
	var last: Vector3 = pts[-1]
	p.append(Furniture._t(c, last.x, last.y, last.z).origin)
	rad.append(r)
	(c["mb"] as MeshBatch).tube(p, rad, m, Color.WHITE, 5)


static func _lining(mesh: MeshBatch, at: Transform3D, bottom: float, top: float, height: float, segments: int, material: Material, tone := Color.WHITE) -> void:
	# A superfície principal descarta faces traseiras. A parede interna olha para o eixo.
	for k in segments:
		var a := TAU * k / segments
		var b := TAU * (k + 1) / segments
		var u := Vector3(cos(a), 0, sin(a))
		var v := Vector3(cos(b), 0, sin(b))
		mesh.quad(at * (u * bottom), at * (v * bottom), at * (v * top + Vector3.UP * height),
			at * (u * top + Vector3.UP * height), at.basis * -(u + v).normalized(), material, tone)


static func _mat(hex: String, r := 0.5, m := 0.0) -> Material:
	return Furniture._s({"p": "liso", "a": hex, "r": r, "m": m})


static func _team(cores: Array, i: int, fb: Color) -> Color:
	if cores.size() > i:
		return Color(str(cores[i]))
	return fb


static func _on_top(c: Dictionary, it: String, p: Vector2, cores: Array, dono: Dictionary, rng: RandomNumberGenerator) -> void:
	var x := p.x
	var z := p.y
	var y := TOP
	match it:
		"garrafa_esporte", "garrafa_agua", "shaker":
			var col := Color(0.2, 0.55, 0.85) if it == "garrafa_agua" else Color.from_hsv(rng.randf(), 0.65, 0.85)
			var mat := Furniture._s({"p": "liso", "a": "#ffffff", "r": 0.25}) if it != "garrafa_agua" else Furniture._s({"p": "liso", "a": "#cfe6f5", "r": 0.08, "m": 0.1})
			var hgt := 0.2 if it != "shaker" else 0.16
			var r := 0.036 if it != "shaker" else 0.045
			Furniture._cyl(c, x, y, z, r, r, hgt, mat, col, 14)
			Furniture._cyl(c, x, y + hgt, z, r * 0.8, r * 0.55, 0.035, _mat("#1c1c1c", 0.6), Color.WHITE, 12)
		"caneca", "caneca_cha", "caneca_engracada", "caneca_time":
			var mc := Color.WHITE
			if it == "caneca_time":
				mc = _team(cores, 0, Color(0.8, 0.2, 0.2))
			elif it == "caneca_engracada":
				mc = [Color(0.98, 0.85, 0.2), Color(0.95, 0.45, 0.6), Color(0.4, 0.8, 0.6)][rng.randi() % 3]
			var mug: MeshBatch = c.mb
			var ceramic := Furniture._s("loucas")
			var at := Furniture._t(c, x, y, z)
			# Louça aberta, com borda, líquido e uma alça vazada.
			mug.cyl(at, 0.037, 0.042, 0.095, ceramic, mc, 14, false)
			mug.cyl(at.translated_local(Vector3.UP * 0.094), 0.042, 0.037, 0.002, ceramic, mc, 14, false)
			_lining(mug, at.translated_local(Vector3.UP * 0.092), 0.037, 0.037, 0.004, 14, ceramic, mc)
			var tea := Color("9b582d") if it == "caneca_cha" else Color("3f291a")
			mug.cyl(at.translated_local(Vector3.UP * 0.090), 0.039, 0.039, 0.002, _mat("#ffffff", 0.18), tea)
			var handle := PackedVector3Array()
			var widths := PackedFloat32Array()
			for k in 9:
				var angle := PI * k / 8.0
				handle.append(at * Vector3(0.037 + 0.029 * sin(angle), 0.05 + 0.029 * cos(angle), 0))
				widths.append(0.006)
			mug.tube(handle, widths, ceramic, mc, 6)
			if it == "caneca_time":
				mug.cyl(at.translated_local(Vector3.UP * 0.035), 0.0393, 0.0407, 0.025, ceramic, _team(cores, 1, Color.WHITE), 14, false)
			if it == "caneca_cha":
				# linha e etiqueta do saquinho de chá
				Furniture._box(c, x - 0.045, y + 0.06, z, Vector3(0.003, 0.05, 0.003), _mat("#eeeeee"))
				Furniture._box(c, x - 0.047, y + 0.03, z, Vector3(0.004, 0.03, 0.025), _mat("#d4a017"))
		"boneco":
			var bc := Color.from_hsv(rng.randf(), 0.6, 0.8)
			Furniture._cyl(c, x, y, z, 0.03, 0.03, 0.006, _mat("#222222"))
			Furniture._cyl(c, x, y + 0.006, z, 0.022, 0.026, 0.07, _mat("#ffffff", 0.4), bc, 10)
			(c["mb"] as MeshBatch).sphere(Furniture._t(c, x, y + 0.1, z), Vector3(0.032, 0.03, 0.03), _mat("#f2d3b0", 0.45), Color.WHITE, 6, 10)
			(c["mb"] as MeshBatch).sphere(Furniture._t(c, x, y + 0.115, z - 0.004), Vector3(0.034, 0.022, 0.032), _mat("#ffffff", 0.5), bc.darkened(0.4), 6, 10, 0.0, 1.0)
		"fone_grande":
			_headphones(c, x, z, rng)
		"palheta":
			# Três palhetas num estojo aberto.
			var case := Furniture._t(c, x, y + 0.003, z)
			var mesh: MeshBatch = c.mb
			mesh.rbox(case, Vector3(0.077, 0.006, 0.052), 0.002, _mat("#28252a"))
			var outline := PackedVector2Array([Vector2(0, -0.017), Vector2(-0.012, -0.001), Vector2(-0.011, 0.009), Vector2(0, 0.013), Vector2(0.011, 0.009), Vector2(0.012, -0.001)])
			for k in 3:
				var piece := case * Transform3D(Basis(Vector3.UP, (k - 1) * 0.3) * Basis(Vector3.RIGHT, PI * 0.5), Vector3((k - 1) * 0.021, 0.004 + k * 0.001, 0))
				mesh.extrude(piece, outline, 0.001, _mat("#ffffff", 0.3), [Color("d89733"), Color("a94a55"), Color("5da6a2")][k])
		"livros", "jornal":
			if it == "jornal":
				Furniture._box(c, x, y + 0.008, z, Vector3(0.3, 0.016, 0.22), Furniture._s("papelada"), Color(0.82, 0.82, 0.8))
				var ink := _mat("#555555")
				Furniture._box(c, x, y + 0.017, z - 0.084, Vector3(0.26, 0.001, 0.026), ink)
				Furniture._box(c, x - 0.084, y + 0.017, z - 0.01, Vector3(0.083, 0.001, 0.09), ink)
				for k in 3:
					for line in 9:
						if k > 0 or line >= 6:
							Furniture._box(c, x + (k - 1) * 0.085, y + 0.017, z - 0.054 + line * 0.017, Vector3(0.073 - (line % 3) * 0.006, 0.001, 0.003), ink)
			else:
				var cols := [Color(0.55, 0.12, 0.12), Color(0.16, 0.25, 0.42), Color(0.15, 0.36, 0.22), Color(0.85, 0.75, 0.55), Color(0.3, 0.3, 0.32)]
				var hy := y
				for k in rng.randi_range(2, 4):
					var t := rng.randf_range(0.025, 0.045)
					var book := Furniture._t(c, x + rng.randf_range(-0.01, 0.01), hy + t * 0.5, z, rng.randf_range(-0.2, 0.2))
					var cover := _mat("#ffffff", 0.6)
					var tone: Color = cols[rng.randi() % cols.size()]
					var batch: MeshBatch = c.mb
					batch.box(book, Vector3(0.153, t - 0.006, 0.222), Furniture._s("papelada"))
					for side: float in [-1.0, 1.0]:
						batch.box(book.translated_local(Vector3(0, side * (t - 0.003) * 0.5, 0)), Vector3(0.16, 0.003, 0.23), cover, tone)
					batch.box(book.translated_local(Vector3(-0.078, 0, 0)), Vector3(0.004, t, 0.23), cover, tone.darkened(0.22))
					batch.box(book.translated_local(Vector3(0, t * 0.5 + 0.0004, -0.06)), Vector3(0.109, 0.0008, 0.014), cover, tone.lightened(0.6))
					hy += t
		"pote_marmita":
			Furniture._rbox(c, x, y + 0.035, z, Vector3(0.18, 0.07, 0.12), 0.015, _mat("#e8eef2", 0.3))
			Furniture._rbox(c, x, y + 0.075, z, Vector3(0.185, 0.014, 0.125), 0.006, _mat("#ffffff", 0.4), Color(0.3, 0.6, 0.85))
		"globo":
			Furniture._cyl(c, x, y, z, 0.045, 0.05, 0.012, _mat("#3a2a1a", 0.4))
			Furniture._box(c, x, y + 0.05, z, Vector3(0.006, 0.09, 0.006), _mat("#b08d57", 0.3, 0.7))
			(c["mb"] as MeshBatch).sphere(Furniture._t(c, x, y + 0.13, z), Vector3(0.065, 0.065, 0.065), Furniture._s({"p": "granito", "a": "#2e86c1", "b": "#58a55c", "s": 5.0, "r": 0.35}), Color.WHITE, 10, 16)
		"suculentas", "regador":
			if it == "regador":
				Furniture._cyl(c, x, y, z, 0.05, 0.045, 0.1, _mat("#5dade2", 0.4))
				(c["mb"] as MeshBatch).tube(PackedVector3Array([Furniture._t(c, x + 0.04, y + 0.03, z).origin, Furniture._t(c, x + 0.12, y + 0.11, z).origin]), PackedFloat32Array([0.008, 0.006]), _mat("#5dade2", 0.4), Color.WHITE, 6)
			else:
				for k in 3:
					var sx := x + (k - 1) * 0.075
					Furniture._cyl(c, sx, y, z, 0.03, 0.035, 0.055, Furniture._s("vaso_ceramica"), [Color(0.95, 0.95, 0.93), Color(0.85, 0.55, 0.4), Color(0.35, 0.45, 0.55)][k], 10)
					(c["mb"] as MeshBatch).sphere(Furniture._t(c, sx, y + 0.062, z), Vector3(0.034, 0.022, 0.034), Furniture._s({"p": "folhas", "a": "#6c9a5b", "b": "#a3c38c", "s": 8.0}), Color.WHITE, 5, 9)
		"camera":
			Furniture._rbox(c, x, y + 0.045, z, Vector3(0.13, 0.09, 0.07), 0.012, _mat("#1b1b1b", 0.5))
			Furniture._hcyl(c, x, y + 0.045, z + 0.06, 0.032, 0.06, _mat("#111111", 0.3), false)
			Furniture._hcyl(c, x, y + 0.045, z + 0.085, 0.033, 0.006, Furniture._s("inox"), false)
			Furniture._hcyl(c, x, y + 0.045, z + 0.091, 0.025, 0.004, _mat("#17262e", 0.1), false)
			Furniture._box(c, x, y + 0.09, z, Vector3(0.046, 0.02, 0.046), _mat("#111111", 0.3))
			Furniture._box(c, x, y + 0.091, z + 0.024, Vector3(0.032, 0.012, 0.003), Furniture._s("inox"))
			Furniture._cyl(c, x + 0.04, y + 0.09, z, 0.008, 0.008, 0.012, _mat("#9a9a9a", 0.3, 0.8))
		"terco":
			var mb: MeshBatch = c["mb"]
			var pts := PackedVector3Array()
			var rad := PackedFloat32Array()
			for k in 17:
				var a := TAU * k / 16.0
				pts.append(Furniture._t(c, x + cos(a) * 0.06, y + 0.004, z + sin(a) * 0.04).origin)
				rad.append(0.004)
			mb.tube(pts, rad, _mat("#7b4a2a", 0.4), Color.WHITE, 5)
			Furniture._box(c, x, y + 0.004, z + 0.07, Vector3(0.012, 0.004, 0.05), _mat("#c9b26b", 0.3, 0.7))
			Furniture._box(c, x, y + 0.004, z + 0.08, Vector3(0.035, 0.004, 0.012), _mat("#c9b26b", 0.3, 0.7))
		"oculos_sol_mesa":
			for s: float in [-1.0, 1.0]:
				Furniture._cyl(c, x + s * 0.035, y, z, 0.028, 0.028, 0.006, _mat("#111111", 0.15), Color.WHITE, 12)
			Furniture._box(c, x, y + 0.004, z, Vector3(0.02, 0.004, 0.006), _mat("#111111"))
			Furniture._box(c, x - 0.065, y + 0.004, z - 0.06, Vector3(0.004, 0.004, 0.12), _mat("#111111"))
			Furniture._box(c, x + 0.065, y + 0.004, z - 0.06, Vector3(0.004, 0.004, 0.12), _mat("#111111"))
		"foto_pet", "desenho_filho_mesa":
			_frame(c, x, z, rng, 0.45 * signf(-x) if x != 0.0 else 0.3, true)
		"brinquedo_pet":
			var bc2: Color = [Color(0.9, 0.2, 0.2), Color(0.2, 0.6, 0.9), Color(0.95, 0.8, 0.2)][rng.randi() % 3]
			(c["mb"] as MeshBatch).sphere(Furniture._t(c, x, y + 0.03, z), Vector3(0.03, 0.03, 0.03), _mat("#ffffff", 0.6), bc2, 6, 10)
		"calculadora":
			var calc := Furniture._t(c, x, y + 0.01, z, rng.randf_range(-0.15, 0.15))
			var batch: MeshBatch = c.mb
			batch.rbox(calc, Vector3(0.09, 0.02, 0.15), 0.006, _mat("#2b2b2b", 0.5))
			batch.box(calc.translated_local(Vector3(0, 0.011, -0.045)), Vector3(0.07, 0.002, 0.03), _mat("#9fae8f", 0.3))
			var key := _mat("#ffffff", 0.6)
			for row in 5:
				for col in 4:
					var pos := Vector3((col - 1.5) * 0.019, 0.013, -0.014 + row * 0.018)
					batch.box(calc.translated_local(pos), Vector3(0.015, 0.006, 0.014), key, Color("dd8534") if col == 3 else Color("e0e2de"))
		"novelo":
			var nc := Color.from_hsv(rng.randf(), 0.55, 0.85)
			(c["mb"] as MeshBatch).sphere(Furniture._t(c, x, y + 0.045, z), Vector3(0.05, 0.045, 0.05), Furniture._s({"p": "tecido", "a": "#ffffff", "b": "#dddddd", "s": 20.0}), nc, 8, 12)
			for s: float in [-1.0, 1.0]:
				(c["mb"] as MeshBatch).tube(PackedVector3Array([Furniture._t(c, x + s * 0.02, y + 0.06, z - 0.07).origin, Furniture._t(c, x + s * 0.01, y + 0.03, z + 0.1).origin]), PackedFloat32Array([0.003, 0.003]), _mat("#cfcfcf", 0.3, 0.7), Color.WHITE, 5)
		"miniatura_carro":
			var cc := Color.from_hsv(rng.randf(), 0.75, 0.8)
			var yaw := rng.randf_range(-0.6, 0.6)
			Furniture._rbox(c, x, y + 0.025, z, Vector3(0.05, 0.022, 0.11), 0.008, _mat("#ffffff", 0.2, 0.4), cc, yaw)
			var car := Furniture._t(c, x, y, z, yaw)
			var batch: MeshBatch = c.mb
			batch.rbox(car.translated_local(Vector3(0, 0.042, 0.005)), Vector3(0.045, 0.018, 0.055), 0.008, _mat("#203040", 0.1))
			for side: float in [-1.0, 1.0]:
				for end: float in [-1.0, 1.0]:
					var wheel := car * Transform3D(Basis(Vector3.BACK, -side * PI * 0.5), Vector3(0.018 * side, 0.012, end * 0.033))
					batch.cyl(wheel, 0.012, 0.012, 0.01, _mat("#1c1c1c", 0.6), Color.WHITE, 10)
					batch.cyl(wheel.translated_local(Vector3(0, 0.01, 0)), 0.006, 0.006, 0.001, Furniture._s("aluminio"), Color.WHITE, 8)
		"chaveiro":
			Furniture._cyl(c, x, y, z, 0.015, 0.015, 0.003, _mat("#bdbdbd", 0.3, 0.9), Color.WHITE, 10)
			Furniture._box(c, x + 0.02, y + 0.003, z + 0.01, Vector3(0.012, 0.004, 0.045), _mat("#bdbdbd", 0.3, 0.9), Color.WHITE, 0.4)
		"biscoitos":
			var pc: Color = [Color(0.85, 0.2, 0.15), Color(0.2, 0.35, 0.75), Color(0.95, 0.7, 0.1)][rng.randi() % 3]
			Furniture._rbox(c, x, y + 0.025, z, Vector3(0.07, 0.05, 0.19), 0.01, _mat("#ffffff", 0.3), pc, rng.randf_range(-0.4, 0.4))
		"copinhos":
			for k in 3:
				Furniture._cyl(c, x + k * 0.045 - 0.045, y, z + (k % 2) * 0.03, 0.022, 0.028, 0.055, _mat("#f4f1ea", 0.6), Color.WHITE, 10)
		_:
			pass


static func _on_panel(c: Dictionary, it: String, wx: float, cores: Array, rng: RandomNumberGenerator) -> void:
	## Pregado na frente do biombo (z -0,39), entre 0,85 e 1,15 de altura.
	var z := -0.388
	var mb: MeshBatch = c["mb"]
	match it:
		"flamula_time":
			var c1 := _team(cores, 0, Color(0.8, 0.2, 0.2))
			var c2 := _team(cores, 1, Color.WHITE)
			var poly := PackedVector2Array([Vector2(-0.13, 0.06), Vector2(-0.13, -0.06), Vector2(0.15, 0.0)])
			mb.extrude(Furniture._t(c, wx, 1.0, z), poly, 0.003, _mat("#ffffff", 0.8), c1)
			mb.extrude(Furniture._t(c, wx - 0.1, 1.0, z + 0.002), PackedVector2Array([Vector2(-0.03, 0.05), Vector2(-0.03, -0.05), Vector2(0.03, -0.035), Vector2(0.03, 0.035)]), 0.003, _mat("#ffffff", 0.8), c2)
			mb.tube(PackedVector3Array([Furniture._t(c, wx - 0.135, 1.07, z + 0.003).origin, Furniture._t(c, wx - 0.135, 0.93, z + 0.003).origin]), PackedFloat32Array([0.004, 0.004]), _mat("#6b4a2a"), Color.WHITE, 5)
		"fotos_mural":
			for k in 3:
				var fx := wx + (k - 1) * 0.085 + rng.randf_range(-0.01, 0.01)
				var fy := 1.0 + rng.randf_range(-0.04, 0.05)
				Furniture._box(c, fx, fy, z, Vector3(0.075, 0.1, 0.003), _mat("#f5f5f5", 0.6))
				Furniture._box(c, fx, fy + 0.008, z + 0.002, Vector3(0.062, 0.07, 0.002), _mat("#ffffff", 0.4), Color.from_hsv(rng.randf(), 0.4, 0.7))
				_pin(c, fx, fy + 0.045, z, rng)
		"cartao_postal":
			Furniture._box(c, wx, 0.98, z, Vector3(0.15, 0.1, 0.003), _mat("#ffffff", 0.5), Color(0.35, 0.6, 0.85))
			Furniture._box(c, wx, 0.95, z + 0.002, Vector3(0.15, 0.035, 0.002), _mat("#ffffff", 0.5), Color(0.92, 0.82, 0.55))
			_pin(c, wx, 1.025, z, rng)
		"versiculo":
			Furniture._box(c, wx, 1.0, z, Vector3(0.12, 0.08, 0.003), _mat("#f3ead2", 0.7))
			for k in 3:
				Furniture._box(c, wx, 1.015 - k * 0.018, z + 0.002, Vector3(0.09 - k * 0.02, 0.005, 0.001), _mat("#5a4a3a"))
			_pin(c, wx, 1.035, z, rng)
		"desenho_filho":
			Furniture._box(c, wx, 0.98, z, Vector3(0.21, 0.15, 0.002), _mat("#ffffff", 0.7), Color(0.98, 0.98, 0.96), 0.0)
			# casinha, sol e gente de palito em giz de cera
			Furniture._box(c, wx - 0.04, 0.95, z + 0.002, Vector3(0.06, 0.05, 0.001), _mat("#ffffff"), Color(0.9, 0.3, 0.25))
			mb.extrude(Furniture._t(c, wx - 0.04, 0.985, z + 0.002), PackedVector2Array([Vector2(-0.04, 0.0), Vector2(0.04, 0.0), Vector2(0.0, 0.035)]), 0.001, _mat("#ffffff"), Color(0.55, 0.3, 0.15))
			mb.cyl(Furniture._t(c, wx + 0.07, 1.03, z + 0.002, 0, PI * 0.5), 0.018, 0.018, 0.001, _mat("#ffffff"), Color(0.98, 0.8, 0.1), 10)
			Furniture._box(c, wx + 0.04, 0.95, z + 0.002, Vector3(0.004, 0.04, 0.001), _mat("#ffffff"), Color(0.2, 0.3, 0.8))
			Furniture._box(c, wx, 0.912, z + 0.002, Vector3(0.2, 0.01, 0.001), _mat("#ffffff"), Color(0.3, 0.7, 0.3))
			_pin(c, wx, 1.045, z, rng)
		"post_its":
			# Este conjunto acompanha o ponto de interação no próprio biombo.
			for k in 4:
				var px := wx + (k % 2 - 0.5) * 0.078
				var py := 1.0 + (k / 2 - 0.5) * 0.078
				var col := Color("f6d656") if k % 2 == 0 else Color("83d5ca")
				Furniture._box(c, px, py, z, Vector3(0.072, 0.072, 0.002), _mat("#ffffff", 0.7), col)
				for line in 3:
					Furniture._box(c, px - line * 0.003, py + 0.01 - line * 0.012, z + 0.0015, Vector3(0.046 - line * 0.006, 0.002, 0.001), _mat("#555555"))


static func _pin(c: Dictionary, x: float, y: float, z: float, rng: RandomNumberGenerator) -> void:
	(c["mb"] as MeshBatch).sphere(Furniture._t(c, x, y, z + 0.006), Vector3(0.006, 0.006, 0.006), _mat("#ffffff", 0.3), Color.from_hsv(rng.randf(), 0.8, 0.9), 4, 6)


static func _post_its(c: Dictionary, hw: float, rng: RandomNumberGenerator, n: int) -> void:
	## Lembretes colados na borda do monitor e no biombo.
	var cols := [Color(1.0, 0.92, 0.35), Color(1.0, 0.6, 0.75), Color(0.55, 0.85, 1.0), Color(0.6, 0.95, 0.55)]
	for k in n:
		# nas pontas do biombo, que o monitor não tapa
		var x := (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.36, maxf(hw - 0.08, 0.4))
		var y := rng.randf_range(0.81, 0.86)
		Furniture._box(c, x, y, -0.386, Vector3(0.075, 0.075, 0.002), _mat("#ffffff", 0.7), cols[rng.randi() % cols.size()], 0.0)


static func _pen_cup(c: Dictionary, x: float, z: float, rng: RandomNumberGenerator) -> void:
	Furniture._cyl(c, x, TOP, z, 0.035, 0.035, 0.1, _mat("#2a2a2a", 0.45), Color.WHITE, 12)
	var pens := [Color(0.1, 0.2, 0.7), Color(0.8, 0.1, 0.1), Color(0.1, 0.1, 0.1), Color(0.95, 0.8, 0.1)]
	for k in 4:
		var a := TAU * k / 4.0 + rng.randf()
		var top := Furniture._t(c, x + cos(a) * 0.03, TOP + 0.16, z + sin(a) * 0.03).origin
		var bot := Furniture._t(c, x + cos(a) * 0.01, TOP + 0.02, z + sin(a) * 0.01).origin
		(c["mb"] as MeshBatch).tube(PackedVector3Array([bot, top]), PackedFloat32Array([0.0045, 0.0045]), _mat("#ffffff", 0.4), pens[k], 5)


static func _bin(c: Dictionary, p: Vector2, rng: RandomNumberGenerator) -> void:
	## Lixeira de tela embaixo da mesa, às vezes com papel amassado.
	var mesh: MeshBatch = c.mb
	var base := Furniture._t(c, p.x, 0.0, p.y)
	var rim := _mat("#1a1a1a", 0.5, 0.5)
	mesh.cyl(base, 0.12, 0.14, 0.3, _mat("#2b2b2b", 0.6, 0.4), Color.WHITE, 16, false)
	_lining(mesh, base, 0.115, 0.134, 0.303, 16, rim)
	mesh.cyl(base, 0.12, 0.12, 0.005, rim, Color.WHITE, 16)
	mesh.cyl(base.translated_local(Vector3.UP * 0.29), 0.142, 0.142, 0.012, rim, Color.WHITE, 16, false)
	mesh.cyl(base.translated_local(Vector3.UP * 0.302), 0.142, 0.134, 0.001, rim, Color.WHITE, 16, false)
	if rng.randf() < 0.6:
		for k in 3:
			var pos := Vector3((k % 2 - 0.5) * 0.065, 0.053 + k * 0.078, 0)
			mesh.sphere(base.translated_local(pos), Vector3(0.074, 0.052, 0.067), Furniture._s("papelada"), Color(0.95, 0.95, 0.93), 3, 6)


static func _crumple(c: Dictionary, x: float, z: float, rng: RandomNumberGenerator) -> void:
	(c["mb"] as MeshBatch).sphere(Furniture._t(c, x, TOP + 0.025, z, rng.randf() * TAU), Vector3(0.03, 0.025, 0.028), Furniture._s("papelada"), Color(0.96, 0.96, 0.94), 3, 6)


static func _tray(c: Dictionary, x: float, z: float) -> void:
	## Bandeja de documentos de dois andares, papéis alinhados.
	var m := _mat("#3a3a3a", 0.5, 0.3)
	for k in 2:
		var y := TOP + k * 0.07
		Furniture._box(c, x, y + 0.005, z, Vector3(0.26, 0.01, 0.33), m)
		Furniture._box(c, x - 0.125, y + 0.03, z, Vector3(0.01, 0.05, 0.33), m)
		Furniture._box(c, x + 0.125, y + 0.03, z, Vector3(0.01, 0.05, 0.33), m)
		Furniture._box(c, x, y + 0.012 + k * 0.002, z, Vector3(0.21, 0.006, 0.297), Furniture._s("papelada"))


static func _frame(c: Dictionary, x: float, z: float, rng: RandomNumberGenerator, yaw: float, _pet: bool) -> void:
	## Porta-retrato inclinado com uma foto colorida (o bicho, a família).
	var b := Furniture._t(c, x, TOP, z, yaw)
	var mb: MeshBatch = c["mb"]
	var tilt := b * Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0, 0.0, 0))
	mb.rbox(tilt * Transform3D(Basis.IDENTITY, Vector3(0, 0.085, 0)), Vector3(0.14, 0.17, 0.014), 0.004, Furniture._s("moldura_preta"))
	mb.box(tilt * Transform3D(Basis.IDENTITY, Vector3(0, 0.085, 0.0075)), Vector3(0.11, 0.14, 0.002), _mat("#ffffff", 0.3), Color.from_hsv(rng.randf_range(0.05, 0.6), 0.35, 0.75))
	var print_mat := _mat("#ffffff", 0.4)
	var fur := Color("b57648")
	mb.sphere(tilt.translated_local(Vector3(0, 0.045, 0.009)), Vector3(0.04, 0.03, 0.001), print_mat, fur.darkened(0.2), 5, 10)
	mb.sphere(tilt.translated_local(Vector3(0, 0.09, 0.010)), Vector3(0.033, 0.032, 0.001), print_mat, fur, 6, 12)
	mb.sphere(tilt.translated_local(Vector3(0, 0.077, 0.011)), Vector3(0.016, 0.011, 0.001), print_mat, Color("ead2aa"), 4, 8)
	mb.sphere(tilt.translated_local(Vector3(0, 0.081, 0.012)), Vector3(0.006, 0.005, 0.001), print_mat, Color("282022"), 4, 6)
	for side: float in [-1.0, 1.0]:
		var ear := tilt * Transform3D(Basis(Vector3.BACK, side * 0.27), Vector3(side * 0.031, 0.099, 0.011))
		mb.sphere(ear, Vector3(0.012, 0.024, 0.001), print_mat, fur.darkened(0.42), 4, 8)
		mb.sphere(tilt.translated_local(Vector3(side * 0.012, 0.095, 0.011)), Vector3(0.004, 0.005, 0.001), print_mat, Color("282022"), 4, 6)


static func _headphones(c: Dictionary, x: float, z: float, rng: RandomNumberGenerator) -> void:
	var mb: MeshBatch = c["mb"]
	var dark := _mat("#1d1d1d", 0.45)
	var band := Furniture._t(c, x, TOP + 0.025, z - 0.015, rng.randf_range(-0.12, 0.12))
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	for k in 9:
		var a := PI * k / 8.0
		pts.append(band * Vector3(cos(a) * 0.085, 0, sin(a) * 0.075))
		rad.append(0.011)
	mb.tube(pts, rad, dark, Color.WHITE, 6)
	for s: float in [-1.0, 1.0]:
		var p := band.translated_local(Vector3(s * 0.085, 0.005, 0))
		mb.cyl(p * Transform3D(Basis.IDENTITY, Vector3(0, -0.03, 0)), 0.045, 0.045, 0.035, dark, Color.WHITE, 14)
		mb.cyl(p.translated_local(Vector3(0, 0.005, 0)), 0.041, 0.033, 0.012, Furniture._s("couro_preto"), Color.WHITE, 14)
		mb.cyl(p.translated_local(Vector3(0, 0.017, 0)), 0.025, 0.025, 0.002, Furniture._s("metal_grafite"), Color.WHITE, 14)


static func _sneakers(c: Dictionary, p: Vector2, rng: RandomNumberGenerator) -> void:
	var col := Color.from_hsv(rng.randf(), 0.5, 0.9)
	for s: float in [-1.0, 1.0]:
		var x := p.x + s * 0.06
		var yaw := rng.randf_range(-0.3, 0.3)
		Furniture._rbox(c, x, 0.03, p.y, Vector3(0.09, 0.05, 0.27), 0.02, _mat("#f2f2f2", 0.6), Color.WHITE, yaw)
		Furniture._rbox(c, x, 0.07, p.y - 0.02, Vector3(0.085, 0.06, 0.2), 0.025, _mat("#ffffff", 0.6), col, yaw)


static func _bag(c: Dictionary, x: float, z: float, fem: bool, rng: RandomNumberGenerator) -> void:
	var mb: MeshBatch = c["mb"]
	if fem and rng.randf() < 0.75:
		# bolsa de couro com alça
		var col: Color = [Color(0.25, 0.14, 0.08), Color(0.1, 0.1, 0.1), Color(0.6, 0.45, 0.3), Color(0.55, 0.12, 0.15)][rng.randi() % 4]
		var yaw := rng.randf_range(-0.6, 0.6)
		Furniture._rbox(c, x, 0.13, z, Vector3(0.32, 0.24, 0.13), 0.03, Furniture._s("couro_marrom"), col.lightened(0.3), yaw)
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		for k in 7:
			var a := PI * k / 6.0
			pts.append(Furniture._t(c, x, 0.25, z, yaw) * Vector3(cos(a) * 0.11, sin(a) * 0.12, 0))
			rad.append(0.008)
		mb.tube(pts, rad, Furniture._s("couro_marrom"), col.lightened(0.3), 5)
	else:
		# mochila em pé encostada
		var col2: Color = [Color(0.15, 0.15, 0.18), Color(0.2, 0.3, 0.5), Color(0.35, 0.35, 0.3), Color(0.5, 0.15, 0.15)][rng.randi() % 4]
		var yaw2 := rng.randf_range(-0.8, 0.8)
		Furniture._rbox(c, x, 0.22, z, Vector3(0.3, 0.42, 0.16), 0.06, Furniture._s({"p": "tecido", "a": "#ffffff", "b": "#dddddd", "s": 12.0}), col2, yaw2)
		var pocket := Furniture._t(c, x, 0.14, z, yaw2).translated_local(Vector3(0, 0, 0.09))
		mb.rbox(pocket, Vector3(0.22, 0.18, 0.06), 0.03, Furniture._s({"p": "tecido", "a": "#ffffff", "b": "#dddddd", "s": 12.0}), col2.darkened(0.15))
		mb.box(pocket.translated_local(Vector3(0, 0.05, 0.030)), Vector3(0.18, 0.005, 0.003), Furniture._s("metal_preto"))
		mb.box(pocket.translated_local(Vector3(0.07, 0.038, 0.032)), Vector3(0.009, 0.025, 0.004), Furniture._s("aluminio"))
