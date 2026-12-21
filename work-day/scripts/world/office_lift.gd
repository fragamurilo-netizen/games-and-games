class_name OfficeLift
extends Node3D
## Cabine, portas e ciclo de viagem. O Game da empresa continua vivo enquanto o mesmo
## Worker do chefe navega em outro andar ou explora o bairro no térreo.

enum Stop { ESCRITORIO, PRIMEIRO, ESTACIONAMENTO, TERREO }
enum Phase { LIVRE, ABRINDO_ENTRADA, EMBARCANDO, PAINEL, FECHANDO, VIAGEM, ABRINDO_SAIDA, DESEMBARCANDO }

signal floor_changed(floor_id: int)

const STOPS := ["Escritório", "1º andar", "Estacionamento", "Térreo · Bairro"]
const DOOR_T := 0.48
const WALK_RATE := 1.45
const CALL_RADIUS := 1.55

var floor_id := Stop.ESCRITORIO
var phase := Phase.LIVRE
var door_amount := 0.0
var _requested := Stop.ESCRITORIO
var _time := 0.0
var _open_from := 0.0
var _office: OfficeSim
var _office_geo: OfficeBuilder
var _view: OfficeSim
var _boss: Worker
var _rig: CameraRig
var _gate_office := Vector3.ZERO
var _toward_hall := Vector3.FORWARD
var _levels: Dictionary = {}
var _street: Node
var _stored_camera := Vector3.ZERO
var _cabins: Dictionary = {}
var _step_path := Vector3.ZERO
var _notice := ""
var _hall_boxes: Array[AABB] = []
var _ui: PanelContainer
var _title: Label
var _call: Button
var _destinations: Array[Button] = []
var _exit: Button
var _shade: ColorRect


func bind(sim: OfficeSim, builder: OfficeBuilder, character: Worker, rig: CameraRig) -> void:
	_office = sim
	_office_geo = builder
	_boss = character
	_rig = rig
	for d: Dictionary in sim.layout.doors:
		if d["entrada"]:
			var a: Vector2 = d["a"]
			var z: Vector2 = d["b"]
			var mid := (a + z) * 0.5
			var edge := Vector3(mid.x, 0, mid.y)
			var outside := (sim.layout.entrance - edge).normalized()
			_toward_hall = -outside
			_gate_office = edge + outside * 4.2 - Vector3.RIGHT * 1.15
			break
	_build_cabin(Stop.ESCRITORIO, _gate_office, _toward_hall)
	_build_hall_boxes()
	_rig.add_view_blocks(_hall_boxes)
	_rig.add_view_blocks(_cabin_boxes(Stop.ESCRITORIO))
	_build_ui()
	_refresh(false)


func active_navigation() -> OfficeSim:
	return _view if is_instance_valid(_view) else _office


func is_offsite() -> bool:
	return floor_id != Stop.ESCRITORIO


func blocks_world() -> bool:
	return phase != Phase.LIVRE


func gate() -> Vector3:
	return _gate_office if floor_id == Stop.ESCRITORIO else (_levels[floor_id] as OfficeLiftFloor).gate


func hall_point() -> Vector3:
	return gate() + _hall_direction() * 0.96


func _hall_direction() -> Vector3:
	return _toward_hall if floor_id == Stop.ESCRITORIO else (_levels[floor_id] as OfficeLiftFloor).facing


func _cabin_point() -> Vector3:
	return gate() - _hall_direction() * 0.68


func _near_call() -> bool:
	return is_instance_valid(_boss) and _boss.global_position.distance_to(hall_point()) <= CALL_RADIUS


