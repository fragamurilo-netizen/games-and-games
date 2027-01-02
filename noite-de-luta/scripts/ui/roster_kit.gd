class_name RosterKit
extends RefCounted
## Peças no estilo das páginas oficiais de uma liga grande (1.24.0):
## - card de lutador: o busto recortado (com o cinturão no ombro do campeão) sobre uma linha,
##   o apelido entre aspas, o NOME na fonte da casa, a categoria e o cartel (V-D-E);
## - grade de cards, com a chave "Lista | Cards" que vale para todas as listas de lutadores;
## - luta do card principal: os dois bustos nas pontas, "C" do campeão ou "#3" do ranking em cima
##   do nome, VS no meio e, embaixo, a faixa com bandeira, país e as cotações das casas de aposta;
## - card de luta do histórico: os dois bustos e a etiqueta VITÓRIA embaixo de quem venceu.

const Flag := preload("res://scripts/ui/components/nation_flag.gd")
const LINE := Color("#3A3732")


## Fonte dos nomes: Oswald condensada, quadrada como as letras das páginas oficiais
## (a fonte do logo fica para os títulos grandes: em nome pequeno ela não se lê).
static func name_font(_w: GameWorld) -> Font:
	if _name_font == null:
		_name_font = Fonts.condensed(600)
	return _name_font


static var _name_font: Font = null


static func _name_label(w: GameWorld, text: String, fs: int, col: Color = UIColors.TEXT) -> Label:
	var l := UIKit.label(text.to_upper(), "")
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_override(&"font", name_font(w))
	l.add_theme_font_size_override(&"font_size", fs)
	l.add_theme_color_override(&"font_color", col)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


## "C" (campeão), "IC" (interino) ou "#3"; vazio fora do ranking.
static func rank_tag(w: GameWorld, f: Fighter) -> String:
	var r := w.rank_of(f)
	if r == 0:
		return "C"
	if w.is_interim(f):
		return "IC"
	return "#%d" % r if r > 0 and r <= 15 else ""


## Etiqueta de ranking: o "C" num quadrado dourado, o número em texto cinza.
static func rank_chip(tag: String) -> Control:
	if tag == "C" or tag == "IC":
		var p := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = OrgMarks.UFC_GOLD
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
		p.add_theme_stylebox_override(&"panel", sb)
		var l := UIKit.label(tag, "Caps")
		l.add_theme_color_override(&"font_color", Color("#141414"))
		p.add_child(l)
		p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return p
	var t := UIKit.label(tag, "Meta")
	t.add_theme_color_override(&"font_color", UIColors.MUTED)
	return t


## Grade de cards: duas colunas no celular, três ou quatro no tablet.
static func grid(cards: Array) -> GridContainer:
	var g := GridContainer.new()
	var wide := UILayout.viewport.x
	g.columns = 4 if wide >= 1100.0 else (3 if wide >= 700.0 else 2)
	g.add_theme_constant_override(&"h_separation", UITokens.S2)
	g.add_theme_constant_override(&"v_separation", UITokens.S2)
	for c: Control in cards:
		g.add_child(c)
	return g


static func cards_on() -> bool:
	return AppSettings.roster_view == "cards"


# --- Card da noite -------------------------------------------------------------------------

## Cotação americana a partir da chance (0 a 1): -150 o favorito, +125 o azarão (com a margem
## da casa, como nas casas de aposta).
static func american_odds(p: float) -> String:
	var q := clampf(p * 1.04, 0.05, 0.95)
	var v := 0
	if q >= 0.5:
		v = -int(round(100.0 * q / (1.0 - q) / 5.0)) * 5
		return str(v)
	v = int(round(100.0 * (1.0 - q) / q / 5.0)) * 5
	return "+%d" % v


