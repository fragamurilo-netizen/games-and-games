class_name Building
extends Node3D
## Um prédio montado no mundo: andares, telhado, portas, móveis e luzes. Sabe dizer se um ponto
## está dentro dele e em que andar, e esconde telhado e andares de cima quando o foco (jogador ou
## binóculo) está lá dentro — o recorte de paredes fica a cargo do shader (cv_cut_building).

var bid := -1
var def: Dictionary = {}
var lot: Dictionary = {}
var plan: Plan
var display_name := ""
var kind := ""
var floor_nodes: Array[Node3D] = []
var roof: Node3D
var doors: Array = []
var glass_meshes: Array = []          # MeshInstance3D por andar (para acender à noite)
var breakables: Array = []            # vitrines quebráveis (Breakable)
var room_lights: Array = []           # [{light: OmniLight3D, floor: int, unit: String}]
var units: Dictionary = {}            # unit -> {kind, rooms: [], beds: [], doors: [], household: -1, entrance}
var rooms: Dictionary = {}            # "andar:char" -> {tipo, unit, floor, cells: [Vector2i], center (global)}
var object_uids: Array = []
var entrance_world := Vector3.ZERO    # ponto na calçada em frente à porta principal
var entrance_inside := Vector3.ZERO   # logo depois da porta principal, do lado de dentro
var hours: Array = []
var days: Array = []
var tags: Array = []
var cut_level := -1
var _lights_on := false


func world_xf() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(lot.get("rot", 0)))), DB.v3(lot.get("pos", [0, 0])))


func is_open_at(hour_f: float, weekday: int) -> bool:
	if hours.size() < 2:
		return true
	if days.size() > 0 and not (float(weekday) in days or weekday in days):
		return false
	return Clock.in_window(hour_f, float(hours[0]), float(hours[1]))


func locate(world_pos: Vector3) -> Dictionary:
	## {inside: bool, floor: int, room: String, unit: String} para um ponto do mundo.
	var p := world_xf().affine_inverse() * world_pos
	var c := plan.local_to_cell(p)
	var fi := plan.floor_at_height(world_pos.y)
	if not plan.is_inside(fi, c.x, c.y):
		return {"inside": false, "floor": -1, "room": "", "unit": ""}
	var r := plan.room(fi, c.x, c.y)
	var rd: Dictionary = def.get("comodos", {}).get(r, {})
	if rd.get("externo", false):
		return {"inside": false, "floor": fi, "room": r, "unit": unit_name(rd, fi, kind)}
	return {"inside": true, "floor": fi, "room": r, "unit": unit_name(rd, fi, kind)}


static func unit_name(rd: Dictionary, fi: int, building_kind: String) -> String:
	## Nome da unidade do cômodo; "{andar}01" vira 101, 201... (apartamentos).
	var u: String = rd.get("unidade", "casa" if building_kind == "residencia" else "publico")
	return u.replace("{andar}", str(fi + 1))


func set_cut(level: int) -> void:
	## level = andar do foco; -1 desliga o recorte.
	if level == cut_level:
		return
	cut_level = level
	for i in floor_nodes.size():
		floor_nodes[i].visible = level < 0 or i <= level
	if roof:
		roof.visible = level < 0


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
