class_name EventPoster
extends PanelContainer
const UfcArt := preload("res://scripts/ui/brand/ufc_art.gd")
## Cartaz da noite no topo do evento (1.24.0), como a arte oficial de uma organização grande:
## fundo preto com a cor da casa vindo de baixo e faixas inclinadas, o logo (oficial no UFC
## licenciado), o tipo de noite, o nome do evento na fonte da casa, os dois da luta principal
## recortados e frente a frente, o cinturão em jogo e a grade da transmissão em horário local.

var ident: Dictionary = {}
## Pacote da casa (OrgLook): textura, corte, destaque, canal e cinturão.
var look: Dictionary = {}
var _accent := UIColors.GOLD
var numbered := false
var _house := ""


static func make(w: GameWorld, ev: FightEvent) -> EventPoster:
	var p := EventPoster.new()
	p._build(w, ev)
	return p


func _build(w: GameWorld, ev: FightEvent) -> void:
	ident = Promotions.identity(w, ev)
	look = OrgLook.of(ident)
	var ufc := OrgMarks.logo(ident) != null
	_house = String(ident.get("league", ident.key))
	# 1.62.0: o destaque vem do pacote da casa (o dourado do Imperium, o amarelo do Condor, a cor
	# clara da marca de cada promoção).
	numbered = ufc and ev.ppv
	_accent = (OrgMarks.UFC_GOLD if numbered else Color("#FF5148")) if ufc else (look.get("accent", UIColors.GOLD) as Color)
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	var bg := _Bg.new()
	bg.clip_contents = true
	bg.poster = self
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	if not ufc:
		_house_bill(w, ev)
		return
	var title_font := OrgLook.title_font(look)
	var v := UIKit.vbox(UITokens.S1)
	# Topo: logo e o tipo de noite.
	var top := UIKit.hbox(8)
	var tex := OrgMarks.logo(ident, true)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(26.0 * OrgMarks.aspect(tex), 26.0)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		top.add_child(tr)
	else:
		top.add_child(OrgBadge.make(ident, 40.0))
	var short := OrgMarks.short_event_name(ident, ev.name)
	var lockup := short.is_valid_int() or short.begins_with("Fight Night")
	if lockup:
		var series := UIKit.label(short.to_upper(), "")
		series.add_theme_font_override(&"font", title_font)
		series.add_theme_font_size_override(&"font_size", 32 if numbered else 20)
		series.add_theme_color_override(&"font_color", _accent if numbered else Color.WHITE)
		series.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		series.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(series)
	else:
		top.add_child(UIKit.spacer())
	var kind_t := Broadcast.night_kind(w, ev)
	# "Fight Night" já está no nome: a etiqueta não repete.
	if not short.to_lower().contains(kind_t.to_lower()):
		var kind := UIKit.label(kind_t.to_upper(), "Caps")
		kind.add_theme_color_override(&"font_color", _accent)
		top.add_child(kind)
	v.add_child(top)
	if not lockup:
		var name_l := UIKit.label(short.to_upper(), "")
		name_l.add_theme_font_override(&"font", title_font)
		name_l.add_theme_font_size_override(&"font_size", 34)
		name_l.add_theme_color_override(&"font_color", Color.WHITE)
		name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(name_l)
	# Luta principal: os dois recortados, frente a frente, com os sobrenomes entre eles.
	var main: Bout = null
	for b: Bout in Card.bouts(w, ev):
		if b.main_event:
			main = b
	if main != null and w.fighter(main.a) != null and w.fighter(main.b) != null:
		var fa := w.fighter(main.a)
		var fb := w.fighter(main.b)
		var row := UIKit.hbox(0)
		row.add_child(FightKit.cutout(w, fa, 124, false, 1.1))
		var mid := UIKit.vbox(-2)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for i in 3:
			var t := fa.last if i == 0 else ("VS" if i == 1 else fb.last)
			if t == "":
				t = (fa if i == 0 else fb).short_name()
			var l := UIKit.label(t.to_upper(), "")
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_font_override(&"font", title_font if i == 1 else RosterKit.name_font(w))
			l.add_theme_font_size_override(&"font_size", 16 if i == 1 else 27)
			l.add_theme_color_override(&"font_color", _accent if i == 1 else Color.WHITE)
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			mid.add_child(l)
		var label := "Cinturão interino" if main.interim else ("Cinturão" if main.title else "Luta principal")
		var belt := "%s · %s" % [I18n.t(label), Matchmaker.division_short(main.division)]
		var bl := UIKit.label(belt.to_upper(), "Caps")
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.add_theme_color_override(&"font_color", OrgMarks.UFC_GOLD if main.title or main.interim else Color("#E3E5EB"))
		bl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mid.add_child(UIKit.margin(UIKit.fit_font(bl, 13), 0, 4, 0, 0))
		if main.title or main.belt != "" or main.interim:
			# O cinturão da casa em jogo, desenhado (BeltArt).
			var belt_look := look
			if main.belt != "" and not main.title:
				belt_look = OrgLook.of(Promotions.circuit_ident(main.belt))
			var ba := BeltArt.make(belt_look, 112.0)
			ba.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			mid.add_child(ba)
		row.add_child(mid)
		row.add_child(FightKit.cutout(w, fb, 124, true, 1.1))
		v.add_child(row)
	# Rodapé: data e sede, grade da transmissão e a semana da luta.
	var venue := Promotions.venue(w, ev)
	var where := ("%s, %s" % [venue, ev.city]) if venue != "" else ("%s, %s" % [ev.city, DataDB.nation_name(ev.nation)])
	if venue != "":
		var arena := UIKit.label(where.to_upper(), "Caps")
		arena.add_theme_color_override(&"font_color", Color.WHITE)
		arena.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(arena)
	var date := GameWorld.fight_date_text(ev.week)
	var when := UIKit.label(date if venue != "" else "%s · %s" % [date, where], "Meta")
	when.add_theme_color_override(&"font_color", Color.WHITE)
	when.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(when)
	if not ev.done:
		var grade := "%s (%s)" % [Broadcast.schedule_line(ev, w), Broadcast.time_zone(w, ev)]
		var sched := UIKit.fit_font(UIKit.label(grade, "Small"), 16)
		sched.add_theme_color_override(&"font_color", Color.WHITE)
		v.add_child(sched)
		var ch := String(look.get("channel", ""))
		if w.plays_ufc() and w.tv.has("partner") and TVDeal.weeks_left(w) > ev.week - w.week:
			ch = String(TVDeal.partner_of(w).name)
		if ch != "":
			var chl := UIKit.label(I18n.t("Ao vivo: %s") % ch, "Small")
			chl.add_theme_color_override(&"font_color", Color(1, 1, 1, 0.8))
			v.add_child(chl)
		# Branco apagado sobre o preto do cartaz (no tema claro o texto vinha escuro e sumia).
		var wl := UIKit.label(Broadcast.week_line(w, ev), "Small", true)
		wl.add_theme_color_override(&"font_color", Color(1, 1, 1, 0.8))
		v.add_child(wl)
		# Contagem regressiva, como a página de evento dos sites das ligas.
		if ev.week >= w.week:
			v.add_child(_countdown(w, ev))
	add_child(UIKit.margin(v, 14, 12, 14, 12))


