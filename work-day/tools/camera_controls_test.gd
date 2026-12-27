extends Node
## godot --headless -- --tool=camera_controls_test
## Mede a projeção durante a aproximação e o arrasto, não apenas no fim.
var failures := 0
var checks := 0
var rig: CameraRig


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _ready() -> void:
	rig = CameraRig.new()
	add_child(rig)
	rig.set_process(false)
	var boss := Worker.new()
	boss.position = Vector3(8, 0, 12)
	add_child(boss)
	var other := Worker.new()
	other.position = Vector3(12, 0, 9)
	add_child(other)
	for id: String in ["agencia", "advocacia", "atendimento"]:
		DB.use_company(id)
		var layout := OfficeLayout.new()
		layout.build(DB.office)
		rig.configure_player(boss, layout)
		rig.bounds = AABB(Vector3(-2, 0, -2), Vector3(layout.W + 4, 3, layout.D + 4))
		_measure_zoom(30)
		_measure_zoom(144)
		_follow(other, boss)
		_clearance(layout)
		_column_cutaway(other)
		print(id, " | controles e colisão | ", checks, " verificações acumuladas")
	print("Falhas ", failures)
	get_tree().quit(1 if failures else 0)


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = code
	rig._input(key)


func _measure_zoom(fps: int) -> void:
	rig.follow = null
	rig.yaw = -0.65
	rig.pitch = -0.62
	rig.look_at_point(Vector3(14, 0.7, 14), 12)
	rig.snap()
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.factor = 0.5
	wheel.position = get_viewport().get_visible_rect().size * Vector2(0.66, 0.59)
	var point := rig.cam.global_position + rig.cam.project_ray_normal(wheel.position) * 10.7
	var drift := 0.0
	for i in fps:
		if i < 4:
			rig._unhandled_input(wheel)
		rig._process(1.0 / fps)
		drift = maxf(drift, rig.cam.unproject_position(point).distance_to(wheel.position))
	_check(drift < 0.08, "desvio do zoom %.4f px em %d FPS" % [drift, fps])
	_check(absf(rig.distance - 12 * 0.88 ** 2) < 0.0001, "roda fracionária")
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.factor = 2
	rig._unhandled_input(wheel)
	rig.snap()
	_check(absf(rig.distance - 12) < 0.0001, "zoom reversível")
	var floor_plane := Plane(Vector3.UP, rig.target.y)
	var pivot: Vector3 = floor_plane.intersects_ray(rig.cam.global_position, rig.cam.project_ray_normal(wheel.position))
	var end := wheel.position - Vector2(42, 29)
	rig._drag_map(wheel.position, end)
	_check(rig.cam.unproject_position(pivot).distance_to(end) < 0.08, "arrasto fiel ao piso")
	var gesture := InputEventMagnifyGesture.new()
	gesture.position = end
	gesture.factor = 1.2
	rig._unhandled_input(gesture)
	_check(absf(rig.distance - 10.0) < 0.001, "pinça no touchpad")
	rig.set_world_input_blocked(true)
	rig._unhandled_input(wheel)
	_key(KEY_F)
	_check(rig.follow == null and absf(rig.distance - 10.0) < 0.001, "painel bloqueia atalhos")
	_check(not rig.frame_group(Vector3.ZERO), "painel bloqueia foco de grupo")
	rig.set_world_input_blocked(false)


func _follow(person: Worker, boss: Worker) -> void:
	rig.subject = person
	_key(KEY_F)
	rig._process(0.1)
	_check(rig.follow == person and rig.target.y > 0.5, "foco no tronco")
	rig._zoom(1.0, Vector2.ZERO)
	_check(rig.follow == person, "zoom mantém acompanhamento")
	person.hide()
	rig._process(0.1)
	_check(rig.follow == null, "solta alvo oculto")
	_key(KEY_F)
	_check(rig.follow == boss, "foco alternativo na chefia")
	person.show()
	_check(rig.frame_group(boss.position) and rig.follow == null and rig.distance >= 7.0, "plano de grupo")
	_key(KEY_HOME)
	rig.snap()
	for x: float in [0.0, float(rig._layout.W)]:
		for z: float in [0.0, float(rig._layout.D)]:
			var px := rig.cam.unproject_position(Vector3(x, 0, z))
			_check(get_viewport().get_visible_rect().has_point(px), "Home enquadra as quatro quinas")


func _clearance(layout: OfficeLayout) -> void:
	for f: Dictionary in layout.furniture:
		if f.forma not in ["coluna", "estante", "arquivo", "geladeira"]:
			continue
		var y := 1.25 if f.forma == "arquivo" else 1.69
		var head: Vector3 = f.xf * Vector3(0, y, 0.93)
		var behind: Vector3 = f.xf * Vector3(0, y, -0.95)
		_check(rig._arm_limit(head, behind) < 0.93, f.forma + " à altura do rosto")
		var shot := rig._open_shot(head, behind)
		_check(shot.is_finite() and rig._wall_clear(head, shot), f.forma + " em modo cinema")


func _column_cutaway(person: Worker) -> void:
	if rig._pillars.is_empty():
		return
	var initial := person.position
	var column := rig._pillars[0].get_center()
	person.position = Vector3(column.x, 0.0, column.z - 1.2)
	rig.follow = person
	rig.pitch = deg_to_rad(-29.0)
	rig.yaw = 0.0
	rig.look_at_point(rig._follow_point(person), 5.6)
	rig.snap()
	_check(absf(rig._pillar_in_front() - 1.2) < 0.01, "abaixa a coluna que encobre a pessoa")
	rig.set_full_walls(true)
	_check(is_zero_approx(rig._pillar_in_front()), "paredes inteiras mantêm a coluna")
	rig.set_full_walls(false)
	rig.yaw = PI
	rig.snap()
	_check(is_zero_approx(rig._pillar_in_front()), "ignora a coluna atrás da pessoa")
	rig.yaw = 0.0
	rig.follow = null
	rig.snap()
	_check(is_zero_approx(rig._pillar_in_front()), "vista livre sem cortes em colunas")
	person.position = initial
