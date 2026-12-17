class_name OrgKit
extends RefCounted
## Peças das telas do presidente e do "fã que acompanha o mundo": o duelo (corner vermelho ×
## corner azul), o cartão de uma noite da liga, as contas da noite e a lista de quem o jogador
## segue. Seguem o DESIGN.md: vermelho e azul só dentro da luta, ouro só para cinturão.


## Duelo: categoria e rounds em cima; os dois lutadores frente a frente; o resultado embaixo.
## `hype` (0 a 100) mostra o termômetro da luta; `show_slot` = false quando a tela já diz o lugar
## dela no card (blocos de luta principal, co-principal...).
static func bout_row(w: GameWorld, b: Bout, cb: Callable = Callable(), with_result: bool = true, hype: float = -1.0, show_slot: bool = true) -> PanelContainer:
	var v := UIKit.vbox(6)
	var cap := UIKit.hbox(8)
	var parts: Array = []
	if b.main_event and show_slot:
		parts.append("Luta principal")
	parts.append(Matchmaker.division_short(b.division))
	parts.append("%d rounds" % b.rounds)
	var rk := EventKit.rematch_text(w, b)
	if rk != "":
		parts.append(rk)
	var cl := UIKit.label(" · ".join(parts), "Caps")
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cap.add_child(cl)
	if not (b.weigh.get("missed", []) as Array).is_empty():
		cap.add_child(UIKit.colored("Peso combinado", UIColors.MUTED, "Caps"))
	if hype >= 0.0:
		cap.add_child(EventKit.hype_tag(hype))
	var tag := EventKit.bout_tag(w, b)
	if String(tag[0]) != "":
		cap.add_child(UIKit.colored(String(tag[0]), tag[1], "Caps"))
	v.add_child(cap)
	var h := UIKit.hbox(UITokens.S1)
	var wid := int(b.result.get("winner_id", -1)) if b.status == "feita" else -2
	for i in 2:
		var f := w.fighter(b.a if i == 0 else b.b)
		var side := UIKit.hbox(8)
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bar := ColorRect.new()
		bar.color = UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE
		bar.custom_minimum_size = Vector2(4, 56)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var p := FightKit.portrait(w, f, 56)
		var tv := UIKit.vbox(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var n := UIKit.label(f.short_name(), "H3")
		# Nome de gente não se traduz ("Cruz", "Marco", "Mercado" também são palavras do jogo).
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var sub := UIKit.label("%s · %s" % [w.rank_text(f), f.record_text()], "Small")
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if w.rank_of(f) == 0:
			sub.add_theme_color_override(&"font_color", UIColors.GOLD)
		if wid >= 0 and wid != f.id:
			n.add_theme_color_override(&"font_color", UIColors.MUTED)
		# O nome com a bandeira, como nas fichas de evento dos sites.
		var nr := UIKit.hbox(6)
		var fl := UIKit.flag(f.nation, 22)
		fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i == 1:
			nr.add_child(n)
			nr.add_child(fl)
		else:
			nr.add_child(fl)
			nr.add_child(n)
		tv.add_child(nr)
		tv.add_child(sub)
		if wid == f.id:
			var tg := AthleteKit.result_tag("V")
			if i == 1:
				tg.size_flags_horizontal = Control.SIZE_SHRINK_END
			tv.add_child(tg)
		if i == 1:
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			side.add_child(tv)
			side.add_child(p)
			side.add_child(bar)
		else:
			side.add_child(bar)
			side.add_child(p)
			side.add_child(tv)
		h.add_child(side)
		if i == 0:
			var vs := UIKit.label("VS", "Section")
			vs.add_theme_color_override(&"font_color", UIColors.L_RED)
			vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(vs)
	v.add_child(h)
	if with_result and b.status == "feita":
		# Round · tempo · método, e os cartões dos juízes quando foi para a decisão.
		var m := String(b.result.get("method", ""))
		var how := AthleteKit.method_text(String(b.result.get("detail", "")), m)
		if wid < 0:
			how = "Empate" + ((" (%s)" % String(b.result.get("detail", ""))) if String(b.result.get("detail", "")) not in ["", "empate"] else "")
		var rnd := int(b.result.get("round", b.rounds))
		var tm := float(b.result.get("time", 300.0))
		if m in ["DEC", "EMP"] or wid < 0:
			rnd = b.rounds
			tm = 300.0
		v.add_child(AthleteKit.rtm(rnd, tm, how))
		if m == "DEC" or b.result.has("ballots") or (wid < 0 and not (b.result.get("cards", []) as Array).is_empty()):
			v.add_child(UIKit.label("Juízes: %s" % FightKit.cards_text(b), "Small", true))
	var row := UIKit.tap_row(v, cb)
	return row


## Cartão de uma noite da liga, no jeito da lista de eventos do site: data à esquerda, nome,
## cidade e a luta principal. Os dois da principal aparecem no retrato oficial, ou no busto
## quando não há foto. A lista não monta o boneco 2D.
static func event_card(w: GameWorld, ev: FightEvent, cb: Callable) -> PanelContainer:
	var card := UIKit.card("CardHighlight" if ev.ppv else "Card", UITokens.S2)
	var head := UIKit.hbox(12)
	head.add_child(UIKit.date_block(ev.week, false, _league_accent(w, ev)))
	var col := UIKit.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_row := UIKit.hbox(8)
	var t := UIKit.label(ev.name, "Section")
	t.uppercase = true
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_row.add_child(UIKit.fit_font(t, 16))
	var mark := _league_mark(w, ev)
	if mark != null:
		title_row.add_child(mark)
	title_row.add_child(UIKit.colored("Evento numerado" if ev.ppv else "Fight Night", UIColors.GOLD if ev.ppv else UIColors.MUTED, "Caps"))
	col.add_child(title_row)
	var lst := Org.event_bouts(w, ev)
	col.add_child(UIKit.label("%s · %s" % [ev.city, w.weeks_from_now(ev.week)], "Small"))
	var main: Bout = null
	for b: Bout in lst:
		if b.main_event:
			main = b
	if main != null and w.fighter(main.a) != null and w.fighter(main.b) != null:
		var fa := w.fighter(main.a)
		var fb := w.fighter(main.b)
		var heads := UIKit.hbox(10)
		heads.alignment = BoxContainer.ALIGNMENT_CENTER
		heads.add_child(FightKit.portrait(w, fa, 64))
		var vs_head := UIKit.label("VS", "Caps")
		vs_head.add_theme_color_override(&"font_color", UIColors.L_RED)
		vs_head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		heads.add_child(vs_head)
		heads.add_child(FightKit.portrait(w, fb, 64))
		col.add_child(heads)
		var line := UIKit.hbox(6)
		var na := UIKit.label(fa.short_name(), "H3")
		na.uppercase = true
		na.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		na.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		na.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		na.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var vb := UIKit.label("VS", "Caps")
		vb.add_theme_color_override(&"font_color", UIColors.L_RED)
		vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var nb := UIKit.label(fb.short_name(), "H3")
		nb.uppercase = true
		nb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.add_child(na)
		line.add_child(vb)
		line.add_child(nb)
		col.add_child(line)
		var recs := UIKit.label("%s   ·   %s" % [fa.record_text(), fb.record_text()], "Small")
		recs.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(recs)
		if main.title:
			col.add_child(UIKit.colored("Valendo o cinturão dos %s" % Matchmaker.division_name(main.division, true), UIColors.GOLD, "Small"))
		elif main.interim:
			col.add_child(UIKit.colored("Valendo o cinturão interino dos %s" % Matchmaker.division_name(main.division, true), UIColors.GOLD, "Small"))
	else:
		col.add_child(UIKit.colored("Sem luta principal", UIColors.ORANGE, "H3"))
	head.add_child(col)
	card.add_child(head)
	var hv := float(ev.report.get("draw", 0.0)) if ev.closed else Hype.event_value(w, ev)
	if not lst.is_empty():
		var hb := HeatBar.new()
		hb.value = hv
		hb.bar_h = 8.0
		hb.marker = false
		card.add_child(hb)
	var fill := UIKit.hbox(8)
	var fl := UIKit.label("%d de %d lutas" % [lst.size(), ev.slots], "Small")
	fill.add_child(fl)
	var ht := EventKit.hype_tag(hv, true)
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not lst.is_empty():
		fill.add_child(ht)
	else:
		fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if ev.closed:
		var profit := float(ev.report.get("profit", 0.0))
		fill.add_child(UIKit.colored(Fmt.money(profit), UIColors.GREEN if profit >= 0.0 else UIColors.RED, "H3"))
	else:
		var pr := Org.projection(w, ev)
		fill.add_child(UIKit.label("previsão " + Fmt.money(float(pr["profit"])), "Small"))
	card.add_child(fill)
	var row := UIKit.tap_row(UIKit.card_panel(card), cb, "PanelContainer")
	return row


## Contas da noite (projeção antes, fechamento depois).
static func shop_lines(card: VBoxContainer, store: Dictionary, projected := false) -> void:
	if store.mode == "license":
		card.add_child(UIKit.kv("Licença da loja", Fmt.money(store.gross), UIColors.GREEN))
		return
	card.add_child(UIKit.kv("Peças previstas" if projected else "Peças vendidas", "%s de %s" % [Fmt.thousands(int(store.sold)), Fmt.thousands(int(store.stock))]))
	card.add_child(UIKit.kv("Vendas da loja", Fmt.money(store.gross), UIColors.GREEN))
	card.add_child(UIKit.kv("Lote e montagem", Fmt.money(float(store.share) - float(store.cost)), UIColors.RED))
	card.add_child(UIKit.kv("Taxa da arena", Fmt.money(-float(store.share)), UIColors.RED))


static func money_card(r: Dictionary, title: String, ppv: bool) -> PanelContainer:
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label(title, "Section"))
	card.add_child(UIKit.kv("Público", "%s de %s lugares" % [Fmt.thousands(int(r.get("crowd", 0))), Fmt.thousands(int(r.get("capacity", 0)))]))
	if r.has("ticket"):
		card.add_child(UIKit.kv("Ingresso médio", Fmt.money(float(r["ticket"]))))
	card.add_child(UIKit.kv("Bilheteria", Fmt.money(float(r.get("gate", 0.0))), UIColors.GREEN))
	if ppv:
		if bool(r.get("ppv_in_deal", false)):
			card.add_child(UIKit.kv("Pay-per-view", "dentro do contrato de TV"))
		else:
			card.add_child(UIKit.kv("Pay-per-view (%s compras)" % Fmt.thousands(int(r.get("ppv_buys", 0))), Fmt.money(float(r.get("ppv", 0.0))), UIColors.GREEN))
	card.add_child(UIKit.kv("Direitos de TV", Fmt.money(float(r.get("tv", 0.0))), UIColors.GREEN))
	if float(r.get("tv_bonus", 0.0)) > 0.0:
		card.add_child(UIKit.label("Inclui %s de bônus de audiência (noite acima de %d de hype)." % [Fmt.money(float(r["tv_bonus"])), int(TVDeal.BONUS_HYPE)], "Small", true))
	if int(r.get("viewers", 0)) > 0:
		card.add_child(UIKit.kv("Audiência", "%s mi de pessoas" % Fmt.dec(float(r["viewers"]) / 1000000.0, 1)))
	card.add_child(UIKit.kv("Patrocínio", Fmt.money(float(r.get("sponsors", 0.0))), UIColors.GREEN))
	if float(r.get("host_fee", 0.0)) > 0.0:
		card.add_child(UIKit.kv("Acordo de sede", Fmt.money(float(r.host_fee)), UIColors.GREEN))
	if r.has("retail"):
		shop_lines(card, r.retail, r.has("bonuses"))
	card.add_child(UIKit.kv("Bolsas", Fmt.money(-float(r.get("purses", 0.0))), UIColors.RED))
	card.add_child(UIKit.kv("Produção e arena", Fmt.money(-float(r.get("production", 0.0))), UIColors.RED))
	var bonus := float(r.get("bonus", r.get("bonuses", 0.0)))
	card.add_child(UIKit.kv("Bônus da noite", Fmt.money(-bonus), UIColors.RED))
	card.add_child(UIKit.separator())
	var profit := float(r.get("profit", 0.0))
	card.add_child(UIKit.kv("Resultado", Fmt.money(profit), UIColors.GREEN if profit >= 0.0 else UIColors.RED))
	return UIKit.card_panel(card)


