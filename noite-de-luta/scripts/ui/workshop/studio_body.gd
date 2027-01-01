class_name StudioBody
extends StudioStage
## O atleta no estúdio, em guarda: calção e rosto. Arrastar de lado gira, a roda do mouse aproxima. Com uma
## camada do calção aberta (`hold`), arrastar leva a camada em vez de girar.

## Quanto a mão andou com uma camada aberta, em decímetros no pano.
signal moved(by: Vector2)

const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const MODELS := [["m", "Homem"], ["f", "Mulher"]]
## Onde a câmera olha e quantos decímetros cabem na altura do quadro.
const FRAMES := {"corpo": [9.0, 19.5], "calcao": [9.6, 9.2], "perto": [8.6, 6.4], "rosto": [15.9, 4.2], "busto": [14.6, 7.0]}

var frame := "calcao":
	set(v):
		if v != frame:
			frame = v
			_aim = FRAMES[v]
			_look()
var hold := false
var angle := 0.0
var zoom := 1.0

var _world := GameWorld.new()
var _who: Fighter
var _kind := ""
var _data := {}
var _view: SubViewport
var _cam: Camera3D
var _lamps: Node3D
var _model: Node3D
var _rig: Rig2D
var _mesh_key := 0
var _face_key := 0
var _aim: Array = FRAMES.calcao
var _now: Array = []
var _turn: Tween
var _sharpen := -1.0
var _rebuild := -1.0
var _drag := false
var _spin := true


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	scene = "m"
	angle = 0.42


## O atleta que está sendo editado; sem ele, um modelo de cada corpo.
func cast(w: GameWorld, f: Fighter) -> void:
	_world = w if w != null else GameWorld.new()
	_who = Fighter.from_dict(f.to_dict())
	scene = ""


func scenes() -> Array:
	return [] if _who != null and scene == "" else MODELS


func show_scene(key: String) -> void:
	super.show_scene(key)
	_dress(false)


func _ready() -> void:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.handle_input_locally = false
	box.add_child(_view)
	_cam = Camera3D.new()
	_view.add_child(_cam)
	_lamps = Studio.lighting(_view, _cam)
	_frame_it()
	resized.connect(_look)
	if not _data.is_empty():
		_dress(false)


static func sample(sex: String) -> Fighter:
	var f := Fighter.new()
	f.id = 3 if sex == "m" else 4
	f.first = "Davi" if sex == "m" else "Lia"
	f.last = "Silva"
	f.nation = "BRA"
	f.sex = sex
	f.face_seed = 77123 if sex == "m" else 40211
	f.height_cm = 178 if sex == "m" else 168
	f.reach_cm = 182 if sex == "m" else 170
	f.natural_kg = 80.0 if sex == "m" else 61.0
	f.base = "muay_thai"
	f.birth_year = 2026 - 27
	return f


func wear(kind: String, data: Dictionary) -> void:
	_kind = kind
	_data = data.duplicate(true)
	if _view != null:
		_dress(true)


func _draft() -> Fighter:
	var f := _who if _who != null and scene == "" else sample(scene)
	var out := Fighter.from_dict(f.to_dict())
	match _kind:
		"calcao":
			out.look["calcao"] = ShortsDesign.clean(_data)
		"rosto":
			FaceDesign.put_on(out, _data)
	return out


## Cor e desenho trocam só o pano; corte, comprimento e luva refazem o corpo, com a mão já parada.
func _dress(quick: bool) -> void:
	var f := _draft()
	var rig := Studio._studio_rig(_world, f)
	var key := hash([f.id, f.sex, rig.kit_cut, rig.kit_length, rig.kit_fit, rig.kit_fabric, rig.glove, scene])
	var face := hash(RealPhotos.model_look(f, _world)) if _kind == "rosto" else 0
	if not is_instance_valid(_model) or key != _mesh_key and not quick or face != _face_key and not quick:
		_build(f)
	elif key != _mesh_key or face != _face_key:
		_rig = rig
		_rebuild = 0.16
		return
	else:
		_rig = rig
		_paint(quick)
	_mesh_key = key
	_face_key = face
	_shoot()


func _build(f: Fighter) -> void:
	if is_instance_valid(_model):
		_view.remove_child(_model)
		_model.queue_free()
	_model = Studio.build(_world, f, _view)
	var body: Human3D = _model.get_meta("body")
	_rig = body.rig
	if _kind == "calcao":
		_raise_hands(body)
	_look()


## Sem refazer a malha: o material do pano sai da ficha nova.
func _paint(quick: bool) -> void:
	var body: Human3D = _model.get_meta("body")
	KitArt.sketch = quick
	body.cloth_mat = HumanDress.new(body, _rig).cloth()
	KitArt.sketch = false
	body.cloth_mesh.material_override = body.cloth_mat
	_sharpen = 0.28 if quick else -1.0


