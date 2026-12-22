extends BaseScreen
## Mundo da academia: o que saiu do Início para ele caber numa dobra. Os atalhos (cinturões,
## resultados, legado, história), o assistente, a academia com o caixa, a equipe numa faixa, a
## temporada com as metas, a agenda, os prêmios, quem você segue, o Combate e as notícias.

const HATS := {"cinturao": "Cinturão", "resultado": "Resultado", "equipe": "Sua academia", "aposentadoria": "Aposentadoria",
	"marco": "Marco", "olheiro": "Olheiro", "mercado": "Mercado", "rivalidade": "Rivalidade", "premio": "Prêmios", "hall": "Hall da Fama",
	"categoria": "Categoria", "visual": "Visual", "meta": "Temporada", "apoio": "Cidade", "conquista": "Conquista",
	"noite": "A noite", "circuito": "Pelo mundo", "anuncio": "Luta marcada", "ranking": "Ranking", "baixa": "Fora da luta", "vida": "Vida", "liga": "Outras ligas", "dinheiro": "Dinheiro", "contrato": "Contrato"}


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Mundo"


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = "Semana de " + GameWorld.week_short(w.week)
	UIManager.refresh_chrome()
	var c := reset()
	var t := w.user_team()
	var mine := w.user_fighters()
	var pending := Career.pending_user_bouts(w)
	var weekly := Career.weekly_net(w)
	var scn := DashKit.scenario_card(w)
	if scn != null:
		c.add_child(scn)
	c.add_child(UIKit.menu_row("globe", "Circuito mundial", "Agenciar lutas, ver cards e cinturões", UIManager.push.bind("circuito")))
	c.add_child(DashKit.shortcuts([
		["belt", "Cinturões", func(): UIManager.push("titles")],
		["list", "Resultados", func(): UIManager.push("results")],
		["trophy", "Legado", func(): UIManager.push("legacy")],
		["book", "História", func(): UIManager.push("history")],
		["bolt", "Rivalidades", func(): UIManager.push("rivalidade")],
	]))
	var asst := _assistant(w)
	if asst != null:
		c.add_child(asst)
	c.add_child(DashKit.identity(w, t, "%s · %s" % [t.city, DataDB.nation_name(t.nation)], "Reputação", [
		[str(mine.size()), "Lutadores"], [("+" if weekly > 0.0 else "") + Fmt.money(weekly), "Fixo por semana", UIColors.RED if weekly < 0.0 else Color(0, 0, 0, 0)], [DashKit.best_rank(w, mine), "Melhor ranking", UIColors.GOLD if DashKit.best_rank(w, mine) == "Campeão" else Color(0, 0, 0, 0)]], intro_pending))
	if not mine.is_empty():
		c.add_child(_team_strip(w, mine))
	var season := SeasonKit.hub_card(w, intro_pending)
	if season != null:
		c.add_child(season)
	var agd := DashKit.agenda(w, _agenda(w, mine, pending))
	if agd != null:
		c.add_child(agd)
	OrgKit.awards_banner(w, c)
	OrgKit.followed_section(w, c)
	c.add_child(UIKit.menu_row("play", "CagePulse TV", "Lutas e especiais", UIManager.push.bind("highlights")))
	c.add_child(DashKit.combate_card(w))
	var nb := UIKit.vbox(UITokens.S1)
	DashKit.news(w, nb, HATS)
	c.add_child(nb)
	columnize(c, 0, 2)


## O assistente no Início: quem é e as duas últimas coisas que ele fez (toque abre a tela dele).
## Só aparece com alguém contratado.
func _assistant(w: GameWorld) -> Control:
	var s := Assistant.who(w)
	if s.is_empty():
		return null
	var v := UIKit.vbox(UITokens.S1)
	var h := UIKit.hbox(UITokens.S2)
	h.add_child(FightKit.staff_portrait(s, 56, w.user_team().color1))
	var tv := UIKit.vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_child(UIKit.kicker("Assistente", UIColors.GOLD))
	var n := UIKit.label(String(s["name"]), "H3")
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(n)
	h.add_child(tv)
	var on := Assistant.count_on(w)
	h.add_child(UIKit.label("%d de %d áreas" % [on, Assistant.AREAS.size()], "Caps"))
	v.add_child(h)
	for e: Dictionary in Assistant.recent(w, 2):
		v.add_child(UIKit.colored(String(e["t"]), UIColors.RED if int(e.get("k", 0)) < 0 else UIColors.TEXT, "Small", true))
	return UIKit.tap_row(v, func(): UIManager.push("assistant"))


