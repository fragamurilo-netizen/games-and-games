class_name FightKit
extends RefCounted
const BoutPortrait := preload("res://scripts/ui/components/bout_portrait.gd")
const AttributeArt := preload("res://scripts/ui/components/attribute_art.gd")
const UfcArt := preload("res://scripts/ui/brand/ufc_art.gd")
## Peças de interface próprias do jogo de luta: retrato do lutador, linha de lista, barras de
## atributo, cartel, ficha comparativa (tale of the tape) e textos de resultado.


## Retrato do lutador: a imagem guardada pelo PortraitCache num quadro de cantos arredondados.
## `tone` pinta o fundo (corner, equipe, campeão); sem ele, o tom neutro do tema.
static func portrait(w: GameWorld, f: Fighter, px: int, tone: Color = Color(0, 0, 0, 0)) -> Portrait:
	var v := Portrait.new()
	v.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.tone = tone
	v.setup(Portraits.spec_of(w, f), px)
	if px >= 48:
		champion_belt(v,w,f)
	return v


static func champion_belt(v: Portrait, w: GameWorld, f: Fighter) -> void:
	# Campeão aparece com o cinturão no ombro (em miniatura não cabe).
	if w == null or f == null:
		return
	if w.rank_of(f) != 0:
		# O dono do desafio do mais duro da casa leva o cinturão dele.
		if Bmf.holder(w) == f:
			v.belt = true
			v.set_belt_look(OrgLook.top(w), "duro")
	else:
		v.belt = true
		v.set_belt_look(OrgLook.top(w))
		# Sem placa de vídeo o desenho simples leva a marca gravada.
		if not w.is_president() and Promotions.licensed():
			v.set_belt_logo(OrgMarks.ufc(true))
		else:
			# Fora do UFC licenciado: o emblema da LGC ou da liga do presidente gravado no ouro.
			v.set_belt_logo(OrgEmblems.belt_logo(w))


## O lutador recortado, sem quadro (cartazes, cabeçalho da ficha).
static func cutout(w: GameWorld, f: Fighter, px: int, flip: bool = false, zoom: float = 1.0) -> Portrait:
	var v := portrait(w, f, px)
	v.zoom = zoom
	v.cutout = true
	v.flip = flip
	return v


static func staff_portrait(s: Dictionary, px: int, accent: Color) -> Portrait:
	var v := Portrait.new()
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var look := {"fem": 1} if bool(s.get("fem", false)) else {}
	look["staff_role"] = String(s.get("role", ""))
	v.setup({"seed": int(s.get("face", 1)), "eth": int(s.get("eth", 1)), "age": int(s.get("age", 40)), "look": look, "suit": true, "accent": accent}, px)
	return v


static func level_color(v: float) -> Color:
	return UIColors.ink(UIColors.attr_color(v))


## Nível em número grande com a cor da escala.
static func level_label(lvl: int, variation: String = "H3") -> Label:
	var l := UIKit.label(str(lvl), variation)
	l.add_theme_color_override(&"font_color", level_color(lvl))
	l.add_theme_font_override(&"font", DataTable.tabular_font())
	l.tooltip_text = "Nível geral"
	return l


## "18-3-0 · 9 KO, 4 FIN, 5 DEC"
static func record_detail(f: Fighter) -> String:
	var r := f.record
	if not f.is_pro():
		return "Amador %d-%d" % [int(f.amateur.get("w", 0)), int(f.amateur.get("l", 0))]
	return "%s · %d KO, %d FIN, %d DEC" % [f.record_text(), int(r["ko_w"]), int(r["sub_w"]), int(r["dec_w"])]