## Guarda de ensaio: as mãos sobem e o lado do calção aparece inteiro.
static func _raise_hands(b: Human3D) -> void:
	var r: Rig2D = b.rig
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		var shoulder: Vector3 = b._limb[Body3D.side_bone(s, 0)][0]
		var elbow := shoulder + Vector3(0.44, -0.86, side * 0.30).normalized() * r.upper_arm
		var wrist := elbow + Vector3(0.50, 0.84, side * -0.16).normalized() * r.forearm
		var bend := Vector3(-0.5, -0.4, side * 0.5)
		b.pose_limb(Body3D.side_bone(s, 0), shoulder, elbow, bend)
		b.pose_limb(Body3D.side_bone(s, 1), elbow, wrist, bend)
		b.pose_hand(s, Vector3(0.9, 0.0, side * 0.35), 0.0, 0.05)
	b.settle(Vector3.INF, Vector3(40.0, b.head_at().y, 0.0))


# --- Câmera ------------------------------------------------------------------------------------

func turn_to(group: String) -> void:
	if _kind == "calcao":
		frame = "corpo" if group == "Detalhes" else "calcao"


## Traz para a frente o ponto da camada: 0 é a costura da frente, 100 o meio das costas.
func face_layer(l: Dictionary) -> void:
	var side := -1.0 if String(l.get("perna", "")) != "direita" else 1.0
	swing(side * PI * clampf(float(l.get("x", 30.0)) / 100.0, 0.0, 1.0) * 0.92)


func swing(to: float) -> void:
	_spin = false
	if _turn != null:
		_turn.kill()
	var from := angle
	var span := wrapf(to - from, -PI, PI)
	if AppSettings.reduce_motion or not is_inside_tree():
		angle = to
		_look()
		return
	_turn = create_tween()
	_turn.tween_method(func(k: float):
		angle = from + span * k
		_look(), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _look() -> void:
	if not is_instance_valid(_model) or not is_inside_tree():
		return
	if _now.is_empty():
		_now = _aim.duplicate()
	_lamps.rotation.y = -angle
	var view := _view.size
	var k := _scale()
	var tall := float(_now[1]) * k / zoom
	# No quadro em pé e estreito, a largura manda: os dois lados do calção cabem.
	tall = maxf(tall, float(_now[1]) * k * 0.62 / zoom * view.y / maxf(1.0, view.x))
	var target := Vector3(0.0, _model.position.y + float(_now[0]) * k, 0.0)
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.fov = 13.0
	_cam.current = true
	_cam.look_at_from_position(target + Vector3(cos(angle), 0.06, sin(angle)).normalized() * (tall * 0.5 / tan(deg_to_rad(_cam.fov) * 0.5)), target)
	_shoot()


## Quanto vale um decímetro do molde no estúdio.
func _scale() -> float:
	return _model.scale.y * (_model.get_meta("body") as Human3D).unit


func _shoot() -> void:
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	if _rebuild >= 0.0:
		_rebuild -= delta
		if _rebuild < 0.0:
			_dress(false)
	if _sharpen >= 0.0:
		_sharpen -= delta
		if _sharpen < 0.0 and is_instance_valid(_model):
			_paint(false)
			_shoot()
	if _now != _aim and not _now.is_empty():
		var k := 1.0 if AppSettings.reduce_motion else 1.0 - exp(-delta * 9.0)
		_now = [lerpf(_now[0], _aim[0], k), lerpf(_now[1], _aim[1], k)]
		if absf(float(_now[0]) - float(_aim[0])) + absf(float(_now[1]) - float(_aim[1])) < 0.01:
			_now = _aim.duplicate()
		_look()
	elif _spin and not hold and not AppSettings.reduce_motion and is_instance_valid(_model) and is_visible_in_tree():
		angle += delta * 0.32
		_look()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_drag = event.pressed
			if event.pressed:
				_spin = false
				if _turn != null:
					_turn.kill()
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom * (1.1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1), 0.6, 2.4)
			_look()
			accept_event()
	elif event is InputEventMagnifyGesture:
		zoom = clampf(zoom * event.factor, 0.6, 2.4)
		_look()
		accept_event()
	elif event is InputEventMouseMotion and _drag:
		if hold:
			var dm := float(_now[1]) / zoom / maxf(1.0, size.y)
			moved.emit(event.relative * dm)
		else:
			angle = wrapf(angle - event.relative.x * TAU / maxf(360.0, size.x * 1.5), -PI, PI)
			_look()
		accept_event()
