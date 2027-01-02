extends BaseScreen
## O que as telas dos modos históricos têm em comum: esperam o elenco do mundo escolhido, mandam uma luta para o palco e
## recebem o resultado de volta em `_finished`.
const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Strip := preload("res://scripts/ui/modes/goal_strip.gd")
const Compare := preload("res://scripts/ui/components/athlete_compare.gd")

var _loaded := false
var _live: GameWorld
var _view := "2d"
var _late := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 1700.0
	_view = ModeKit.view_now()


func on_show() -> void:
	if not _loaded:
		_load.call_deferred()
		return
	RealWorld.sync(Roster.world())
	if _live != null:
		var w := _live
		_live = null
		if w.bouts.values()[0].status == "feita":
			_finished(w)
	refresh()


func _load() -> void:
	await Roster.ensure(get_tree())
	if not is_inside_tree():
		return
	_loaded = true
	RealWorld.sync(Roster.world())
	_ready_to_play()
	refresh()


## O elenco chegou: a tela lê o que estava guardado.
func _ready_to_play() -> void:
	pass


## A luta acabou e o jogador voltou.
func _finished(_w: GameWorld) -> void:
	pass


## Leva a luta ao palco. `goals` são os objetivos que o jogador acompanha de dentro dela.
func _fight(w: GameWorld, goals: Array, late := false) -> void:
	_live = w
	# Luta que começa no meio já abre com o gongo, sem entrada.
	var params_of := {"exhibition": w, "bout": w.bouts.keys()[0], "spectator": true, "control": 0, "view": _view}
	if late:
		params_of["portal"] = 0
	if not goals.is_empty():
		Strip.follow(get_tree(), w, goals)
	UIManager.push("fight", params_of)


func _camera() -> OptionRow:
	return ModeKit.camera(_view, func(key: String): _view = key)


## As teclas do pé; a última é a vermelha, a que o Enter e o A apertam.
func _answer(list: Array) -> void:
	UIKit.clear(footer())
	DuelSheet.answers(footer(), list)
	(footer().find_children("*", "Button", true, false)[-1] as Button).name = "PCDefault"
