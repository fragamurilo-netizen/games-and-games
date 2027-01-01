class_name DamageMap
extends BodyMap
## Mapa frontal espelhado por corner. O preenchimento é absoluto em ambos os lados.
const METRICS := ["Cabeça", "Tronco", "Pernas", "Inchaço", "Cortes", "Sangramento", "Pico no round"]
const AMBER := Color("#FFBD55")
const HIGH := Color("#FF493C")
var _values: Array
var _history := Control.new()
var _round_seconds := 300


## Lê o histórico visível em vez do resultado pré-calculado. O boxe
## registra as exposições por lance e não grava um laudo no cartel.
static func boxing_round(beats: Array, shown: int, seconds: int) -> Array:
	var pair := []
	var end := clampi(shown,0,beats.size())
	if end == 0:
		return pair
	var last: Dictionary = beats[end-1]
	for i in 2:
		var trend := []
		var peak := 0.0
		for index in end:
			var beat: Dictionary = beats[index]
			var bucket := mini(int(beat.t / 30.0),seconds / 30 - 1)
			while trend.size() <= bucket:
				trend.append(0)
			var flow := float(beat.bleed[i])
			peak = maxf(peak,flow)
			trend[bucket] = maxi(trend[bucket],FightDamage.index_of(flow))
		var exposure := FightDamage.snapshot({"head":last.head[i],"body":last.body[i]*1.3,"legs":0,
			"swell":last.swell[i],"cut":last.cut[i],"bleed":last.bleed[i],"sites":last.sites[i],
			"source":last.source[i],"peak":peak,"trend":trend})
		pair.append(exposure)
	return pair


static func show_report(w: GameWorld, bout: Bout, rounds: Array, live := false) -> Control:
	return _report(w.fighter(bout.a),w.fighter(bout.b),rounds,live,300,bout.result.get("medical",[]))


static func show_boxing(fa: Fighter, fb: Fighter, rounds: Array, live: bool, seconds: int) -> Control:
	return _report(fa,fb,rounds,live,seconds,[])


static func _report(fa: Fighter, fb: Fighter, rounds: Array, live: bool, seconds: int, medical: Array) -> Control:
	var box := UIKit.vbox(UITokens.S2)
	box.add_child(UIKit.label(I18n.t("Mapa de danos"), "Title"))
	box.add_child(_panel(fa, fb, rounds, live, seconds))
	box.add_child(UIKit.label(I18n.t("Índice de 0 a 100. Dano acumulado até o fim do round ou o momento da pausa."), "Small", true))
	if medical.size() == 2 and maxi(medical[0], medical[1]) > 0:
		box.add_child(UIKit.section_header(I18n.t("Suspensão médica após a luta")))
		for i in 2:
			if int(medical[i]) > 0:
				box.add_child(UIKit.kv((fa if i == 0 else fb).short_name(), Health.weeks_text(int(medical[i]))))
	box.add_child(UIKit.button(I18n.t("Retomar luta") if live else I18n.t("Voltar"), "InkButton", UIManager.close_modal))
	return UIManager.show_modal(box, true)


## O mapa sem a folha em volta, para a pausa da luta.
static func panel(w: GameWorld, bout: Bout, rounds: Array, live: bool) -> Control:
	return _panel(w.fighter(bout.a), w.fighter(bout.b), rounds, live, 300, true)


static func boxing_panel(fa: Fighter, fb: Fighter, rounds: Array, live: bool, seconds: int) -> Control:
	return _panel(fa, fb, rounds, live, seconds, true)


static func _panel(fa: Fighter, fb: Fighter, rounds: Array, live: bool, seconds: int, bare := false) -> VBoxContainer:
	var box := UIKit.vbox(UITokens.S2)
	var panel := DamageMap.new()
	panel._round_seconds = seconds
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
				label.text = ", ".join(sites) + ("\n" + state if AppSettings.injuries == 0 else "")
	var items := []
	for r in rounds.size():
		var text := "R%d" % (r + 1)
		if live and r == rounds.size() - 1:
			text += " •"
		items.append([str(r), text])
	if items.size() == 1:
		pass
	elif items.size() <= 5:
		box.add_child(UIKit.segment(items, str(items.size() - 1), set_round))
	else:
		# Doze rounds continuam legíveis nos aparelhos estreitos.
		var selector := GridContainer.new()
		selector.columns = 6
		var group := ButtonGroup.new()
		for item in items:
			var button := UIKit.button(item[1],"ChipButton",set_round.bind(item[0]))
			button.add_theme_font_size_override(&"font_size",21)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.toggle_mode = true
			button.button_group = group
			button.button_pressed = item == items.back()
			selector.add_child(button)
		box.add_child(selector)
	var fill := func(card: VBoxContainer):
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
		panel._history.visible = AppSettings.injuries == 0
		if panel._history.visible:
			card.add_child(UIKit.separator())
			card.add_child(UIKit.kicker(I18n.t("Sangramento  /  pico a cada 30 s"), UIColors.ON_INK_MUTED))
		panel._history.custom_minimum_size.y = 104
		panel._history.draw.connect(panel._draw_history)
		card.add_child(panel._history)
	if bare:
		# Na pausa o fundo já é preto: o mapa vai direto na página.
		var flat := UIKit.vbox(UITokens.S1)
		fill.call(flat)
		box.add_child(flat)
	else:
		box.add_child(UIKit.ink_card(fill, UITokens.S1))
	set_round.call(str(items.size() - 1))
	return box


static func _heat(v: int) -> Color:
	if v < 36:
		return NEUTRAL.lerp(AMBER, float(v) / 36.0)
	return AMBER.lerp(HIGH, minf(1, (v - 36) / 42.0))


func _draw_history() -> void:
	if _values.size() != 2:
		return
	var w := _history.size.x
	var slots := _round_seconds / 30
	var step := w / slots
	for j in slots:
		var mid := (j + 0.5) * step
		for i in 2:
			var values: Array = _values[i][FightDamage.TREND]
			var x := mid + (1.0 if i == 1 else -1.0 - step * 0.35)
			var ink := FightHud.corner_color(i).lightened(0.16)
			_history.draw_rect(Rect2(x, 2, step * 0.35, 66), Color(Color.WHITE, 0.075))
			if j < values.size():
				var h := maxf(2.0, 66.0 * int(values[j]) / 100.0)
				_history.draw_rect(Rect2(x, 68 - h, step * 0.35, h), ink)
	for m in 1 + _round_seconds / 60:
		var x := clampf(m * w * 60.0 / _round_seconds - 24, 0, w - 48)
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
	var rows := [FightDamage.HEAD, FightDamage.BODY]
	if _round_seconds == 300:
		rows.append(FightDamage.LEGS)
	rows.append_array([FightDamage.SWELL,FightDamage.CUT])
	if AppSettings.injuries == 0:
		rows.append_array([FightDamage.FLOW,FightDamage.PEAK])
	for n in rows.size():
		var row: int = rows[n]
		var y := 32.0 + 300.0 * n / (rows.size()-1)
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
	_shape(face, trunk, leg)
	if AppSettings.injuries == 0 and int(v[FightDamage.CUT]) > 0:
		var points := [Vector2(8,12), Vector2(10,21), Vector2(0,22), Vector2(1,29)]
		for j in points.size():
			if int(v[FightDamage.BROW + j]) > 0:
				draw_circle(points[j], 4, UIColors.INK)
				draw_circle(points[j], 3, HIGH if v[FightDamage.FLOW] > 0 and j == int(v[FightDamage.SOURCE]) else AMBER)
