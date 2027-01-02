class_name StudioFace
extends StudioBody
## O rosto de dois jeitos: o retrato, como sai nos menus e nos cartazes, e a cabeça que luta em 3D, que gira com o
## dedo. O retrato chega perto do que o grupo aberto do editor mexe.

const PORTRAIT := "retrato"
const FIGHT := "luta"
## Ampliação e o ponto do quadro que fica no meio, por grupo.
const CLOSE := {"Formato": [1.08, 0.40], "Olhos": [1.9, 0.335], "Nariz": [1.9, 0.40], "Boca": [1.9, 0.46], "Queixo": [1.6, 0.49], "Orelhas": [1.36, 0.36], "Pele": [1.2, 0.4],
	"Cabelo": [1.0, 0.5], "Barba": [1.5, 0.48], "Maquiagem": [1.5, 0.38]}

## Dois retratos: o novo entra quando fica pronto, sem a silhueta piscar no meio.
var _cards: Array[Portrait] = []
var _front := 0
var _loading := false
var _ask_in := -1.0
var _fine_in := -1.0
var _zoom := 1.0
var _focus := 0.5
var _goal := Vector2(1.0, 0.5)


func _init() -> void:
	super()
	scene = PORTRAIT
	frame = "busto"
	angle = 0.3
	_spin = false


func cast(w: GameWorld, f: Fighter) -> void:
	super(w, f)
	scene = PORTRAIT


func scenes() -> Array:
	return [[PORTRAIT, "Retrato"], [FIGHT, "Na luta"]]


func show_scene(key: String) -> void:
	scene = key
	_sync_scene()
	if key == FIGHT:
		_dress(false)
	else:
		_ask_in = 0.0


func _ready() -> void:
	super()
	for i in 2:
		var p := Portrait.new()
		p.cutout = true
		p.visible = i == 0
		add_child(p)
		move_child(p, _edge.get_index())
		_cards.append(p)
	resized.connect(_place)
	_sync_scene()
	if not _data.is_empty():
		_ask_in = 0.0


func _sync_scene() -> void:
	if _box == null:
		return
	_box.visible = true
	for i in _cards.size():
		_cards[i].visible = scene == PORTRAIT and i == _front
	if scene == PORTRAIT and is_instance_valid(_model):
		_model.visible = false
		_shoot()
	elif is_instance_valid(_model):
		_model.visible = true
	mouse_default_cursor_shape = Control.CURSOR_DRAG if scene == FIGHT else Control.CURSOR_ARROW


func wear(kind: String, data: Dictionary) -> void:
	_kind = kind
	_data = data.duplicate(true)
	if _box == null:
		return
	if scene == FIGHT:
		_dress(true)
	else:
		_ask_in = 0.1 if _ask_in < 0.0 else _ask_in


func _draft() -> Fighter:
	return faced(_who, _data)


## O atleta (ou a amostra, sem ele) com o rosto da ficha.
static func faced(f: Fighter, data: Dictionary) -> Fighter:
	var out := Workshop.double_of(f if f != null else sample(String(FaceDesign.full(data).sexo)))
	FaceDesign.put_on(out, data)
	return out


func _face_mark(f: Fighter) -> int:
	# A cabeça da luta sai do retrato, lido em segundo plano: quando ele chega, o atleta é refeito com ele.
	var key := hash(RealPhotos.model_look(f, _world))
	HumanPortrait.ensure(f, _world, _read.bind(key))
	return key


func _read(key: int) -> void:
	if key == _face_key:
		_face_key = 0
		if scene == FIGHT:
			_dress(false)


func _build(f: Fighter) -> void:
	super(f)
	# A câmera mira a cabeça deste corpo: baixo e alto ficam no mesmo lugar do quadro.
	var body: Human3D = _model.get_meta("body")
	var head := body.head_at().y / maxf(0.01, body.unit)
	_aim = [head - 0.2, 4.7]
	_now = _aim.duplicate()
	_look()


func turn_to(group: String) -> void:
	_goal = Vector2(CLOSE[group][0], CLOSE[group][1]) if CLOSE.has(group) else Vector2(1.0, 0.5)
	set_process(true)


func _place() -> void:
	var side := maxf(minf(size.x * 1.12, size.y * 0.98), 64.0) * _zoom
	for p in _cards:
		p.size = Vector2.ONE * side
		# No quadro inteiro o busto assenta na base; de perto, o ponto do grupo fica no meio.
		var near := clampf((_zoom - 1.0) / 0.3, 0.0, 1.0)
		var y := lerpf(size.y - side, clampf(size.y * 0.5 - side * _focus, size.y - side, size.y * 0.02), near)
		p.position = Vector2((size.x - side) * 0.5, y)


func _process(delta: float) -> void:
	super(delta)
	if _goal != Vector2(_zoom, _focus):
		var k := 1.0 if AppSettings.reduce_motion else 1.0 - exp(-delta * 9.0)
		_zoom = lerpf(_zoom, _goal.x, k)
		_focus = lerpf(_focus, _goal.y, k)
		if absf(_zoom - _goal.x) + absf(_focus - _goal.y) < 0.003:
			_zoom = _goal.x
			_focus = _goal.y
		_place()
	if scene != PORTRAIT:
		return
	if _ask_in >= 0.0:
		_ask_in -= delta
		if _ask_in < 0.0:
			# Com a mão mexendo, o retrato sai menor e mais rápido; parada, sai o grande.
			_order(220)
			_fine_in = 0.45
	elif _fine_in >= 0.0 and not _loading:
		_fine_in -= delta
		if _fine_in < 0.0:
			_order(440)
	if _loading and _cards[1 - _front]._real:
		_cards[_front].visible = false
		_front = 1 - _front
		_cards[_front].visible = true
		_loading = false


func _order(px: int) -> void:
	var spec := Portraits.spec_of(_world, _draft())
	spec["temp"] = true
	spec["press_side"] = 0
	var back := _cards[1 - _front]
	back.visible = false
	back.setup(spec, px)
	back.custom_minimum_size = Vector2.ZERO
	_place()
	_loading = true


func _gui_input(event: InputEvent) -> void:
	if scene == FIGHT:
		super(event)
