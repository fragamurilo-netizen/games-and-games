class_name StudioNight
extends StudioStage
## A noite do atleta em três cenas, repetidas enquanto se edita: a caminhada até a grade com a roupa, o chapéu e as luzes
## dele, a apresentação no canto com a encarada, e a comemoração de quem venceu.

const SCENES := [["entrada", "Entrada"], ["canto", "No canto"], ["vitoria", "Vitória"]]
## Trocas que refazem a cena; as outras só mudam a luz ou a legenda.
const REBUILD := ["entrada", "roupa", "chapeu", "veste", "pano", "vivo", "ritual", "encarada", "festa"]
const WALK := Vector2(0.15, 9.5)

var _stage: FightStage2D
var _view: FightView3D
var _data := {}
var _f: Fighter
var _shown := ""
var _stale := -1.0
var _clock := 0.0
## Trecho da apresentação que se repete: o gesto no canto ou a encarada.
var _part := Vector2(0.33, 0.445)
var _words := Label.new()


func _init() -> void:
	super()
	scene = "entrada"


func scenes() -> Array:
	return SCENES


func _ready() -> void:
	_words.theme_type_variation = "H3"
	_words.add_theme_color_override(&"font_color", Color.WHITE)
	_words.add_theme_color_override(&"font_outline_color", Color(0.03, 0.03, 0.04, 0.9))
	_words.add_theme_constant_override(&"outline_size", 9)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_words)
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	_frame_it()


func wear(_k: String, data: Dictionary) -> void:
	var heavy := REBUILD.any(func(k: String) -> bool: return not DesignSpec.same(data.get(k), _data.get(k)))
	_data = data.duplicate(true)
	if _stage == null:
		return
	if heavy:
		_stale = 0.35
	else:
		NightDesign.put_on(_f, _data)
		if _view._aisle != null:
			_view._aisle._side = -1
		_say()


func turn_to(group: String) -> void:
	match group:
		"Entrada", "Música":
			scene = "entrada"
		"Antes da luta":
			scene = "canto"
		"Vitória":
			scene = "vitoria"
	_say()


func point(k: String, _item: int) -> void:
	if k in ["ritual", "encarada"]:
		_part = Vector2(0.33, 0.445) if k == "ritual" else Vector2(0.6, 0.8)
		_clock = 0.0
	_say(k)


func _say(k := "") -> void:
	_words.text = ""
	if _f == null or scene == "canto":
		return
	var n := Signature.night(_f)
	if scene == "entrada":
		_words.text = "♪ " + Walkout.song_line(n)
	elif k in ["frase", "voz"] or k == "":
		_words.text = "“%s”" % I18n.t(String(n["phrase"]))


# --- Cenas ---------------------------------------------------------------------------------------

func _clear() -> void:
	if _view != null:
		_view.queue_free()
		remove_child(_view)
	_view = null
	_stage = null


func _mount() -> void:
	_shown = scene
	_stale = -1.0
	_clock = 0.0
	_clear()
	_f = Fighter.from_dict((_who if _who != null else sample("m")).to_dict())
	NightDesign.put_on(_f, _data)
	var foe := partner(_f)
	_stage = FightStage2D.new()
	_stage.setup(_world, _f, foe)
	_stage.time_scale = AppSettings.FIGHT_MOTION[0]
	_stage.set_clock(1, "5:00")
	_stage.intro = scene != "vitoria"
	_stage.walkout = scene == "entrada"
	_stage.production = 2 if scene == "entrada" else 0
	_stage.size = size
	_view = FightView3D.new()
	_view.setup(_stage)
	add_child(_view)
	move_child(_view, 0)
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view._quality.adaptive = true
	_view._hud.visible = false
	_stage.set_process(false)
	_view.set_process(false)
	if scene == "vitoria":
		_win()
	else:
		_stage.add_beat({"type": "round", "side": -1, "pos": "solto", "top": -1, "g": "", "cage": false, "dist": 1, "r": 1, "n": 1, "t": 0.0})
		for i in 4:
			_stage._process(1.0 / 60.0)
	_say()


func _win() -> void:
	_stage.lined = false
	_stage._ended = true
	_stage._winner = 0
	_stage._method = "DEC"
	_stage._end_t = 4.0
	_stage._ann_from = [-2.1, 2.1]
	_stage._ann = _stage.GESTURE_AT - 0.28
	_stage._ann_c = 0.0
	_stage._pick_victory()


func _process(delta: float) -> void:
	if size.x < 8.0 or not is_visible_in_tree():
		return
	if _stale >= 0.0:
		_stale -= delta
	if _shown != scene or _stale < 0.0 and _stale > -1.0:
		var him := _who if _who != null else sample("m")
		if not _faces([him, partner(him)], delta):
			return
		_met = -1.0
		hush(_mount)
	var dt := minf(delta, 0.05)
	hush(_step.bind(dt))


func _step(dt: float) -> void:
	_clock += dt
	match scene:
		"entrada":
			var walk := _stage._wk
			if walk != null:
				var start := float(walk.order.find(0)) * walk.seg_s
				if walk.t < start + WALK.x or walk.t > start + WALK.y:
					walk.t = start + WALK.x
					_view._snap = true
			_stage._process(dt)
		"canto":
			if bool(_stage._act.get("intro", false)) and (float(_stage._act["p"]) < _part.x or float(_stage._act["p"]) > _part.y):
				_stage._act["p"] = _part.x
				_stage._loc_t = 99.0
				_view._snap = true
			_stage._process(dt)
		_:
			if _stage._ann > _stage._victory_end + 0.7:
				_stage._ann = _stage.GESTURE_AT - 0.28
				_stage.rigs[0].reset_feet()
				_view._snap = true
			_stage._ann += dt
			_stage._time += dt
			_stage._animate(dt)
			_stage._animate_ref(dt)
	_view._process(dt)
	if scene == "canto":
		_near()


## A apresentação é filmada de longe para caber os dois. Aqui interessa o gesto dele, e na encarada os dois rostos.
func _near() -> void:
	if _view._figs.size() < 2:
		return
	var him: Vector3 = _view._figs[0].frame_hip
	var foe: Vector3 = _view._figs[1].frame_hip
	var flat := Vector3(1, 0, 1)
	var front := ((foe - him) * flat).normalized()
	var face := _part.x > 0.5
	var goal := (him.lerp(foe, 0.5) * flat + Vector3.UP * 5.6) if face else (him * flat + Vector3.UP * 4.0)
	# Os dois cabem de lado a lado no quadro, do peito para cima.
	var tall := maxf(5.6, (((foe - him) * flat).length() + 3.4) * size.y / maxf(1.0, size.x)) if face else 9.6
	if _view._ref_fig != null:
		(_view._ref_fig.root as Node3D).visible = not face
	var away := front.rotated(Vector3.UP, -PI * (0.5 if face else 0.2))
	_view._cam.fov = 40.0
	_view._cam.look_at_from_position(goal + (away + Vector3.UP * 0.07).normalized() * tall * 0.5 / tan(deg_to_rad(20.0)), goal)


func _exit_tree() -> void:
	_clear()
	_shown = ""