## Situação do lutador para listas da equipe.
## `short`: a versão da lista da equipe (a data fica na ficha).
static func status_text(w: GameWorld, f: Fighter, short: bool = false) -> Array:
	if f.retired:
		return ["Aposentado", UIColors.DIM]
	if not f.injury.is_empty():
		return ["%s · %d sem." % [String(f.injury["name"]), int(f.injury["weeks"])], UIColors.RED]
	if f.suspension > 0:
		return ["Suspensão médica · %d sem." % f.suspension, UIColors.ORANGE]
	var b := w.bout(f.bout_id)
	if b != null:
		var o := w.fighter(b.other(f.id))
		return ["Luta %s contra %s" % [w.weeks_from_now(b.week), o.short_name()], UIColors.TEXT]
	if int(f.dope.get("left", 0)) > 0:
		return ["Suspensão no antidoping · %d sem." % int(f.dope["left"]), UIColors.RED]
	if Reality.busy(f):
		return ["Técnico no reality" if f.promo.has("rc") else "Na casa do reality", UIColors.RED]
	var from := Matchmaker.free_from(w, f)
	if from > w.week:
		if Matchmaker.bookable(w, f):
			if short:
				return ["Já pode marcar luta", UIColors.GREEN]
			return ["Já pode marcar luta · volta a lutar a partir de %s" % GameWorld.week_short(from), UIColors.GREEN]
		if short:
			return ["Descansando · %d sem." % (from - Matchmaker.BOOK_AHEAD - w.week), UIColors.MUTED]
		return ["Descansando · pode marcar luta em %s" % Fmt.plural(from - Matchmaker.BOOK_AHEAD - w.week, "semana", "semanas"), UIColors.MUTED]
	return ["Pode marcar luta · condição %d%%" % int(f.condition), UIColors.GREEN]


## Tom do fundo do retrato: a cor da equipe para quem é da casa, dourado para o campeão, neutro
## para o resto do mundo.
static func tone_of(w: GameWorld, f: Fighter) -> Color:
	if w == null or f == null:
		return Color(0, 0, 0, 0)
	if w.is_user_fighter(f):
		return UIColors.TEAM_TONE.darkened(0.25)
	if w.rank_of(f) == 0:
		return UIColors.GOLD.darkened(0.35)
	return Color(0, 0, 0, 0)


## Linha de lista: retrato, nome e segunda linha; à direita o ranking e o nível num quadrinho.
## `right_node` troca o ranking por outra coisa (as estrelas do olheiro, no mercado).
static func fighter_row(w: GameWorld, f: Fighter, cb: Callable, line2: String = "", line2_color: Color = Color(0, 0, 0, 0), right: String = "", right_node: Control = null, tag: String = "", tag_color: Color = Color(0, 0, 0, 0), lead: Control = null, recent: Control = null) -> PanelContainer:
	var h := UIKit.hbox(UITokens.S2)
	if lead != null:
		lead.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(lead)
	h.add_child(cutout(w, f, 96, false, 1.12))
	var tv := UIKit.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UIKit.hbox(8)
	var fl := UIKit.flag(f.nation, 28)
	fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(fl)
	var n := UIKit.label(f.display_name(), "Section")
	n.uppercase = true
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UIKit.fit_font(n, 19)
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(n)
	tv.add_child(top)
	var sub := UIKit.label(line2 if line2 != "" else "%s · %s" % [Matchmaker.division_short(f.division), f.record_text()], "Small")
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if line2_color.a > 0.0:
		sub.add_theme_color_override(&"font_color", UIColors.ink(line2_color))
	tv.add_child(sub)
	# Etiqueta curta (o humor, por exemplo) embaixo, em cápsula: não disputa espaço com o nome.
	if tag != "":
		tv.add_child(UIKit.state_pill(tag, UIColors.GREEN if tag_color == UIColors.GOLD else tag_color, 17))
	if recent != null:
		tv.add_child(recent)
	h.add_child(tv)
	var rv := UIKit.vbox(4)
	rv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if right_node != null:
		right_node.size_flags_horizontal = Control.SIZE_SHRINK_END
		rv.add_child(right_node)
	elif right == "":
		rv.add_child(rank_badge(w, f))
	else:
		var rk := UIKit.label(right, "Caps")
		rk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rv.add_child(rk)
	var lv := UIKit.badge(str(f.level()), UIColors.attr_color(f.level()))
	lv.tooltip_text = "Nível geral"
	rv.add_child(lv)
	h.add_child(rv)
	var row := UIKit.tap_row(h, cb)
	row.custom_minimum_size.y = 96
	return row


## Posição no ranking como na tabela do site: número em chapa preta, campeão em dourado.
static func rank_badge(w: GameWorld, f: Fighter) -> Control:
	var pos := w.rank_of(f)
	var txt := w.rank_text(f)
	if pos < 0:
		var off := UIKit.label(txt, "Caps")
		off.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		off.add_theme_color_override(&"font_color", UIColors.MUTED)
		return off
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	var champ := pos == 0
	sb.bg_color = UIColors.INK if not champ else Color(0, 0, 0, 0)
	if champ:
		sb.border_color = ChampBelt.GOLD
		sb.border_width_bottom = 3
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override(&"panel", sb)
	p.custom_minimum_size.x = 52 if not champ else 0
	var l := UIKit.label(txt, "Caps")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override(&"font_color", ChampBelt.GOLD if champ else UIColors.ON_INK)
	p.add_child(l)
	p.tooltip_text = txt
	return p


