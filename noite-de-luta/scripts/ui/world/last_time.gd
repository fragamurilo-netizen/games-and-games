class_name LastTime
extends "res://scripts/ui/components/combate_player.gd"
## Antes de uma revanche, o lance da última vez passa sozinho, como foto de jornal que se mexe: é o que a luta guardou (`Bout.reel`),
## refeito no palco 2D. Duas voltas e a imagem para no lance que decidiu. O toque abre a gravação inteira.

const Media := preload("res://scripts/ui/components/combate_media.gd")
const VOLTAS := 2

var _turns := 0


## A última luta entre os dois que ainda tem gravação, ou null.
static func bout_of(w: GameWorld, fa: Fighter, fb: Fighter) -> Bout:
	if fa == null or fb == null:
		return null
	for i in range(fa.history.size() - 1, -1, -1):
		var h: Dictionary = fa.history[i]
		if int(h.get("opp", -1)) == fb.id:
			var b := w.bout(int(h.get("bout", -1)))
			return b if Reel.playable(w, b) else null
	return null


## A folha com a foto e a legenda, ou null quando não há o que mostrar.
static func sheet(w: GameWorld, f: Fighter, o: Fighter) -> Control:
	var b := bout_of(w, f, o)
	if b == null:
		return null
	var list: Array = []
	Media._archived(w, b, list)
	if list.is_empty():
		return null
	var paper := PaperSheet.new()
	paper._lay(12)
	var clip := LastTime.new()
	clip._bare(w, list)
	paper._rows.add_child(clip)
	var ev := w.event(b.event_id)
	var side := "E" if b.winner() < 0 else ("V" if b.winner() == f.id else "D")
	var words := "%s: %s. %s, %s" % [f.short_name(), WorldCity._how(side, String(b.result.get("method", "DEC")), int(b.result.get("round", 1))).to_lower(), Atlas.nome(ev.city), GameWorld.week_short(b.week)]
	var line := UIKit.label(words, "Body", true)
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	line.add_theme_font_size_override(&"font_size", 20)
	line.add_theme_color_override(&"font_color", FightPoster.INK)
	paper._rows.add_child(line)
	return paper


func _bare(w: GameWorld, list: Array) -> void:
	_world = w
	_list = list
	_rate = 0.75
	size_flags_horizontal = SIZE_EXPAND_FILL
	# A mesa de comandos do Combate existe, mas fica guardada: aqui a foto anda sozinha.
	var desk := UIKit.vbox(0)
	desk.visible = false
	add_child(desk)
	_build(desk)
	var frame := _picture.get_parent() as ColorRect
	frame.get_parent().remove_child(frame)
	add_child(frame)
	(_tag.get_parent() as Control).visible = false
	_bar.modulate.a = 0.0
	_loading.modulate.a = 0.0
	for c in frame.get_children():
		if c is Button:
			for link: Dictionary in (c as Button).pressed.get_connections():
				(c as Button).pressed.disconnect(link.callable)
			(c as Button).accessibility_name = I18n.t("Rever a luta")
			(c as Button).pressed.connect(_open)
	_select(0)
	visibility_changed.connect(_visibility)


func _controls() -> void:
	super()
	if _pending or _playing or _paused or _shots.is_empty() or _turns >= VOLTAS or not Anim.on() or not is_inside_tree():
		return
	_turns += 1
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		if is_instance_valid(self) and is_visible_in_tree() and not _playing and not _pending:
			_play())
