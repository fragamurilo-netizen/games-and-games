extends BaseScreen
## Início da academia: o painel da semana. Em cima, a casa (caixa com tendência, reputação e os
## números); depois a noite de luta ou a próxima luta, o que espera decisão (a caixa de entrada),
## a agenda das próximas semanas, a equipe numa faixa e as notícias. O botão fecha a semana.

const HATS := {"cinturao": "Cinturão", "resultado": "Resultado", "equipe": "Sua academia", "aposentadoria": "Aposentadoria",
	"marco": "Marco", "olheiro": "Olheiro", "mercado": "Mercado", "rivalidade": "Rivalidade", "premio": "Prêmios", "hall": "Hall da Fama",
	"categoria": "Categoria", "visual": "Visual", "meta": "Temporada", "apoio": "Cidade", "conquista": "Conquista",
	"noite": "A noite", "circuito": "Pelo mundo", "anuncio": "Luta marcada", "ranking": "Ranking", "baixa": "Fora da luta", "vida": "Vida", "contrato": "Contrato"}

func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Início"


func on_show() -> void:
	super.on_show()
	var w := world()
	if w != null:
		(func(): SeasonKit.board_event(w, refresh)).call_deferred()


func refresh() -> void:
	var w := world()
	if w == null:
		return
	TutorialKit.sync(w)
	Inbox.scan(w)
	screen_subtitle = "Semana de " + GameWorld.week_short(w.week)
	UIManager.refresh_chrome()
	var c := reset()
	var t := w.user_team()
	var mine := w.user_fighters()
	var weekly := Career.weekly_net(w)
	var best := ""
	for f: Fighter in mine:
		var r := w.rank_of(f)
		if r == 0:
			best = "Campeão"
		elif r > 0 and best != "Campeão" and (best == "" or r < int(best.trim_prefix("#"))):
			best = "#%d" % r
	# Primeiro o que a semana pede: a luta de hoje (ou a próxima), o passo do guia e o que espera
	# decisão. A casa, a equipe e o mundo vêm depois.
	var pending := Career.pending_user_bouts(w)
	for b: Bout in pending:
		c.add_child(_fight_night(w, b))
	var hero := 0
	if pending.is_empty():
		var nxt := _next_fight(w, mine)
		if nxt != null:
			c.add_child(nxt)
			hero = 1
	var guide := TutorialKit.hub_card(w, refresh)
	if guide != null:
		c.add_child(guide)
	c.add_child(InboxKit.todo_block(w, refresh))
	c.add_child(DashKit.shortcuts([
		["belt", "Cinturões", func(): UIManager.push("titles")],
		["list", "Resultados", func(): UIManager.push("results")],
		["trophy", "Legado", func(): UIManager.push("legacy")],
		["book", "História", func(): UIManager.push("history")],
	]))
	var asst := _assistant(w)
	if asst != null:
		c.add_child(asst)
	c.add_child(DashKit.identity(w, t, "%s · %s" % [t.city, DataDB.nation_name(t.nation)], "Reputação", [
		[str(mine.size()), "Lutadores"], [("+" if weekly > 0.0 else "") + Fmt.money(weekly), "Fixo por semana", UIColors.RED if weekly < 0.0 else Color(0, 0, 0, 0)], [best if best != "" else "sem", "Melhor ranking", UIColors.GOLD if best == "Campeão" else Color(0, 0, 0, 0)]], intro_pending))
	if not mine.is_empty():
		c.add_child(_team_strip(w, mine))
	var season := SeasonKit.hub_card(w, intro_pending)
	if season != null:
		c.add_child(season)
	var ag := DashKit.agenda(w, _agenda(w, mine, pending))
	if ag != null:
		c.add_child(ag)
	OrgKit.awards_banner(w, c)
	OrgKit.followed_section(w, c)
	c.add_child(DashKit.combate_card(w))
	var nb := UIKit.vbox(UITokens.S1)
	DashKit.news(w, nb, HATS)
	c.add_child(nb)
	columnize(c, 0, 2, pending.size() + hero)
	SeasonKit.celebrate(w)
	var foot := footer()
	if pending.is_empty():
		# Semana sem luta: fechar uma, ou adiantar até aparecer algo para decidir. (Com o guia dos
		# primeiros passos na tela fica só o botão de uma semana.)
		var adv := UIKit.button("Avançar semana", "PrimaryButton", func(): DashKit.close_week(self, false), "fast")
		if guide != null:
			foot.add_child(adv)
		else:
			var arow := UIKit.hbox(UITokens.S2)
			var skip := UIKit.button("Adiantar", "GhostButton", func(): DashKit.close_week(self, true), "skip")
			skip.custom_minimum_size.y = 76
			skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			skip.size_flags_stretch_ratio = 0.6
			arow.add_child(skip)
			adv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			arow.add_child(adv)
			foot.add_child(arow)
	elif Assistant.on(w, "lutas"):
		# Córner com o assistente: a semana fecha e ele leva a luta; dá para ir assistir mesmo assim.
		var b1: Bout = pending[0]
		var row1 := UIKit.hbox(UITokens.S2)
		var watch := UIKit.button("Ir para a luta", "GhostButton", func(): UIManager.push("fight_plan", {"bout": b1.id}))
		watch.custom_minimum_size.y = 76
		watch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		watch.size_flags_stretch_ratio = 0.8
		row1.add_child(watch)
		var adv1 := UIKit.button("Avançar semana", "PrimaryButton", func(): DashKit.close_week(self, false), "fast")
		adv1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row1.add_child(adv1)
		foot.add_child(row1)
	else:
		# Luta da casa nesta semana: assistir (com o plano) ou resolver na hora. Sem botão travado.
		var b0: Bout = pending[0]
		var row := UIKit.hbox(UITokens.S2)
		var sim := UIKit.button("Simular", "GhostButton", func(): _simulate(b0))
		sim.custom_minimum_size.y = 76
		sim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sim.size_flags_stretch_ratio = 0.6
		row.add_child(sim)
		var go := UIKit.button("Ir para a luta", "PrimaryButton", func(): UIManager.push("fight_plan", {"bout": b0.id}))
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(go)
		foot.add_child(row)
	# A equipe e os campeões ficam prontos em segundo plano: abrir Equipe e Rankings não espera.
	Portraits.prewarm(w, mine)
	var champs: Array = []
	for div: String in w.champions:
		champs.append(w.fighter(int(w.champions[div])))
	Portraits.prewarm(w, champs)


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


