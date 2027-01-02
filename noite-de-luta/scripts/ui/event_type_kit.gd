extends RefCounted
## Identidade editorial dos eventos. Apenas apresentação: não escreve em GameWorld/save.
## Fontes OFL existentes, sem depender da fonte proprietária de uma marca.
## Acentos e números são texto renderizado, nunca rótulos assados na arte.

const Metrics := preload("res://scripts/ui/components/fight_metrics.gd")
static var _fonts: Dictionary = {}

static func house(ident: Dictionary) -> String:
	var league := OrgMarks.league(ident)
	return league if not league.is_empty() else String(ident.get("key", "lgc"))

static func font(role: String, ident: Dictionary = {}) -> FontVariation:
	var h := house(ident)
	var k := role + "|" + h
	if _fonts.has(k):
		return _fonts[k]
	var f: FontVariation
	match role:
		"headline":
			f = Fonts.ui(900.0 if h not in ["pfl", "one"] else 850.0, 87.5 if h == "pfl" else 72.0)
		"label":
			f = Fonts.ui(600.0, 87.5, 1 if h == "one" else 0)
		"number":
			f = Fonts.ui(600.0, 87.5)
			f.opentype_features = {"tnum": 1, "lnum": 1}
		_:
			f = Fonts.ui(500.0, 100.0)
	_fonts[k] = f
	return f

static func palette(ident: Dictionary) -> Dictionary:
	var h := house(ident)
	var accent := UIColors.ACCENT
	var stage := Color("#111113")
	match h:
		"pfl":
			accent = Color("#195DB7") if UIColors.light else Color("#92BFFF")
			stage = Color("#0B172A")
		"one":
			accent = Color("#76551B") if UIColors.light else Color("#E4C485")
			stage = Color("#141311")
	if ident.get("mirror", false):
		stage = ident.c2
		accent = ident.c1
		if UIColors.light and accent.get_luminance() > 0.17:
			accent = accent.darkened(0.45)
	return {"paper": Color.WHITE if UIColors.light else UIColors.SURFACE,
		"ink": UIColors.TEXT, "muted": UIColors.MUTED, "line": UIColors.LINE,
		"accent": accent, "stage": stage}