## Estrelas do potencial como a equipe enxerga (faixa quando há dúvida). Null sem olheiro.
static func potential_stars(w: GameWorld, f: Fighter, px: float = 15.0) -> StarsView:
	var est := Scouting.estimate(w, f)
	if bool(est.get("none", false)):
		return null
	var sv := StarsView.new()
	sv.star_size = px
	sv.stars = StarsView.from_value(float(est["lo"]))
	var up := StarsView.from_value(float(est["hi"]))
	sv.upper_stars = up if up > sv.stars else -1.0
	return sv


## Atributo: nome, número e uma barra fina na cor da escala.
static func attr_row(key: String, value: float, other: float = -1.0) -> VBoxContainer:
	var v := UIKit.vbox(4)
	var h := UIKit.hbox(8)
	var n := UIKit.label(String(Fighter.ATTR_NAMES.get(key, key)), "Small")
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.tooltip_text = String(Fighter.ATTR_HELP.get(key, ""))
	n.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(n)
	if other >= 0.0:
		var d := int(round(value - other))
		if d != 0:
			var dl := UIKit.label(Fmt.signed(d), "Caps")
			dl.add_theme_color_override(&"font_color", UIColors.ink(UIColors.GREEN if d > 0 else UIColors.RED))
			h.add_child(dl)
	var val := UIKit.label(str(int(value)), "H3")
	val.add_theme_color_override(&"font_color", level_color(value))
	val.add_theme_font_override(&"font", DataTable.tabular_font())
	val.custom_minimum_size.x = 40
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	v.add_child(h)
	v.add_child(UIKit.bar(value, 100.0, UIColors.attr_color(value), 6))
	return v


## Os 18 atributos em três blocos (Em pé · Luta agarrada · Físico e mental).
static func attr_blocks(f: Fighter, against: Fighter = null) -> Array:
	var out: Array = []
	for g: Array in Fighter.GROUPS:
		var card := UIKit.card("Card", UITokens.S2)
		var head := UIKit.hbox(8)
		var t := UIKit.label(String(g[0]), "Section")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(t)
		head.add_child(level_label(int(round(f.avg(g[1])))))
		card.add_child(head)
		for k: String in g[1]:
			card.add_child(attr_row(k, f.a(k), against.a(k) if against != null else -1.0))
		out.append(UIKit.card_panel(card))
	return out


## Nomes curtos para a ficha em duas colunas.
const ATTR_SHORT := {"def_finalizacao": "Def. finalização", "def_queda": "Def. de queda", "defesa": "Defesa em pé"}


## Os 18 atributos num cartão só: cada grupo com a média e os seis atributos em duas colunas.
## Cabe numa dobra da tela (os três blocos empilhados ocupavam duas).
static func attr_card(f: Fighter, against: Fighter = null, decorated_width: float = 0) -> Control:
	var card := UIKit.card("Card", UITokens.S2)
	var first := true
	for g: Array in Fighter.GROUPS:
		if not first:
			card.add_child(UIKit.separator())
		first = false
		var head := UIKit.hbox(8)
		var t := UIKit.kicker(String(g[0]))
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(t)
		head.add_child(UIKit.badge(str(int(round(f.avg(g[1])))), UIColors.attr_color(f.avg(g[1])), 22, 48))
		card.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 1 if decorated_width > 0 and decorated_width < 600 else 2
		grid.add_theme_constant_override(&"h_separation", 24)
		grid.add_theme_constant_override(&"v_separation", 7 if decorated_width > 0 else 10)
		for k: String in g[1]:
			var cell := UIKit.vbox(3)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var h := UIKit.hbox(6)
			if decorated_width > 0:
				var glyph := AttributeArt.icon(k, 24)
				if glyph != null:
					h.add_child(glyph)
			var label := String(Fighter.ATTR_NAMES.get(k, k)) if decorated_width > 0 else String(ATTR_SHORT.get(k, Fighter.ATTR_NAMES.get(k, k)))
			var n := UIKit.label(label, "Small", decorated_width > 0)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if decorated_width <= 0:
				n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			n.tooltip_text = String(Fighter.ATTR_HELP.get(k, ""))
			n.mouse_filter = Control.MOUSE_FILTER_PASS
			h.add_child(n)
			var value := f.a(k)
			if against != null:
				var d := int(round(value - against.a(k)))
				if d != 0:
					var dl := UIKit.label(Fmt.signed(d), "Caps")
					dl.add_theme_color_override(&"font_color", UIColors.ink(UIColors.GREEN if d > 0 else UIColors.RED))
					h.add_child(dl)
			var val := UIKit.label(str(int(value)), "H3")
			val.add_theme_color_override(&"font_color", level_color(value))
			val.add_theme_font_override(&"font", DataTable.tabular_font())
			val.custom_minimum_size.x = 36
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			h.add_child(val)
			cell.add_child(h)
			cell.add_child(UIKit.bar(value, 100.0, UIColors.attr_color(value), 5))
			grid.add_child(cell)
		card.add_child(grid)
	return UIKit.card_panel(card)