## "Quem você acompanha": cada lutador seguido com a próxima luta ou o último resultado.
static func followed_section(w: GameWorld, c: VBoxContainer) -> void:
	var ids: Array = w.followed.filter(func(id: int) -> bool: return w.fighter(id) != null)
	if ids.is_empty():
		return
	c.add_child(UIKit.section_header("Quem você acompanha"))
	for id: int in ids:
		var f := w.fighter(id)
		var line := ""
		var col := Color(0, 0, 0, 0)
		var b := w.bout(f.bout_id)
		if f.retired:
			line = "Aposentado · " + f.record_text()
		elif b != null and b.status == "marcada":
			var ev := w.event(b.event_id)
			line = "contra %s · %s, %s" % [w.fighter(b.other(f.id)).short_name(), ev.name if ev != null else "", w.weeks_from_now(b.week)]
			col = UIColors.ACCENT
		elif not f.history.is_empty():
			var h: Dictionary = f.history.back()
			var res := String(h.get("res", ""))
			line = "%s contra %s (%s) · %s" % [{"V": "Venceu", "D": "Perdeu", "E": "Empatou"}.get(res, res), String(h.get("opp_name", "")), String(h.get("detail", "")), w.weeks_from_now(int(h.get("week", w.week)))]
			col = UIColors.GREEN if res == "V" else (UIColors.RED if res == "D" else Color(0, 0, 0, 0))
		else:
			line = "Sem luta marcada · " + f.record_text()
		c.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": id}), line, col))


