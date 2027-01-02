class_name FightPreview
extends Control
## Uma luta de amostra dentro da tela de Opções: a mesma cena da bancada, com os ajustes de imagem da vez. Muda
## junto com eles, na hora quando a vista 3D aceita, ou remontando a cena quando o ajuste nasce com ela.

const SETTLE_S := 0.35
const TEAR := preload("res://scripts/ui/poster/rasgo.gdshader")

## Rasgo por lado, como na foto que ela substitui: esquerda, cima, direita, baixo.
var torn := Vector4.ZERO

var _bench: FightBench
var _rev := -1
var _wait := 0.0
var _fps: Label
var _tick := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	_bench = FightBench.new()
	_bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bench)
	_bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var edge := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = TEAR
	mat.set_shader_parameter(&"torn", torn)
	edge.material = mat
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.resized.connect(func(): mat.set_shader_parameter(&"extent", edge.size))
	add_child(edge)
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fps = UIKit.label("", "Small")
	_fps.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_fps.add_theme_color_override(&"font_color", Color.WHITE)
	_fps.add_theme_constant_override(&"outline_size", 6)
	_fps.add_theme_color_override(&"font_outline_color", Color("#0A0A0B"))
	add_child(_fps)
	_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_fps.offset_left = -130
	_fps.offset_top = 16
	_fps.offset_right = -20
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mount()


func _mount() -> void:
	_rev = GraphicsOptions.rev
	var framed := _bench._script
	_bench.mount("trocacao")
	if framed != "":
		_bench._script = framed
	_bench.view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bench.view._quality.adaptive = AppSettings.graphics_profile() == AppSettings.GraphicsProfile.AUTO


## Troca só o enquadramento: o rosto de perto, a arena inteira ou a trocação.
func frame(code: String) -> void:
	_bench._script = code


func _process(delta: float) -> void:
	if _bench.view == null:
		return
	if _rev != GraphicsOptions.rev:
		if not _bench.view.retune():
			_rev = GraphicsOptions.rev
			_wait = 0.0
		else:
			# Espera a mão parar: percorrer uma lista de valores não remonta a cena a cada passo.
			_wait += delta
			if _wait >= SETTLE_S:
				_wait = 0.0
				_mount()
			return
	# A amostra é muda e não treme o aparelho.
	var sound := AppSettings.sound
	var buzz := AppSettings.vibration
	AppSettings.sound = false
	AppSettings.vibration = false
	_bench.advance(minf(delta, 0.05))
	AppSettings.sound = sound
	AppSettings.vibration = buzz
	_tick += delta
	if _tick >= 0.5:
		_tick = 0.0
		_fps.text = "%d FPS" % roundi(Engine.get_frames_per_second())


func _exit_tree() -> void:
	if is_instance_valid(_bench):
		_bench.clear()
