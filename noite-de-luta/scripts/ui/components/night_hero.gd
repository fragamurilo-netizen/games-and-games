class_name NightHero
extends RefCounted
const NightArt := preload("res://scripts/ui/night_art/night_art.gd")
const Figure := preload("res://scripts/ui/night_art/night_figure.gd")
const FeaturedArt := preload("res://scripts/ui/components/featured_event_art.gd")
## 3.36 (fase 1 do redesenho): o cartaz da noite como abertura de transmissão. Os dois da luta
## principal recortados, um de cada lado, virados um para o outro sobre a arena vermelha e azul;
## no meio, os sobrenomes empilhados em letra de cartaz. Em cima o nome do evento e quando é;
## embaixo a data, a cidade, o cinturão em jogo, o hype e quantas lutas estão fechadas.
## Usado no Início (noite desta semana e a próxima).


static func make(w: GameWorld, ev: FightEvent, kicker: String, badge: String, open: Callable) -> PanelContainer:
	var band := UIKit.ink_link(func(card: VBoxContainer): body(w, ev, kicker, badge, card), open, 0)
	var sb := band.get_theme_stylebox(&"panel") as StyleBoxFlat
	if sb != null:
		sb.content_margin_left = 0
		sb.content_margin_right = 0
		sb.content_margin_top = 0
	return band


static func body(w: GameWorld, ev: FightEvent, kicker: String, badge: String, card: VBoxContainer) -> void:
	var lst := Org.event_bouts(w, ev)
	var main: Bout = lst.back() if not lst.is_empty() else null
	var tall := UILayout.viewport.y >= 1200
	# Cantos de cima: o tipo de noite à esquerda e quando é à direita.
	var top := UIKit.hbox(8)
	var kl := _poster_label(kicker, "Caps", 6)
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(kl)
	if badge != "":
		var pl := preload("res://scripts/ui/event_type_kit.gd").chip(badge, Color("#222934"), Color.WHITE)
		pl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		top.add_child(pl)
	card.add_child(FeaturedArt.art(w, ev, main, 360 if tall else 323, top, false))
	# Faixa de dados embaixo do cartaz: o que está em jogo, quantas lutas e o hype.
	var info := UIKit.vbox(UITokens.S1)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UIKit.hbox(UITokens.S2)
	var what := UIKit.vbox(0)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if main != null and (main.title or main.interim):
		var t := "Cinturão em jogo" if main.title else "Cinturão interino em jogo"
		what.add_child(UIKit.colored(t, UIColors.GOLD, "Caps"))
		var dv := UIKit.label(Matchmaker.division_title(main.division), "Value")
		dv.add_theme_color_override(&"font_color", UIColors.ON_INK)
		dv.uppercase = true
		what.add_child(dv)
	elif main != null:
		what.add_child(UIKit.colored("Luta principal", UIColors.ON_INK_MUTED, "Caps"))
		var dv2 := UIKit.label("%s · %d rounds" % [Matchmaker.division_title(main.division), main.rounds], "Value")
		dv2.add_theme_color_override(&"font_color", UIColors.ON_INK)
		dv2.uppercase = true
		what.add_child(UIKit.fit_font(dv2, 20))
	else:
		what.add_child(UIKit.colored("Card vazio: sem luta, a noite cai.", UIColors.INK_LOSS, "Caps", true))
	row.add_child(what)
	if not lst.is_empty():
		var done := lst.filter(func(b: Bout) -> bool: return b.status == "feita").size()
		var right := UIKit.vbox(0)
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var cap := UIKit.colored("lutas feitas" if done > 0 else "lutas", UIColors.ON_INK_MUTED, "Caps")
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_child(cap)
		var n := UIKit.label("%d/%d" % [done, lst.size()] if done > 0 else str(lst.size()), "Value")
		n.add_theme_color_override(&"font_color", UIColors.ON_INK)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_child(n)
		row.add_child(right)
	info.add_child(row)
	if main != null:
		var hv := Hype.event_value(w, ev)
		var hb := HeatBar.new()
		hb.bar_h = 6.0
		hb.marker = false
		Anim.grow(hb, "value", hv, 0.6, 0.1)
		info.add_child(hb)
		info.add_child(EventKit.hype_tag(hv, true))
	card.add_child(UIKit.margin(info, UITokens.S3, UITokens.S2, UITokens.S3, 0))


