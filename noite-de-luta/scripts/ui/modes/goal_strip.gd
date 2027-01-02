extends Control
## Os objetivos do modo por cima da luta: aparecem no começo de cada round e quando um deles muda.
## Não recebem toque e somem sozinhos.
const Historic := preload("res://scripts/systems/historic_fights.gd")
const HOLD := 4.2

var _goals: Array = []
var _state: Array[int] = []
var _round := -1
var _show_until := 0.0
var _clock := 0.0
var _screen: BaseScreen
var _font := Fonts.cut(820.0, 88.0)


## Espera a tela da luta ficar pronta e se prende a ela.
static func follow(tree: SceneTree, w: GameWorld, goals: Array) -> void:
	var wait: Array = [null]
	var until := Time.get_ticks_msec() + 60000
	wait[0] = func():
		var now := UIManager.current()
		var mine: bool = now != null and now.params.get("exhibition") == w
		if mine and now.get("_e") != null:
			var strip = new()
			strip._goals = goals
			strip._screen = now
			now.add_child(strip)
			tree.process_frame.disconnect(wait[0])
		elif Time.get_ticks_msec() > until:
			tree.process_frame.disconnect(wait[0])
	tree.process_frame.connect(wait[0])


func _ready() -> void:
	name = "Objetivos"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 4
	modulate.a = 0.0
	_state.resize(_goals.size())
	_state.fill(0)


func _process(delta: float) -> void:
	var e: FightEngine = _screen.get("_e") if is_instance_valid(_screen) else null
	if e == null or e.finished:
		modulate.a = move_toward(modulate.a, 0.0, delta * 4.0)
		return
	_clock += delta
	var fresh := e.round_no != _round
	if fresh:
		_round = e.round_no
	if e.round_no > 0:
		for n in _goals.size():
			var now: int = Historic.live(_goals[n], e.round_no, e.t, e.s[0].total, e.s[1].total)
			if now != _state[n]:
				_state[n] = now
				fresh = true
	if fresh and e.round_no > 0:
		_show_until = _clock + HOLD
		queue_redraw()
	modulate.a = move_toward(modulate.a, 1.0 if _clock < _show_until else 0.0, delta * 4.0)


## A mesma lista com quadradinhos da página da luta, numa fita preta: o risco vermelho é objetivo cumprido, a linha por
## cima do texto é o que já não dá mais.
func _draw() -> void:
	var tall := size.y > size.x
	var px := 23 if tall else clampi(roundi(size.y * 0.026), 17, 30)
	var line := px * 1.62
	var wide := 0.0
	for goal: Dictionary in _goals:
		wide = maxf(wide, _font.get_string_size(goal.text, 0, -1, px).x)
	var box := Rect2(Vector2(14.0 if tall else size.x * 0.03, size.y * (0.20 if tall else 0.17)), Vector2(wide + px * 3.1, line * _goals.size() + px * 0.7))
	TapeBox.paint(get_canvas_item(), box, Color("#0B0C10E0"), px * 0.25, 0.0, 0.0, false)
	for n in _goals.size():
		var mid := box.position.y + px * 0.35 + line * (n + 0.5)
		var tone := Color(Color.WHITE, 0.45 if _state[n] == -1 else 1.0)
		var mark := Rect2(box.position.x + px * 0.8, mid - px * 0.42, px * 0.84, px * 0.84)
		draw_rect(mark, tone, false, maxf(2.0, px * 0.11))
		if _state[n] == 1:
			PaperChecks.tick(self, mark, UIColors.L_RED)
		var at := Vector2(mark.end.x + px * 0.7, mid + px * PosterLabel.CAP * 0.5)
		draw_string(_font, at, _goals[n].text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tone)
		if _state[n] == -1:
			draw_rect(Rect2(at.x, mid - 1.0, _font.get_string_size(_goals[n].text, 0, -1, px).x, 2.0), tone)