## O método como o site do UFC escreve ("KO/TKO", "Finalização", "Decisão unânime"), com o golpe
## entre parênteses quando há ("KO/TKO (socos)", "Finalização (mata-leão)").
static func method_line(r: Dictionary) -> String:
	var how := String(r.get("detail", ""))
	var inner := ""
	var a := how.find("(")
	var z := how.rfind(")")
	if a >= 0 and z > a:
		inner = how.substr(a + 1, z - a - 1)
	var head := how.substr(0, a).strip_edges() if a >= 0 else how
	match String(r.get("method", "")):
		"KO", "TKO":
			if not (head.begins_with("nocaute")):
				inner = head + (", " + inner if inner != "" else "")
			return "KO/TKO" + (" (%s)" % inner if inner != "" else "")
		"FIN":
			return ("Finalização técnica" if head.begins_with("finalização técnica") else "Finalização") + (" (%s)" % inner if inner != "" else "")
		"EMP":
			return ("Empate técnico" if head.contains("técnico") else "Empate") + (" (%s)" % inner if inner != "" and inner != "luta inteira" else "")
		"SR":
			return "Sem resultado" + (" (%s)" % inner if inner != "" else "")
	return (head.substr(0, 1).to_upper() + head.substr(1)) if head != "" else "Decisão"


## A linha do resultado do site do UFC: Round, Tempo e Método lado a lado, o rótulo pequeno em
## cima e o valor embaixo. `light`: letra para fundo claro (a cor do tema).
static func result_trio(b: Bout) -> HBoxContainer:
	return result_trio_of(b.result, b.rounds)


## O mesmo para um resultado guardado (a linha do histórico tem method, detail, round e time).
static func result_trio_of(r: Dictionary, rounds: int) -> HBoxContainer:
	var h := UIKit.hbox(UITokens.S3)
	var dec := Bout.full_time(r)
	var rows := [["Round", str(int(r.get("round", rounds)))], ["Tempo", Fmt.elapsed(FightEngine.ROUND_S if dec else float(r.get("time", 0.0)))], ["Método", method_line(r)]]
	for i in rows.size():
		var v := UIKit.vbox(0)
		var cap := UIKit.label(String(rows[i][0]), "Caps")
		cap.add_theme_color_override(&"font_color", UIColors.MUTED)
		v.add_child(cap)
		var val := UIKit.label(String(rows[i][1]), "H3", i == 2)
		val.uppercase = true
		if i < 2:
			val.add_theme_font_override(&"font", DataTable.tabular_font())
		v.add_child(val)
		if i == 2:
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
	return h


## A etiqueta vermelha "VITÓRIA" debaixo da foto do vencedor, como no site do UFC.
static func win_tag(text: String = "Vitória") -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = OrgMarks.UFC_RED
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override(&"panel", sb)
	var l := UIKit.label(text, "Caps")
	l.uppercase = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override(&"font_color", Color.WHITE)
	p.add_child(l)
	return p