func request_board() -> bool:
	if phase != Phase.LIVRE or not _near_call():
		return false
	if is_offsite():
		_view.boss["moving"] = false
	else:
		var task: Dictionary = _office.boss["task"]
		if not task.is_empty() or not _office.pending_event.is_empty() or _office.day_over:
			_notice = "Conclua a ação ou o evento antes de entrar."
			return false
		if _office._coffee_active():
			_notice = "Aguarde a entrega do café ou cancele o pedido."
			return false
		_view = OfficeSim.new()
		# A navegação troca de planta, mas o ritmo da caminhada ainda
		# depende do que a chefia consumiu neste expediente.
		_view.breaks = _office.breaks
		_view.layout = _office.layout
		_view.day = _office.day
		_view.boss = _office.boss.duplicate(true)
		_view.boss["task"] = {}
		_view.boss["moving"] = false
		_office.boss["moving"] = false
		_office.set_boss_offsite(true)
		_boss.sim = _view
	_phase(Phase.ABRINDO_ENTRADA)
	return true


func request_destination(stop: int) -> bool:
	if phase != Phase.PAINEL or stop < Stop.ESCRITORIO or stop > Stop.TERREO:
		return false
	if stop == floor_id:
		_step_path = hall_point()
		_phase(Phase.DESEMBARCANDO)
	else:
		_requested = stop
		_phase(Phase.FECHANDO)
	return true


func street_click(pixel: Vector2) -> bool:
	if floor_id != Stop.TERREO or blocks_world():
		return false
	var panel := AABB(gate() - Vector3(1,0,0.1), Vector3(2,2.4,0.2))
	if panel.intersects_ray(_rig.cam.project_ray_origin(pixel), _rig.cam.project_ray_normal(pixel)) != null:
		return request_access()
	return _street.click(pixel, _rig, _view)


func street_hint() -> String:
	if floor_id != Stop.TERREO or blocks_world():
		return ""
	return _street.hint(_view, _near_call())


func use_street() -> bool:
	if floor_id != Stop.TERREO or blocks_world():
		return false
	if _near_call():
		return request_board()
	return _street.use_nearby(_view)


func navigate_to(p: Vector3, running := false) -> bool:
	if blocks_world():
		return true
	if not is_offsite():
		# Na frente da soleira do elevador, o hall continua sendo navegado pelo chefe.
		if p.distance_to(hall_point()) <= 0.78:
			return request_board() if _near_call() else _walk_office_hall()
		return false
	var l := _view.layout
	if p.x < 0.10 or p.x >= float(l.W) - 0.10 or p.z < 0.10 or p.z >= float(l.D) - 0.10:
		return true
	if p.distance_to(hall_point()) <= 0.60 and _near_call():
		request_board()
	elif not l.nav.is_point_solid(l.to_cell(p)):
		if floor_id == Stop.TERREO:
			_street.cancel_route()
		_view.boss_walk_to(p, running)
	return true


func request_access() -> bool:
	return request_board() if _near_call() else _walk_office_hall()


func _walk_office_hall() -> bool:
	if not is_instance_valid(_office) or not _office.pending_event.is_empty() or blocks_world() or _office.day_over:
		return false
	if is_offsite():
		if floor_id == Stop.TERREO:
			_street.cancel_route()
			if _rig.is_management():
				_rig.follow = _boss
				_rig.distance = clampf(_rig.distance, 10, 18)
		_view.boss_walk_to(hall_point())
		return true
	# Sai pela porta que já existe, antes de virar no hall. O corredor fica fora
	# da grade original, então não usa a célula clamped como passagem pela fachada.
	_office.boss_walk_to(_office.layout.entrance)
	var path: PackedVector3Array = _office.boss["path"]
	path.append(hall_point())
	_office.boss["path"] = path
	return true


