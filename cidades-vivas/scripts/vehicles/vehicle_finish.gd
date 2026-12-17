extends RefCounted
## A placa é gerada por execução, não identifica propriedade no save. O perfil
## persistido é só um projeto por modelo; aplicá-lo em outro exemplar é manual.
## A garagem física pode chamar Vehicle.open_garage() usando o mesmo painel.
const PATH := "user://garagem_visual.cfg"
const CATALOG := "res://data/vehicle_finishes.json"
static var catalog := {}


static func supported(def: Dictionary) -> bool:
	return def.get("classe") in ["carro", "moto"]


static func fields(def: Dictionary) -> Array:
	return ["tinta", "aros", "estofado"] if def.get("classe") == "moto" else ["tinta", "rodas", "teto", "estofado"]


static func options(key: String) -> Array:
	if catalog.is_empty():
		catalog = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	return catalog[key]


static func clean(def: Dictionary, raw: Dictionary) -> Dictionary:
	var out := {}
	for key: String in fields(def):
		var v: Variant = raw.get(key)
		out[key] = int(v) if v is int and v >= 0 and v < options(key).size() else 0
	return out


static func read(def: Dictionary, path := PATH) -> Dictionary:
	var cfg := ConfigFile.new()
	if not FileAccess.file_exists(path) or cfg.load(path) != OK:
		return {}
	var raw: Variant = cfg.get_value("modelos", String(def.id), null)
	return clean(def, raw) if raw is Dictionary else {}


static func save(def: Dictionary, design: Dictionary, path := PATH) -> Error:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(path):
		var err := cfg.load(path)
		if err != OK:
			return err
	cfg.set_value("modelos", String(def.id), clean(def, design))
	var err := cfg.save(path + ".tmp")
	if err != OK:
		return err
	return DirAccess.rename_absolute(path + ".tmp", path)


static func _value(design: Dictionary, key: String) -> Variant:
	return options(key)[int(design[key])][1]


## As partes físicas e a hierarquia ficam intactas. Troca apenas malhas de
## pintura e rodas, e o material de estofado local. Nunca edita DB.vehicles.
static func apply(p: VehicleBuilder.Parts, def: Dictionary, factory: Color, old: Color, design: Dictionary) -> Color:
	design = clean(def, design)
	var tint := DB.col(_value(design, "tinta"), factory)
	var roof := Color.TRANSPARENT
	var moto: bool = def.classe == "moto"
	if not moto:
		var choice := String(_value(design, "teto"))
		roof = tint if choice == "lataria" else DB.col(choice, DB.col(def.get("teto_contraste", ""), tint))
	_tint(p.root, old, tint, roof)
	var cover := DB.col(_value(design, "estofado"), Color.TRANSPARENT)
	var seat := DB.col(def.get("banco", "#282627")) if moto else DB.col(def.get("interior", "#2b2d31"))
	var fabric := VehicleBuilder._upholstery(seat)
	var highlight := VehicleBuilder._upholstery(seat.lightened(0.1)) if not moto else null
	for i in p.body.mesh.get_surface_count():
		var mat := p.body.mesh.surface_get_material(i)
		if mat == fabric or (highlight and mat == highlight):
			var next: Material = null
			if cover.a > 0:
				next = VehicleBuilder._upholstery(cover.lightened(0.1) if mat == highlight else cover)
			p.body.set_surface_override_material(i, next)
	var style := int(_value(design, "aros" if moto else "rodas"))
	if style < 0:
		style = VehicleBuilder.moto_spokes(def) if moto else int(def.get("aro", absi(hash(String(def.id))) % 4))
	for w: Node3D in p.wheels:
		var donor: Node3D
		var r := p.wheel_r
		if moto:
			var wide: bool = def.get("estilo") in ["custom", "esportiva"]
			var width := 0.104 if w.get_parent() in p.front_wheels else (0.184 if wide else 0.135)
			donor = VehicleBuilder._moto_wheel(r, width, style)
		else:
			var rim := Mats.painted(Color(0.78, 0.79, 0.8), 0.12, 0.95)
			donor = VehicleBuilder._wheel(r, 0.21 + maxf(r - 0.31, 0.0) * 0.5, rim, style)
		(w.get_child(0) as MeshInstance3D).mesh = (donor.get_child(0) as MeshInstance3D).mesh
		donor.free()
	return tint


static func _tint(n: Node, old: Color, tint: Color, roof: Color) -> void:
	if n is MeshInstance3D and n.mesh is ArrayMesh:
		var mi := n as MeshInstance3D
		var result := VehicleCache.repaint(mi.mesh, tint, old, roof)
		if result != mi.mesh:
			var overrides := []
			for i in mi.mesh.get_surface_count():
				overrides.append(mi.get_surface_override_material(i))
			mi.mesh = result
			for i in overrides.size():
				if overrides[i]:
					mi.set_surface_override_material(i, overrides[i])
	for c in n.get_children():
		_tint(c, old, tint, roof)