## O palco do cartaz no padrão da página de evento do ufc.com.br: os dois da luta principal grandes
## nas pontas, o nome do evento pequeno, os sobrenomes enormes empilhados com "vs", a data no
## formato 13.12.26 com a cidade. `header` vai no topo (selo,
## logo); `posed` troca o retrato pelo boneco 3D; `show_name` põe o nome do evento acima dos sobrenomes.
static func stage(w: GameWorld, ev: FightEvent, main: Bout, h: int, header: Control, show_name: bool, posed := false) -> Control:
	# O boneco 3D é montado na hora e pesa no celular. O padrão é a foto ou o retrato do atleta.
	posed = posed and AppSettings.poster_art == "3d"
	var full := int(h * 0.98)
	var px := full
	var plan := NightArt.of(w, ev, main)
	var st := Control.new()
	st.custom_minimum_size = Vector2(0, h)
	st.clip_contents = true
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.draw.connect(func(): Ringside.poster(st, UIColors.CORNER_RED, UIColors.CORNER_BLUE, false))
	var fa: Fighter = null
	var fb: Fighter = null
	if main != null:
		fa = w.fighter(main.a)
		fb = w.fighter(main.b)
	if fa != null and fb != null:
		for i in 2:
			var f := fa if i == 0 else fb
			px = int(full * NightArt.frame(plan, i == 1).x)
			# Na página do evento os dois são os bonecos da luta, de perfil, como no cartaz.
			var bust: Control = Figure.make(w, f, i == 1, Figure.Pose.STARE, 0.30, Vector2(px, px)) if posed else FightKit.cutout(w, f, px, i == 1, 0.96)
			if posed:
				bust.ink(Figure.Grade.CINEMA, plan.right if i == 1 else plan.left, plan.accent)
			bust.anchor_top = 1.0
			bust.anchor_bottom = 1.0
			bust.offset_top = -px - h * 0.09
			bust.offset_bottom = -h * 0.09
			if i == 0:
				bust.offset_left = -px * 0.30
				bust.offset_right = px * 0.70
			else:
				bust.anchor_left = 1.0
				bust.anchor_right = 1.0
				bust.offset_left = -px * 0.70
				bust.offset_right = px * 0.30
			if not posed:
				NightArt.light(bust, plan, i == 1)
			st.add_child(bust)
		# Sombra: o meio e o pé do cartaz escurecem para os nomes lerem bem por cima dos corpos.
		st.add_child(_shade(h))
	var mid := UIKit.vbox(-8)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Os nomes moram no pé do cartaz: os olhos dos dois e a arte da noite ficam livres.
	mid.alignment = BoxContainer.ALIGNMENT_END if fa != null and fb != null else BoxContainer.ALIGNMENT_CENTER
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.offset_top = h * 0.16
	mid.offset_bottom = -UITokens.S3
	mid.offset_left = full * 0.10
	mid.offset_right = -full * 0.10
	if show_name:
		var evl := _poster_label(RealOrgs.title_of(w, ev, false), "H3", 8)
		UIKit.fit_font(evl, 18)
		mid.add_child(evl)
	if fa != null and fb != null:
		mid.add_child(UIKit.fit_font(_poster_label(_surname(fa), "Big", 12), 30))
		var vs := _poster_label("vs", "H3", 6)
		vs.add_theme_color_override(&"font_color", UIColors.ON_INK_MUTED)
		mid.add_child(vs)
		mid.add_child(UIKit.fit_font(_poster_label(_surname(fb), "Big", 12), 30))
	else:
		mid.add_child(UIKit.fit_font(_poster_label(I18n.t("Card vazio"), "Big", 12), 30))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, UITokens.S2)
	mid.add_child(gap)
	var when := _poster_label("%s / %s" % [UIKit.date_dots(ev.week), ev.city], "Caps", 6)
	UIKit.fit_font(when, 15)
	mid.add_child(when)
	st.add_child(mid)
	if header != null:
		header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.set_anchors_preset(Control.PRESET_TOP_WIDE)
		header.offset_left = UITokens.S3
		header.offset_right = -UITokens.S3
		header.offset_top = UITokens.S2
		st.add_child(header)
	return st


