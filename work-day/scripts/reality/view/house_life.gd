extends RefCounted


const DB = preload("res://scripts/reality/sim/defs.gd")
var dishes: MultiMesh
var meals: MultiMesh
var linen: MultiMesh
var laundry: MultiMesh
var _rack: Array[Transform3D] = []
var _food: Array[Transform3D] = []
var _idx := {}


const Props := preload("res://scripts/reality/view/avatar_props.gd")
var covers: MultiMesh
var taps: MultiMesh
var heat: MultiMesh
var _seats := {}
var _stoves := {}
var _sinks := {}
var _fridges: Array[Dictionary] = []


func fridge(h: Node3D, xf: Transform3D, doors: Array) -> void:
	var pivot := xf * Vector3(0, 0, 0.8)
	var pair: Array[MeshInstance3D] = []
	for i in 2:
		var node: MeshInstance3D = h._add(doors[i], "Geladeira", h._lay("K"))
		node.transform = xf * Transform3D(Basis.IDENTITY, Vector3((-1 if i == 0 else 1) * 0.47, 0, 0.33))
		pair.append(node)
	_fridges.append({"door": pair, "xf": xf, "pos": _key(pivot), "angle": 0.0, "active": false})


func step(dt: float) -> void:
	for data in _fridges:
		var before: float = data.angle
		data.angle = move_toward(before, 1.0 if data.active else 0.0, dt * 1.15)
		if before == data.angle: continue
		var theta := smoothstep(0.0, 1.0, data.angle) * 1.33
		for i in 2:
			var sign_ := -1 if i == 0 else 1
			data.door[i].transform = data.xf * Transform3D(Basis(Vector3.UP, sign_ * theta), Vector3(sign_ * 0.47, 0, 0.33))


static func _key(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x * 100), roundi(p.z * 100))


func _stations(h: Node3D) -> void:
	for slot: Dictionary in h.layout.slots:
		if slot.tag not in ["comer", "louca", "cozinhar"]: continue
		var start := Transform3D(Basis(Vector3.UP, slot.yaw), slot.pos)
		var key := _key(slot.pos)
		match slot.tag:
			"comer": _seats[key] = start.translated_local(Vector3(0, 0.787, 0.42))
			"louca": _sinks[key] = start.translated_local(Vector3(0, 0.917, 0.565))
			"cozinhar": _stoves[key] = start.translated_local(Vector3(0, 0.933, 0.54))
	var place := MeshBatch.new()
	place.append_mesh(Transform3D.IDENTITY, Props.mesh("prato", true))
	place.append_mesh(Transform3D(Basis.IDENTITY, Vector3(-0.144, -0.007, -0.053)), Props.mesh("garfo", true))
	covers = _batch(h, "MesaPosta", place.commit(), _seats.size(), h._lay("J"))
	var stream := MeshBatch.new()
	var water := ShaderMaterial.new()
	water.shader = preload("res://assets/shaders/reality_jato.gdshader")
	stream.cyl(Transform3D.IDENTITY, 0.006, 0.009, 0.26, water, Color.WHITE, 12)
	taps = _batch(h, "Torneiras", stream.commit(), _sinks.size(), h._lay("K"))
	var burner := MeshBatch.new()
	var ring := StandardMaterial3D.new()
	ring.albedo_color = Color("#e23e16")
	ring.emission_enabled = true
	ring.emission = Color("#d93709")
	ring.emission_energy_multiplier = 1.75
	for x in [0.111, 0.119, 0.13]:
		var path := PackedVector3Array()
		var widths := PackedFloat32Array()
		for i in 41:
			var a := TAU * i / 40.0
			path.append(Vector3(cos(a) * x, 0, sin(a) * x))
			widths.append(0.002)
		burner.tube(path, widths, ring, Color.WHITE, 4)
	heat = _batch(h, "Inducao", burner.commit(), _stoves.size(), h._lay("K"))
	_activity(null)