## O torneio tem a fase acima do duelo. Na liga asiática, o cinturão
## fica no eixo dos dois atletas e a sede define gaiola ou ringue.
func _house_bill(w: GameWorld, ev: FightEvent) -> void:
	var grid := UIKit.vbox(0)
	var season := _house == "vfl"
	var east := _house == "zen"
	var banner := UIKit.hbox(UITokens.S2)
	var mark := OrgLook.mark(look, 128)
	if mark != null:
		var logo := TextureRect.new()
		logo.texture = mark
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		logo.custom_minimum_size = Vector2(minf(135, 56 * OrgMarks.aspect(mark)), 56)
		banner.add_child(logo)
	var title := UIKit.vbox(-3)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var headline := ev.name
	if OrgMarks.league(ident) == "pfl" and ev.name.begins_with("PFL World Tournament "):
		headline = ev.name.trim_prefix("PFL ")
	var topic := Broadcast.night_kind(w, ev)
	if season:
		var phase := Leagues.stage_of(ev)
		topic = String(Leagues.STAGE_NAMES.get(phase, "Temporada"))
	elif east:
		topic = Promotions.rules_lines(Promotions.rules(w, ev))[0]
	if not ev.name.to_lower().contains(topic.to_lower()):
		title.add_child(_type(topic.to_upper(), UITokens.F_CAPTION, _accent, false))
	title.add_child(_type(headline.to_upper(), UITokens.F_SECTION, Color.WHITE, false))
	banner.add_child(title)
	if DataDB.nation(ev.nation).has("flag"):
		banner.add_child(UIKit.flag(ev.nation, 36))
	elif ev.nation != "":
		banner.add_child(UIKit.colored(ev.nation, _accent, "Caps"))
	grid.add_child(UIKit.margin(banner, 18, 12, 18, 6))
	var fights := Card.bouts(w, ev)
	# O último confronto anunciado também vende o evento quando o card
	# ainda está aberto. Não dar a ele o título de principal antes da hora.
	if not fights.is_empty():
		var b: Bout = fights.back()
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		if fa != null and fb != null:
			var stage := UIKit.hbox(0)
			var portraits := 192 if east else 174
			stage.add_child(FightKit.cutout(w, fa, portraits, false, 1.17))
			var center := UIKit.vbox(0)
			center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			center.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var stake := EventKit.stakes(b)
			if not stake.is_empty():
				var belt_look := look if b.belt == "" else OrgLook.of(Promotions.circuit_ident(b.belt))
				var art := BeltArt.make(belt_look, 138.0)
				art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				center.add_child(art)
				center.add_child(_type(stake.to_upper(), UITokens.F_CAPTION, _accent))
			else:
				center.add_child(_type("VS", UITokens.F_SCREEN, _accent))
			center.add_child(_type(Matchmaker.division_short(b.division).to_upper(), UITokens.F_META, Color.WHITE))
			stage.add_child(center)
			stage.add_child(FightKit.cutout(w, fb, portraits, true, 1.17))
			grid.add_child(stage)
			var names := UIKit.hbox(6)
			for f: Fighter in [fa, fb]:
				var n := _type(f.short_name().to_upper(), UITokens.F_SCREEN, Color.WHITE)
				n.add_theme_font_override(&"font", RosterKit.name_font(w))
				names.add_child(n)
			grid.add_child(_strip(names, Color(look.panel, 0.94), look.stripe))
	var schedule := UIKit.hbox(12)
	var location := _type(ev.city.to_upper(), UITokens.F_BODY, Color.WHITE, false)
	schedule.add_child(location)
	var day := GameWorld.fight_date_text(ev.week).to_upper()
	if not ev.done:
		day += "  ·  %02dh" % Broadcast.block_hour(ev, "main", w)
	var date := _type(day, UITokens.F_META, _accent)
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	date.size_flags_stretch_ratio = 1.42
	schedule.add_child(date)
	grid.add_child(_strip(schedule, Color(look.panel, 0.86)))
	if _house == "org" and not ev.done:
		var air := "%s (%s)" % [Broadcast.schedule_line(ev, w), Broadcast.time_zone(w, ev)]
		grid.add_child(_strip(_type(air, UITokens.F_META, Color.WHITE), look.panel))
		grid.add_child(_strip(_type(Broadcast.week_line(w, ev), UITokens.F_CAPTION, _accent), look.panel))
		if ev.week >= w.week:
			grid.add_child(_strip(_countdown(w, ev), look.panel))
	add_child(grid)


