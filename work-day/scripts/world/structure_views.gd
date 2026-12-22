class_name StructureViews
extends Node3D
## O que se vê dos objetos da estrutura: persianas que descem nas paredes de vidro e na fachada,
## a folha da porta que abre e fecha. Escuta InteractionSystem.state_changed e anima. Geometria
## simples de propósito: a frente de arte pode trocar o desenho sem mexer na lógica.

const BLIND_OPEN := 0.22      # altura da persiana recolhida, em metros
const LEAF_T := 0.045

var objects: InteractionSystem
var _blinds: Dictionary = {}     # obj_id -> Array[MeshInstance3D]
var _leaves: Dictionary = {}     # obj_id -> Array[Node3D] (pivôs)
var _height := 3.0


func bind(sys: InteractionSystem, height: float) -> void:
	objects = sys
	_height = height
	for o: Dictionary in sys.objects.values():
		match str(o["kind"]):
			"persiana": _make_blinds(o)
			"porta": _make_leaves(o)
	sys.state_changed.connect(_on_state)
	for id: String in sys.objects:
		_on_state(id, str(sys.objects[id]["state"]), true)


func _mat(spec: Variant) -> Material:
	return Mats.surface(spec, 1)


func _cut(mi: MeshInstance3D) -> void:
	mi.set_instance_shader_parameter("building_id", OfficeBuilder.BUILDING)
	mi.set_instance_shader_parameter("base_y", 0.0)


func _into_room(seg: Array, room: String) -> Vector3:
	var a: Vector2 = seg[0]
	var b: Vector2 = seg[1]
	var left_is_room := bool(seg[3]) if seg.size() > 3 else true
	if absf(a.y - b.y) < 0.01:      # horizontal: left = norte (-z)
		return Vector3(0, 0, -1) if left_is_room else Vector3(0, 0, 1)
	return Vector3(-1, 0, 0) if left_is_room else Vector3(1, 0, 0)


func _make_blinds(o: Dictionary) -> void:
	var list: Array = []
	var mat := _mat("plastico_branco_fosco")
	for seg: Array in o["segs"]:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var n := _into_room(seg, o["room"])
		var mid := Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5) + n * 0.11
		var horiz := absf(a.y - b.y) < 0.01
		var length := a.distance_to(b) - 0.06
		var bm := BoxMesh.new()
		bm.size = Vector3(length if horiz else 0.018, 1.0, 0.018 if horiz else length)
		bm.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.position = mid
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
		_cut(mi)
		# trilho em cima
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(length if horiz else 0.06, 0.07, 0.06 if horiz else length)
		rm.material = _mat("aluminio")
		rail.mesh = rm
		rail.position = mid + Vector3(0, _height - 0.12, 0)
		add_child(rail)
		_cut(rail)
		list.append(mi)
	_blinds[o["id"]] = list


func _make_leaves(o: Dictionary) -> void:
	var list: Array = []
	var mat := _mat("madeira_porta")
	for seg: Array in o["segs"]:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var length := a.distance_to(b) - 0.06
		var pivot := Node3D.new()
		pivot.position = Vector3(a.x, 0, a.y)
		var dir := (b - a).normalized()
		pivot.rotation.y = atan2(-dir.y, dir.x)
		add_child(pivot)
		var leaf := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(length, 2.1, LEAF_T)
		bm.material = mat
		leaf.mesh = bm
		leaf.position = Vector3(length * 0.5 + 0.03, 1.05, 0)
		pivot.add_child(leaf)
		_cut(leaf)
		var knob := MeshInstance3D.new()
		var km := SphereMesh.new()
		km.radius = 0.03
		km.height = 0.06
		km.material = _mat("inox")
		knob.mesh = km
		knob.position = Vector3(length - 0.08, 1.0, 0.04)
		pivot.add_child(knob)
		pivot.set_meta("into", _into_room(seg, o["room"]))
		pivot.set_meta("dir", Vector3(dir.x, 0, dir.y))
		list.append(pivot)
	_leaves[o["id"]] = list


func _on_state(obj_id: String, state: String, instant := false) -> void:
	if _blinds.has(obj_id):
		var h := (_height - 0.25) if state == "fechada" else BLIND_OPEN
		for mi: MeshInstance3D in _blinds[obj_id]:
			var target_scale := Vector3(1, h, 1)
			var target_pos := Vector3(mi.position.x, _height - 0.16 - h * 0.5, mi.position.z)
			if instant:
				mi.scale = target_scale
				mi.position = target_pos
			else:
				var t := create_tween().set_parallel(true)
				t.tween_property(mi, "scale", target_scale, 0.8)
				t.tween_property(mi, "position", target_pos, 0.8)
	if _leaves.has(obj_id):
		for p: Node3D in _leaves[obj_id]:
			var dir: Vector3 = p.get_meta("dir")
			var into: Vector3 = p.get_meta("into")
			# aberta: a folha gira 95 graus para dentro da sala
			var base := atan2(-dir.z, dir.x)
			var swing := deg_to_rad(95.0) * (1.0 if dir.cross(into).y > 0.0 else -1.0)
			var yaw := base + (swing if state == "aberta" else 0.0)
			if instant:
				p.rotation.y = yaw
			else:
				create_tween().tween_property(p, "rotation:y", yaw, 0.45)
