extends RefCounted
## Uma tabela de pesos no celular e, em tela larga, o detalhe ao lado dela.
const Market := preload("res://scripts/systems/division_market.gd")
const Index := preload("res://scripts/ui/components/league_index.gd")
const GOLD := Color("#E6BC72")


static func build(c: VBoxContainer, w: GameWorld, selected: String, change: Callable, open: Callable, wide: bool) -> void:
	var data := Market.snapshot(w)
	var rows := data.values()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.targets.size() != b.targets.size():
			return a.targets.size() > b.targets.size()
		return a.div < b.div)
	if rows.is_empty():
		return
	if not data.has(selected):
		selected = rows.front().div if wide else ""
	var table := UIKit.vbox(4)
	var detail := UIKit.vbox(10)
	if wide:
		var split := UIKit.hbox(28)
		table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		split.add_child(table)
		split.add_child(detail)
		c.add_child(split)
	elif selected.is_empty():
		c.add_child(table)
		detail.free()
	else:
		table.free()
		c.add_child(UIKit.button(I18n.t("Todas as divisões"), "GhostButton", change.bind(""), "back"))
		c.add_child(detail)
	if wide or selected.is_empty():
		_overview(table, w, rows, selected, change)
	if not selected.is_empty():
		_detail(detail, w, data[selected], open)


static func _columns(values: Array, heading: bool, selected := false) -> Control:
	var row := UIKit.hbox(6)
	row.custom_minimum_size.y = 40 if heading else 65
	for i in values.size():
		var ink := UIColors.D_MUTED if heading else (GOLD if i == 2 or selected else UIColors.D_TEXT)
		var cell := Index.line(str(values[i]), 19 if heading else 24, ink, "headline")
		cell.size_flags_stretch_ratio = 2.3 if i == 0 else (1.4 if i == 2 else 1.0)
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(cell)
	return row


static func _overview(c: VBoxContainer, w: GameWorld, rows: Array, selected: String, change: Callable) -> void:
	var book := Market.booking_only(w)
	c.add_child(UIKit.section_header(I18n.t("Mercado por divisão")))
	var note := I18n.t("Opções para o card entre os atletas disponíveis do elenco.") if book else I18n.t("Opções para propor contrato hoje. A aceitação depende da negociação.")
	c.add_child(UIKit.label(note, "Meta", true))
	c.add_child(_columns([I18n.t("Categoria"), I18n.t("Elenco"), I18n.t("Opções"), I18n.t("Lutas")], true))
	c.add_child(Index.rule())
	for row: Dictionary in rows:
		var title := Matchmaker.division_short(row.div)
		var activity := str(row.current.bouts) if w.week > 0 else "—"
		var line := _columns([title, row.home, row.targets.size(), activity], false, row.div == selected)
		var label := I18n.t("%s, elenco %d, opções %d, lutas %s") % [title, row.home, row.targets.size(), activity]
		c.add_child(Index.link(line, change.bind(row.div), label))
	c.add_child(UIKit.label(I18n.t("Lutas em todas as organizações nas últimas 13 semanas encerradas da carreira."), "Meta", true))


static func _chart(counts: Array[int]) -> Control:
	var chart := Control.new()
	chart.custom_minimum_size.y = 96
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.accessibility_name = I18n.t("Lutas por semana") + " · " + str(counts)
	chart.draw.connect(func():
		var peak := maxi(1, int(counts.max()))
		var step := chart.size.x / counts.size()
		var font := Fonts.condensed(600)
		for i in counts.size():
			var h := (chart.size.y - 26) * counts[i] / peak
			var tint := GOLD if counts[i] == peak else UIColors.D_MUTED
			var x := i * step
			chart.draw_rect(Rect2(x + 3, chart.size.y - maxf(2, h), step - 6, maxf(2, h)), tint)
			chart.draw_string(font, Vector2(x, chart.size.y - h - 6), str(counts[i]), HORIZONTAL_ALIGNMENT_CENTER, step, 18, tint))
	return chart


static func _comparison(w: GameWorld, recent: String, previous: String) -> String:
	return previous + "  →  " + recent if w.week >= 2 * Market.PERIOD else recent


