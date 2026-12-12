class_name DamageMap
extends Control
## Mapa frontal espelhado por corner. O preenchimento é absoluto em ambos os lados.
const METRICS := ["Cabeça", "Tronco", "Pernas", "Inchaço", "Cortes", "Sangramento", "Pico no round"]
const NEUTRAL := Color("#56616D")
const AMBER := Color("#FFBD55")
const HIGH := Color("#FF493C")
var _values: Array
var _font := BrandLogo.font(800, 72)
var _history := Control.new()


static func show_report(w: GameWorld, bout: Bout, rounds: Array, live := false) -> Control:
	var box := UIKit.vbox(UITokens.S2)
	var fa := w.fighter(bout.a)
	var fb := w.fighter(bout.b)
	var panel := DamageMap.new()
	var status := [UIKit.label("", "Small", true), UIKit.label("", "Small", true)]
	var set_round := func(key: String):
		panel._values = rounds[int(key)]
		panel.queue_redraw()
		panel._history.queue_redraw()
		for i in 2:
			var v: Array = panel._values[i]
			var sites := PackedStringArray()
			for j in FightDamage.SITES.size():
				if int(v[FightDamage.BROW + j]) > 0:
					sites.append(I18n.t(FightDamage.NAMES[j]))
			var label: Label = status[i]
			if sites.is_empty():
				label.text = I18n.t("Sem corte")
			else:
				var state := I18n.t("Fluxo contido") if int(v[FightDamage.FLOW]) == 0 else I18n.t("Sangramento ativo")
				label.text = ", ".join(sites) + "\n" + state
	var items := []
	for r in rounds.size():
		var text := "R%d" % (r + 1)
		if live and r == rounds.size() - 1:
			text += " •"
		items.append([str(r), text])
	box.add_child(UIKit.label(I18n.t("Mapa de danos"), "Title"))
	box.add_child(UIKit.segment(items, str(items.size() - 1), set_round))
	box.add_child(UIKit.ink_card(func(card: VBoxContainer):
		var names := UIKit.hbox(16)
		var marks := UIKit.hbox(16)
		for i in 2:
			var align := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			var name_label := UIKit.label((fa if i == 0 else fb).short_name(), "Section")
			name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			name_label.horizontal_alignment = align
			name_label.uppercase = true
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			names.add_child(UIKit.fit_font(name_label, 18))
			var line: Label = status[i]
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.horizontal_alignment = align
			marks.add_child(line)
		card.add_child(names)
		panel.custom_minimum_size.y = 366
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(panel)
		card.add_child(marks)
		card.add_child(UIKit.separator())
		card.add_child(UIKit.kicker(I18n.t("Sangramento  /  pico a cada 30 s"), UIColors.ON_INK_MUTED))
		panel._history.custom_minimum_size.y = 104
		panel._history.draw.connect(panel._draw_history)
		card.add_child(panel._history), UITokens.S1))
	set_round.call(str(items.size() - 1))
	box.add_child(UIKit.label(I18n.t("Índice de 0 a 100. Dano acumulado até o fim do round ou o momento da pausa."), "Small", true))
	var medical: Array = bout.result.get("medical", [])
	if medical.size() == 2 and maxi(medical[0], medical[1]) > 0:
		box.add_child(UIKit.section_header(I18n.t("Suspensão médica após a luta")))
		for i in 2:
			if int(medical[i]) > 0:
				box.add_child(UIKit.kv((fa if i == 0 else fb).short_name(), Health.weeks_text(int(medical[i]))))
	box.add_child(UIKit.button(I18n.t("Retomar luta") if live else I18n.t("Voltar"), "InkButton", UIManager.close_modal))
	return UIManager.show_modal(box, true)


static func _heat(v: int) -> Color:
	if v < 36:
		return NEUTRAL.lerp(AMBER, float(v) / 36.0)
	return AMBER.lerp(HIGH, minf(1, (v - 36) / 42.0))


func _draw_history() -> void:
	if _values.size() != 2:
		return
	var w := _history.size.x
	var step := w / 10.0
	for j in 10:
		var mid := (j + 0.5) * step
		for i in 2:
			var values: Array = _values[i][FightDamage.TREND]
			var x := mid + (1.0 if i == 1 else -1.0 - step * 0.35)
			var ink := FightHud.corner_color(i).lightened(0.16)
			_history.draw_rect(Rect2(x, 2, step * 0.35, 66), Color(Color.WHITE, 0.075))
			if j < values.size():
				var h := maxf(2.0, 66.0 * int(values[j]) / 100.0)
				_history.draw_rect(Rect2(x, 68 - h, step * 0.35, h), ink)
	for m in 6:
		var x := clampf(m * w / 5 - 24, 0, w - 48)
		_history.draw_string(_font, Vector2(x, 94), Fmt.clock(m * 60), HORIZONTAL_ALIGNMENT_CENTER, 48, 18, UIColors.ON_INK_MUTED)