## Nas primeiras semanas do ano: os prêmios do ano que passou, com o vencedor principal.
static func awards_banner(w: GameWorld, c: VBoxContainer) -> void:
	if w.awards.is_empty():
		return
	var a: Dictionary = w.awards.back()
	var y := int(a["year"])
	if y != w.year() - 1 or w.week - _first_week_of(y + 1) > 5:
		return
	var card := UIKit.card("CardHighlight", UITokens.S2)
	var head := UIKit.hbox(8)
	head.add_child(UIKit.icon_rect("trophy", 26, UIColors.GOLD))
	var t := UIKit.colored("Prêmios de %d" % y, UIColors.GOLD, "Section")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	card.add_child(head)
	var shown := 0
	for it: Dictionary in a["items"]:
		if it.has("a") or shown >= 2:
			continue
		var f := w.fighter(int(it.get("id", -1)))
		if f == null:
			continue
		var fid := f.id
		card.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), String(it["title"]), UIColors.GOLD))
		shown += 1
	var hof: Array = w.hall.filter(func(h: Dictionary) -> bool: return int(h["year"]) == y)
	if not hof.is_empty():
		card.add_child(UIKit.label("Hall da Fama: " + ", ".join(hof.map(func(h: Dictionary) -> String: return String(h["name"]))), "Small", true))
	var go := UIKit.button("Ver todos os prêmios", "GhostButton", func(): UIManager.push("legacy"))
	card.add_child(go)
	c.add_child(UIKit.card_panel(card))