static func _average(period: Dictionary) -> String:
	return Fmt.money(period.paid / period.purses) if period.purses > 0 else "—"


static func _detail(c: VBoxContainer, w: GameWorld, row: Dictionary, open: Callable) -> void:
	c.add_child(UIKit.section_header(Matchmaker.division_title(row.div), I18n.t("Ranking"), UIManager.push.bind("rankings", {"div":row.div})))
	var totals := UIKit.hbox(12)
	totals.add_child(UIKit.stat(str(row.active), I18n.t("Em atividade")))
	totals.add_child(UIKit.stat(str(row.home), I18n.t("Elenco")))
	totals.add_child(UIKit.stat(str(row.ready), I18n.t("Disponíveis"), GOLD))
	c.add_child(totals)
	var card := UIKit.card()
	if row.counts.is_empty():
		card.add_child(UIKit.label(I18n.t("A primeira semana ainda está em curso. Os resultados entram quando ela terminar."), "Meta", true))
	else:
		var start := GameWorld.week_short(w.week - row.counts.size())
		card.add_child(UIKit.label(I18n.t("Lutas por semana") + "  ·  " + start + " – " + GameWorld.week_short(w.week - 1), "Meta", true))
		card.add_child(_chart(row.counts))
		if w.week >= 2 * Market.PERIOD:
			card.add_child(UIKit.label(I18n.t("13 semanas anteriores  →  13 mais recentes"), "Meta", true))
		card.add_child(UIKit.kv(I18n.t("Lutas"), _comparison(w, str(row.current.bouts), str(row.previous.bouts))))
		card.add_child(UIKit.kv(I18n.t("KO, TKO ou finalização"), _comparison(w, str(row.current.stops), str(row.previous.stops))))
		card.add_child(UIKit.kv(I18n.t("Bolsa média"), _comparison(w, _average(row.current), _average(row.previous)), GOLD))
		card.add_child(UIKit.label(I18n.t("Por atleta e por luta, em todas as organizações. Inclui a bolsa de presença e o bônus de vitória."), "Meta", true))
	card.add_child(Index.rule())
	var projected := I18n.t("Bolsas a pagar") if w.is_president() else I18n.t("Comissões a receber")
	card.add_child(UIKit.kv(projected, Fmt.money(row.forecast)))
	card.add_child(UIKit.label(I18n.t("Projeção para as próximas 13 semanas, só com a parte fixa das lutas marcadas."), "Meta", true))
	c.add_child(UIKit.card_panel(card))
	if not row.expiring.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Uma luta ou menos no contrato")))
		for f: Fighter in row.expiring:
			c.add_child(UIKit.menu_row("", f.display_name(), f.record_text(), open.bind(f.id)))
	var title := I18n.t("Opções para o card") if Market.booking_only(w) else I18n.t("Opções de contrato")
	c.add_child(UIKit.section_header(title + "  ·  " + str(row.targets.size())))
	if row.targets.is_empty():
		c.add_child(UIKit.label(I18n.t("Nenhum atleta elegível hoje nesta categoria."), "Meta", true))
		return
	c.add_child(UIKit.label(I18n.t("Ordem por vitórias recentes no peso e, em caso de empate, por rating."), "Meta", true))
	UIKit.fill_rows(c, row.targets.size(), func(i: int) -> Control:
		var f: Fighter = row.targets[i]
		var cost := I18n.t("Bolsa base estimada") + " " + Fmt.money(Matchmaker.purse(w, f, 2, false).show) if w.is_president() else I18n.t("Observação") + " " + Fmt.money(Scouting.cost_for(w, f))
		var line := UIKit.hbox(12)
		line.add_child(Index.face(w, f, 88, 94))
		var text := UIKit.vbox(2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_child(Index.line(f.display_name(), 25, UIColors.D_TEXT, "headline"))
		text.add_child(Index.line(f.record_text() + "  ·  " + Fmt.plural(row.wins.get(f.id, 0), "vitória no período", "vitórias no período"), 20, UIColors.D_MUTED))
		text.add_child(Index.line(cost, 21, GOLD))
		line.add_child(text)
		return Index.link(line, open.bind(f.id), f.display_name()), 5)