func _activity(s: RefCounted) -> void:
	var at_table := {}
	var cook := 0
	var wash := 0
	for pair in _fridges: pair.active = false
	if s != null:
		for id: int in s.inside:
			var p: RefCounted = s.cast[id]
			if p.slot < 0 or not p.trip.is_empty() or p.conv >= 0 or p.act.is_empty(): continue
			var key := _key(s.space.slots[p.slot].pos)
			match p.act.id:
				"comer": at_table[key] = true
				"cozinhar", "refeicao":
					if _stoves.has(key):
						heat.set_instance_transform(cook, _stoves[key])
						cook += 1
				"lavar_louca":
					if _sinks.has(key):
						taps.set_instance_transform(wash, _sinks[key])
						wash += 1
				"beliscar", "beber_agua":
					for pair in _fridges:
						if key == pair.pos: pair.active = true
	var n := 0
	for key: Vector2i in _seats:
		if at_table.has(key): continue
		covers.set_instance_transform(n, _seats[key])
		n += 1
	covers.visible_instance_count = n
	heat.visible_instance_count = cook
	taps.visible_instance_count = wash


func build(h: Node3D) -> void:
	_stations(h)
	for f: Dictionary in h.layout.furniture:
		var xf: Transform3D = f.xf
		if f.forma == "r_bancada_pia":
			for i in 14:
				var y := 0.917 + (i / 2) * 0.026
				var p := Vector3(-1.21 if i % 2 else 1.89, y, 0.09 if i % 2 else 0.04)
				p.x += sin(i * 3.57) * 0.012
				_rack.append(xf * Transform3D(Basis(Vector3.UP, i * 1.74), p))
		if f.forma == "r_mesa_jantar":
			for i in 14:
				var a := float(i / 2) * TAU / 6.0
				var p := Vector3(0.7 if i % 2 else -0.7, 0.849 if i < 12 else 0.886, 0.0)
				if i < 12: p += Vector3(cos(a), 0.0, sin(a)) * 0.086
				_food.append(xf * Transform3D(Basis(Vector3.UP, a), p))
	dishes = _batch(h, "LoucaUsada", _plate(), _rack.size(), h._lay("K"))
	meals = _batch(h, "Travessas", _portion(), _food.size(), h._lay("J"))
	var cloth := _linen()
	var layers: int = h._lay("A") | h._lay("B") | h._lay("L")
	linen = _batch(h, "Dobras", cloth, 30, layers)
	laundry = _batch(h, "RoupaUsada", cloth, 30, layers)
	for i in _rack.size():
		dishes.set_instance_transform(i, _rack[i])
	for i in _food.size():
		meals.set_instance_transform(i, _food[i])
		meals.set_instance_color(i, [Color("#9dbf4a"), Color("#f5b63d"), Color("#e74c26")][i % 3].srgb_to_linear())
	for id: String in ["dormir", "cochilar", "limpar", "treinar", "esteira", "lavar_roupa", "nadar", "guardar_roupa", "arrumar_cama", "alongar"]:
		_idx[id] = -100 - int(DB.db().ativ_by[id].ix)