func _build_hall_boxes() -> void:
	for door: Dictionary in _office.layout.doors:
		if not bool(door["entrada"]):
			continue
		var a: Vector2 = door["a"]
		var b: Vector2 = door["b"]
		var z := minf(a.y, _gate_office.z)
		var height := _office.layout.height
		var min_x := a.x - 2.2
		var max_x := b.x + 2.2
		for x: float in [min_x, max_x]:
			_hall_boxes.append(AABB(Vector3(x-0.065,0,z),Vector3(0.13,height,4.2)))
		var z_far := _gate_office.z - 0.065
		_hall_boxes.append(AABB(Vector3(min_x,0,z_far),Vector3(_gate_office.x-0.57-min_x,height,0.13)))
		_hall_boxes.append(AABB(Vector3(_gate_office.x+0.57,0,z_far),Vector3(max_x-_gate_office.x-0.57,height,0.13)))
		return



func step(delta: float, interface_blocked: bool) -> void:
	if not is_instance_valid(_office):
		return
	_time += delta
	if is_instance_valid(_view):
		_view.abs_min = _office.abs_min
	if floor_id == Stop.TERREO:
		_street.advance(0.0 if interface_blocked else delta, _view)
	match phase:
		Phase.LIVRE:
			if door_amount > 0.0:
				doors(maxf(0.0, door_amount - delta / DOOR_T))
			if is_offsite() and not interface_blocked and (floor_id != Stop.TERREO or _street.crossing_clear(_view)):
				_view._boss_update(delta * 0.65)
		Phase.ABRINDO_ENTRADA:
			doors(lerpf(_open_from, 1.0, clampf(_time / DOOR_T, 0.0, 1.0)))
			if _time >= DOOR_T:
				_step_path = _cabin_point()
				_phase(Phase.EMBARCANDO)
		Phase.EMBARCANDO:
			if _walk_small(delta, _step_path):
				_phase(Phase.PAINEL)
		Phase.FECHANDO:
			doors(1.0 - clampf(_time / DOOR_T, 0.0, 1.0))
			if _time >= DOOR_T:
				_phase(Phase.VIAGEM)
		Phase.VIAGEM:
			if _time >= 1.15 + abs(_requested - floor_id) * 0.22:
				_switch_floor()
				_phase(Phase.ABRINDO_SAIDA)
		Phase.ABRINDO_SAIDA:
			doors(clampf(_time / DOOR_T, 0.0, 1.0))
			if _time >= DOOR_T:
				_step_path = hall_point()
				_phase(Phase.DESEMBARCANDO)
		Phase.DESEMBARCANDO:
			if _walk_small(delta, _step_path):
				if not is_offsite():
					_office.boss["pos"] = _view.boss["pos"]
					_office.boss["yaw"] = _view.boss["yaw"]
					_office.boss["moving"] = false
					_office.boss["pose"] = "em_pe"
					_office.boss["sentado"] = false
					_office.set_boss_offsite(false)
					_boss.sim = _office
					_view = null
				_phase(Phase.LIVRE)
	_refresh(interface_blocked)


func _phase(value: int) -> void:
	if value == Phase.ABRINDO_ENTRADA:
		_open_from = door_amount
	phase = value
	_time = 0.0
	_notice = ""


func _walk_small(delta: float, to: Vector3) -> bool:
	var b: Dictionary = _view.boss
	var p: Vector3 = b["pos"]
	var vec := to - p
	b["pos"] = p.move_toward(to, delta * WALK_RATE)
	if vec.length_squared() > 0.001:
		b["yaw"] = atan2(vec.x, vec.z)
	b["moving"] = (b["pos"] as Vector3).distance_to(to) > 0.001
	b["sentado"] = false
	b["pose"] = "andar" if b["moving"] else "em_pe"
	return not b["moving"]