static func _surname(f: Fighter) -> String:
	return f.short_name()


static func _poster_label(t: String, variation: String, outline: int) -> Label:
	var l := UIKit.label(t, variation)
	l.uppercase = true
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override(&"font_color", UIColors.ON_INK)
	l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override(&"outline_size", outline)
	return l


static func _shade(h: int) -> TextureRect:
	var fade := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(UIKit.ink_bg, 0.0))
	g.set_color(1, Color(UIKit.ink_bg, 0.95))
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 64
	fade.texture = gt
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.anchor_top = 1.0
	fade.anchor_right = 1.0
	fade.anchor_bottom = 1.0
	fade.offset_top = -h * 0.72
	return fade


## 3.42: faixa baixa para listas (Eventos), como os cartões da agenda do ufc.com.br: os dois
## recortes nas pontas, "SOBRENOME vs SOBRENOME" numa linha, o nome da noite em cima e a data
## embaixo. O cabeçalho (data, selo) vai no alto.
static func strip(w: GameWorld, ev: FightEvent, main: Bout, h: int, header: Control, gold: bool) -> Control:
	var px := int(h * 1.02)
	var st := Control.new()
	st.custom_minimum_size = Vector2(0, h)
	st.clip_contents = true
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.draw.connect(func(): Ringside.poster(st, UIColors.CORNER_RED, UIColors.CORNER_BLUE, false))
	var fa: Fighter = null
	var fb: Fighter = null
	if main != null:
		fa = w.fighter(main.a)
		fb = w.fighter(main.b)
	if fa != null and fb != null:
		for i in 2:
			var f := fa if i == 0 else fb
			var bust := FightKit.cutout(w, f, px, i == 1, 0.96)
			bust.anchor_top = 1.0
			bust.anchor_bottom = 1.0
			bust.offset_top = -px
			bust.offset_bottom = 0
			if i == 0:
				bust.offset_left = -px * 0.34
				bust.offset_right = px * 0.66
			else:
				bust.anchor_left = 1.0
				bust.anchor_right = 1.0
				bust.offset_left = -px * 0.66
				bust.offset_right = px * 0.34
			BrandBackdrop.corner_light(bust, i == 1)
			st.add_child(bust)
		st.add_child(_shade(h))
	var mid := UIKit.vbox(0)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.alignment = BoxContainer.ALIGNMENT_END
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.offset_top = h * 0.22
	mid.offset_bottom = -UITokens.S3
	mid.offset_left = px * 0.30
	mid.offset_right = -px * 0.30
	var evl := _poster_label(RealOrgs.title_of(w, ev, false), "Caps", 6)
	if gold:
		evl.add_theme_color_override(&"font_color", OrgMarks.UFC_GOLD)
	UIKit.fit_font(evl, 13)
	mid.add_child(evl)
	if fa != null and fb != null:
		# Um confronto por linha, como na agenda do site: "DVALISHVILI vs YADONG".
		var pair := _poster_label("%s  vs  %s" % [_surname(fa), _surname(fb)], "Screen", 10)
		mid.add_child(UIKit.fit_font(pair, 18))
		var recs := _poster_label("%s   ·   %s" % [fa.record_text(), fb.record_text()], "Caps", 4)
		recs.add_theme_color_override(&"font_color", UIColors.ON_INK_MUTED)
		mid.add_child(recs)
	else:
		var empty := _poster_label(I18n.t("Sem luta principal"), "H3", 8)
		empty.add_theme_color_override(&"font_color", UIColors.ORANGE)
		mid.add_child(UIKit.fit_font(empty, 16))
	st.add_child(mid)
	if header != null:
		header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.set_anchors_preset(Control.PRESET_TOP_WIDE)
		header.offset_left = UITokens.S3
		header.offset_right = -UITokens.S3
		header.offset_top = UITokens.S2
		st.add_child(header)
	return st
