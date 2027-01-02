class_name EventPoster
extends PanelContainer
const UfcArt := preload("res://scripts/ui/brand/ufc_art.gd")
const FeaturedArt := preload("res://scripts/ui/components/featured_event_art.gd")
const NightPoster := preload("res://scripts/ui/night_art/night_poster.gd")
const Film := preload("res://scripts/ui/screens/film_screen.gd")
const Editorial := preload("res://scripts/ui/event_type_kit.gd")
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
	var title_font := Editorial.font("headline", ident)
	var v := UIKit.vbox(0)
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
	var short := OrgMarks.short_event_name(ident, RealOrgs.title_of(w, ev, false))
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
	# 3.36: o palco segue a página de evento do ufc.com.br (recortes grandes, sobrenomes enormes
	# empilhados, data 13.12.26 e cidade).
	var main: Bout = null
	for b: Bout in Card.bouts(w, ev):
		if b.main_event:
			main = b
	var tall := UILayout.viewport.y >= 1200
	var hero := NightHero.stage(w, ev, main, 400 if tall else 330, top, not lockup, true)
	Editorial.refine_stage(hero, ident)
	FeaturedArt.opening_background(hero, w, ev, main)
	v.add_child(hero)
	v.add_child(Editorial.details(w, ev, ident))
	v.add_child(_full(w, ev, main))
	add_child(v)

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
	var headline := RealOrgs.title_of(w, ev, false)
	if OrgMarks.league(ident) == "pfl" and headline.begins_with("PFL World Tournament "):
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
			var stage := NightHero.stage(w, ev, b, 280, null, false, true)
			Editorial.refine_stage(stage, ident)
			FeaturedArt.opening_background(stage, w, ev, b)
			grid.add_child(stage)
	grid.add_child(Editorial.details(w, ev, ident))
	grid.add_child(_full(w, ev, fights.back() if not fights.is_empty() else null))
	add_child(grid)


## O cartaz em pé e a encarada filmada, a um toque da página do evento.
func _full(w: GameWorld, ev: FightEvent, main: Bout) -> Control:
	var row := UIKit.hbox(UITokens.S2)
	var buttons: Array = [UIKit.button("Ver cartaz", "GhostButton", NightPoster.open.bind(w, ev), "star")]
	if Film.ready_for(w, ev, main, "encarada"):
		buttons.append(UIKit.button("Ver encarada", "GhostButton", Film.open.bind(w, ev, main, "encarada"), "play"))
	buttons.append(UIKit.button("Arte", "GhostButton", pick_art, "palette"))
	for b: Button in buttons:
		b.custom_minimum_size.y = UIKit.segment_height()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	return row


const ART := [["leve", "Leve: foto ou retrato"], ["3d", "Boneco 3D (mais pesado)"], ["sem", "Sem arte"]]


## A troca rápida da arte, sem sair da página do evento.
static func pick_art() -> void:
	PickSheet.open("Arte dos cartazes", ART, AppSettings.poster_art, func(k: String):
		AppSettings.poster_art = k
		AppSettings.save_settings()
		var here := UIManager.current()
		if is_instance_valid(here):
			here.refresh())


func _type(value: String, px: int, ink: Color, center: bool = true) -> Label:
	var line := UIKit.colored(value, ink)
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	line.add_theme_font_override(&"font", Editorial.font("headline" if px >= UITokens.F_SECTION else "label", ident))
	line.add_theme_font_size_override(&"font_size", px)
	return UIKit.fit_font(line, 16)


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


## Fundo do cartaz com o padrão e a iluminação da organização.
class _Bg:
	extends Control
	var poster: EventPoster

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if poster._house != "ufc":
			_bill_ground(w, h)
			return
		# 3.37: o palco do NightHero cobre o topo; embaixo, a faixa de informação fica num chão
		# chapado e escuro, como o bloco de dados da página de evento do site (texto limpo, sem
		# textura atrás).
		draw_rect(Rect2(Vector2.ZERO, size), Color("#141417"))

	func _bill_ground(w: float, h: float) -> void:
		var lk := poster.look
		var panel: Color = Editorial.palette(poster.ident).stage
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
