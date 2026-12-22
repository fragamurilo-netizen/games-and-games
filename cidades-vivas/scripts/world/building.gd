class_name Building
extends Node3D
## Um prédio montado no mundo: andares, telhado, portas, móveis e luzes. Sabe dizer se um ponto
## está dentro dele, em qual unidade e andar. Só a entrada física autoriza o recorte.

var bid := -1
var def: Dictionary = {}
var lot: Dictionary = {}
var plan: Plan
var display_name := ""
var kind := ""
var floor_nodes: Array[Node3D] = []
var roof: Node3D
var lower_roofs: Dictionary = {}      # andar -> cobertura parcial de um recuo
var doors: Array = []
var glass_meshes: Array = []          # MeshInstance3D por andar (para acender à noite)
var breakables: Array = []            # vitrines quebráveis (Breakable)
var room_lights: Array = []           # [{light: OmniLight3D, floor: int, unit: String}]
var units: Dictionary = {}            # unit -> {kind, rooms: [], beds: [], doors: [], household: -1, entrance}
var rooms: Dictionary = {}            # "andar:char" -> {tipo, unit, floor, cells: [Vector2i], center (global)}
var object_uids: Array = []
var entry_path := PackedVector3Array()   # base do acesso, patamares e soleira em coordenadas mundiais
var entrance_world := Vector3.ZERO    # ponto na calçada em frente à porta principal
var entrance_inside := Vector3.ZERO   # logo depois da porta principal, do lado de dentro
var hours: Array = []
var days: Array = []
var tags: Array = []
var cut_level := -1
var cut_unit := ""
var _privacy_cover: MeshInstance3D
var _lights_on := false


func world_xf() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(lot.get("rot", 0)))), DB.v3(lot.get("pos", [0, 0])))


func is_open_at(hour_f: float, weekday: int) -> bool:
	if hours.size() < 2:
		return true
	# Um turno que acaba de madrugada pertence ao dia da abertura.
	if float(hours[0]) > float(hours[1]) and hour_f < float(hours[1]):
		weekday = posmod(weekday - 1, 7)
	if days.size() > 0 and not (float(weekday) in days or weekday in days):
		return false
	return Clock.in_window(hour_f, float(hours[0]), float(hours[1]))


func locate(world_pos: Vector3) -> Dictionary:
	## Altura local inclusive nos lotes em encosta e nas palafitas.
	var p := world_xf().affine_inverse() * world_pos
	var c := plan.local_to_cell(p)
	var outside := {"inside": false, "floor": -1, "room": "", "unit": ""}
	if p.y < Plan.GROUND_Y - 0.45 or p.y >= plan.floor_y(plan.floors.size() - 1) + Plan.WALL_H:
		return outside
	var fi := plan.floor_at_height(p.y)
	var k := plan.kind(fi, c.x, c.y)
	if k == Plan.VOID or k == Plan.MURO or k == Plan.GATE:
		return outside
	if k in Plan.WALLISH:
		# A parede fina passa pelo meio da célula de 1 m. Só a metade após a
		# soleira pertence à casa. Nos cantos, olhe para o quadrante ocupado.
		var rel := p - plan.cell_center(c.x, c.y)
		var along_x := plan.is_wallish(fi, c.x - 1, c.y) or plan.is_wallish(fi, c.x + 1, c.y)
		var along_z := plan.is_wallish(fi, c.x, c.y - 1) or plan.is_wallish(fi, c.x, c.y + 1)
		if along_x:
			c.y += 1 if rel.z >= 0.0 else -1
		if not along_x or (along_z and k == Plan.WALL):
			c.x += 1 if rel.x >= 0.0 else -1
		k = plan.kind(fi, c.x, c.y)
		if k != Plan.ROOM and k != Plan.HOLE:
			return outside
	var r := plan.room(fi, c.x, c.y)
	if k == Plan.HOLE:
		# Vãos de escada não têm letra própria. Seguem o patamar do andar.
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			r = plan.room(fi, c.x + side.x, c.y + side.y)
			if not r.is_empty():
				break
	var room: Dictionary = rooms.get("%d:%s" % [fi, r], {})
	if not room.is_empty():
		return {"inside": not room["externo"], "floor": fi, "room": r, "unit": room["unit"]}
	# Plantas consultadas antes de receber a mobília e a lista de cômodos.
	var rd: Dictionary = def.get("comodos", {}).get(r, {})
	return {"inside": not rd.get("externo", false), "floor": fi, "room": r, "unit": unit_name(rd, fi, kind)}


