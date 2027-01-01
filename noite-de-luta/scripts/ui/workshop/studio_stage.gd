class_name StudioStage
extends Control
## O palco da Oficina: a luta de verdade, com a criação da vez valendo nela. A cena é a da bancada do
## Laboratório; cada tipo de criação escolhe qual.

const TEAR := preload("res://scripts/ui/poster/rasgo.gdshader")
const SCENES := [["trocacao", "Em pé"], ["clinch", "Clinch"], ["chao", "No chão"], ["arena", "Arena"]]

## Rasgo por lado, como nas fotos dos menus: esquerda, cima, direita, baixo.
var torn := Vector4.ZERO
var scene := "trocacao"
## Ensaia a câmera de quem joga ("j") ou a de quem assiste ("").
var rehearse := ""
var _bench: FightBench
var _edge: ColorRect
var _shown := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	_bench = FightBench.new()
	_bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bench)
	_bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge = ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = TEAR
	_edge.material = mat
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.resized.connect(_tear)
	add_child(_edge)
	_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tear()


func _tear() -> void:
	var mat := _edge.material as ShaderMaterial
	mat.set_shader_parameter(&"extent", _edge.size)
	mat.set_shader_parameter(&"torn", torn)


func _mount() -> void:
	_shown = scene
	_bench.mount(scene)
	_bench.view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bench.view._quality.adaptive = true
	# No chão e no clinch a cena só chega à posição depois de alguns segundos: eles passam sem desenhar.
	if scene in ["chao", "clinch"]:
		_hush(_bench.lead_in)


func _process(delta: float) -> void:
	if size.x < 8.0 or not is_visible_in_tree():
		return
	if _shown != scene:
		_mount()
	_bench.view.rehearse = rehearse
	_hush(_bench.advance.bind(minf(delta, 0.05)))


## A amostra é muda e não treme o aparelho.
func _hush(work: Callable) -> void:
	var sound := AppSettings.sound
	var buzz := AppSettings.vibration
	AppSettings.sound = false
	AppSettings.vibration = false
	work.call()
	AppSettings.sound = sound
	AppSettings.vibration = buzz


func _exit_tree() -> void:
	if is_instance_valid(_bench):
		_bench.clear()
		_shown = ""