## Uma luta do card no estilo da página oficial. `hype` ≥ 0 mostra a etiqueta de hype.
static func bout_card(w: GameWorld, b: Bout, cb: Callable, hype: float = -1.0) -> PanelContainer:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var v := UIKit.vbox(0)
	var cap_parts: PackedStringArray = []
	cap_parts.append(I18n.t("Luta pelo cinturão") if b.title else Matchmaker.division_short(b.division))
	if b.title:
		cap_parts.append(Matchmaker.division_short(b.division))
	cap_parts.append("%d rounds" % b.rounds)
	var rk := EventKit.rematch_text(w, b)
	if rk != "":
		cap_parts.append(rk)
	var cap_row := UIKit.hbox(6)
	var cap := UIKit.label(" · ".join(cap_parts).to_upper(), "Caps")
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cap.add_theme_color_override(&"font_color", OrgMarks.UFC_GOLD if b.title else UIColors.MUTED)
	cap_row.add_child(cap)
	if hype >= 0.0:
		cap_row.add_child(EventKit.hype_tag(hype))
	v.add_child(UIKit.margin(cap_row, 8, 8, 8, 0))
	var wid := b.winner() if b.status == "feita" else -2
	var row := UIKit.hbox(0)
	for i in 2:
		var f := fa if i == 0 else fb
		# Os dois recortados nas pontas, do peito para cima e cortados pela beira de baixo, como no
		# card da página oficial.
		var bust_box := Control.new()
		bust_box.custom_minimum_size = Vector2(112, 120)
		bust_box.clip_contents = true
		var bust := FightKit.cutout(w, f, 124, i == 1, 1.3)
		if not UIColors.light:
			BrandBackdrop.portrait_panel(bust, UIColors.D_SURFACE_3.lerp(UIColors.CORNER_BLUE if i == 1 else UIColors.CORNER_RED, 0.25))
		bust.position = Vector2(-6, 6)
		bust.size = Vector2(124, 124)
		bust_box.add_child(bust)
		if wid == f.id:
			var win := _win_tag()
			win.position = Vector2(22, 96)
			bust_box.add_child(win)
		elif wid >= 0:
			bust.modulate = Color(0.62, 0.62, 0.62)
		var nv := UIKit.vbox(0)
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var tg := rank_tag(w, f)
		var chip_row := UIKit.hbox(0)
		chip_row.alignment = BoxContainer.ALIGNMENT_BEGIN if i == 0 else BoxContainer.ALIGNMENT_END
		chip_row.add_child(rank_chip(tg) if tg != "" else UIKit.gap(18))
		nv.add_child(chip_row)
		var first := f.first.get_slice(" ", 0) if not f.family_first else f.last
		var last := f.last if not f.family_first else f.first.get_slice(" ", 0)
		for k in 2:
			var nl := _name_label(w, first if k == 0 else last, 17 if k == 0 else 26, UIColors.MUTED if k == 0 else UIColors.TEXT)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			# Sobrenome comprido encolhe a letra antes de cortar.
			nv.add_child(UIKit.fit_font(nl, 14 if k == 0 else 18))
		if i == 0:
			row.add_child(bust_box)
			row.add_child(nv)
			var vs := UIKit.label("VS", "")
			vs.add_theme_font_override(&"font", name_font(w))
			vs.add_theme_font_size_override(&"font_size", 20)
			vs.add_theme_color_override(&"font_color", UIColors.L_RED)
			vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(UIKit.margin(vs, 4, 0, 4, 0))
		else:
			row.add_child(nv)
			row.add_child(bust_box)
	v.add_child(row)
	# Faixa de baixo: país de cada um e as cotações (ou como acabou).
	var bar := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.SURFACE_3
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	bar.add_theme_stylebox_override(&"panel", sb)
	var bh := UIKit.hbox(6)
	for i in 2:
		var f := fa if i == 0 else fb
		var nat := UIKit.hbox(5)
		nat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nat.alignment = BoxContainer.ALIGNMENT_BEGIN if i == 0 else BoxContainer.ALIGNMENT_END
		var nl := UIKit.label(DataDB.nation_name(f.nation).to_upper(), "Caps")
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		if i == 0:
			nat.add_child(Flag.make(f.nation, 26))
			nat.add_child(nl)
		else:
			nat.add_child(nl)
			nat.add_child(Flag.make(f.nation, 26))
		bh.add_child(nat)
		if i == 0 and b.status != "feita":
			var mid := UIKit.label(_middle_text(w, b, fa, fb), "Caps")
			mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mid.add_theme_color_override(&"font_color", UIColors.TEXT)
			bh.add_child(mid)
	bar.add_child(bh)
	v.add_child(bar)
	# 3.37: luta encerrada ganha a linha do site do UFC, Round · Tempo · Método lado a lado.
	if b.status == "feita" and not b.result.is_empty():
		var t := 300.0 if Bout.full_time(b.result) else float(b.result.get("time", 300.0))
		v.add_child(UIKit.margin(AthleteKit.rtm(int(b.result.get("round", b.rounds)), t, FightKit.method_line(b.result)), 10, 8, 10, 10))
	var p := UIKit.tap_row(v, cb, "RowPanel")
	FightKit.profile_target(row.get_child(0), fa)
	FightKit.profile_target(row.get_child(-1), fb)
	return p


static func _middle_text(w: GameWorld, b: Bout, fa: Fighter, fb: Fighter) -> String:
	if b.status == "feita":
		var m := String(b.result.get("method", ""))
		var r := int(b.result.get("round", 0))
		if bool(b.result.get("overturned", false)):
			return I18n.t("Anulado")
		if m in ["DEC", "EMP"]:
			return I18n.t("Decisão") if m == "DEC" else I18n.t("Empate")
		if m in ["SR", "NC"]:
			return I18n.t("Sem resultado")
		return "%s · R%d" % [m, r]
	var p := Combate.odds(fa, fb, w)
	return "%s   %s   %s" % [american_odds(p), I18n.t("COTAÇÃO"), american_odds(1.0 - p)]


## Etiqueta vermelha VITÓRIA embaixo do busto de quem venceu.
static func _win_tag() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = OrgMarks.UFC_RED
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override(&"panel", sb)
	var l := UIKit.label(I18n.t("VITÓRIA"), "Caps")
	l.add_theme_color_override(&"font_color", Color.WHITE)
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


# --- Última luta ---------------------------------------------------------------------------