func _type(value: String, px: int, ink: Color, center: bool = true) -> Label:
	var line := UIKit.colored(value, ink)
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	line.add_theme_font_override(&"font", OrgLook.title_font(look))
	line.add_theme_font_size_override(&"font_size", px)
	return UIKit.fit_font(line, 16)


static func _strip(content: Control, bg: Color, edge := Color.TRANSPARENT) -> Control:
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.border_width_top = 3 if edge.a > 0 else 0
	box.add_theme_stylebox_override(&"panel", sb)
	box.add_child(UIKit.margin(content, 18, 6, 18, 6))
	return box


## "FALTAM 12 DIAS" em blocos (semanas e dias), ou "É HOJE" / "É NESTA SEMANA".
func _countdown(w: GameWorld, ev: FightEvent) -> Control:
	# A semana do jogo começa na segunda; a noite é no sábado.
	var days := (ev.week - w.week) * 7 + 5
	var row := UIKit.hbox(6)
	var lead := UIKit.label(I18n.t("FALTAM") if days > 1 else (I18n.t("É AMANHÃ") if days == 1 else I18n.t("É HOJE")), "Caps")
	lead.add_theme_color_override(&"font_color", Color(1, 1, 1, 0.7))
	lead.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(lead)
	if days <= 1:
		return row
	var parts: Array = []
	if days >= 7:
		parts.append([days / 7, "SEMANAS" if days / 7 != 1 else "SEMANA"])
	parts.append([days % 7 if days >= 7 else days, "DIAS" if (days % 7 if days >= 7 else days) != 1 else "DIA"])
	for it: Array in parts:
		var box := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.08)
		sb.border_color = Color(_accent, 0.7)
		sb.border_width_bottom = 2
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		box.add_theme_stylebox_override(&"panel", sb)
		var hb := UIKit.hbox(4)
		var n := UIKit.label(str(int(it[0])), "")
		n.add_theme_font_override(&"font", BrandLogo.font(900.0, 96.0))
		n.add_theme_font_size_override(&"font_size", 22)
		n.add_theme_color_override(&"font_color", Color.WHITE)
		hb.add_child(n)
		var lb := UIKit.label(I18n.t(String(it[1])), "Caps")
		lb.add_theme_color_override(&"font_color", _accent)
		lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(lb)
		box.add_child(hb)
		row.add_child(box)
	return row