## Texto do resultado do ponto de vista do lutador `fid` ("Vitória por nocaute (gancho), R2 3:12").
static func result_text(b: Bout, fid: int = -1) -> String:
	var r := b.result
	if r.is_empty():
		return ""
	var wid := int(r.get("winner_id", -1))
	var how := String(r.get("detail", ""))
	var method := String(r.get("method", ""))
	var when := ""
	if not Bout.full_time(r):
		when = ", %dº round, %s" % [int(r.get("round", 1)), Fmt.elapsed(float(r.get("time", 0.0)))]
	if method == "SR":
		return how.substr(0, 1).to_upper() + how.substr(1) + when
	if wid < 0:
		return "Empate" + (" (%s)" % how if how != "empate" else "")
	if fid < 0:
		return how.substr(0, 1).to_upper() + how.substr(1) + when
	return ("Vitória" if wid == fid else "Derrota") + " por " + how + when


## Cartões dos juízes: "29-28, 29-28, 28-29".
## Como acabou uma luta do histórico ("Nocaute, 2º round", "Decisão unânime").
static func result_text_hist(hst: Dictionary) -> String:
	var how := String(hst.get("detail", ""))
	if how == "":
		how = String(hst.get("method", ""))
	if not Bout.full_time(hst):
		how += ", %dº round" % int(hst.get("round", 1))
	return how


static func cards_text(b: Bout) -> String:
	if b.result.has("ballots"):
		var sides: Array = b.result.ballots.map(func(v): return int(v))
		var line := I18n.t("Vermelho %d · Azul %d") % [sides.count(0), sides.count(1)]
		if sides.has(-1):
			line += " · " + I18n.t("Empate %d") % sides.count(-1)
		return line
	var cards: Array = b.result.get("cards", [])
	var parts: Array = []
	for c: Array in cards:
		parts.append("%d-%d" % [int(c[0]), int(c[1])])
	return ", ".join(parts)


## Ficha comparativa (tale of the tape): linhas "valor A · rótulo · valor B".
static func tape(w: GameWorld, fa: Fighter, fb: Fighter) -> VBoxContainer:
	var v := UIKit.vbox(0)
	v.add_child(bodies(w, fa, fb, 300))
	var rows := [
		["Cartel", fa.record_text() if fa.is_pro() else "Amador", fb.record_text() if fb.is_pro() else "Amador"],
		["Ranking", w.rank_text(fa), w.rank_text(fb)],
		["Idade", str(w.age_of(fa)), str(w.age_of(fb))],
		["Altura", Fmt.height(fa.height_cm), Fmt.height(fb.height_cm)],
		["Envergadura", "%d cm" % fa.reach_cm, "%d cm" % fb.reach_cm],
		["Base", fa.stance_name(), fb.stance_name()],
		["Estilo", fa.style_label(), fb.style_label()],
		["Arte de base", Styles.describe(fa), Styles.describe(fb)],
		["Nível", str(fa.level()), str(fb.level())],
	]
	for key: String in ["contra", "entrada", "controle", "escape"]:
		rows.append([I18n.t(FightSkills.NAMES[key]), str(roundi(FightSkills.rating(fa, key))), str(roundi(FightSkills.rating(fb, key)))])
	for r: Array in rows:
		var h := UIKit.hbox(8)
		h.custom_minimum_size.y = 46
		var a := UIKit.label(String(r[1]), "H3")
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.size_flags_stretch_ratio = 1.2
		a.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		h.add_child(a)
		var c := UIKit.label(String(r[0]), "Caps", true)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(c)
		var b := UIKit.label(String(r[2]), "H3")
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1.2
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		h.add_child(b)
		v.add_child(h)
		var line := ColorRect.new()
		line.color = UITokens.HAIRLINE
		line.custom_minimum_size.y = 1
		v.add_child(line)
	if fa.is_pro() and fb.is_pro():
		v.add_child(UIKit.gap(UITokens.S1))
		v.add_child(UIKit.button("Comparar estatísticas", "GhostButton", UIManager.push.bind("fighter_stats", {"id": fa.id, "vs": fb.id}), "chart"))
	return v


## Corpo inteiro do lutador (pesagem): `ref_cm` igual nos dois lados compara a altura de verdade.
static func body(w: GameWorld, f: Fighter, h: int, ref_cm: int = 0) -> Control:
	if AppSettings.no_rigs:
		var photo := cutout(w, f, mini(h, 280))
		photo.custom_minimum_size = Vector2(h * 0.48, h)
		photo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return photo
	var b := BodyView.new()
	b.live = false
	b.set_fighter(w, f)
	b.ref_cm = ref_cm if ref_cm > 0 else f.height_cm + 4
	b.custom_minimum_size = Vector2(h * 0.48, h)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## Os dois corpos lado a lado, na mesma escala (quem é mais alto aparece mais alto).
