class_name EventPoster
extends PanelContainer
## Cartaz da noite no topo do evento (1.24.0), como a arte oficial de uma organização grande:
## fundo preto com a cor da casa vindo de baixo e faixas inclinadas, o logo (oficial no UFC
## licenciado), o tipo de noite, o nome do evento na fonte da casa, os dois da luta principal
## recortados e frente a frente, o cinturão em jogo e a grade da transmissão em horário local.

var ident: Dictionary = {}
## Pacote da casa (OrgLook): textura, corte, destaque, canal e cinturão.
var look: Dictionary = {}
var _accent := UIColors.GOLD
var numbered := false


static func make(w: GameWorld, ev: FightEvent) -> EventPoster:
	var p := EventPoster.new()
	p._build(w, ev)
	return p


func _build(w: GameWorld, ev: FightEvent) -> void:
	ident = Promotions.identity(w, ev)
	look = OrgLook.of(ident)
	var ufc := OrgMarks.logo(ident) != null
	# 1.62.0: o destaque vem do pacote da casa (o dourado do Imperium, o amarelo do Condor, a cor
	# clara da marca de cada promoção).
	numbered = ufc and ev.ppv
	_accent = (OrgMarks.UFC_GOLD if numbered else Color("#FF5148")) if ufc else (look.get("accent", UIColors.GOLD) as Color)
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	var bg := _Bg.new()
	bg.poster = self
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var title_font := OrgLook.title_font(look)
	var v := UIKit.vbox(UITokens.S1)
	# Topo: logo e o tipo de noite.
	var top := UIKit.hbox(8)
	var league := OrgMarks.league(ident)
	var tex := OrgMarks.league_texture(league) if league != "" else OrgMarks.logo(ident, true)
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
	var lockup := ufc and (short.is_valid_int() or short.begins_with("Fight Night"))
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
			# Saves antigos podiam marcar duas disputas como principais.
			if not ufc:
				break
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
		var trophy := league != "" and main.lg in ["zen:t", "vfl:f"]
		var belt := ("Cinturão %s" % Matchmaker.division_name(main.division)) if main.title else ("Luta principal · %s" % Matchmaker.division_name(main.division))
		if trophy:
			belt = ("Final · " if main.lg == "vfl:f" else "Cinturão · ") + Matchmaker.division_short(main.division)
		if ufc:
			var label := "Cinturão interino" if main.interim else ("Cinturão" if main.title else "Luta principal")
			belt = "%s · %s" % [I18n.t(label), Matchmaker.division_short(main.division)]
		var bl := UIKit.label(belt.to_upper(), "Caps")
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.add_theme_color_override(&"font_color", OrgMarks.UFC_GOLD if (main.title or main.interim) and ufc else Color("#E3E5EB"))
		bl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mid.add_child(UIKit.margin(UIKit.fit_font(bl, 13) if ufc else bl, 0, 4, 0, 0))
		if main.title or main.belt != "" or main.interim or trophy:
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
	if ufc and venue != "":
		var arena := UIKit.label(where.to_upper(), "Caps")
		arena.add_theme_color_override(&"font_color", Color.WHITE)
		arena.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(arena)
	var date := GameWorld.fight_date_text(ev.week)
	var when := UIKit.label(date if ufc and venue != "" else "%s · %s" % [date, where], "Meta")
	when.add_theme_color_override(&"font_color", Color.WHITE)
	when.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(when)
	if not ev.done:
		var grade := "%s (%s)" % [Broadcast.schedule_line(ev, w), Broadcast.time_zone(w, ev)]
		var sched := UIKit.label(grade, "Small", not ufc)
		if ufc:
			UIKit.fit_font(sched, 16)
		sched.add_theme_color_override(&"font_color", Color.WHITE if ufc else _accent)
		v.add_child(sched)
		var ch := String(look.get("channel", ""))
		if ufc and w.plays_ufc() and w.tv.has("partner") and TVDeal.weeks_left(w) > ev.week - w.week:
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
		var league := OrgMarks.league(poster.ident)
		if league != "":
			c1 = Color("#1449BF") if league == "pfl" else Color("#86451C")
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
		# A marca da casa, grande e apagada, no alto à direita.
		var key := String(poster.ident.get("key", ""))
		if key == "ufc":
			var ink := OrgMarks.UFC_GOLD if poster.numbered else OrgMarks.UFC_RED
			draw_rect(Rect2(cut, 0, w - cut * 2.0, 3), ink)
			var mark := OrgMarks.logo(poster.ident, true)
			if mark != null:
				OrgMarks.draw_centered(self, mark, Vector2(w * 0.55, h * 0.33), w * 0.8 / OrgMarks.aspect(mark), Color(1, 1, 1, 0.045))
		if OrgEmblems.has(key):
			OrgEmblems.draw(self, key, Vector2(w * 0.84, h * 0.2), h * 0.22, c1, poster.ident.get("c2", c1), Color(1, 1, 1, 0.07))
		elif not lk.is_empty() and key != "ufc":
			var tex := OrgLook.mark(lk, 256, true)
			if tex != null:
				var mh := h * 0.42
				var mw := minf(mh * OrgMarks.aspect(tex), w * 0.5)
				mh = mw / OrgMarks.aspect(tex)
				draw_texture_rect(tex, Rect2(Vector2(w - mw - 10.0, h * 0.06), Vector2(mw, mh)), false, Color(1, 1, 1, 0.08))
		var stripe: Color = lk.get("stripe", c1) if not lk.is_empty() else c1
		draw_line(Vector2(cut, 1), Vector2(w, 1), poster._accent, 2.0)
		draw_line(Vector2(0, h - 1), Vector2(w - cut, h - 1), Color(stripe, 0.95), 3.0)
