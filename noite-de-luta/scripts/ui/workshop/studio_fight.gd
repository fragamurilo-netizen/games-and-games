class_name StudioFight
extends StudioStage
## A luta de verdade, com o filtro ou a câmera da vez valendo nela.

const SCENES := [["trocacao", "Em pé"], ["clinch", "Clinch"], ["chao", "No chão"], ["arena", "Arena"]]

var _bench := FightBench.new()
var _shown := ""
## "j" ensaia a câmera de quem joga.
var _rehearse := ""


func _init() -> void:
	super()
	scene = "trocacao"


func _ready() -> void:
	_bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bench)
	_bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame_it()


func scenes() -> Array:
	return SCENES


func wear(kind: String, data: Dictionary) -> void:
	if kind == "camera" and Workshop._trial.has("filtro") or kind == "filtro" and Workshop._trial.has("camera"):
		Workshop.stop_trial("camera" if kind == "filtro" else "filtro")
	Workshop.try_on(kind, data)


func turn_to(group: String) -> void:
	_rehearse = "j" if group == "Jogando" else ""
	if group == "No chão":
		scene = "chao"
	elif group in ["Jogando", "Assistindo"] and scene != "clinch":
		scene = "trocacao"


func _mount() -> void:
	_shown = scene
	_bench.mount(scene)
	_bench.view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bench.view._quality.adaptive = true
	# No chão e no clinch a cena só chega à posição depois de alguns segundos: eles passam sem desenhar.
	if scene in ["chao", "clinch"]:
		hush(_bench.lead_in)


func _process(delta: float) -> void:
	if size.x < 8.0 or not is_visible_in_tree():
		return
	if _shown != scene:
		_mount()
	_bench.view.rehearse = _rehearse
	hush(_bench.advance.bind(minf(delta, 0.05)))


func _exit_tree() -> void:
	_bench.clear()
	_shown = ""