static func type_label(value: String, role: String, px: int, ink: Color, ident: Dictionary = {}) -> Label:
	var l := UIKit.label(value, "", true)
	l.name = "Editorial_" + role
	l.add_theme_font_override(&"font", font(role, ident))
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", ink)
	l.add_theme_constant_override(&"outline_size", 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

## O selo tem texto real. A forma é decorativa e não intercepta o toque.
static func chip(value: String, fill: Color, ink: Color, ident: Dictionary = {}) -> Control:
	var c := PanelContainer.new()
	c.name = "EventChip"
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	c.add_theme_stylebox_override(&"panel", style)
	c.draw.connect(func():
		var s := c.size
		var cut := minf(5.0, s.y * 0.18)
		c.draw_colored_polygon(PackedVector2Array([Vector2(cut,0),Vector2(s.x,0),Vector2(s.x,s.y-cut),Vector2(s.x-cut,s.y),Vector2(0,s.y),Vector2(0,cut)]),fill))
	c.resized.connect(c.queue_redraw)
	var l := type_label(value, "label", UITokens.F_CAPTION, ink, ident)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.add_child(l)
	return c

## Gancho de transmissão: quem reproduz a luta deve informar o estado de fato.
## Semana/data futura NÃO constitui transmissão ao vivo.
static func live_chip(is_broadcasting: bool, ident: Dictionary = {}) -> Control:
	return chip(I18n.t("Ao vivo"), UIColors.L_RED, Color.WHITE, ident) if is_broadcasting else null

## Faixa de dados abaixo do cartaz, branca no claro. Nenhum nome, posição ou resultado inventado.
static func details(w: GameWorld, ev: FightEvent, ident: Dictionary) -> Control:
	var pal := palette(ident)
	var body := UIKit.vbox(UITokens.S2)
	body.name = "EventEditorialDetails"
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 6)
	flow.add_theme_constant_override(&"v_separation", 6)
	var bouts := Card.bouts(w, ev)
	flow.add_child(chip(I18n.t("Encerrado") if ev.done else I18n.t("Agendado"), pal.accent, Color.WHITE if UIColors.light else Color("#101010"), ident))
	var title_count := 0
	var main: Bout = null
	for b: Bout in bouts:
		if b.main_event:
			main = b
		if b.title or b.interim or b.belt != "" or b.lg == "zen:t":
			title_count += 1
	if title_count > 0:
		flow.add_child(chip(I18n.t("Cinturão em disputa") if not ev.done else I18n.t("Disputa de cinturão"), Color("#D7B873"), Color("#211B0C"), ident))
	if main != null:
		var division := type_label("%s · %d rounds" % [Matchmaker.division_short(main.division), main.rounds], "number", UITokens.F_META, pal.ink, ident)
		division.autowrap_mode = TextServer.AUTOWRAP_OFF
		division.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		flow.add_child(division)
	body.add_child(flow)
	var venue := Promotions.venue(w, ev)
	var location := ev.city
	if not venue.is_empty():
		location = venue if ev.city.is_empty() else "%s · %s" % [venue, ev.city]
	var header := UIKit.hbox(15)
	header.add_child(Metrics.date(ev.week, ev.weekday()))
	var info := UIKit.vbox(5)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	if not location.strip_edges().is_empty():
		info.add_child(type_label(location, "body", UITokens.F_BODY_SMALL, pal.ink, ident))
	var numbers := UIKit.hbox(12)
	var summary := Fmt.plural(bouts.size(), "luta", "lutas")
	if not ev.done and ev.slots > 0:
		summary = I18n.t("%d/%d lutas") % [bouts.size(), ev.slots]
	numbers.add_child(UIKit.label(summary, "Caps"))
	if not ev.done:
		var channel := String(OrgLook.of(ident).get("channel", ""))
		if w.plays_ufc() and w.tv.has("partner") and TVDeal.weeks_left(w) > ev.week - w.week:
			channel = String(TVDeal.partner_of(w).name)
		if not channel.is_empty():
			var station := Metrics.line("play", channel)
			station.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			numbers.add_child(station)
	info.add_child(numbers)
	if not ev.done and ev.slots > 0:
		info.add_child(Metrics.slots(bouts.size(), ev.slots))
	header.add_child(info)
	if not ev.done:
		var hours := "%s (%s)" % [Broadcast.schedule_line(ev, w), Broadcast.time_zone(w, ev)]
		var agenda := "\n".join([GameWorld.fight_date_text(ev.week, true, ev.weekday()), hours, Broadcast.week_line(w, ev)])
		header.add_child(UIKit.button(I18n.t("Horários"), "TextButton", func():
			var sheet := UIKit.vbox(12)
			sheet.custom_minimum_size.x = 480
			sheet.add_child(UIKit.label(I18n.t("Horários"), "Section"))
			sheet.add_child(UIKit.label(agenda, "", true))
			UIManager.show_modal(sheet, true), "clock"))
	else:
		header.add_child(UIKit.label(str(GameWorld.date_of(ev.week, 5).year), "Value"))
	body.add_child(header)
	var rules := Leagues.event_line(w, ev)
	if not rules.is_empty():
		body.add_child(type_label(rules, "body", UITokens.F_META, pal.muted, ident))
	var panel := PanelContainer.new()
	panel.name = "EventEditorialPaper"
	var sb := StyleBoxFlat.new()
	sb.bg_color = pal.paper
	sb.content_margin_left = UITokens.S3
	sb.content_margin_right = UITokens.S3
	sb.content_margin_top = UITokens.S3
	sb.content_margin_bottom = UITokens.S3
	panel.add_theme_stylebox_override(&"panel", sb)
	panel.add_child(body)
	return panel

## Opt-in para o cartaz existente: preserva os modelos/retratos e troca só a hierarquia de texto.
static func refine_stage(root: Node, ident: Dictionary) -> void:
	for child: Node in root.get_children():
		if child is Label and not (child as Label).has_theme_font_override(&"font"):
			var label := child as Label
			var role := "headline" if label.theme_type_variation in ["Big", "H3"] else "number"
			label.add_theme_font_override(&"font", font(role, ident))
			label.add_theme_constant_override(&"outline_size", 2 if role == "headline" else 1)
		refine_stage(child, ident)