func _switch_floor() -> void:
	doors(0.0)
	var returning := floor_id == Stop.TERREO
	floor_id = _requested
	if floor_id == Stop.TERREO and _street == null:
		_street = load("res://scripts/world/street_floor.gd").new()
		add_child(_street)
		_street.setup(_office)
		_levels[floor_id] = _street
		_build_cabin(floor_id, _street.gate, _street.facing)
	elif is_offsite() and not _levels.has(floor_id):
		var floor_ := OfficeLiftFloor.new()
		add_child(floor_)
		floor_.build(floor_id == Stop.ESTACIONAMENTO)
		_levels[floor_id] = floor_
		_build_cabin(floor_id, floor_.gate, floor_.facing)
		floor_.layout._block_rect(Transform3D(Basis.IDENTITY, floor_.gate), Rect2(-1.12,-1.49,2.24,1.40))
	_office_geo.visible = not is_offsite()
	for key: int in _levels:
		(_levels[key] as OfficeLiftFloor).visible = key == floor_id
	for key: int in _cabins:
		(_cabins[key]["root"] as Node3D).visible = key == floor_id
	_view.layout = (_levels[floor_id] as OfficeLiftFloor).layout if is_offsite() else _office.layout
	_view.boss["pos"] = _cabin_point()
	_view.boss["yaw"] = atan2(_hall_direction().x, _hall_direction().z)
	_view.boss["pose"] = "em_pe"
	_view.boss["moving"] = false
	_boss.position = _view.boss["pos"]
	_boss._display_ready = false # nova cena sob portas fechadas, não interpola pelo vão
	_rig.configure_player(_boss, _view.layout)
	_rig.add_view_blocks(_cabin_boxes(floor_id))
	if not is_offsite():
		_rig.add_view_blocks(_hall_boxes)
	_rig.bounds = AABB(Vector3(-2,0,-2), Vector3(_view.layout.W + 4,3,_view.layout.D + 6))
	_rig.follow = null
	if not _rig.is_management() and not _rig.is_show():
		# O hall do outro andar pode ficar do lado oposto à porta de embarque.
		_rig._look_yaw = wrapf(float(_view.boss["yaw"]) + PI, -PI, PI)
	if floor_id == Stop.TERREO:
		_rig.add_view_blocks(_street.camera_blocks)
		_stored_camera = Vector3(_rig.yaw, _rig.pitch, _rig.distance)
		_rig.yaw = deg_to_rad(-8)
		_rig.pitch = deg_to_rad(-31)
		_rig.look_at_point(_street.overview, 27.0)
	elif returning:
		_rig.yaw = _stored_camera.x
		_rig.pitch = _stored_camera.y
		_rig.look_at_point(_boss.position, _stored_camera.z)
	else:
		_rig.look_at_point(_boss.position)
	_rig.snap()
	floor_changed.emit(floor_id)


func doors(amount: float) -> void:
	door_amount = amount
	var cabin: Dictionary = _cabins[floor_id]
	var a: Node3D = cabin["a"]
	var b: Node3D = cabin["b"]
	a.position.x = -0.29 - amount * 0.61
	b.position.x = 0.29 + amount * 0.61


