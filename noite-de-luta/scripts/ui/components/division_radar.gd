extends RefCounted
const Radar := preload("res://scripts/systems/division_radar.gd")
const Index := preload("res://scripts/ui/components/league_index.gd")
const HEADERS := {"up": "Em alta", "down": "Em baixa", "hype": "Mais hype"}
const ART := {"up": ArenaArt.Scene.BLUE, "down": ArenaArt.Scene.RED, "hype": ArenaArt.Scene.ARENA}


static func build(screen, c: VBoxContainer, w: GameWorld, div: String, scope: String, change: Callable, wide: bool, mode: String, free: bool) -> void:
	var options := [["all", "Mundo"]]
	if Promotions.has_division(w, div):
		options = [["league", Promotions.top_short()], options[0], ["outside", "Fora da liga"]]
	else:
		scope = "all"
	var filters := Index.choices(options, scope, change, 21)
	filters.add_child(UIKit.help("Radar da divisão",
		"Últimas cinco lutas no peso em dois anos, da mais recente à esquerda. Duas ou mais vitórias ou derrotas seguidas com luta no último ano formam as séries. Interrupções, data e adversários do top 15 pesam na ordem.\n\nHype de 0 a 100 estima o interesse do público pela fama, resultados e cinturão.\n\nAs semanas contam desde a última luta em qualquer peso. As sugestões consideram atletas disponíveis com vitórias seguidas ou vitória sobre um top 15. Não garantem disputa de título."))
	c.add_child(filters)
	c.add_child(UIKit.section_header("Radar", "Destaques do mundo", UIManager.push.bind("rankings",{"spotlight":true,"div":div})))
	c.add_child(Index.choices([["form","Fase e hype"],["idle","Sem lutar"],["chance","Merecem chance"]], mode, screen._set_mode, 21))
	if mode != "form":
		agenda(screen, c, w, div, scope, mode, free, filters)
		return
	var data := Radar.groups(w, div, scope)
	var picks := []
	for key: String in HEADERS:
		for item: Dictionary in data[key].slice(0, 5):
			picks.append(item.fighter)
	Portrait.add_group_button(filters, w, picks)
	var columns: BoxContainer = UIKit.hbox(22) if wide else UIKit.vbox(18)
	c.add_child(columns)
	for key: String in HEADERS:
		var list := UIKit.vbox(0)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(list)
		var band := UIKit.ink_card(func(v: VBoxContainer):
			v.add_child(Index.line(I18n.t(HEADERS[key]).to_upper(), 32, Color.WHITE, "poster")))
		ArenaArt.mount(band, ART[key], 0.94)
		ArenaArt.shade(band, 0.78, 0.08)
		list.add_child(band)
		if data[key].is_empty():
			list.add_child(UIKit.label("Sem sequência recente" if key != "hype" else "Sem atletas", "Small"))
		for item: Dictionary in data[key].slice(0, 5):
			list.add_child(_row(w, item, key))


static func _row(w: GameWorld, item: Dictionary, key: String) -> Control:
	var f: Fighter = item.fighter
	var row := UIKit.hbox(12)
	var portrait := Index.face(w, f, 104, 102)
	if not UIColors.light:
		BrandBackdrop.corner_light(portrait, key != "down")
	row.add_child(portrait)
	var text := UIKit.vbox(3)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := UIKit.hbox(9)
	title.add_child(UIKit.flag(f.nation, 30))
	var athlete := Index.line(f.display_name().to_upper(), 26, UIColors.TEXT, "headline")
	athlete.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	athlete.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_child(athlete)
	text.add_child(title)
	var form := UIKit.hbox(4)
	for h: Dictionary in item.form:
		form.add_child(AthleteKit.result_square(h.res, 26))
	var context := f.record_text() if key == "hype" else "%s %d" % [I18n.t("Hype"), item.hype]
	var info := Index.line("  " + context, 20, UIColors.MUTED, "headline")
	form.add_child(info)
	text.add_child(form)
	row.add_child(text)
	var score := UIKit.vbox(0)
	score.custom_minimum_size.x = 92
	score.name = "RadarScore"
	score.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ink := UIColors.TEXT if key == "hype" else (UIColors.GREEN if key == "up" else UIColors.RED)
	var value := Index.line(str(item.hype if key == "hype" else item.run), 36, ink, "poster")
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_child(value)
	var label := Index.line(I18n.t({"up":"Vitórias", "down":"Derrotas", "hype":"Hype"}[key]).to_upper(), 17, UIColors.MUTED, "headline")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_child(label)
	row.add_child(score)
	return Index.link(row, UIManager.push.bind("fighter", {"id":f.id}), f.display_name())


static func agenda(screen, c: VBoxContainer, w: GameWorld, div: String, scope: String, mode: String, free: bool, filters: Container) -> void:
	if mode == "idle":
		c.add_child(Index.choices([["all","Todos"],["free","Só disponíveis"]], "free" if free else "all", screen._set_ready))
	var rows := Radar.opportunities(w, div, scope, mode, mode == "idle" and free)
	Portrait.add_group_button(filters, w, rows.map(func(d: Dictionary): return d.fighter))
	if rows.is_empty():
		c.add_child(UIKit.label("Nenhum atleta nesta seleção.", "Small"))
		return
	var page := preload("res://scripts/ui/components/progressive_roster.gd").new()
	c.add_child(page)
	page.start(screen.scroll(), UIKit.vbox(5), rows.size(), func(parent: Container, i: int):
		var data: Dictionary = rows[i]
		var f: Fighter = data.fighter
		var row := UIKit.hbox(12)
		var portrait := Index.face(w, f, 104, 104)
		if not UIColors.light:
			BrandBackdrop.corner_light(portrait, true)
		row.add_child(portrait)
		var copy := UIKit.vbox(0)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var top := UIKit.hbox(9)
		top.add_child(UIKit.flag(f.nation, 29))
		top.add_child(Index.line(f.display_name().to_upper(), 26, UIColors.TEXT, "headline"))
		copy.add_child(top)
		copy.add_child(Index.line(data.context + " · " + f.record_text(), 20, UIColors.MUTED))
		copy.add_child(Index.line(data.note, 21, UIColors.GREEN if data.ready else UIColors.MUTED))
		row.add_child(copy)
		var clock := UIKit.vbox(0)
		clock.custom_minimum_size.x = 78
		clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var number := Index.line(str(data.idle), 35, UIColors.TEXT, "poster")
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		clock.add_child(number)
		var unit := Index.line(I18n.t("SEM."), 19, UIColors.MUTED, "headline")
		unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		clock.add_child(unit)
		row.add_child(clock)
		parent.add_child(Index.link(row, UIManager.push.bind("fighter", {"id":f.id}), f.display_name())), int(screen.get_meta(&"scroll_y", 0)))