## Resolve a luta na hora, com o plano do técnico, e mostra o resultado.
func _simulate(b: Bout) -> void:
	var w := world()
	if b == null or b.status != "marcada":
		refresh()
		return
	var side := 0 if w.is_user_fighter(w.fighter(b.a)) else 1
	var me := w.fighter(b.a if side == 0 else b.b)
	var opp := w.fighter(b.b if side == 0 else b.a)
	var e := Career.engine_for(w, b, true)
	e.set_plan(side, FightPlan.suggest(me, opp))
	var res := e.run_all()
	Career.resolve(w, b, res, e)
	FightScreen.keep_log(b, e)
	GameManager.save_now()
	UIManager.push("fight", {"bout": b.id, "fresh": true})


func _fight_night(w: GameWorld, b: Bout) -> Control:
	return UIKit.ink_card(func(card: VBoxContainer): _fight_night_body(w, b, card), UITokens.S1)


func _fight_night_body(w: GameWorld, b: Bout, card: VBoxContainer) -> void:
	var ev := w.event(b.event_id)
	var head := UIKit.hbox(8)
	var k := UIKit.kicker("Noite de luta")
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(k)
	if b.title or b.interim:
		head.add_child(UIKit.pill("Cinturão" if b.title else "Interino", UIColors.GOLD))
	head.add_child(UIKit.pill("Hoje", UIColors.RED))
	card.add_child(head)
	var t := UIKit.label(ev.name, "Title")
	t.uppercase = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(t)
	card.add_child(UIKit.label("%s · %s · %s" % [GameWorld.fight_date_text(b.week), ev.city, Matchmaker.division_short(b.division)], "Small"))
	card.add_child(UIKit.gap(4))
	card.add_child(FightKit.faceoff(w, w.fighter(b.a), w.fighter(b.b), 210))
	# A coletiva da semana da luta: o adversário fala, o seu lutador responde (Press).
	var press := PressKit.presser_block(w, b, refresh)
	if press != null:
		card.add_child(UIKit.gap(4))
		card.add_child(press)