func _draw() -> void:
	if _values.size() != 2 or size.x < 20:
		return
	var center := size.x * 0.5
	var edge := minf(145, size.x * 0.235)
	var width := center - edge
	var k := minf(edge / 142.0, size.y / 336)
	for i in 2:
		var x := edge * 0.5 if i == 0 else size.x - edge * 0.5
		draw_rect(Rect2(x - edge * 0.5, 0, edge, 5), FightHud.corner_color(i))
		draw_set_transform(Vector2(x, (size.y - k * 302) * 0.5), 0, Vector2(k, k))
		_athlete(_values[i])
		draw_set_transform(Vector2.ZERO)
	for row in METRICS.size():
		var y := 32.0 + row * 50.0
		var txt := I18n.t(METRICS[row]).to_upper()
		var fs := 21
		while fs > 13 and _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width * 2 - 74:
			fs -= 1
		draw_string(_font, Vector2(center - width, y), txt, HORIZONTAL_ALIGNMENT_CENTER, width * 2, fs, UIColors.ON_INK_MUTED)
		for i in 2:
			var v := int(_values[i][row])
			var x := center - width if i == 0 else center + width - 38
			draw_string(_font, Vector2(x, y), str(v), HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, 38, 24, UIColors.ON_INK if v < 36 else _heat(v))
			var bar := width - 4
			var fill := bar * v / 100.0
			draw_rect(Rect2(center - width if i == 0 else center + 4, y + 7, bar, 7), UIColors.INK_LINE)
			if fill > 0:
				draw_rect(Rect2(center - width if i == 0 else center + width - fill, y + 7, fill, 7), _heat(v).lerp(Color.WHITE, 0.12))


## Duas metades com a mesma origem. Linhas de articulação separam as regiões medidas.
func _athlete(v: Array) -> void:
	var face := _heat(v[FightDamage.HEAD])
	var trunk := _heat(v[FightDamage.BODY])
	var leg := _heat(v[FightDamage.LEGS])
	var line := Color(UIColors.INK, 0.58)
	for side in [-1, 1]:
		var s := float(side)
		_part([0,0, 10,2, 15,9, 15,17, 17,18, 16,25, 13,26, 11,34, 5,39, 0,39], s, face)
		_part([0,41, 8,39, 8,44, 28,51, 39,54, 46,63, 48,78, 52,90, 52,102, 57,110, 61,135, 65,146, 65,158, 59,162, 53,159, 50,144, 41,121, 40,108, 33,92, 27,107, 26,121, 31,138, 0,138], s, trunk)
		_part([0,140, 31,140, 33,159, 32,176, 29,199, 30,211, 33,229, 31,247, 28,269, 29,282, 37,293, 37,300, 20,300, 15,295, 16,275, 11,248, 11,227, 13,215, 8,201, 3,169, 0,164], s, leg)
		_part([1,52, 27,56, 36,65, 31,84, 12,87, 1,82], s, trunk.lightened(0.14))
		_part([3,164, 22,149, 29,158, 24,196, 16,201], s, leg.lightened(0.13))
		_part([20,220, 27,221, 29,237, 23,272], s, leg.lightened(0.17))
		_part([15,90, 32,84, 24,109, 21,125, 15,130], s, trunk.darkened(0.26))
		_part([34,60, 43,64, 46,76, 39,78, 34,71], s, trunk.lightened(0.12))
		_part([14,207, 21,202, 28,205, 25,214, 17,215], s, leg.darkened(0.28))
		for j in 4:
			var y := 89 + j * 11
			_part([1,y, 12,y, 12,y + 6, 1,y + 9], s, trunk.lightened(0.10))
		draw_line(Vector2(0, 16), Vector2(s * 11, 15), line, 2, true)
		draw_line(Vector2(0, 28), Vector2(s * 6, 28), line, 1, true)
		draw_line(Vector2(0, 68), Vector2(s * 16, 50), line, 1, true)
		draw_line(Vector2(0, 84), Vector2(s * 30, 87), line, 1.5, true)
	if AppSettings.injuries == 0 and int(v[FightDamage.CUT]) > 0:
		var points := [Vector2(8,12), Vector2(10,21), Vector2(0,22), Vector2(1,29)]
		for j in points.size():
			if int(v[FightDamage.BROW + j]) > 0:
				draw_circle(points[j], 4, UIColors.INK)
				draw_circle(points[j], 3, HIGH if v[FightDamage.FLOW] > 0 and j == int(v[FightDamage.SOURCE]) else AMBER)


func _part(coords: Array, side: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		pts.append(Vector2(coords[i] * side, coords[i + 1]))
	draw_colored_polygon(pts, col)
