extends Node3D
## godot --headless --fixed-fps 60 --path . -- --tool=acessos_test
## Mesma cápsula, limite de inclinação e aderência ao chão usados a pé.
## Confere a ida e a volta em rampas, escadas dobradas e casas rotacionadas.

var checks := 0
var failures := 0
var walker := CharacterBody3D.new()


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Falha: ", msg)


func _run() -> void:
	var ground := StaticBody3D.new()
	var plate := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(90, 0.3, 90)
	plate.position = Vector3.DOWN * 0.15
	plate.shape = box
	ground.add_child(plate)
	add_child(ground)
	var cs := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.75
	cs.shape = capsule
	cs.position.y = capsule.height * 0.5
	walker.add_child(cs)
	walker.floor_max_angle = deg_to_rad(50)
	walker.floor_snap_length = 0.35
	walker.collision_layer = 2
	walker.collision_mask = 1 | 8
	add_child(walker)
	for height: float in [0.12, 0.31, 0.85, 1.68, 2.31, 4.25, 10.31, 13.5]:
		await _slope(height)
	_shop()
	_keys()
	_generated()
	walker.free()
	ground.free()
	print("acessos_test: %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)


func _walk(path: PackedVector3Array) -> bool:
	for target: Vector3 in path:
		for i in 230:
			var offset := target - walker.global_position
			offset.y = 0
			if offset.length() < 0.055:
				break
			walker.velocity = offset.normalized() * 3.3
			walker.velocity.y = -0.5
			walker.move_and_slide()
			await get_tree().physics_frame
		if walker.global_position.distance_to(target) > 0.19:
			printerr("Alvo ", target, " posição ", walker.global_position)
			return false
	return true


func _slope(height: float) -> void:
	var def := {"comodos": {"a": {}}, "andares": [
		["##########", "#aaaaaaaa#", "#aaaaaaaa#", "#aaaaaaaa#", "####P#####"]]}
	var base := {"pos": [4, height - Plan.GROUND_Y, -3], "rot": 123.6 + height * 8}
	var b := BuildingBuilder.build(def, base, 0, WorldIndex.new(), func(_x: float, _z: float) -> float: return 0.0)
	add_child(b)
	var path := b.entry_path.duplicate()
	var door: Door = b.doors[0]
	_check(path.size() >= 3, "sem acesso a %.2f m" % height)
	if path.is_empty():
		b.free()
		return
	_check(absf(path[0].y) <= 0.05 and path[-1].distance_to(door.global_position) < 0.01, "extremos da escada")
	var dir := path[0] - path[1]
	dir.y = 0.0
	walker.global_position = path[0] + dir.normalized() * 0.42
	walker.global_position.y = 0.01
	await get_tree().physics_frame
	path.append(b.entrance_inside)
	var ok := await _walk(path)
	_check(ok, "subida %.2f" % height)
	_check(b.locate(walker.global_position).inside, "entrada %.2f" % height)
	_check(absf(walker.global_position.y - height) < 0.03, "piso do térreo %.2f" % height)
	_check(door._open > 0.8, "porta em repouso na travessia")
	if ok:
		path.reverse()
		_check(await _walk(path), "volta %.2f" % height)
		_check(not b.locate(walker.global_position).inside, "saída %.2f" % height)
	b.free()


class Guest extends CharacterBody3D:
	func has_key_for(_b: Node, _unit: String) -> bool:
		return true


func _keys() -> void:
	var d := Door.new()
	d.setup(0.86, 2.13, Mats.surface("madeira_porta"), Mats.surface("metal_escuro"))
	add_child(d)
	var guest := Guest.new()
	add_child(guest)
	d.set_locked(true)
	d._on_enter(guest)
	d._on_enter(walker)
	_check(d._blocker.collision_layer == Door.LAYER_DOOR, "trinco compartilhado")
	_check(guest.get_collision_exceptions().has(d._blocker), "chave do hóspede")
	_check(not walker.get_collision_exceptions().has(d._blocker), "acompanhante sem chave")
	d._on_exit(walker)
	_check(d._passing.has(guest.get_instance_id()), "outro ator saiu antes do hóspede")
	d._on_exit(guest)
	_check(not guest.get_collision_exceptions().has(d._blocker), "chave depois da saída")
	guest.free()
	d.free()


func _shop() -> void:
	var b := BuildingBuilder.build(DB.buildings["bar"], {"horario":[10, 23], "dias":[]}, 0, WorldIndex.new())
	add_child(b)
	var details := b.get_node("detalhes_de_uso")
	var old := Clock.minutes
	Clock.minutes = 17 * 60
	details._refresh(17)
	_check(details.sign != null and details.sign.text.begins_with("ABERTO"), "expediente")
	var changes := 0
	for group: Array in details.tables:
		if group[1] != "bar":
			continue
		var table: MeshInstance3D = group[0]
		var original := table.mesh
		Clock.minutes = 19 * 60
		details._refresh(19)
		if original and table.mesh and original != table.mesh:
			changes += 1
	_check(changes > 0, "mesa segue a hora")
	Clock.minutes = 23 * 60
	details._refresh(23)
	_check(details.sign.text.begins_with("FECHADO"), "fim do expediente")
	for group: Array in details.tables:
		_check(group[0].mesh == null, "tampo desocupado após fechamento")
	Clock.minutes = old
	b.free()


func _generated() -> void:
	Furnisher.prepare()
	for seed_value in [359906, 145, 572, 48]:
		var def := InteriorGen.generate({"semente": seed_value, "uso": "sobrado", "w": 11, "d": 21, "quintal": false})
		var plan := Plan.from_def(def)
		_check(plan.main_doors.size() == 1, "uma entrada no sobrado")
		for main: Dictionary in plan.main_doors:
			var rm := plan.room(0, int(main.x), int(main.z) - 1)
			_check(def.comodos.get(rm, {}).get("tipo", "") == "hall", "porta abre para o hall do sobrado")