## Fundo do cartaz: preto, a cor da casa subindo de baixo, faixas inclinadas e o canto cortado
## de octógono, com a linha fina da cor de destaque em cima.
class _Bg:
	extends Control
	var poster: EventPoster

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c1: Color = poster.ident.get("c1", UIColors.GOLD)
		if poster._house != "ufc":
			_bill_ground(w, h)
			return
		var night := UfcArt.night()
		if night != null:
			draw_texture_rect(night, Rect2(Vector2.ZERO, size), false)
			draw_rect(Rect2(0, h * 0.72, w, h * 0.28), Color(0.45, 0.02, 0.02, 0.55))
			draw_line(Vector2(0, 1), Vector2(w, 1), poster._accent, 2.0)
			return
		var cut := 14.0
		var shape := PackedVector2Array([Vector2(cut, 0), Vector2(w, 0), Vector2(w, h - cut), Vector2(w - cut, h), Vector2(0, h), Vector2(0, cut)])
		draw_colored_polygon(shape, Color("#0B0B0D"))
		# A cor da casa numa faixa chapada e inclinada no pé do cartaz (desde a 1.68 sem o degradê
		# que subia de baixo: cor lisa, como as artes de evento do site).
		var band_h := h * 0.16
		draw_colored_polygon(PackedVector2Array([Vector2(0, h - band_h), Vector2(w, h - band_h * 1.9), Vector2(w, h - cut), Vector2(w - cut, h), Vector2(0, h)]),
			Color(c1.darkened(0.35), 0.9))
		# Faixas inclinadas (15°) atrás dos lutadores.
		var sl := h * 0.27
		for k in 3:
			var x := w * (0.56 + 0.1 * float(k))
			var bw := 10.0 + 8.0 * float(k)
			draw_colored_polygon(PackedVector2Array([Vector2(x + sl, 0), Vector2(x + sl + bw, 0), Vector2(x + bw - sl * 2.7, h), Vector2(x - sl * 2.7, h)]),
				Color(1, 1, 1, 0.035 + 0.015 * float(k)))
		# 1.62.0: a textura da casa (riscos, grade, raios, colmeia, ondas...) bem apagada.
		var lk: Dictionary = poster.look
		if not lk.is_empty():
			OrgLook.draw_pattern(self, Rect2(cut, 0, w - cut * 2.0, h), String(lk.get("pattern", "riscos")), Color(1, 1, 1, 0.045), 1.2)
		var mark := OrgMarks.logo(poster.ident, true)
		if mark != null:
			OrgMarks.draw_centered(self, mark, Vector2(w * 0.55, h * 0.33), w * 0.8 / OrgMarks.aspect(mark), Color(1, 1, 1, 0.045))
		var stripe: Color = lk.stripe
		draw_line(Vector2(cut, 1), Vector2(w, 1), poster._accent, 2.0)
		draw_line(Vector2(0, h - 1), Vector2(w - cut, h - 1), Color(stripe, 0.95), 3.0)


	func _bill_ground(w: float, h: float) -> void:
		var lk := poster.look
		var panel: Color = lk.panel
		var edge: Color = lk.stripe
		var east := poster._house == "zen"
		var season := poster._house == "vfl"
		var light := edge
		if season:
			light = Color("#175ABD") if OrgMarks.league(poster.ident) == "pfl" else Color(lk.c2).lightened(0.32)
		var origin := Vector2(w * 0.5, h * 0.52)
		draw_rect(Rect2(0, 0, w, h), panel)
		# Iluminação e textura ficam no Control estático, sem desenhar
		# novamente a cada quadro enquanto os retratos são carregados.
		var center := origin + Vector2(0, h * 0.22)
		var spread := w * 0.64
		var middle := panel.lerp(light, 0.84 if east else 0.67)
		for i in 32:
			var a := Vector2.from_angle(TAU * i / 32.0) * spread
			var b := Vector2.from_angle(TAU * (i + 1) / 32.0) * spread
			draw_polygon(PackedVector2Array([center, center + a, center + b]), PackedColorArray([middle, panel, panel]))
		if east:
			for side in [-1.0, 1.0]:
				for i in range(7):
					var x := (i + 1) * 0.105
					draw_line(origin + Vector2(side * w * x, -h * 0.54), origin + Vector2(side * w * (x - 0.28), h * 0.24), Color(edge, 0.12), 1.5, true)
			for radius in [0.36, 0.39, 0.64]:
				draw_arc(origin, h * radius, 0, TAU, 96, Color(lk.accent, 0.18), 1.0, true)
		elif season:
			OrgLook.draw_pattern(self, Rect2(0, 0, w, h), "grade", Color(light, 0.32), 1.42)
			for side in [-1.0, 1.0]:
				for i in 4:
					var v := Vector2(w * (0.5 + side * (0.39 - i * 0.06)), 0)
					var off := Vector2(-side * 0.28 * w, h)
					draw_line(v, v + off, Color(light, 0.30), 18, true)
			draw_rect(Rect2(0, 0, 6, h), edge)
		else:
			OrgLook.draw_pattern(self, Rect2(0, 0, w, h), lk.pattern, Color(lk.accent, 0.13), 1.4)
			draw_colored_polygon(OrgLook.plate_points(Rect2(0, 0, w, 88), lk.cut), Color(panel, 0.83))
		draw_rect(Rect2(0, 0, w, 3), edge)
