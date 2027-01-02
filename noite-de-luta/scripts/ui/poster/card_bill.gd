class_name CardBill
extends PanelContainer
## O resto do card impresso no pé do cartaz, como nos cartazes de noite de luta: o card principal com os dois rostos,
## as preliminares só em letra. Cada linha é um botão. Depois da noite, quem perdeu perde tinta e o meio diz como
## acabou.

var _paper: Control
var _rows: VBoxContainer
var _second := FightPoster.INK
## O rasgo do papel: esquerda, alto, direita, pé. Colada embaixo do cartaz, a folha não tem rasgo no alto.
var torn := Vector4(0, 0, 0, 9)


## `skip` é a luta que já está no cartaz. `cb` recebe a luta tocada.
static func of_event(w: GameWorld, ev: FightEvent, skip: Bout, cb: Callable, alone := false) -> CardBill:
	var bill := CardBill.new()
	if alone:
		bill.torn.y = 7
	bill._second = FightPoster.inks(OrgLook.of_event(w, ev))["second"]
	bill._make()
	var groups := {}
	var order: Array = []
	var list := Card.bouts(w, ev)
	for i in range(list.size() - 1, -1, -1):
		var b: Bout = list[i]
		if b == skip or w.fighter(b.a) == null or w.fighter(b.b) == null:
			continue
		var air := Card.air_slot(w, ev, b)
		var block := air if air in ["prelim", "early"] else "main"
		if not groups.has(block):
			groups[block] = []
			order.append(block)
		groups[block].append(b)
	if order.is_empty():
		return null
	for block: String in order:
		if block != "main" or alone:
			bill._rows.add_child(Rule.new().say(_block_name(w, ev, block), bill._second))
		for b: Bout in groups[block]:
			bill._rows.add_child(Row.new().setup(w, b, cb, block == "main", bill._second))
	return bill


static func _block_name(w: GameWorld, ev: FightEvent, block: String) -> String:
	var words := I18n.t(String({"main": "Card principal", "prelim": "Preliminares", "early": "Preliminares iniciais"}[block]))
	return words if ev.done else "%s · %dh" % [words, Broadcast.block_hour(ev, block, w)]


func _make() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	_paper = Control.new()
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = FightPoster.SHEET
	m.set_shader_parameter(&"paper", FightPoster.PAPER)
	m.set_shader_parameter(&"torn", torn)
	_paper.material = m
	_paper.draw.connect(func():
		m.set_shader_parameter(&"extent", _paper.size)
		_paper.draw_rect(Rect2(Vector2.ZERO, _paper.size), Color.WHITE))
	_paper.resized.connect(_paper.queue_redraw)
	add_child(_paper)
	_rows = UIKit.vbox(0)
	add_child(UIKit.margin(_rows, 0, 14 if torn.y > 0.0 else 2, 0, 20))


