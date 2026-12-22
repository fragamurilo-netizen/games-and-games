extends RefCounted
## Capital planejada no cerrado. Concreto, cerâmica colorida e dispositivos de
## proteção solar seguem a modulação de cada edifício. As empenas das lâminas
## começam sobre os pilotis e a torre respeita o recuo dos últimos pavimentos.
## Tudo vai para o mesmo lote de geometria da fachada, sem nós ou colisões extras.

static var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/cidades/planalto_central.json"))


static func trim_palette(district: String, _key: int) -> Dictionary:
	var row: Dictionary = config.bairros.get(district, {})
	return {} if row.is_empty() else {"modelo": "brise", "cor": row.esmalte, "filete": row.concreto, "recuo": row.motivo == "lago"}


static func exterior(g: GeoBuf, b: Dictionary, xf: Transform3D, height: float, district: Dictionary, key: int) -> void:
	var district_data: Dictionary = config.bairros.get(district.get("nome", ""), {})
	if district_data.is_empty():
		return
	var enamel := Color(district_data.esmalte)
	var stone := Color(district_data.concreto)
	# Variações de queima e de insolação, sem consumir o gerador da célula.
	enamel = enamel.lerp(stone, float(key % 7) * 0.036)
	var kind := int(b.kind)
	var w := float(b.w)
	var d := float(b.d)
	var front := xf.translated_local(Vector3(0, 0, d * 0.5))
	var side := -1.0 if key & 1 else 1.0
	match kind:
		WorldCell.K_LAMINA:
			# Vão livre de 3,5 m. Cada superquadra tem uma empena de pastilhas
			# e uma faixa pintada diferente. O hall dos blocos retoma essa cor.
			var wall := xf.translated_local(Vector3(side * w * 0.5, 3.5, 0)).rotated_local(Vector3.UP, side * PI * 0.5)
			var span := d * 0.31
			var rise := height - 3.5
			_face(g, wall, 0, rise * 0.5, 0.032, span, rise, enamel)
			for level in 6:
				var xx := span * (0.18 if (level + key) % 2 == 0 else -0.18)
				var tile := wall.translated_local(Vector3(xx, (level + 0.5) * rise / 6, 0.055))
				_face(g, tile.rotated_local(Vector3.BACK, side * PI * 0.25), 0, 0, 0, 1.58, 1.58, stone)
			_face(g, front, 0, 3.64, 0.03, w, 0.28, enamel)
			_face(g, front, 0, height + 0.42, 0.03, w, 0.42, enamel)
			_fin(g, front, side * (w * 0.5 - 0.3), 3.55, height, 0.62, stone)
		WorldCell.K_TORRE, WorldCell.K_MINISTERIO:
			# A base comercial avança 70 cm até 7,2 m. As aletas começam
			# sobre ela e terminam na primeira laje de transição.
			var lo := 7.35 if b.floors >= 6 and minf(w, d) >= 14.0 else 4.95
			var hi := height - 6.0
			if b.floors >= 14 and minf(w, d) >= 16.0:
				hi = floorf(float(b.floors) * 0.7) * 3.4 + 2.0
			var n := 8 if kind == WorldCell.K_MINISTERIO else 3
			for j in n:
				var xx := w * ((j + 0.5) / n - 0.5)
				_fin(g, front, xx, lo, hi, 0.76 if kind == WorldCell.K_MINISTERIO else 0.44, stone if j % 2 == 0 else enamel)
			_face(g, front, 0, lo + 0.18, 0.034, w, 0.34, enamel)
		WorldCell.K_PREDIO, WorldCell.K_CAMPUS, WorldCell.K_BLOCO:
			# As sacadas ocupam 72% da frente. Os montantes coloridos ficam
			# no trecho livre das quinas, fora do vão de acesso.
			var blade := minf(0.68, w * 0.045)
			for sign_x: float in [-1.0, 1.0]:
				_fin(g, front, sign_x * (w * 0.5 - blade), 2.62, height + 0.69, blade, enamel)
			_face(g, front, 0, height + 0.62, 0.03, w, 0.18, stone)
			if kind == WorldCell.K_BLOCO:
				# Frente da caixa de escada, que fica 1,4 m à direita do limite.
				var stair := xf.translated_local(Vector3(w * 0.5 + 1.4, 0, 2.0))
				_face(g, stair, 0, height * 0.5, 0.03, 1.92, height, enamel)
				for i in int(b.floors):
					_face(g, stair, 0, i * 3.0 + 1.5, 0.048, 1.38, 0.35, stone)
			else:
				_face(g, front, 0, height + 0.26, 0.03, w, 0.45, enamel)
		WorldCell.K_MANSAO:
			# A ala lateral é recuada. A pala e o acabamento de madeira
			# assentam no volume principal, que tem apenas 62% da largura total.
			_hood(g, front, -w * 0.15, 3.08, w * 0.30, 1.08, stone)
			for i in 4:
				_face(g, front, -w * 0.235 + i * 0.22, 1.62, 0.04, 0.165, 2.78, enamel)
			_face(g, front, 0, height + 0.38, 0.04, w * 0.62, 0.58, enamel)
		WorldCell.K_CASA, WorldCell.K_SOBRADO:
			var edge := -w * 0.5 + 0.53
			match String(district_data.motivo):
				"cobogo":
					_screen(g, front, edge, enamel, stone, key)
				"platibanda":
					# A moldura acompanha o topo da platibanda dos sobrados
					# da vila velha, acima dos azulejos da fachada.
					var trim_y := height + 1.09 if kind == WorldCell.K_SOBRADO else 2.94
					_hood(g, front, 0, trim_y, w, 0.28, stone)
					for sign_x: float in [-1.0, 1.0]:
						_face(g, front, sign_x * (w * 0.5 - 0.2), trim_y * 0.5, 0.06, 0.32, trim_y, enamel)
				"lago":
					_hood(g, front, -w * 0.22, 2.47, w * 0.46, 0.79, stone)
					_fin(g, front, edge, 0.09, 2.40, 0.52, enamel)
				_:
					_fin(g, front, edge, 0.09, 2.58, 0.32, enamel)
					_face(g, front, -w * 0.26, 0.29, 0.033, w * 0.44, 0.39, stone)
		WorldCell.K_BARRACO:
			# Bandeira de ventilação entre a verga da porta e o friso da
			# laje. As lâminas variam entre madeira pintada e concreto.
			_face(g, front, 0, 2.30, 0.032, 1.04, 0.23, enamel.darkened(0.61))
			for i in 3:
				_face(g, front, 0, 2.23 + i * 0.07, 0.055, 1.0, 0.032, enamel if key % 2 else stone)
			_face(g, front, -w * 0.5 + 0.12, 1.18, 0.035, 0.19, 2.36, enamel)
		WorldCell.K_COMERCIO:
			# A testeira fica sobre o letreiro e não interfere no toldo.
			_face(g, front, 0, height + 0.45, 0.031, w, 0.68, enamel)
			var step := minf(w * 0.10, 0.58)
			for i in 5:
				var detail := front.translated_local(Vector3(side * (w * 0.49 - step * (i + 1)), height + 0.45, 0.052))
				_face(g, detail.rotated_local(Vector3.BACK, -0.44 * side), 0, 0, 0, step * 0.52, 0.56, stone)
		WorldCell.K_PALACIO, WorldCell.K_TERMINAL:
			# Viga de borda sobre o pórtico de pilares, no limite da cobertura.
			var beam := front.translated_local(Vector3(0, height - 0.4, 2.04))
			_face(g, beam, 0, 0, 0, w + 4.0, 0.48, enamel)
			for i in 7:
				_face(g, beam, (i - 3) * 1.46, 0, 0.03, 1.05, 0.49, stone)
		WorldCell.K_IGREJA:
			var tw := minf(w * 0.32, 4.5)
			var bell := front.translated_local(Vector3(0, 11.8, tw - 0.2))
			for i in 3:
				_face(g, bell, (i - 1) * tw * 0.19, 0, 0.034, tw * 0.12, 2.06, enamel)
			_hood(g, bell, 0, -1.1, tw, 0.35, stone)
		WorldCell.K_POSTO:
			_face(g, xf, 0, 5.62, 3.035 + d * 0.3, w * 0.75, 0.17, stone)
			_face(g, xf, 0, 5.90, 3.035 + d * 0.3, w * 0.75, 0.12, enamel)
		WorldCell.K_ESTADIO:
			# Faixa da torcida na frente do anel. As emendas seguem as 40
			# facetas reais das arquibancadas para não atravessar a parede.
			for i in range(5, 15):
				var a := TAU * i / 40.0
				var b_ang := TAU * (i + 1) / 40.0
				var p := xf * Vector3(cos(a) * (w * 0.5 + 0.06), 18.0, sin(a) * (d * 0.5 + 0.06))
				var q := xf * Vector3(cos(b_ang) * (w * 0.5 + 0.06), 18.0, sin(b_ang) * (d * 0.5 + 0.06))
				var up := Vector3.UP * 1.55
				var normal := (q - p).cross(up).normalized()
				if normal.dot(p - xf.origin) < 0.0:
					normal = -normal
				_quad(g, p, q, q + up, p + up, normal, Color(config.arena[i % 2]))