static func bodies(w: GameWorld, fa: Fighter, fb: Fighter, h: int) -> HBoxContainer:
	var row := UIKit.hbox(0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var ref := maxi(fa.height_cm, fb.height_cm) + 4
	for f: Fighter in [fa, fb]:
		var b := body(w, f, h, ref)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	return row


## Como o corpo dele aparece em palavras (pela ficha do físico).
static func physique_text(f: Fighter, age: int = 27) -> String:
	var lk := f.look
	var parts: Array = []
	var ms := float(lk.get("ms", 0.5))
	var bf := float(lk.get("bf", 0.15))
	var fem := f.is_female()
	if bf >= 0.32:
		parts.append("corpo cheio" if fem else "corpo pesado, de barriga")
	elif bf <= 0.12 and ms >= 0.55:
		parts.append("seca e definida" if fem else "seco e definido")
	elif bf <= 0.12:
		parts.append("magra" if fem else "magro")
	if ms >= 0.8:
		parts.append("muito forte")
	elif ms >= 0.6:
		parts.append("forte")
	elif ms < 0.35:
		parts.append("pouco músculo")
	if float(lk.get("tr", 0.0)) >= 0.6:
		parts.append("pescoço e trapézio de quem vive no clinch")
	var tt := int(lk.get("tt", 0))
	if tt > 0 or lk.has("ink"):
		var pcs := RigInk.for_face(FaceGen.features(f.face_seed, f.eth, age, lk))
		if pcs.size() > 0:
			parts.append(Fmt.plural(pcs.size(), "tatuagem", "tatuagens"))
	if lk.has("er"):
		parts.append("orelha de couve-flor")
	if lk.has("ns"):
		parts.append("nariz quebrado")
	if parts.is_empty():
		return "Físico comum para a categoria."
	var t := ", ".join(parts)
	return t.substr(0, 1).to_upper() + t.substr(1) + "."


## Encarada com a arte da disputa e retratos ancorados na base do cartaz.
static func faceoff(w: GameWorld, fa: Fighter, fb: Fighter, px: int = 150, corners: bool = true, links: bool = false, belt := false, studio := false, pose := -1) -> VBoxContainer:
	var condensed := pose >= 0 and (not UILayout.is_landscape() or UILayout.viewport.y < 800)
	var big := px >= 100 and not condensed
	# Cartaz grande só usa os bonecos quando os dois estão sem foto e a opção de boneco está ligada.
	# Com retrato oficial, ou no modo sem bonecos, os dois saem no recorte (foto ou busto).
	var portraits := studio and BoutPortrait.available(w, fa, fb)
	var dolls := not studio and UfcArt.versus() == null and px >= 200 and not AppSettings.no_rigs and not RealPhotos.show_photo(fa, w) and not RealPhotos.show_photo(fb, w)
	var box := UIKit.vbox(6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(0, px)
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ArenaArt.mount(stage, ArenaArt.Scene.TITLE if belt else (ArenaArt.Scene.DUEL if corners else ArenaArt.Scene.ARENA))
	if corners:
		ArenaArt.rail(stage, UIColors.CORNER_RED, UIColors.CORNER_BLUE)
	if portraits and pose in [0, 1]:
		preload("res://scripts/ui/components/lineup_portrait.gd").mount(stage, w, [fa, fb], pose == 1)
	elif portraits:
		BoutPortrait.mount(stage, w, fa, 0, fb.height_cm if pose == 2 else 0)
		BoutPortrait.mount(stage, w, fb, 1, fa.height_cm if pose == 2 else 0)
	elif dolls:
		# Cartaz grande (a luta da semana, a noite de luta): os dois de corpo, na guarda de cada um,
		# frente a frente e vivos, do joelho para cima, com o calção na cor do córner.
		var live := FighterStage.of(w, [fa, fb])
		live.moods = ["encarada", "encarada"]
		live.crop = 0.55
		live.cone = false
		live.gap = 4.2
		live.need_w = 9.0
		live.light_col = Color(1.0, 0.93, 0.8)
		if corners:
			for i in 2:
				var r: Rig2D = live.rigs[i]
				r.corner = UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE
		live.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.add_child(live)
	else:
		var side := roundi(px * 1.08)
		var pair: Array = []
		for i in 2:
			var p := cutout(w, fa if i == 0 else fb, side, i == 1)
			p.size = Vector2(side, side)
			stage.add_child(p)
			pair.append(p)
		# Os dois ficam perto do meio mesmo em tela larga (deitado, tablet): frente a frente.
		var place := func():
			var width := minf(stage.size.x * 0.43, px * 1.02)
			var off := minf(stage.size.x * 0.25, px * 0.86)
			for i in 2:
				(pair[i] as Control).size = Vector2(width, width)
				(pair[i] as Control).position = Vector2(stage.size.x * 0.5 + (-off if i == 0 else off) - width * 0.5, stage.size.y - width)
		stage.resized.connect(place)
		place.call()
	var vs := UIKit.label("VS", "Section" if not big else "Title")
	vs.add_theme_color_override(&"font_color", UIColors.ON_INK)
	vs.add_theme_color_override(&"font_outline_color", UIColors.INK)
	vs.add_theme_constant_override(&"outline_size", 10)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if dolls:
		# Com os dois de corpo as luvas se encontram no meio: o VS desce para a altura da cintura.
		vs.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		vs.offset_bottom = -px * 0.05
		vs.add_theme_font_size_override(&"font_size", int(px * 0.2))
	stage.add_child(vs)
	if Anim.on():
		vs.modulate.a = 0.0
		var tw := vs.create_tween()
		tw.tween_interval(0.38)
		tw.tween_property(vs, "modulate:a", 1.0, 0.12)
	box.add_child(stage)
	var names := UIKit.hbox(UITokens.S2)
	for i in 2:
		var f := fa if i == 0 else fb
		var al := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		var v := UIKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if big:
			var first := UIKit.label(f.nickname if f.nickname != "" else f.first, "Caps")
			# Nome de gente não se traduz ("Cruz", "Marco", "Mercado" também são palavras do jogo).
			first.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			first.uppercase = true
			first.horizontal_alignment = al
			first.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			if studio:
				first.add_theme_color_override(&"font_color", FightHud.corner_color(i).lightened(0.42))
			elif f.nickname != "":
				first.add_theme_color_override(&"font_color", UIColors.GOLD)
			v.add_child(first)
		var n := UIKit.label(f.short_name(), "Title" if px >= 126 else "Section")
		if condensed:
			n.add_theme_font_size_override(&"font_size", 31)
		# Nome de gente não se traduz ("Cruz", "Marco", "Mercado" também são palavras do jogo).
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		n.horizontal_alignment = al
		# Sobrenome comprido ("Vasconcelos Leite") encolhe a letra antes de cortar.
		v.add_child(UIKit.fit_font(n, 22 if px >= 126 else 20))
		var fl := UIKit.hbox(6)
		fl.alignment = BoxContainer.ALIGNMENT_BEGIN if i == 0 else BoxContainer.ALIGNMENT_END
		var fg := UIKit.flag(f.nation, 28)
		fg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var rec := UIKit.label(f.record_text() if f.is_pro() else "Estreia", "Small")
		rec.size_flags_horizontal = Control.SIZE_SHRINK_END if i else Control.SIZE_SHRINK_BEGIN
		if i == 0:
			fl.add_child(fg)
			fl.add_child(rec)
		else:
			fl.add_child(rec)
			fl.add_child(fg)
		if condensed and UILayout.is_landscape():
			fl.free()
		else:
			v.add_child(fl)
		if links:
			var link := UIKit.tap_row(v, UIManager.push.bind("fighter", {"id":f.id}))
			link.find_child("Tap", true, false).accessibility_name = f.display_name()
			link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			names.add_child(link)
		else:
			names.add_child(v)
	box.add_child(names)
	return box


static func link_portraits(row: Control, athletes: Array) -> void:
	var photos := row.find_children("*", "Portrait", true, false)
	if photos.size() != athletes.size():
		return
	for i in photos.size():
		profile_target(photos[i], athletes[i])


## A foto recebe seu próprio alvo depois de UIKit.tap_row preparar o restante
## do card. O centro continua abrindo o confronto e suas opções.
static func profile_target(photo: Control, f: Fighter) -> Control:
	var button := Button.new()
	button.name = "Profile%d" % f.id
	button.accessibility_name = I18n.t("Abrir perfil de %s") % f.display_name()
	button.tooltip_text = button.accessibility_name
	button.theme_type_variation = "RowOverlay"
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(func():
		Sfx.click()
		UIManager.close_all_modals()
		UIManager.push("fighter", {"id": f.id}))
	photo.add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return photo
