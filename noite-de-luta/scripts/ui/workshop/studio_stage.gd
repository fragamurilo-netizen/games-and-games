class_name StudioStage
extends Control
## O palco da Oficina, com a borda rasgada das fotos dos menus. Cada tipo de criação tem o seu: a luta para
## imagem e câmera, o atleta girando para roupa e rosto, o lance repetido para golpe e movimento.

const TEAR := preload("res://scripts/ui/poster/rasgo.gdshader")

## Rasgo por lado: esquerda, cima, direita, baixo.
var torn := Vector4.ZERO:
	set(v):
		torn = v
		_tear()
var scene := ""
var _edge := ColorRect.new()


static func make(kind: String) -> StudioStage:
	match kind:
		"filtro", "camera":
			return StudioFight.new()
		"calcao", "rosto":
			return StudioBody.new()
	return StudioFight.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var mat := ShaderMaterial.new()
	mat.shader = TEAR
	_edge.material = mat
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.resized.connect(_tear)


## Chamado por quem monta a cena, depois dela: o papel rasgado fica por cima.
func _frame_it() -> void:
	add_child(_edge)
	_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tear()


func _tear() -> void:
	var mat := _edge.material as ShaderMaterial
	mat.set_shader_parameter(&"extent", _edge.size)
	mat.set_shader_parameter(&"torn", torn)


## As cenas que o palco sabe mostrar: [[chave, nome], ...].
func scenes() -> Array:
	return []


func show_scene(key: String) -> void:
	scene = key


## A criação que o palco mostra agora, inteira ou só com o que muda.
func wear(_kind: String, _data: Dictionary) -> void:
	pass


## O editor abriu este grupo de ajustes: o palco mostra a parte que eles mudam.
func turn_to(_group: String) -> void:
	pass


## A amostra é muda e não treme o aparelho.
static func hush(work: Callable) -> void:
	var sound := AppSettings.sound
	var buzz := AppSettings.vibration
	AppSettings.sound = false
	AppSettings.vibration = false
	work.call()
	AppSettings.sound = sound
	AppSettings.vibration = buzz
