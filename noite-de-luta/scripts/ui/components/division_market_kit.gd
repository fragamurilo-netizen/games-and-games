extends RefCounted
## O mercado por categoria: uma folha com todos os pesos e, na tela larga, o peso escolhido ao lado dela.
const Market := preload("res://scripts/systems/division_market.gd")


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
	if wide:
		var split := UIKit.hbox(36)
		for part: Control in [_overview(w, rows, selected, change), _detail(w, data[selected], open)]:
			part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			split.add_child(part)
		c.add_child(split)
	elif selected.is_empty():
		c.add_child(_overview(w, rows, selected, change))
	else:
		c.add_child(HubKit.tapes([[I18n.t("Todas as categorias"), "GhostButton", change.bind("")]]))
		c.add_child(_detail(w, data[selected], open))


static func _overview(w: GameWorld, rows: Array, selected: String, change: Callable) -> Control:
	var v := UIKit.vbox(0)
	for row: Dictionary in rows:
		var line := PaperRow.plain(Matchmaker.division_short(row.div), change.bind(row.div))
		line.side = str(row.targets.size())
		line.under = I18n.t("%d na casa") % int(row.home) + (", " + Fmt.plural(int(row.current.bouts), "luta no trimestre", "lutas no trimestre") if w.week > 0 else "")
		line.mine = row.div == selected
		v.add_child(line)
	var col := UIKit.vbox(UITokens.S1)
	col.add_child(UIKit.section_header(_title(w)))
	col.add_child(PaperSheet.of(v))
	return col


static func _title(w: GameWorld) -> String:
	return I18n.t("Livres para o card") if Market.booking_only(w) else I18n.t("Livres para assinar")


## Lutas por semana: a barra cheia é a semana mais movimentada.
static func _chart(counts: Array[int]) -> Control:
	var chart := Control.new()
	chart.custom_minimum_size.y = 96
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.accessibility_name = I18n.t("Lutas por semana") + ": " + str(counts)
	chart.draw.connect(func():
		var peak := maxi(1, int(counts.max()))
		var step := minf(chart.size.x / counts.size(), 96.0)
		var font := Fonts.cut(700.0, 88.0)
		for i in counts.size():
			var h := (chart.size.y - 26) * counts[i] / peak
			var ink := Color(FightPoster.INK, 1.0 if counts[i] == peak else 0.5)
			chart.draw_rect(Rect2(i * step + 3, chart.size.y - maxf(2, h), step - 6, maxf(2, h)), ink)
			chart.draw_string(font, Vector2(i * step, chart.size.y - h - 6), str(counts[i]), HORIZONTAL_ALIGNMENT_CENTER, step, 18, ink))
	return chart


static func _average(period: Dictionary) -> String:
	return Fmt.money(period.paid / period.purses) if period.purses > 0 else "–"


static func _detail(w: GameWorld, row: Dictionary, open: Callable) -> Control:
	var c := UIKit.vbox(UITokens.S3)
	c.add_child(PaperStrip.make(Matchmaker.division_short(row.div), [I18n.t("%d em atividade") % int(row.active), ""],
		[I18n.t("%d na casa") % int(row.home), "", I18n.t("%d prontos para lutar") % int(row.ready)]))
	c.add_child(UIKit.section_header(_title(w), I18n.t("Ranking"), UIManager.push.bind("rankings", {"div": row.div})))
	if row.targets.is_empty():
		c.add_child(UIKit.label(I18n.t("Ninguém livre hoje nesta categoria."), "Muted", true))
	else:
		var rows := UIKit.vbox(0)
		for f: Fighter in row.targets.slice(0, 8):
			var line := PaperRow.of(w, f, open.bind(f.id))
			var wins := int(row.wins.get(f.id, 0))
			line.under = Fmt.plural(wins, "vitória no trimestre", "vitórias no trimestre") if wins > 0 else ""
			line.side = f.record_text()
			line.low = Fmt.money(Matchmaker.purse(w, f, 2, false).show) if w.is_president() else I18n.t("%d anos") % w.age_of(f)
			rows.add_child(line)
		c.add_child(PaperSheet.of(rows))
	if not row.expiring.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Contrato acabando")))
		var ending := UIKit.vbox(0)
		for f: Fighter in row.expiring:
			var line := PaperRow.of(w, f, open.bind(f.id))
			line.side = f.record_text()
			ending.add_child(line)
		c.add_child(PaperSheet.of(ending))
	if not row.counts.is_empty():
		var body := UIKit.vbox(UITokens.S2)
		body.add_child(_chart(row.counts))
		var old := w.week >= 2 * Market.PERIOD
		var figures: Array = [
			[I18n.t("Lutas"), str(row.previous.bouts), str(row.current.bouts)],
			[I18n.t("Nocautes e finalizações"), str(row.previous.stops), str(row.current.stops)],
			[I18n.t("Bolsa média"), _average(row.previous), _average(row.current)]]
		if not old:
			figures = figures.map(func(r: Array) -> Array: return [r[0], r[2]])
		body.add_child(PaperTable.make(I18n.t("Trimestre"), [I18n.t("Antes"), I18n.t("Agora")] if old else [""], figures).versus())
		c.add_child(PaperSheet.of(body))
	if float(row.forecast) > 0.0:
		c.add_child(DuelSheet.facts([[I18n.t("Bolsas a pagar") if w.is_president() else I18n.t("Comissões a receber"), Fmt.money(row.forecast)]]))
	return c
