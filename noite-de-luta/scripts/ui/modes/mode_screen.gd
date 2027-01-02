extends BaseScreen
## O que as telas dos modos históricos têm em comum: esperam o elenco do mundo escolhido, mandam
## uma luta para o palco e recebem o resultado de volta em `_finished`.
const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Page := preload("res://scripts/ui/components/front_page.gd")
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const Art := preload("res://scripts/ui/modes/mode_art.gd")
const Strip := preload("res://scripts/ui/modes/goal_strip.gd")
const ViewChoice := preload("res://scripts/ui/components/view_choice.gd")
const GOLD := Color("#FFCF4A")

var _loaded := false
var _live: GameWorld
var _view := "2d"
var _late := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 1480.0
	_view = "octagon3d" if not AppSettings.no_rigs and AppSettings.fight_view == "octagon3d" else "2d"
	if UILayout.is_landscape():
		_margin_node.add_theme_constant_override(&"margin_bottom", UITokens.S2)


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


# --- Peças ---------------------------------------------------------------------------------------

## Celular em pé: uma coluna. Tela larga: duas, com a primeira em `share` da largura.
func _columns(c: VBoxContainer, share := 0.5) -> Array[VBoxContainer]:
	var left := UIKit.vbox(UITokens.S3)
	var right := UIKit.vbox(UITokens.S3)
	var out: Array[VBoxContainer] = [left, right]
	if not UILayout.is_landscape():
		c.add_child(left)
		c.add_child(right)
		return out
	var row := UIKit.hbox(UITokens.S5)
	c.add_child(row)
	left.custom_minimum_size.x = content_width() * share
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	row.add_child(right)
	return out


func _face_px() -> int:
	if not UILayout.is_landscape():
		return 210
	return clampi(roundi(UILayout.viewport.y * 0.215), 130, 340) if UILayout.viewport.y > 640.0 else 110


## Linha de texto com o nome de gente ou de evento, que não passa pela tradução.
func _plain(text: String, variation := "Meta", wrap := true) -> Label:
	var l := UIKit.label(text, variation, wrap)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


func _main_button(text: String, cb: Callable) -> Button:
	var go := UIKit.button(text, "PrimaryButton", cb)
	go.name = "PCDefault"
	go.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	footer().add_child(go)
	return go
