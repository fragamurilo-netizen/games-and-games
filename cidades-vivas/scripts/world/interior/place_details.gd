extends Node
## Pequenos sinais de uso. Só reage à mudança de hora, sem criar um corpo
## ou uma luz por objeto. Os conjuntos repetidos dividem a mesma malha.

const SOURCE := "res://data/life/lugares.json"
static var config: Dictionary = {}
static var trays: Dictionary = {}
var building: Building
var sign: Label3D
var tables: Array = []


func setup(b: Building, placements: Array) -> void:
	building = b
	if config.is_empty():
		config = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	if b.has_meta("main_door_local"):
		_front()
	if "hotel" in b.tags:
		_room_numbers()
	_table_groups(placements)
	if not tables.is_empty() or sign:
		_refresh(Clock.hour())
		Clock.hour_changed.connect(_refresh)


func _front() -> void:
	var out: Vector3 = building.get_meta("main_door_out")
	var point: Vector3 = building.get_meta("main_door_local")
	var axes := Basis(Vector3.UP, atan2(out.x, out.z))
	var parent: Node3D = building.floor_nodes[0]
	var batch := MeshBatch.new()
	var mat := Mats.surface("cimento_liso")
	var open_air := building.plan.main_doors.is_empty()
	var seed_value := absi(hash(Vector2i(roundi(building.position.x), roundi(building.position.z))))
	if not open_air:
		# Capacho raso, sem obstáculo no vão, e campainha embutida no batente.
		var tones: Array = config.tapetes
		var color := DB.col(tones[seed_value % tones.size()])
		var pos := point + out * 0.305 + Vector3.UP * 0.011
		batch.box(Transform3D(axes, pos), Vector3(0.83, 0.014, 0.36), mat, color.darkened(0.5))
		batch.box(Transform3D(axes, pos + Vector3.UP * 0.008), Vector3(0.78, 0.005, 0.31), mat, color)
		for i in [-1, 1]:
			batch.box(Transform3D(axes, pos + Vector3.UP * 0.012 + out * (i * 0.122)), Vector3(0.71, 0.003, 0.014), mat, color.lightened(0.36))
		if building.kind in ["residencia", "apartamentos"]:
			var button := point + axes * Vector3(0.468, 1.32, 0.11)
			batch.box(Transform3D(axes, button), Vector3(0.064, 0.15, 0.034), mat, Color("#40464a"))
			batch.box(Transform3D(axes, button + out * 0.019), Vector3(0.048, 0.065, 0.015), mat, Color("#e5dfce"))
	if building.hours.size() >= 2 and not open_air and building.kind not in ["residencia", "apartamentos"]:
		var pos := point + axes * Vector3(-0.92, 1.52, 0.17)
		batch.box(Transform3D(axes, pos), Vector3(0.68, 0.36, 0.045), mat, Color("#dad4c6"))
		batch.box(Transform3D(axes, pos + out * 0.025), Vector3(0.64, 0.32, 0.012), mat, Color("#1b2a2d"))
		sign = Label3D.new()
		sign.name = "expediente"
		sign.font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
		sign.font_size = 80
		sign.pixel_size = 0.0014
		sign.outline_size = 0
		sign.double_sided = false
		sign.transform = Transform3D(axes, pos + out * 0.035)
		sign.visibility_range_end = 28.0
		sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(sign)
	if not batch.is_empty():
		var mi := MeshInstance3D.new()
		mi.name = "soleira"
		mi.mesh = batch.commit()
		mi.visibility_range_end = 36.0
		parent.add_child(mi)


func _room_numbers() -> void:
	# O número fica do lado do corredor e acompanha a folha ao abrir.
	for door: Door in building.doors:
		if not door.lockable or not door.unit.begins_with("quarto_"):
			continue
		var label := Label3D.new()
		label.name = "numero_quarto"
		label.text = door.unit.trim_prefix("quarto_")
		label.font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
		label.font_size = 80
		label.pixel_size = 0.0018
		label.double_sided = false
		label.position = Vector3(door.width * 0.5, 1.57, -door.swing_sign * 0.042)
		label.rotation.y = PI if door.swing_sign > 0 else 0.0
		label.visibility_range_end = 20.0
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		door._leaf_pivot.add_child(label)


func _table_groups(placements: Array) -> void:
	var occupied := {}
	var address := Vector2i(roundi(building.position.x), roundi(building.position.z))
	for p: Dictionary in placements:
		var pos: Vector3 = p.local
		if pos.y - building.plan.floor_y(int(p.floor)) < 0.32:
			continue
		var key := Vector3i(floori(pos.x), int(p.floor), floori(pos.z))
		if not occupied.has(key):
			occupied[key] = []
		occupied[key].append(pos)
	for p: Dictionary in placements:
		if not config.tampos.has(p.obj):
			continue
		var pos: Vector3 = p.local
		var fi := int(p.floor)
		var setting: Array = config.tampos[p.obj]
		var height := float(setting[1])
		var blocked := false
		# Preserva objetos já colocados sobre a mesa pelo mobiliador.
		for x in range(floori(pos.x - 0.85), floori(pos.x + 0.85) + 1):
			for z in range(floori(pos.z - 0.65), floori(pos.z + 0.65) + 1):
				for near: Vector3 in occupied.get(Vector3i(x, fi, z), []):
					if absf(near.y - pos.y - height) < 0.36 and Vector2(near.x - pos.x, near.z - pos.z).length_squared() < 0.85:
						blocked = true
		if blocked:
			continue
		var group: String = setting[0]
		if config.variantes.has(group):
			var choices: Array = config.variantes[group]
			group = choices[absi(hash([address, fi, p.room, pos])) % choices.size()]
		var holder := MeshInstance3D.new()
		holder.name = "rotina_%d" % int(p.seq)
		holder.position = pos + Vector3.UP * (height + 0.002)
		holder.rotation.y = deg_to_rad(float(p.rot))
		holder.visibility_range_end = 23.0
		holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		building.floor_nodes[fi].add_child(holder)
		tables.append([holder, group])
		if tables.size() >= 32:
			break


func _refresh(_hour: int) -> void:
	var hour := Clock.hour_f()
	var active := building.is_open_at(hour, Clock.weekday())
	if sign:
		var a := float(building.hours[0])
		var b := float(building.hours[1])
		var hours := "%02d:%02d – %02d:%02d" % [int(a), roundi(fposmod(a, 1) * 60), int(b), roundi(fposmod(b, 1) * 60)]
		if a == 0 and b == 24:
			hours = config.sempre
		sign.text = String(config.aberto if active else config.fechado) + "\n" + hours
		sign.modulate = Color("#d3ffbd") if active else Color("#ffb090")
	for t: Array in tables:
		var holder: MeshInstance3D = t[0]
		var key: String = t[1]
		var next: ArrayMesh
		if active:
			for rule: Array in config.grupos[key]:
				if not Clock.in_window(hour, rule[0], rule[1]):
					continue
				var id := "%s/%d" % [key, int(rule[0])]
				if not trays.has(id):
					var batch := MeshBatch.new()
					for prop: Array in rule[2]:
						var offset := Vector3(prop[1], 0, prop[2])
						batch.append_mesh(Transform3D(Basis.IDENTITY, offset), ObjectBuilder.mesh_for(prop[0]))
					trays[id] = batch.commit()
				next = trays[id]
				break
		if holder.mesh != next:
			holder.mesh = next
