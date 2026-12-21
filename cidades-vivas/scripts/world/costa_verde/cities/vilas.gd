extends RefCounted
## O perfil da vila acompanha a casa do mapa até o interior da mesma família.

enum { REGION, STYLE, PRIMARY, SECONDARY, WALL, TILE, FLOORING }
static var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/cidades/vilas.json"))["perfis"]


static func region(name: String) -> String:
	return profiles[name][REGION] if profiles.has(name) else ""


static func exterior(g: GeoBuf, b: Dictionary, xf: Transform3D, height: float, district: Dictionary, key: int) -> void:
	var profile: Array = profiles[district["cidade"]]
	var color := Color(profile[PRIMARY if key % 4 != 0 else SECONDARY])
	var w := float(b.w)
	var front := xf.translated_local(Vector3(0.0, 0.0, float(b.d) * 0.5))
	if int(b.kind) in [WorldCell.K_GALPAO, WorldCell.K_USINA]:
		# Lanterna de ventilação na lateral do galpão e faixas de identificação.
		var panel := xf.translated_local(Vector3(w * 0.5, height * 0.71, 0.0))
		var span := minf(5.0, float(b.d) * 0.66)
		_trim(g, panel, Vector3(0.04, 0, 0), Vector3(0.10, 0.94, span), Color("#374045"))
		for i in 4:
			_trim(g, panel, Vector3(0.17, -0.33 + 0.22 * i, 0), Vector3(0.18, 0.06, span), color.lightened(0.18))
		return
	if int(b.kind) not in [WorldCell.K_CASA, WorldCell.K_SOBRADO, WorldCell.K_SITIO, WorldCell.K_PALAFITA, WorldCell.K_COMERCIO, WorldCell.K_BARRACO] or w < 3.5:
		return
	var y := minf(height - 0.13, 2.78)
	var span := minf(w - 0.25, 4.6)
	if profile[STYLE] == "ribeirinha":
		# Duas tábuas de arremate e um friso alto na fachada das casas de madeira.
		for side in [-1.0, 1.0]:
			_trim(g, front, Vector3(side * (w * 0.5 - 0.09), y * 0.5, 0.035), Vector3(0.17, y, 0.09), color)
		_trim(g, front, Vector3(0, y, 0.04), Vector3(w, 0.15, 0.10), color.lightened(0.14))
	elif profile[STYLE] == "beiral":
		# Mãos-francesas sob o beiral. A porta continua livre até a altura da verga.
		_trim(g, front, Vector3(0, y, 0.26), Vector3(span, 0.11, 0.60), color)
		for side in [-1.0, 1.0]:
			var brace := front * Transform3D(Basis(Vector3.RIGHT, PI * 0.25), Vector3(side * (span * 0.5 - 0.28), y - 0.26, 0.22))
			_trim(g, brace, Vector3.ZERO, Vector3(0.09, 0.58, 0.09), Color("#754931"))
	else:
		var canopy := front * Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, y, 0.45))
		_trim(g, canopy, Vector3.ZERO, Vector3(span, 0.08, 0.96), color)
		_trim(g, canopy, Vector3(0, -0.06, 0.47), Vector3(span, 0.15, 0.06), Color("#ecddbe"))
		if key % 3 == 0:
			_trim(g, canopy, Vector3(0, -0.14, 0.47), Vector3(span, 0.06, 0.07), color)


static func _trim(g: GeoBuf, xf: Transform3D, center: Vector3, size: Vector3, color: Color) -> void:
	g.box(xf.translated_local(center), size, color, WorldCell.S_PLAIN, WorldCell.S_PLAIN, 30.0, xf.origin.y, false)


static func interior(plan: Dictionary, spec: Dictionary) -> void:
	var profile: Array = profiles[spec.cidade]
	if plan.tipo != "residencia":
		return
	for ch in plan.comodos:
		var room: Dictionary = plan.comodos[ch]
		if room.get("externo", false):
			continue
		var family: Dictionary = plan.familias.get(room.unidade, {})
		var changes: Array = family.get("reformas", [])
		if "em_obra" in changes:
			continue
		if room.tipo in ["cozinha", "lavanderia"]:
			room["barrado"] = {"sup": profile[TILE], "altura": 1.5}
		elif room.tipo in ["sala", "hall"] and room.unidade != "comum":
			if "pintura_nova" not in changes:
				room.parede = profile[WALL]
			if "piso_novo_sala" not in changes:
				room.piso = profile[FLOORING]