static func unit_name(rd: Dictionary, fi: int, building_kind: String) -> String:
	## Nome da unidade do cômodo; "{andar}01" vira 101, 201... (apartamentos).
	var u: String = rd.get("unidade", "casa" if building_kind == "residencia" else "publico")
	return u.replace("{andar}", str(fi + 1))


func set_cut(level: int, unit := "") -> void:
	## As ferramentas de planta podem pedir o andar inteiro, sem unidade.
	if level == cut_level and unit == cut_unit:
		return
	cut_level = level
	cut_unit = unit
	for i in floor_nodes.size():
		floor_nodes[i].visible = level < 0 or i <= level
	if roof:
		roof.visible = level < 0
	for fi: int in lower_roofs:
		lower_roofs[fi].visible = level < 0 or fi < level
	if level >= 0:
		RenderingServer.global_shader_parameter_set("cv_cut_height", world_xf().origin.y + plan.floor_y(level))
	_cover_neighbors()


func _cover_neighbors() -> void:
	## As paredes e os móveis do andar estão em lotes de desenho compartilhados.
	## Fechamos os apartamentos vizinhos com uma única malha opaca, sem colisão.
	## A malha só muda ao atravessar uma soleira ou trocar de andar.
	if _privacy_cover:
		_privacy_cover.hide()
		_privacy_cover.mesh = null
	if cut_level < 0 or cut_unit.is_empty() or units.size() < 2:
		return
	# Meia célula além do cômodo alcança o eixo da parede e veda a junta.
	var width := plan.w * 2
	var height := plan.d * 2
	var mask := PackedByteArray()
	mask.resize(width * height)
	for room: Dictionary in rooms.values():
		if room["floor"] != cut_level or room["unit"] == cut_unit or room["externo"]:
			continue
		for cell: Vector2i in room["cells"]:
			for z in range(maxi(0, cell.y * 2 - 1), mini(height, cell.y * 2 + 3)):
				for x in range(maxi(0, cell.x * 2 - 1), mini(width, cell.x * 2 + 3)):
					mask[z * width + x] = 1
	var batch := MeshBatch.new()
	var mat := Mats.surface("laje_manta")
	var h := Plan.WALL_H + 0.03
	for z in height:
		var x := 0
		while x < width:
			if mask[z * width + x] == 0:
				x += 1
				continue
			var left := x
			while x < width and mask[z * width + x] != 0:
				x += 1
			var mid := Vector3((left + x - width) * 0.25, plan.floor_y(cut_level) + h * 0.5, (2 * z + 1 - height) * 0.25)
			batch.box_at(mid, Vector3((x - left) * 0.5, h, 0.5), mat)
	if batch.is_empty():
		return
	if not _privacy_cover:
		_privacy_cover = MeshInstance3D.new()
		_privacy_cover.name = "unidades_fechadas"
		_privacy_cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_privacy_cover)
	_privacy_cover.mesh = batch.commit()
	_privacy_cover.show()


func floor_visible(fi: int) -> bool:
	return cut_level < 0 or fi <= cut_level


func set_lights(on: bool) -> void:
	if on == _lights_on:
		return
	_lights_on = on
	for l in room_lights:
		(l["light"] as OmniLight3D).visible = on
	for g in glass_meshes:
		(g as GeometryInstance3D).set_instance_shader_parameter("lit", 1.0 if on else 0.0)


func door_for_unit(u: String) -> Array:
	return doors.filter(func(d: Door) -> bool: return d.unit == u and d.lockable)