func _agenda(w: GameWorld, mine: Array, pending: Array) -> Array:
	var items: Array = []
	for f: Fighter in mine:
		var fid := f.id
		var b := Camp.bout_of(w, f)
		if b != null and not pending.has(b):
			var opp := w.fighter(b.other(f.id))
			var ev := w.event(b.event_id)
			var what := " · cinturão" if b.title else (" · interino" if b.interim else "")
			items.append({"week": b.week, "title": "%s vs %s" % [f.short_name(), opp.short_name()], "text": "%s%s" % [ev.name if ev != null else "", what],
				"color": UIColors.GOLD if b.title or b.interim else Color(0, 0, 0, 0), "cb": func(): UIManager.push("fighter", {"id": fid, "tab": "treino"})})
			if ev != null and b.week > w.week and bool(f.camp.get("early", false)) and FightJourney.forecast(w, f, b).early:
				items.append({"week": b.week - 1, "title": I18n.t("%s viaja para %s") % [f.short_name(), ev.city],
					"text": I18n.t("Hospedagem de uma semana · %s") % Fmt.money(FightJourney.price(w, f)),
					"cb": func(): UIManager.push("fighter", {"id": fid, "tab": "treino"})})
			if Camp.starts_in(w, f) > 0:
				items.append({"week": w.week + Camp.starts_in(w, f), "title": "Começa o camp de %s" % f.short_name(), "text": "Oito semanas até a luta contra %s" % opp.short_name(),
					"cb": func(): UIManager.push("fighter", {"id": fid, "tab": "treino"})})
		if not f.injury.is_empty():
			items.append({"week": w.week + int(f.injury["weeks"]), "title": "%s volta da lesão" % f.short_name(), "text": String(f.injury["name"]),
				"cb": func(): UIManager.push("fighter", {"id": fid})})
		elif b == null and not Matchmaker.bookable(w, f):
			# Descansando: o dia em que a luta seguinte já pode ser marcada.
			var free := Matchmaker.free_from(w, f)
			items.append({"week": maxi(w.week + 1, free - Matchmaker.BOOK_AHEAD), "title": "%s pode marcar luta" % f.short_name(),
				"text": "Livre para lutar a partir de %s" % GameWorld.week_short(free), "color": UIColors.GREEN,
				"cb": func(): UIManager.push("fighter", {"id": fid})})
	for j: Dictionary in Scouting.jobs(w):
		var sf := w.fighter(int(j["id"]))
		if sf != null:
			var sid := sf.id
			items.append({"week": w.week + int(j.get("left", 1)), "title": "Relatório do olheiro", "text": "%s (%s)" % [sf.display_name(), Matchmaker.division_short(sf.division)],
				"cb": func(): UIManager.push("fighter", {"id": sid})})
	var lots := {}
	for o: Dictionary in w.offers:
		var of := w.fighter(int(o["fighter"]))
		var oo := w.fighter(int(o["opp"]))
		if of != null and oo != null and int(o["expires"]) > w.week:
			var oid := int(o["id"])
			var lot := OfferRead.siblings(w, o)
			if lot.size() >= 2:
				var sid := int(o["set"])
				if lots.has(sid):
					continue
				lots[sid] = true
				items.append({"week": int(o["expires"]), "title": "Vencem as propostas para %s" % of.short_name(), "text": Fmt.plural(lot.size(), "caminho", "caminhos"),
					"cb": func(): UIManager.push("offer_set", {"set": sid})})
				continue
			items.append({"week": int(o["expires"]), "title": "Vence a proposta para %s" % of.short_name(), "text": "Contra %s" % oo.short_name(),
				"cb": func(): UIManager.push("offer", {"id": oid})})
	var aw := DashKit.awards_week(w)
	if aw >= 0:
		items.append({"week": aw, "title": "Noite de gala de %d" % w.year(), "text": "Prêmios do ano, balanço das metas e metas novas", "color": UIColors.GOLD,
			"cb": func(): UIManager.push("season")})
	return items


func _team_strip(w: GameWorld, mine: Array) -> Control:
	var order := mine.duplicate()
	order.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		var ba := Camp.bout_of(w, a)
		var bb := Camp.bout_of(w, b)
		if (ba != null) != (bb != null):
			return ba != null
		if ba != null and ba.week != bb.week:
			return ba.week < bb.week
		return a.level() > b.level())
	var tiles: Array = []
	for f: Fighter in order:
		var fid := f.id
		var line := "Pode marcar luta"
		var col := UIColors.GREEN
		var b := Camp.bout_of(w, f)
		if not f.injury.is_empty():
			line = "Lesão · %d sem." % int(f.injury["weeks"])
			col = UIColors.RED
		elif b != null:
			line = "Luta " + DashKit.short_when(w, b.week)
			col = UIColors.TEXT
		elif int(f.dope.get("left", 0)) > 0:
			line = "Antidoping · %d sem." % int(f.dope["left"])
			col = UIColors.RED
		elif f.suspension > 0 and not Matchmaker.bookable(w, f):
			line = "Suspenso · %d sem." % f.suspension
			col = UIColors.ORANGE
		elif not Matchmaker.bookable(w, f):
			line = "Descansando"
			col = UIColors.MUTED
		var tone := Morale.tone(f)
		var tag := w.rank_text(f)
		var tcol := UIColors.GOLD if w.rank_of(f) == 0 else Color(0, 0, 0, 0)
		if tone < 0:
			tag = Morale.label(f)
			tcol = UIColors.RED if tone <= -2 else UIColors.ORANGE
		tiles.append(DashKit.fighter_tile(w, f, tag, tcol, line, col, func(): UIManager.push("fighter", {"id": fid})))
	return DashKit.strip("Equipe (%d)" % mine.size(), tiles, "Ver equipe", func(): UIManager.switch_area("team"))