## Sem luta nesta semana: a próxima da equipe, com a contagem e o camp.
func _next_fight(w: GameWorld, mine: Array) -> Control:
	var best: Bout = null
	var who: Fighter = null
	for f: Fighter in mine:
		var b := Camp.bout_of(w, f)
		if b != null and b.week > w.week and (best == null or b.week < best.week):
			best = b
			who = f
	if best == null:
		return null
	var ev := w.event(best.event_id)
	var left := best.week - w.week
	var p := UIKit.ink_card(func(card: VBoxContainer): _next_fight_body(w, best, who, ev, left, card), UITokens.S1)
	var fid := who.id
	var tap := Button.new()
	tap.theme_type_variation = "RowOverlay"
	tap.pressed.connect(func():
		Sfx.click()
		UIManager.push("fighter", {"id": fid, "tab": "treino"}))
	UIKit.attach_row_overlay(p, tap)
	return p


func _next_fight_body(w: GameWorld, best: Bout, who: Fighter, ev: FightEvent, left: int, card: VBoxContainer) -> void:
	var head := UIKit.hbox(8)
	var el := UIKit.kicker("Próxima luta")
	el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(el)
	if best.title or best.interim:
		head.add_child(UIKit.pill("Cinturão" if best.title else "Interino", UIColors.GOLD))
	head.add_child(UIKit.pill("Faltam %s" % Fmt.plural(left, "semana", "semanas"), UIColors.BLUE))
	card.add_child(head)
	if ev != null:
		var en := UIKit.label(ev.name, "Section")
		en.uppercase = true
		en.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		card.add_child(en)
	var info := UIKit.label("%s · %s" % [GameWorld.fight_date_text(best.week, false), ev.city if ev != null else ""], "Small")
	info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(info)
	card.add_child(UIKit.gap(2))
	card.add_child(FightKit.faceoff(w, w.fighter(best.a), w.fighter(best.b), 130))
	if Camp.in_window(w, who) or float(who.camp.get("pts", 0.0)) > 0.0:
		var pts := float(Camp.ensure(w, who).get("pts", 0.0))
		var row := UIKit.hbox(UITokens.S2)
		row.add_child(UIKit.label("Camp", "Caps"))
		var bar := UIKit.bar(0.0, 100.0, UIColors.ACCENT, 8)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Anim.grow(bar, "value", pts, 0.4, 0.05)
		row.add_child(bar)
		row.add_child(UIKit.label("%d%% · %s" % [int(round(pts)), Camp.label(pts).to_lower()], "Caps"))
		card.add_child(row)
	elif Camp.starts_in(w, who) > 0:
		var cl := UIKit.label("O camp de %s começa em %s." % [who.short_name(), Fmt.plural(Camp.starts_in(w, who), "semana", "semanas")], "Small")
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(cl)


func _agenda(w: GameWorld, mine: Array, pending: Array) -> Array:
	var items: Array = []
	for f: Fighter in mine:
		var fid := f.id
		var b := Camp.bout_of(w, f)
		if b != null and not pending.has(b):
			var opp := w.fighter(b.other(f.id))
			var ev := w.event(b.event_id)
			var what := " · cinturão" if b.title else (" · interino" if b.interim else "")
			items.append({"week": b.week, "title": "%s × %s" % [f.short_name(), opp.short_name()], "text": "%s%s" % [ev.name if ev != null else "", what],
				"color": UIColors.GOLD if b.title or b.interim else Color(0, 0, 0, 0), "cb": func(): UIManager.push("fighter", {"id": fid, "tab": "treino"})})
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
	for o: Dictionary in w.offers:
		var of := w.fighter(int(o["fighter"]))
		var oo := w.fighter(int(o["opp"]))
		if of != null and oo != null and int(o["expires"]) > w.week:
			var oid := int(o["id"])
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
