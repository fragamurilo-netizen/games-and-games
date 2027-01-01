class_name OrgKit
extends RefCounted
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
const Archive := preload("res://scripts/systems/fight_archive.gd")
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
	var photos := []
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
		photos.append(p)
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
		# Embaixo do nome: a etiqueta de vitória e quanto a luta mexeu no ranking dele (setinha).
		var res_row := UIKit.hbox(8)
		res_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i == 1:
			res_row.alignment = BoxContainer.ALIGNMENT_END
		if wid == f.id:
			res_row.add_child(AthleteKit.result_tag("V"))
		if with_result:
			var mv := AthleteKit.bout_move_tag(w, b, f.id)
			if mv != null:
				if i == 1:
					res_row.add_child(mv)
					res_row.move_child(mv, 0)
				else:
					res_row.add_child(mv)
		if res_row.get_child_count() > 0:
			tv.add_child(res_row)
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
			how = FightKit.method_line(b.result) if m == "SR" else "Empate" + ((" (%s)" % String(b.result.get("detail", ""))) if String(b.result.get("detail", "")) not in ["", "empate"] else "")
		var rnd := int(b.result.get("round", b.rounds))
		var tm := float(b.result.get("time", 300.0))
		if Bout.full_time(b.result):
			rnd = b.rounds
			tm = 300.0
		v.add_child(AthleteKit.rtm(rnd, tm, how))
		if m == "DEC" or b.result.has("ballots") or (wid < 0 and not (b.result.get("cards", []) as Array).is_empty()):
			v.add_child(UIKit.label("Juízes: %s" % FightKit.cards_text(b), "Small", true))
	var row := UIKit.tap_row(v, cb)
	FightKit.profile_target(photos[0],w.fighter(b.a))
	FightKit.profile_target(photos[1],w.fighter(b.b))
	return row


## Cartão de uma noite da liga, no jeito da lista de eventos do site: data à esquerda, nome,
## cidade e a luta principal. Os dois da principal aparecem no retrato oficial, ou no busto
## quando não há foto. A lista não monta o boneco 2D.
static func event_card(w: GameWorld, ev: FightEvent, cb: Callable) -> PanelContainer:
	# 3.42: cartão da agenda no padrão do ufc.com.br. Em cima, a faixa com os dois recortes e o
	# confronto; embaixo, onde e quando, a barra de lutas fechadas, o hype e as contas.
	var lst := Org.event_bouts(w, ev)
	var main: Bout = null
	for b: Bout in lst:
		if b.main_event:
			main = b
	var band := UIKit.ink_link(func(card: VBoxContainer): _event_body(w, ev, lst, main, card), cb, 0)
	var sb := band.get_theme_stylebox(&"panel") as StyleBoxFlat
	if sb != null:
		sb = sb.duplicate()
		sb.content_margin_left = 0
		sb.content_margin_right = 0
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		if ev.ppv:
			sb.border_width_left = 4
			sb.border_color = OrgMarks.UFC_GOLD
		band.add_theme_stylebox_override(&"panel", sb)
	return band


static func _event_body(w: GameWorld, ev: FightEvent, lst: Array, main: Bout, card: VBoxContainer) -> void:
	var top := UIKit.hbox(6)
	var day := UIKit.label(GameWorld.fight_date_text(ev.week).to_upper(), "Caps")
	day.add_theme_color_override(&"font_color", UIColors.ON_INK)
	day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	day.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(day)
	var mark := _league_mark(w, ev)
	if mark != null:
		top.add_child(mark)
	var kind := preload("res://scripts/ui/event_type_kit.gd").chip(Broadcast.night_kind(w, ev), Color("#D7B873") if ev.ppv else Color("#252A35"), Color("#211B0C") if ev.ppv else Color.WHITE)
	top.add_child(kind)
	card.add_child(preload("res://scripts/ui/components/featured_event_art.gd").art(w, ev, main, 198, top, true))
	var info := UIKit.vbox(UITokens.S1)
	if main != null and (main.title or main.interim):
		var belt := "Cinturão interino dos %s" if main.interim else "Cinturão dos %s"
		info.add_child(UIKit.colored(belt % Matchmaker.division_name(main.division, true), OrgMarks.UFC_GOLD, "Caps"))
	var where := UIKit.hbox(8)
	var city := UIKit.label("%s · %s" % [ev.city, w.weeks_from_now(ev.week)], "Meta")
	city.add_theme_color_override(&"font_color", UIColors.ON_INK)
	city.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	city.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	where.add_child(city)
	var fl := UIKit.label("%d/%d lutas" % [lst.size(), ev.slots], "Value")
	fl.add_theme_color_override(&"font_color", UIColors.ON_INK if lst.size() >= ev.slots else UIColors.ORANGE)
	where.add_child(fl)
	info.add_child(where)
	var hv := float(ev.report.get("draw", 0.0)) if ev.closed else Hype.event_value(w, ev)
	if not lst.is_empty():
		var hb := HeatBar.new()
		hb.value = hv
		hb.bar_h = 6.0
		hb.marker = false
		info.add_child(hb)
	var foot := UIKit.hbox(8)
	if not lst.is_empty():
		var ht := EventKit.hype_tag(hv, true)
		ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot.add_child(ht)
	else:
		foot.add_child(UIKit.spacer())
	if ev.closed:
		var profit := float(ev.report.get("profit", 0.0))
		foot.add_child(UIKit.colored(Fmt.money(profit), UIColors.GREEN if profit >= 0.0 else UIColors.RED, "Value"))
	else:
		var pr := Org.projection(w, ev)
		var pv := float(pr["profit"])
		var pl := UIKit.label(I18n.t("previsão") + " ", "Caps")
		pl.add_theme_color_override(&"font_color", UIColors.ON_INK_MUTED)
		pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_child(pl)
		foot.add_child(UIKit.colored(Fmt.money(pv), UIColors.GREEN if pv >= 0.0 else UIColors.RED, "Value"))
	info.add_child(foot)
	card.add_child(UIKit.margin(info, 14, 10, 14, 12))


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
	money_rows(card, r, ppv)
	return UIKit.card_panel(card)


## As contas de uma noite, linha por linha, com o resultado no pé.
static func money_rows(card: Control, r: Dictionary, ppv: bool) -> void:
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
	elif float(r.get("tv_bonus", 0.0)) < 0.0:
		card.add_child(UIKit.colored("A TV descontou %s: a noite ficou abaixo da meta de %d de hype." % [Fmt.money(-float(r["tv_bonus"])), int(TVDeal.FLOOR)], UIColors.RED, "Small", true))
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


## "Quem você acompanha": cada lutador seguido com a próxima luta ou o último resultado.
static func followed_section(w: GameWorld, c: VBoxContainer) -> void:
	var ids: Array = w.followed.filter(func(id: int) -> bool: return w.fighter(id) != null)
	var pins := Archive.saved(w)
	if ids.is_empty() and pins.is_empty():
		return
	c.add_child(UIKit.section_header("Quem você acompanha"))
	for row: Dictionary in pins.values():
		c.add_child(UIKit.menu_row("star", row.name, I18n.t("Histórico de lutas"), ArchiveRoutes.show.bind(row)))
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