## Logo oficial da casa no cartão da noite, pequeno, sem moldura. Sem arquivo, o cartão segue só com a cor.
static func _league_mark(w: GameWorld, ev: FightEvent) -> Control:
	var ident := Promotions.identity(w, ev)
	if ident.is_empty():
		return null
	var tex: Texture2D = null
	var org := RealOrgs.of(ident)
	if not org.is_empty():
		var pair := RealOrgs.logo_on(org, UIColors.INK if UIColors.light else UIColors.SURFACE)
		if not pair.is_empty():
			tex = pair[0]
	elif String(ident.get("key", "")) == "ufc":
		tex = OrgMarks.ufc(not UIColors.light)
	if tex == null:
		return null
	var r := TextureRect.new()
	r.texture = tex
	r.custom_minimum_size = Vector2(36, 22)
	r.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Cor de destaque da casa na noite. Sem ficha, fica o vermelho do site.
static func _league_accent(w: GameWorld, ev: FightEvent) -> Color:
	var ident := Promotions.identity(w, ev)
	if ident.is_empty():
		return UIColors.L_RED
	ident = RealOrgs.dress(ident.duplicate(true))
	var c: Variant = ident.get("c1", UIColors.L_RED)
	return c if c is Color else UIColors.L_RED


static func _first_week_of(year: int) -> int:
	var wk := 0
	while int(GameWorld.date_of(wk)["year"]) < year:
		wk += 52 if int(GameWorld.date_of(wk + 52)["year"]) < year else 1
	return wk