static func _quad(g: GeoBuf, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, color: Color) -> void:
	var w := a.distance_to(b)
	var h := a.distance_to(d)
	g.quad(a, b, c, d, normal, color, Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h), Vector2(WorldCell.S_PLAIN, 30))


static func _face(g: GeoBuf, wall: Transform3D, x: float, y: float, z: float, w: float, h: float, color: Color) -> void:
	var a := wall * Vector3(x - w * 0.5, y - h * 0.5, z)
	var b := a + wall.basis.x * w
	var u := wall.basis.y * h
	_quad(g, a, b, b + u, a + u, wall.basis.z, color)


static func _hood(g: GeoBuf, wall: Transform3D, x: float, y: float, w: float, d: float, color: Color) -> void:
	g.box(wall.translated_local(Vector3(x, y, d * 0.5)), Vector3(w, 0.14, d), color, WorldCell.S_PLAIN, WorldCell.S_PLAIN, 30.0, wall.origin.y, false)


static func _fin(g: GeoBuf, wall: Transform3D, x: float, bottom: float, top: float, depth: float, color: Color) -> void:
	if top <= bottom:
		return
	# Aleta vertical de concreto. A face posterior encosta na parede.
	var half := minf(0.115, depth * 0.23)
	var a := wall * Vector3(x - half, bottom, 0)
	var b := wall * Vector3(x + half, bottom, 0)
	var out := wall.basis.z * depth
	var u := wall.basis.y * (top - bottom)
	_quad(g, a, a + out, a + out + u, a + u, -wall.basis.x, color)
	_quad(g, b, b + out, b + out + u, b + u, wall.basis.x, color)
	_quad(g, a + out, b + out, b + out + u, a + out + u, wall.basis.z, color.lightened(0.15))
	_quad(g, a + u, b + u, b + out + u, a + out + u, wall.basis.y, color)
	_quad(g, a, b, b + out, a + out, -wall.basis.y, color)