## "PRELIMINARES · 19h" entre dois fios.
class Rule extends Control:
	var words := ""
	var tint := FightPoster.INK

	func say(text: String, color: Color) -> Rule:
		words = text.to_upper()
		tint = color
		custom_minimum_size.y = 42
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		return self

	func _draw() -> void:
		var pad := 18.0
		var font := Fonts.cut(880.0, 92.0)
		var px := 21
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var mid := size.x * 0.5
		var y := roundf(size.y * 0.5) + 3.0
		draw_string(font, Vector2(roundf(mid - wide * 0.5), roundf(y + px * PosterLabel.CAP * 0.5)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
		for r: Rect2 in [Rect2(pad, y - 1.0, mid - wide * 0.5 - 14.0 - pad, 3.0), Rect2(mid + wide * 0.5 + 14.0, y - 1.0, size.x - pad - mid - wide * 0.5 - 14.0, 3.0)]:
			draw_rect(r, Color(FightPoster.INK, 0.85))


## Uma luta: nome de um lado, nome do outro.
class Row extends TapedButton:
	const FACE := 82.0
	var _names := ["", ""]
	var _small := ["", ""]
	var _mid := "VS"
	var _under := ""
	var _won := -1
	var _mine := -1
	var _tint := FightPoster.INK
	var _faces: Array[Portrait] = []

	func setup(w: GameWorld, b: Bout, go: Callable, big: bool, second: Color) -> Row:
		_tint = second
		var two := [w.fighter(b.a), w.fighter(b.b)]
		for i in 2:
			var f: Fighter = two[i]
			_names[i] = f.short_name().to_upper()
			_small[i] = f.record_text()
			if w.is_user_fighter(f):
				_mine = i
		var belt := EventKit.stakes(b)
		_under = I18n.t(belt) if belt != "" else Matchmaker.division_short(b.division)
		if b.lg.begins_with("vfl:"):
			_under = I18n.t(String(Leagues.STAGE_NAMES.get(b.lg.get_slice(":", 1), ""))) + " · " + Matchmaker.division_short(b.division)
		if b.status == "feita":
			_won = [b.a, b.b].find(int(b.result.get("winner_id", -1)))
			_mid = RosterKit._middle_text(w, b, two[0], two[1]).replace(" · R", " ") + ("R" if String(b.result.get("method", "")) not in ["DEC", "EMP", "SR"] else "")
		custom_minimum_size.y = 92 if big else 54
		accessibility_name = "%s vs %s" % [two[0].display_name(), two[1].display_name()]
		accessibility_description = _under
		if go.is_valid():
			pressed.connect(func():
				Sfx.click()
				go.call(b))
		if big:
			for i in 2:
				var face := Portrait.new()
				face.cutout = true
				face.inked = true
				face.flip = i == 1
				face.mouse_filter = Control.MOUSE_FILTER_IGNORE
				face.setup(Portraits.spec_of(w, two[i]), 128)
				face.custom_minimum_size = Vector2.ZERO
				face.size = Vector2(FACE, FACE)
				face.modulate.a = 0.45 if _won >= 0 and _won != i else 1.0
				_faces.append(face)
				add_child(face)
			resized.connect(_place)
			mouse_entered.connect(queue_redraw)
			mouse_exited.connect(queue_redraw)
		return self

	func _place() -> void:
		for i in _faces.size():
			_faces[i].position = Vector2(10.0 if i == 0 else size.x - FACE - 10.0, size.y - FACE)

	func _draw() -> void:
		if size.x < 60.0:
			return
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2(6, 2), size - Vector2(12, 4)), UIColors.L_RED if on else Color("#CBC2AE"), 5.0, 0.0, 0.0, on, Vector2.ZERO, _grow if on else 1.0)
		var big := not _faces.is_empty()
		var pad := 18.0 + (FACE - 2.0 if big else 0.0)
		var gap := 78.0 if big else 62.0
		var half := (size.x - pad * 2.0 - gap) * 0.5
		var tall := 40 if big else 30
		var y := size.y * (0.40 if big else 0.5)
		for i in 2:
			var ink := Color.WHITE if on else FightPoster.INK
			if _won >= 0 and _won != i:
				ink = Color(ink, 0.45)
			var x := pad if i == 0 else size.x - pad - half
			var side := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			var wide := PosterLabel.print_line(self, Rect2(x, y - tall * 0.5, half, tall), _names[i], tall, ink, 100.0 if big else 88.0, side)
			if i == _mine and not on:
				TapeBox.paint(get_canvas_item(), Rect2(x if i == 0 else x + half - wide, y + tall * 0.40, wide, 5.0), UIColors.L_RED, 2.0, 0.0, 0.0, false)
			if big:
				write(_small[i], Rect2(x, size.y * 0.66, half, 20.0), 18, 640.0, Color(ink, 0.75), side, 90.0)
		var tone := Color.WHITE if on else _tint
		var middle := Rect2(size.x * 0.5 - gap * 0.5 + 3.0, y - 16.0, gap - 6.0, 32.0)
		PosterLabel.print_line(self, middle, _mid.to_upper(), 23 if _won >= 0 or _mid != "VS" else (26 if big else 21), tone, 92.0, HORIZONTAL_ALIGNMENT_CENTER)
		if big:
			write(_under, Rect2(size.x * 0.5 - 75.0, size.y * 0.66, 150.0, 20.0), 17, 700.0, Color(tone, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 86.0)
