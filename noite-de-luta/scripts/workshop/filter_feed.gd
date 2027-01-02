class_name FilterFeed
extends RefCounted
## Leva o filtro em uso até a imagem de uma luta aberta. A tabela de cor nasce em outra thread: trocar de filtro
## com a luta rolando não trava o quadro. Enquanto a mão arrasta uma régua no editor entra a tabela pequena, e
## a inteira logo que ela para.

const COLOR := ["exp", "con", "som", "rea", "preto", "sat", "temp", "mat", "k_som", "c_som", "k_luz", "c_luz", "uma", "tons"]
const REST_S := 0.22
const SHELF := 24

## A nitidez que a vista pediu para a resolução da vez. O filtro parte dela.
var sharp := 0.30
var look := {}
var _rev := -1
var _stale := true
var _asked := ""
var _shown := ""
var _rest := 0.0
var _job := -1
var _box := {}
## Tabelas prontas, por conteúdo: voltar a um filtro já visto é na hora.
static var _shelf := {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)


## A nitidez mudou (a janela mudou de tamanho): os números do shader são refeitos no próximo passo.
func touch(to: float) -> void:
	sharp = to
	_stale = true


## Nada para mostrar? Com a luz de cinema desligada, a vista só monta o acabamento quando há um filtro.
func idle(league: Dictionary) -> bool:
	if _rev != Workshop.rev:
		_rev = Workshop.rev
		var next := ImageFilter.look(league)
		if next != look:
			look = next
			_stale = true
			_rest = 0.0
	return look.is_empty()


func step(mat: ShaderMaterial, league: Dictionary, delta: float) -> void:
	idle(league)
	if _stale:
		_stale = false
		ImageFilter.dress(mat, look, sharp)
	_take(mat)
	if look.is_empty():
		if _shown != "":
			_shown = ""
			mat.set_shader_parameter(&"palette", ImageFilter.Grade.atlas())
			mat.set_shader_parameter(&"steps", float(ImageFilter.Grade.SIZE))
		return
	_rest += delta
	var trial := Workshop._trial.has(ImageFilter.KIND)
	var side: int = ImageFilter.QUICK if trial and _rest < REST_S else ImageFilter.Grade.SIZE
	var key := name_of(look, side)
	if key == _shown or _job >= 0:
		return
	if _shelf.has(key):
		_show(mat, key)
		return
	_asked = key
	_box = {}
	var d := look.duplicate()
	var box := _box
	_job = WorkerThreadPool.add_task(func(): box["bytes"] = ImageFilter.bake(d, side), false, "Filtro da Oficina")


func _take(mat: ShaderMaterial) -> void:
	if _job < 0 or not WorkerThreadPool.is_task_completed(_job):
		return
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	store(_asked, _box.bytes)
	# Trocaram de filtro enquanto a tabela era feita: a próxima já está a caminho.
	if not look.is_empty() and _asked.get_slice("|", 1) == name_of(look, 0).get_slice("|", 1):
		_show(mat, _asked)


func _show(mat: ShaderMaterial, key: String) -> void:
	_shown = key
	mat.set_shader_parameter(&"palette", _shelf[key])
	mat.set_shader_parameter(&"steps", float(int(key.get_slice("|", 0))))


## Para as fotos das ferramentas e dos testes: espera a tabela inteira e deixa tudo aplicado.
func settle(mat: ShaderMaterial, league := {}) -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
	look = ImageFilter.look(league)
	_rev = Workshop.rev
	ImageFilter.dress(mat, look, sharp)
	if look.is_empty():
		mat.set_shader_parameter(&"palette", ImageFilter.Grade.atlas())
		mat.set_shader_parameter(&"steps", float(ImageFilter.Grade.SIZE))
		return
	var key := name_of(look, ImageFilter.Grade.SIZE)
	if not _shelf.has(key):
		store(key, ImageFilter.bake(look, ImageFilter.Grade.SIZE))
	_show(mat, key)


## Só os campos de cor entram no nome: mexer no grão não refaz a tabela.
static func name_of(d: Dictionary, side: int) -> String:
	var parts := []
	for k: String in COLOR:
		parts.append(d[k])
	return "%d|%s" % [side, JSON.stringify(parts).md5_text()]


static func store(key: String, bytes: PackedByteArray) -> void:
	if _shelf.size() >= SHELF:
		_shelf.erase(_shelf.keys()[0])
	_shelf[key] = ImageFilter.texture(bytes, int(key.get_slice("|", 0)))
