extends RefCounted
## Carrega a planta da casa (data/reality/casa.json) com as receitas de móveis próprias.

const HOUSE := "res://data/reality/casa.json"
const FURN := "res://data/reality/moveis.json"


static func load_layout() -> OfficeLayout:
	if FileAccess.file_exists(FURN):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FURN))
		if d is Dictionary:
			d.erase("_doc")
			DB.furniture.merge(d, true)
	var l := OfficeLayout.load_file(HOUSE)
	if l != null:
		_bedsides(l)
	return l


## Cama e espreguiçadeira se usam pela beirada: acha o lado livre de cada uma. A pessoa para ali de costas, senta e
## só então gira as pernas para dentro. `gate` é onde fica em pé, `out` é para onde olha.
static func _bedsides(l: OfficeLayout) -> void:
	for s: Dictionary in l.slots:
		var tag := str(s["tag"])
		if not (tag.begins_with("dormir") or tag == "sol" or str(s["pose"]) in ["supino", "bicicleta"]):
			continue
		var f: Dictionary = l.furniture[s["furn"]]
		var xf: Transform3D = f["xf"]
		var at: Vector3 = xf.affine_inverse() * (s["pos"] as Vector3)
		var box := Rect2()
		for r: Array in (f["def"] as Dictionary).get("bloqueia", []):
			var b := Rect2(float(r[0]), float(r[1]), float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))
			if b.grow(0.05).has_point(Vector2(at.x, at.z)):
				box = b
		if not box.has_area():
			continue
		# na cama de casal cada um tem o seu lado; na de solteiro vale o lado que tiver chão
		var sides: Array = [signf(at.x)] if absf(at.x) > 0.05 else [1.0, -1.0]
		var ride := str(s["pose"]) == "bicicleta"         # monta de lado, já virado para a frente
		var center := l.to_cell(l.room_center(str(s["room"])))
		var found := false
		for z: float in [0.15, 0.4, -0.1, 0.65, 0.85]:
			for k: float in sides:
				var p := xf * Vector3((box.end.x + 0.30) if k > 0.0 else (box.position.x - 0.30), 0.0, at.z + z)
				var c := l.to_cell(p)
				if found or l.nav.is_point_solid(c) or l.room_at(p) != s["room"] or l.nav.get_id_path(c, l.free_cell_near(center)).is_empty():
					continue
				found = true
				s["gate"] = p
				s["out"] = float(f["yaw"]) + (0.0 if ride else PI * 0.5 * k)
		if not found:
			# encostada dos dois lados: entra pelos pés; na bicicleta, por trás
			for x: float in [at.x, at.x * 0.5, 0.0]:
				s["gate"] = xf * Vector3(x, 0.0, box.position.y - 0.32 if ride else box.end.y + 0.32)
				if _clear(l, s["gate"]):
					break
			s["out"] = float(f["yaw"])
		s["approach"] = s["gate"]


## Ponto do chão que não cai dentro de móvel nenhum.
static func _clear(l: OfficeLayout, at: Vector3) -> bool:
	for f: Dictionary in l.furniture:
		var p: Vector3 = (f["xf"] as Transform3D).affine_inverse() * at
		for r: Array in (f["def"] as Dictionary).get("bloqueia", []):
			if p.x > float(r[0]) and p.x < float(r[2]) and p.z > float(r[1]) and p.z < float(r[3]):
				return false
	return true