func _build_cabin(key: int, at: Vector3, facing: Vector3) -> void:
	var root := Node3D.new()
	root.name = "Cabine%d" % key
	root.position = at
	root.rotation.y = atan2(facing.x, facing.z)
	add_child(root)
	var mb := MeshBatch.new()
	var panel := Mats.surface("inox")
	var floor_mat := Mats.surface("marmore_travertino")
	var edge_mat := Mats.surface("metal_preto")
	mb.box(Transform3D(Basis.IDENTITY, Vector3(0,-0.04,-0.74)), Vector3(2.16,0.08,1.51), floor_mat)
	mb.box(Transform3D(Basis.IDENTITY, Vector3(0,1.18,-1.47)), Vector3(2.15,2.36,0.10), panel)
	for side: float in [-1.0, 1.0]:
		mb.box(Transform3D(Basis.IDENTITY, Vector3(side*1.06,1.18,-0.74)), Vector3(0.10,2.36,1.50), panel)
		mb.box(Transform3D(Basis.IDENTITY, Vector3(side*0.82,1.12,0.00)), Vector3(0.50,2.25,0.13), edge_mat)
	mb.box(Transform3D(Basis.IDENTITY, Vector3(0,2.24,-0.05)), Vector3(2.14,0.18,0.18), edge_mat)
	mb.rbox(Transform3D(Basis.IDENTITY,Vector3(0.79,1.20,0.09)),Vector3(0.14,0.31,0.04),0.012,panel)
	for y: float in [1.12,1.20,1.28]:
		mb.box(Transform3D(Basis.IDENTITY,Vector3(0.79,y,0.116)),Vector3(0.04,0.042,0.019),Mats.surface({"p":"liso","a":"#e0ba63","e":0.65,"ec":"#ccb250"}))
	var body := MeshInstance3D.new()
	body.mesh = mb.commit()
	root.add_child(body)
	var a := _leaf(root,-0.29,panel)
	var b := _leaf(root,0.29,panel)
	_cabins[key] = {"root":root,"a":a,"b":b}
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0,2.1,-0.68)
	lamp.light_color = Color(0.84,0.93,1.0)
	lamp.light_energy = 0.82
	lamp.omni_range = 2.8
	root.add_child(lamp)
	var sign_ := Label3D.new()
	sign_.text = "ELEVADOR"
	sign_.font_size = 32
	sign_.pixel_size = 0.0034
	sign_.modulate = Color(1.0,0.76,0.27)
	sign_.outline_size = 6
	sign_.position = Vector3(0,2.36,0.07)
	root.add_child(sign_)


func _cabin_boxes(stop: int) -> Array[AABB]:
	var cabin: Node3D = _cabins[stop]["root"]
	var xf := cabin.global_transform
	return [xf * AABB(Vector3(-1.11,0.0,-1.52), Vector3(2.22,2.36,0.11)),
		xf * AABB(Vector3(-1.11,0.0,-1.49), Vector3(0.11,2.36,1.49)),
		xf * AABB(Vector3(1.00,0.0,-1.49), Vector3(0.11,2.36,1.49))]


func _leaf(parent: Node3D, x: float, material: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.575, 2.13, 0.055)
	m.material = material
	n.mesh = m
	n.position = Vector3(x,1.065,0.022)
	parent.add_child(n)
	return n


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 8
	add_child(canvas)
	var root := Control.new()
	root.theme = preload("res://scripts/ui/office_theme.gd").create()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)
	_shade = ColorRect.new()
	_shade.color = Color(0.035,0.045,0.060,1.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_shade)
	_ui = PanelContainer.new()
	root.add_child(_ui)
	_ui.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_ui.offset_left = -170
	_ui.offset_right = 170
	_ui.offset_top = -308
	_ui.offset_bottom = -103
	var col := VBoxContainer.new()
	_ui.add_child(col)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_title)
	_call = Button.new()
	_call.text = "Entrar no elevador"
	_call.pressed.connect(request_board)
	col.add_child(_call)
	for i in STOPS.size():
		var n := Button.new()
		n.text = STOPS[i]
		n.pressed.connect(func() -> void: request_destination(i))
		col.add_child(n)
		_destinations.append(n)
	_exit = Button.new()
	_exit.text = "Sair neste andar"
	_exit.pressed.connect(func() -> void: request_destination(floor_id))
	col.add_child(_exit)


func _refresh(interface_blocked: bool) -> void:
	if not is_instance_valid(_ui):
		return
	_ui.visible = not interface_blocked and (phase != Phase.LIVRE or (floor_id != Stop.TERREO and _near_call()))
	_shade.visible = phase == Phase.VIAGEM
	_title.text = _notice if not _notice.is_empty() else STOPS[floor_id]
	_call.visible = phase == Phase.LIVRE
	_exit.visible = phase == Phase.PAINEL
	for i in STOPS.size():
		_destinations[i].visible = phase == Phase.PAINEL and i != floor_id
	if phase == Phase.VIAGEM:
		_title.text = "A caminho: " + STOPS[_requested]
	elif phase != Phase.LIVRE and phase != Phase.PAINEL:
		_title.text = "Elevador · " + STOPS[floor_id]
