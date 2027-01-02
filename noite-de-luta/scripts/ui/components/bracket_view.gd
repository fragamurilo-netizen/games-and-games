extends Control
## A chave do mata-mata impressa no papel: uma coluna por fase e os traços que ligam uma luta à seguinte. Cada confronto
## é um botão, então a chave funciona com o dedo, o mouse e o controle. Quem perdeu perde tinta.
signal chosen(match: Dictionary)

const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const INK := FightPoster.INK
const HEAD := 40.0
## Com coluna larga, o rosto de cada um entra ao lado do nome.
const FACES := 236.0
## O torneio: CupRun ou, no boxe, BoxBracket. Os dois respondem às mesmas perguntas.
var _run: RefCounted
var _cells: Array = []
var _second := INK


## `world` é de onde vêm os rostos; sem ele, o elenco da luta rápida. `bars` é o que as barras da tela tomam da altura.
func _init(run: RefCounted, width: float, pick: Dictionary, second := INK, world: GameWorld = null, bars := 300.0) -> void:
	_run = run
	_second = second
	var first: int = run.state.cards.size() / 2
	# Deitado, a chave cresce até encher a altura da janela; os nomes e os rostos crescem junto.
	var line := clampf((UILayout.viewport.y - bars) / first, 84.0, 190.0) if UILayout.is_landscape() else 86.0
	var tall := clampf(roundf(line * 0.68), 74.0, 112.0)
	custom_minimum_size = Vector2(width, HEAD + first * line)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var total: int = run.stage_total()
	var gap := 16.0 if width < 700 else 40.0
	var cw := (width - gap * (total - 1)) / total
	for s in total:
		var count := first >> s
		var column := []
		var step := (custom_minimum_size.y - HEAD) / count
		for i in count:
			var known: bool = s < run.state.stages.size()
			var m: Dictionary = run.state.stages[s][i] if known else {}
			var cell := Match.new().of(run, m, cw >= FACES, tall / 74.0, world if world != null else Roster.world())
			cell.position = Vector2(s * (cw + gap), HEAD + step * (i + 0.5) - tall * 0.5)
			cell.size = Vector2(cw, tall)
			cell.chosen = not m.is_empty() and m == pick
			column.append(Rect2(cell.position, cell.size))
			if not m.is_empty():
				cell.pressed.connect(func():
					Sfx.play("tab", -6.0)
					chosen.emit(m))
			add_child(cell)
		_cells.append(column)


func _draw() -> void:
	for s in _cells.size():
		var column: Array = _cells[s]
		var head: Rect2 = column[0]
		var on: bool = s == _run.stage() and not _run.finished()
		PosterLabel.print_line(self, Rect2(head.position.x, 0, head.size.x, 30), String(_run.stage_name(s)).to_upper(), 24, _second if on else Color(INK, 0.62), 92.0)
		if s == 0:
			continue
		for i in column.size():
			var to: Rect2 = column[i]
			var x := to.position.x
			for k in 2:
				var from: Rect2 = _cells[s - 1][i * 2 + k]
				var bend := roundf((from.end.x + x) * 0.5)
				var y := roundf(from.get_center().y)
				var goal := roundf(to.get_center().y)
				draw_rect(Rect2(from.end.x, y - 1.5, bend - from.end.x + 1.5, 3), INK)
				draw_rect(Rect2(bend - 1.5, minf(y, goal) - 1.5, 3, absf(goal - y) + 3.0), INK)
				if k == 0:
					draw_rect(Rect2(bend, goal - 1.5, x - bend, 3), INK)


## Um confronto: os dois nomes, um em cima do outro.
class Match extends TapedButton:
	var _names := ["", ""]
	var _won := -1
	var _mine := -1
	var _faces: Array[Portrait] = []
	## Quanto o confronto cresceu em relação à altura de 74.
	var _k := 1.0

	func of(run: RefCounted, m: Dictionary, faces: bool, k: float, world: GameWorld) -> Match:
		_k = k
		disabled = m.is_empty()
		if m.is_empty():
			focus_mode = Control.FOCUS_NONE
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			return self
		var two := [int(m.a), int(m.b)]
		for i in 2:
			var f: Fighter = run.fighter(two[i])
			_names[i] = f.short_name().to_upper() if f != null else I18n.t("Vaga").to_upper()
			if two[i] == int(run.state.me):
				_mine = i
			if faces:
				var face := Portrait.new()
				face.cutout = true
				face.inked = true
				face.mouse_filter = Control.MOUSE_FILTER_IGNORE
				if f != null:
					face.setup(Portraits.spec_of(world, f), 64 if k < 1.2 else 96)
				else:
					face.nobody()
				face.custom_minimum_size = Vector2.ZERO
				face.size = Vector2(40, 40) * k
				face.position = Vector2(2, -3 + i * 37) * k
				_faces.append(face)
				add_child(face)
		if m.has("w"):
			_won = two.find(int(m.w))
			for i in _faces.size():
				_faces[i].modulate.a = 1.0 if i == _won else 0.4
		accessibility_name = "%s vs %s" % _names
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		return self

	func _draw() -> void:
		var on := _stuck() > 0.0
		var box := Rect2(Vector2.ZERO, size)
		if on or (is_hovered() and not disabled):
			var tape := Color("#CBC2AE") if not on else (UIColors.L_RED if has_focus(true) or is_pressed() else FightPoster.INK)
			TapeBox.paint(get_canvas_item(), box, tape, 5.0, 0.0, 0.0, on, Vector2.ZERO, _grow if on else 1.0)
		if disabled:
			# A vaga de quem ainda vai ganhar a fase anterior.
			for i in 2:
				draw_rect(Rect2(8, (30 + i * 32) * _k, size.x - 16, 2), Color(FightPoster.INK, 0.32))
			return
		var ink := Color.WHITE if on else FightPoster.INK
		var left := 46.0 * _k if not _faces.is_empty() else 10.0
		for i in 2:
			var tint := Color(ink, 0.45) if _won >= 0 and _won != i else ink
			var line := Rect2(left, (4 + i * 34) * _k, size.x - left - 10.0, 32 * _k)
			var wide := PosterLabel.print_line(self, line, _names[i], roundi(30 * _k), tint, 94.0)
			if i == _mine and not on:
				TapeBox.paint(get_canvas_item(), Rect2(line.position.x, line.end.y - 4.0, wide, 5.0), UIColors.L_RED, 2.0, 0.0, 0.0, false)