static func _batch(h: Node3D, title: String, mesh: ArrayMesh, capacity: int, layers: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	for i in capacity:
		mm.set_instance_color(i, Color.WHITE)
	var holder := MultiMeshInstance3D.new()
	holder.name = title
	holder.multimesh = mm
	holder.layers = layers
	holder.visibility_range_end = 22.0
	holder.visibility_range_end_margin = 2.0
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(holder)
	return mm


static func _mat(rough: float) -> Material:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = rough
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _plate() -> ArrayMesh:
	var b := MeshBatch.new()
	var m := _mat(0.26)
	var porcelain := Color("#f4e9d8").srgb_to_linear()
	b.cyl(Transform3D.IDENTITY, 0.069, 0.114, 0.022, m, porcelain, 24)
	b.cyl(Transform3D(Basis.IDENTITY, Vector3.UP * 0.022), 0.115, 0.113, 0.004, m, Color("#257779").srgb_to_linear(), 24)
	b.cyl(Transform3D(Basis.IDENTITY, Vector3.UP * 0.026), 0.104, 0.104, 0.001, m, porcelain, 24)
	for i in 7:
		var p := Vector3(sin(i * 4.2) * 0.052, 0.028, cos(i * 5.2) * 0.035)
		b.sphere(Transform3D(Basis(Vector3.UP, i * 0.67), p), Vector3(0.017, 0.0015, 0.009), m, Color("#ba5927").srgb_to_linear(), 3, 6)
	return b.commit()


static func _portion() -> ArrayMesh:
	var b := MeshBatch.new()
	var m := _mat(0.38)
	for i in 5:
		var p := Vector3(sin(i * 1.57) * 0.022, 0.014 if i == 4 else -0.008, cos(i * 1.57) * 0.021)
		b.sphere(Transform3D(Basis(Vector3.UP, i), p), Vector3(0.026, 0.023, 0.032), m, Color.WHITE, 4, 8)
	return b.commit()


static func _linen() -> ArrayMesh:
	var b := MeshBatch.new()
	var mat := _mat(0.96)
	var pt := func(i: int, k: int) -> Vector3:
		var u := float(i) / 16.0
		var v := float(k) / 16.0
		var wave := v * 11.0 + u * 1.75 + 0.63 * sin(4.1 * u)
		var edge := sin(u * PI) * sin(v * PI)
		var y := edge * (0.126 + 0.062 * sin(wave) + 0.026 * cos(u * 19.5 + wave) + 0.015 * sin(2.5 * wave))
		return Vector3((u - 0.5) * (0.58 + 0.03 * cos(wave)), y, (v - 0.5) * 0.77 + 0.06 * sin(u * 6.2))
	for i in 16:
		for k in 16:
			var a: Vector3 = pt.call(i, k)
			var b1: Vector3 = pt.call(i + 1, k)
			var c: Vector3 = pt.call(i + 1, k + 1)
			var d: Vector3 = pt.call(i, k + 1)
			var n := (a - c).cross(d - b1).normalized()
			var albedo := 1.0 if k not in [1, 14] else 0.58
			b.quad(a, b1, c, d, n, mat, Color(albedo, albedo, albedo))
	return b.commit()


func update(s: RefCounted) -> void:
	_activity(s)
	if s == null:
		for mm: MultiMesh in [dishes, meals, linen, laundry]:
			if mm != null: mm.visible_instance_count = 0
		return
	dishes.visible_instance_count = roundi(clampf(s.sujeira, 0.0, 1.0) * _rack.size())
	meals.visible_instance_count = roundi(clampf(s.comida_pronta, 0.0, 1.0) * _food.size())
	var blankets := 0
	var shirts := 0
	for id: int in s.inside:
		var p: RefCounted = s.cast[id]
		if p.bed < 0 or p.bed >= s.space.slots.size() or s.space.occ[p.bed] >= 0: continue
		var slot: Dictionary = s.space.slots[p.bed]
		var recent: Dictionary = p.recent
		var slept := maxf(recent.get(_idx.dormir, -1), recent.get(_idx.cochilar, -1))
		var trained := maxf(maxf(recent.get(_idx.treinar, -1), recent.get(_idx.esteira, -1)), recent.get(_idx.nadar, -1))
		var made := maxf(recent.get(_idx.limpar, -1), recent.get(_idx.arrumar_cama, -1))
		var clean := maxf(recent.get(_idx.lavar_roupa, -1), recent.get(_idx.guardar_roupa, -1))
		trained = maxf(trained, recent.get(_idx.alongar, -1))
		var tidy := float(p.t("organizacao"))
		var basis := Basis(Vector3.UP, float(slot.yaw) + sin(id * 13.6) * 0.066)
		var pos: Vector3 = slot.pos
		pos.y = 0.558
		if slept > made and s.now - slept < 1560.0 - 720.0 * tidy and blankets < linen.instance_count:
			linen.set_instance_transform(blankets, Transform3D(basis.scaled_local(Vector3(1.0, 1.0 - 0.6 * tidy, 0.8)), pos + basis.z * 0.09))
			linen.set_instance_color(blankets, Color("#f6ecd9").srgb_to_linear())
			blankets += 1
		if trained > clean and s.now - trained < 930.0 - 650.0 * tidy and shirts < laundry.instance_count:
			var cloth := basis.rotated(Vector3.UP, sin(id * 0.91) * 0.36)
			laundry.set_instance_transform(shirts, Transform3D(cloth.scaled_local(Vector3(0.6, 0.44, 0.33)), pos + basis.z * 0.675 + Vector3.UP * 0.021))
			laundry.set_instance_color(shirts, [Color("#2a5a97"), Color("#af4945"), Color("#efb637"), Color("#365252")][id % 4].srgb_to_linear())
			shirts += 1
	linen.visible_instance_count = blankets
	laundry.visible_instance_count = shirts
