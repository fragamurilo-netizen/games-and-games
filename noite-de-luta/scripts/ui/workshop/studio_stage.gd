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
## O atleta que está sendo editado; sem ele, um modelo de cada corpo.
var _world := GameWorld.new()
var _who: Fighter
const MODELS := [["m", "Homem"], ["f", "Mulher"]]


static func make(kind: String) -> StudioStage:
	match kind:
		"filtro", "camera":
			return StudioFight.new()
		"transmissao":
			return StudioTv.new()
		"calcao":
			return StudioBody.new()
		"rosto":
			return StudioFace.new()
		"golpes", "movimento":
			return StudioSpar.new()
		"noite":
			return StudioNight.new()
		"logo":
			return StudioLogo.new()
		"competicao":
			return StudioLeague.new()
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


func cast(w: GameWorld, f: Fighter) -> void:
	_world = w if w != null else GameWorld.new()
	_who = Workshop.double_of(f)


static func sample(sex: String) -> Fighter:
	return Workshop.sample(sex)


## O parceiro de treino do atleta da cena: do mesmo sexo e porte, com outra cara.
static func partner(f: Fighter) -> Fighter:
	var p := sample(f.sex)
	p.id = f.id + 7001
	p.first = "Caio" if f.sex == "m" else "Bia"
	p.last = "Rocha"
	p.face_seed = 90817 if f.sex == "m" else 51993
	p.nation = "USA"
	p.base = "boxe"
	p.natural_kg = f.natural_kg
	p.division = f.division
	p.look["sh_c"] = 1
	return p


## O rosto da luta sai do retrato, lido em segundo plano na primeira vez: a cena espera por ele (até 2,5 s), senão o
## atleta trocaria de cara com ela aberta.
var _met := -1.0


func _faces(list: Array, delta: float) -> bool:
	if _met < 0.0:
		_met = 0.0
		for f: Fighter in list:
			HumanPortrait.ensure(f, _world)
	_met += delta
	return HumanPortrait._queue.is_empty() or _met > 2.5


## A criação que o palco mostra agora, inteira ou só com o que muda.
func wear(_kind: String, _data: Dictionary) -> void:
	pass


## O editor abriu este grupo de ajustes: o palco mostra a parte que eles mudam.
func turn_to(_group: String) -> void:
	pass


## O ajuste `k` acabou de abrir ou mudar, dentro da peça `item` da lista quando há uma (-1 = fora de lista).
func point(_k: String, _item: int) -> void:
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
