extends Node
## godot --headless --path . -- --tool=garage_test
## Exercita o caminho da oficina e grava apenas um perfil temporário do ensaio.
const Finish = preload("res://scripts/vehicles/vehicle_finish.gd")
const BLUE := Color("#19548c")
var failures := 0
var path := "user://teste_oficina_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]


func _ready() -> void:
	_run.call_deferred()


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _has_color(body: MeshInstance3D, expected: Color, roof: bool) -> bool:
	for i in body.mesh.get_surface_count():
		if body.mesh.surface_get_material(i) != Mats.car_paint():
			continue
		var colors: PackedColorArray = body.mesh.surface_get_arrays(i)[Mesh.ARRAY_COLOR]
		for c: Color in colors:
			if (c.a < 0.9) == roof and c.to_html(false) == expected.to_html(false):
				return true
	return false


func _exercise(def: Dictionary) -> void:
	var v := Vehicle.new()
	var factory := Color("#6b494a")
	v.setup(def, factory)
	var before: String = JSON.stringify(def)
	var wheels := v.parts.wheels
	var base := v.chassis.wheelbase()
	var first: MeshInstance3D = wheels[0].get_child(0)
	var original := first.mesh
	var id := v.plate
	var seats := v.parts.seats.duplicate(true)
	var style := {"tinta": 2, "rodas": 1, "teto": 3, "aros": 1, "estofado": 2}
	v.apply_finish(style)
	if first.mesh == original:
		style.rodas = 2
		style.aros = 2
		v.apply_finish(style)
	_expect(v.color == BLUE and _has_color(v.parts.body, BLUE, false), "%s: pintura não chegou à lataria" % v.kind)
	if def.classe == "carro":
		_expect(_has_color(v.parts.body, Color("#e6d8b7"), true), "%s: teto não mudou de cor" % v.kind)
		_expect(v.parts.loose.frente[0].get_node("placa").text == id, "%s: placa não preservada" % v.kind)
	var upholstered := false
	for i in v.parts.body.mesh.get_surface_count():
		if v.parts.body.get_surface_override_material(i) == VehicleBuilder._upholstery(Color("#a76640")):
			upholstered = true
	_expect(upholstered, "%s: sem estofamento caramelo" % v.kind)
	_expect(first.mesh != original and base == v.chassis.wheelbase(), "%s: rodas não foram trocadas no mesmo suporte" % v.kind)
	_expect(v.parts.seats == seats and JSON.stringify(def) == before, "%s: mudou dados de fábrica" % v.kind)
	_expect(not v.can_customize(), "%s: trânsito ou estacionamento liberou a oficina" % v.kind)
	v.apply_finish({})
	_expect(v.color == factory and first.mesh == original and _has_color(v.parts.body, factory, false), "%s: restauração incompleta" % v.kind)
	v.free()


func _modal() -> void:
	var v := Vehicle.new()
	var twin := Vehicle.new()
	var def: Dictionary = DB.vehicles.vira
	v.setup(def, Color.WHITE)
	twin.setup(def, Color.WHITE)
	add_child(v)
	add_child(twin)
	v.set_mode(Vehicle.PLAYER)
	v.driver_id = -2
	v.speed = 1
	_expect(not v.open_garage(path), "abriu a oficina em movimento")
	v.speed = 0
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.physical_keycode = KEY_F6
	InputMap.add_action("teste_reserva_f6")
	InputMap.action_add_event("teste_reserva_f6", ev)
	_expect(not v._f6_available(), "F6 conflita com outra ação")
	InputMap.erase_action("teste_reserva_f6")
	_expect(v._f6_available(), "F6 está bloqueado")
	# O atalho de verdade abre a prévia. Cancelar não grava nenhum perfil.
	get_viewport().push_input(ev)
	await get_tree().process_frame
	var menu := v.get_node_or_null("Oficina")
	_expect(menu != null and get_tree().paused, "tecla F6 não abriu a oficina")
	if menu == null:
		return
	menu._select(2, "tinta")
	_expect(menu.preview_color == BLUE and _has_color(menu.preview.body, BLUE, false), "prévia não refletiu a cor")
	menu.cancel()
	await get_tree().process_frame
	_expect(v.color == Color.WHITE and not get_tree().paused, "cancelar não desfez a prévia")
	var twin_mesh := twin.parts.body.mesh
	v.damage.deform(Vector3(0, 0.55, v.length * 0.46), Vector3.FORWARD, 0.125, 0.78)
	var dented := v.parts.body.mesh.get_faces()
	v.health = 73.0
	v.set_lights(true)
	v.set_brake(true)
	_expect(v.open_garage(path), "oficina não reabriu")
	menu = v.get_node("Oficina")
	menu._select(2, "tinta")
	menu._select(1, "rodas")
	menu.confirm()
	await get_tree().process_frame
	_expect(not get_tree().paused and v.color == BLUE and v.health == 73.0 and v.damage.dents == 1 and v.parts.body.mesh.get_faces() == dented, "oficina reparou ou perdeu o amassado")
	_expect(v.lights_on and v.braking and v.plate != twin.plate and v.parts.head_mat != twin.parts.head_mat, "placa ou luzes incorretas")
	_expect(twin.color == Color.WHITE and twin_mesh == twin.parts.body.mesh, "projeto afetou um carro de NPC")
	var saved := Finish.read(def, path)
	_expect(not saved.is_empty() and saved.tinta == 2, "não persistiu o projeto por modelo")
	_expect(Finish.save(DB.vehicles.moto, {"tinta": 7}, path) == OK and Finish.read(def, path) == saved, "um projeto sobrescreveu outro")
	twin.set_mode(Vehicle.PLAYER)
	twin.driver_id = -2
	_expect(twin.open_garage(path), "não abriu em outro exemplar")
	menu = twin.get_node("Oficina")
	menu._reuse()
	_expect(menu.preview_color == BLUE and twin.color == Color.WHITE, "reuso manual deve exigir confirmação")
	menu.cancel()
	await get_tree().process_frame
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	v.free()
	twin.free()


func _run() -> void:
	var models := 0
	var names := {}
	for def: Dictionary in DB.vehicles.values():
		_expect(not names.has(def.nome), "nome repetido: %s" % def.nome)
		names[def.nome] = true
		if Finish.supported(def):
			_exercise(def)
			models += 1
	_expect(models >= 77, "catálogo personalizável incompleto")
	await _modal()
	print("Oficina: %d modelos, %d nomes únicos, %d falhas" % [models, names.size(), failures])
	get_tree().quit(1 if failures else 0)