static func _screen(g: GeoBuf, front: Transform3D, x: float, enamel: Color, stone: Color, key: int) -> void:
	# Cobogó junto à quina, afastado da porta e do portão da garagem.
	_face(g, front, x, 1.37, 0.034, 0.82, 2.26, stone)
	for row in 5:
		for col in 2:
			var tile := front.translated_local(Vector3(x + 0.39 * (col - 0.5), 0.51 + 0.43 * row, 0.055))
			var angle := 0.25 * PI if (key + col + row) % 2 else 0.0
			_face(g, tile.rotated_local(Vector3.BACK, angle), 0, 0, 0, 0.23, 0.23, enamel.darkened(0.14))


static func interior(plan: Dictionary, spec: Dictionary) -> void:
	var finish: Dictionary = config.bairros.get(spec.get("bairro", ""), {})
	if finish.is_empty():
		return
	var residential: bool = plan.tipo in ["residencia", "apartamentos"]
	var seed_id := int(spec.get("semente", 0))
	for id in plan.comodos:
		var room: Dictionary = plan.comodos[id]
		if room.get("externo", false):
			continue
		var family: Dictionary = plan.familias.get(room.unidade, {})
		var renovations: Array = family.get("reformas", [])
		if "em_obra" in renovations:
			continue
		var key := hash(Vector2i(seed_id, hash(room.unidade))) & 0x7fffffff
		# Hall e circulação comuns compartilham um revestimento lavável.
		# Depósitos, áreas clínicas, vitrines e ambientes de trabalho
		# especializados mantêm o acabamento próprio do estabelecimento.
		if room.tipo in ["hall", "corredor"] and room.unidade == "comum" and plan.tipo in ["residencia", "apartamentos", "escritorio", "hotel"]:
			room.piso = finish.entrada
			room.barrado = {"sup": finish.painel, "altura": 1.12}
		elif plan.tipo == "escritorio" and room.tipo == "recepcao":
			room.piso = finish.entrada
			room.barrado = {"sup": finish.painel, "altura": 1.28}
		elif residential and room.unidade != "comum":
			match String(room.tipo):
				"sala", "hall":
					if "piso_novo_sala" not in renovations and key % 4 != 0:
						room.piso = finish.piso
					if "pintura_nova" not in renovations and key % 5 != 1:
						room.parede = finish.parede
				"cozinha", "lavanderia":
					room.barrado = {"sup": finish.azulejo, "altura": 1.5}
				"banheiro":
					if "banheiro_reformado" not in renovations and key % 3 == 0:
						room.barrado = {"sup": finish.azulejo, "altura": 2.85}
