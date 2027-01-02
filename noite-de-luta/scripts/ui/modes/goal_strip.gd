extends Control
## Os objetivos do modo por cima da luta: aparecem no começo de cada round e quando um deles muda.
## Não recebem toque e somem sozinhos.
const Historic := preload("res://scripts/systems/historic_fights.gd")
const Art := preload("res://scripts/ui/modes/mode_art.gd")
const HOLD := 4.2
const RED := Color("#FF6A70")

var _goals: Array = []
var _state: Array[int] = []
var _round := -1
var _show_until := 0.0
var _clock := 0.0
var _screen: BaseScreen
var _font := Fonts.condensed(650)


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


func _draw() -> void:
	var tall := size.y > size.x
	var px := 23 if tall else clampi(roundi(size.y * 0.026), 17, 30)
	var line := px * 1.52
	var wide := 0.0
	for goal: Dictionary in _goals:
		wide = maxf(wide, _font.get_string_size(goal.text, 0, -1, px).x)
	var box := Rect2(Vector2(14.0 if tall else size.x * 0.03, size.y * (0.20 if tall else 0.17)), Vector2(wide + px * 2.4, line * _goals.size() + px * 0.7))
	draw_rect(box, Color("#0B0C10CC"))
	draw_rect(Rect2(box.position, Vector2(4, box.size.y)), UIColors.L_RED)
	for n in _goals.size():
		var y := box.position.y + px * 0.35 + line * n
		var tone: Color = Art.GOLD if _state[n] == 1 else (RED if _state[n] == -1 else Color.WHITE)
		var mark := px * 0.86
		var x := box.position.x + px * 0.7
		var w := mark * 0.42
		draw_colored_polygon(PackedVector2Array([Vector2(x + mark * 0.26, y + line * 0.5 - mark * 0.5), Vector2(x + mark * 0.26 + w, y + line * 0.5 - mark * 0.5),
			Vector2(x + w, y + line * 0.5 + mark * 0.5), Vector2(x, y + line * 0.5 + mark * 0.5)]), tone if _state[n] != 0 else Art.FADED)
		var at := Vector2(x + px * 1.1, y + line * 0.5 + _font.get_ascent(px) * 0.36)
		draw_string(_font, at, _goals[n].text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tone)
		if _state[n] == -1:
			var len := _font.get_string_size(_goals[n].text, 0, -1, px).x
			draw_line(at + Vector2(0, -px * 0.32), at + Vector2(len, -px * 0.32), tone, 2.0)
