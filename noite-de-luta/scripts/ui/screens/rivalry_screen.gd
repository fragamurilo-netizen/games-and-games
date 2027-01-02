extends BaseScreen
## Rivalidades (1.68). Sem parâmetros: as rivalidades vivas do mundo, da mais quente para a mais fria, e as que marcaram
## época. Com {a, b}: a página de uma rivalidade, com o cartaz dos dois, o placar, a história capítulo a capítulo e o que
## o jogador pode fazer (botar lenha, baixar o tom, desafiar; o presidente lança o vídeo ou casa a luta).

const Series := preload("res://scripts/systems/rival_series.gd")
const Entries := preload("res://scripts/ui/components/progressive_roster.gd")
const Compare := preload("res://scripts/ui/components/athlete_compare.gd")
const Newspaper := preload("res://scripts/ui/poster/newspaper.gd")

var _filter := "todas"


func setup(p: Dictionary) -> void:
	super.setup(p)
	max_content_width = 1480
	screen_title = "Rivalidade" if p.has("a") else "Rivalidades"


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var c := reset()
	hide_footer()
	if params.has("a"):
		var fa := w.fighter(int(params["a"]))
		var fb := w.fighter(int(params["b"]))
		if fa == null or fb == null:
			c.add_child(HubKit.idle(I18n.t("Essa rivalidade não existe mais"), "noite"))
			return
		_page(w, fa, fb)
		return
	_list(c, w)


# --- Lista ------------------------------------------------------------------------------------

func _list(c: VBoxContainer, w: GameWorld) -> void:
	sections([["todas", "Todas"], ["minhas", "Da organização" if w.is_president() else "Da equipe"], ["series", "Séries"]], _filter, func(k: String):
		_filter = k
		refresh())
	var groups: Array = []
	if _filter == "series":
		groups.append(["", Series.pairs(w).map(func(it: Array) -> Array: return [it[0], it[1], "", it[2].line])])
	else:
		var near := func(it: Array) -> bool: return _filter == "todas" or _mine(w, it[0]) or _mine(w, it[1])
		groups.append(["", Rivalry.hottest(w, 20.0).filter(near).slice(0, 24).map(func(it: Array) -> Array:
			return [it[0], it[1], Rivalry.label(float(it[2]["heat"])), String(it[2].get("why", ""))])])
		groups.append(["Marcaram época", _classics(w).filter(near).slice(0, 10).map(func(it: Array) -> Array:
			return [it[0], it[1], Rivalry.end_text(String(it[2].get("end", ""))), String(it[2].get("why", ""))])])
	groups = groups.filter(func(g: Array) -> bool: return not (g[1] as Array).is_empty())
	if groups.is_empty():
		c.add_child(HubKit.idle(I18n.t("Ainda não houve revanches") if _filter == "series" else I18n.t("Nenhuma rivalidade acesa"), "noite"))
		return
	var first: Array = groups[0][1][0]
	var page := beside(_poster(w, first).open(_open.bind(first)), 0.8)
	page.add_theme_constant_override(&"separation", 0)
	for g: Array in groups:
		if String(g[0]) != "":
			page.add_child(UIKit.section_header(String(g[0])))
		# Com a coluna ao lado, a primeira também entra na lista: é por ela que o foco começa.
		var rows: Array = g[1] if look != null or g != groups[0] else (g[1] as Array).slice(1)
		if rows.is_empty():
			continue
		var list := Entries.new()
		page.add_child(list)
		list.start(scroll(), UIKit.vbox(0), rows.size(), func(into: Container, i: int): into.add_child(_row(w, rows[i])), int(get_meta(&"scroll_y", 0)))


func _mine(w: GameWorld, f: Fighter) -> bool:
	return Org.eligible(w, f) if w.is_president() else w.is_user_fighter(f)


## Rivalidades encerradas que mais esquentaram (cada par uma vez): [[Fighter, Fighter, item], ...].
func _classics(w: GameWorld) -> Array:
	var seen := {}
	var out: Array = []
	for f: Fighter in w.fighters.values():
		for it: Dictionary in f.rivals_past:
			if float(it.get("h", 0.0)) < Rivalry.NAMED:
				continue
			var o := w.fighter(int(it.get("o", -1)))
			if o == null:
				continue
			var k := Rivalry.key(f.id, o.id)
			if seen.has(k) or w.rivalries.has(k):
				continue
			seen[k] = true
			out.append([f, o, it])
	out.sort_custom(func(x: Array, y: Array) -> bool: return float(x[2].get("h", 0.0)) > float(y[2].get("h", 0.0)))
	return out


func _open(it: Array) -> void:
	UIManager.push("rivalidade", {"a": (it[0] as Fighter).id, "b": (it[1] as Fighter).id})


## Os dois, o que há entre eles, o placar e em que pé está.
func _row(w: GameWorld, it: Array) -> Control:
	var fa: Fighter = it[0]
	var fb: Fighter = it[1]
	var series := Series.read(w, fa, fb)
	var score: String = series.score if not series.history.is_empty() else ""
	var line := MessageLine.make(w, "%s vs %s" % [fa.short_name(), fb.short_name()], SeasonKit.cap(I18n.t(String(it[3]))), [fa.id, fb.id], _open.bind(it))
	line.ask(score if score != "" else I18n.t(String(it[2])), I18n.t(String(it[2])) if score != "" else "")
	if look != null:
		look.follow(line, "%d-%d" % [fa.id, fb.id], func() -> Control: return _poster(w, it).open(_open.bind(it)))
	return line


func _poster(w: GameWorld, it: Array) -> FightPoster:
	var fa: Fighter = it[0]
	var fb: Fighter = it[1]
	var what := String(it[2]) if String(it[2]) != "" else String(Series.read(w, fa, fb).title)
	var p := FightPoster.of_pair(w, fa, fb, I18n.t(what), SeasonKit.cap(I18n.t(String(it[3]))), OrgLook.top(w))
	p.custom_minimum_size.y = clampf(HubKit.free_height(true), 300.0, 760.0) if UILayout.side_by_side() else 440.0
	return p


# --- Página de uma rivalidade -------------------------------------------------------------------

func _page(w: GameWorld, fa: Fighter, fb: Fighter) -> void:
	var e := Rivalry.entry(w, fa.id, fb.id)
	var old := Rivalry.archived(fa, fb.id)
	var live := not e.is_empty()
	var past := not live and not old.is_empty()
	var series := Series.read(w, fa, fb)
	var what: String = Rivalry.label(float(e.get("heat", 0.0))) if live else ("Rivalidade encerrada" if past else String(series.title))
	if what == "":
		what = "Frente a frente"
	var why := String(e.get("why", "") if live else old.get("why", ""))
	var p := _poster(w, [fa, fb, what, why])
	var page := beside(p, 1.0)
	var facts: Array = []
	if series.history.is_empty():
		facts.append([I18n.t("Placar"), I18n.t("Ainda não se enfrentaram")])
	else:
		facts.append([I18n.t("Placar"), "%s, %s" % [series.score, String(series.line).to_lower() if String(series.line).begins_with("Vale") or String(series.line).begins_with("Revanche") else series.line]])
	if live or past:
		facts.append([I18n.t("Desde"), GameWorld.fight_date_text(int(e.get("since", w.week) if live else old.get("s", w.week)))])
	if past:
		facts.append([I18n.t("Terminou"), "%s, %s" % [I18n.t(Rivalry.end_text(String(old.get("end", "")))), GameWorld.fight_date_text(int(old.get("e", w.week)))]])
	var b := Rivalry.booked(w, fa, fb)
	if b != null:
		var ev := w.event(b.event_id)
		facts.append([String(series.next) if not series.history.is_empty() else I18n.t("Luta marcada"), "%s, %s" % [ev.name if ev != null else "", I18n.t(w.weeks_from_now(b.week))], UIColors.GOLD])
	elif not series.history.is_empty() and not fa.retired and not fb.retired:
		facts.append([I18n.t("Próximo encontro"), String(series.next)])
	page.add_child(DuelSheet.facts(facts))
	if not series.history.is_empty():
		page.add_child(PaperSheet.list(I18n.t("As lutas"), series.history.map(func(h: Dictionary) -> Control: return _bout(h, fa, fb))))
	var chapters := Rivalry.chapters(w, fa, fb)
	if not chapters.is_empty():
		page.add_child(PaperSheet.list(I18n.t("A história"), chapters.map(_chapter)))
	if series.history.is_empty() and chapters.is_empty():
		page.add_child(Compare.table(fa, fb, 2))
	else:
		page.add_child(HubKit.index([ProgrammeLine.make(I18n.t("Comparar os dois"), "", Compare.open.bind([fa, fb]))]))
	if live:
		_actions(w, fa, fb, b)


func _bout(h: Dictionary, fa: Fighter, fb: Fighter) -> Control:
	var res := String(h.get("res", ""))
	var who := fa.short_name() if res == "V" else (fb.short_name() if res == "D" else I18n.t("Empate"))
	var row := PaperRow.plain(who)
	row.under = SeasonKit.cap(FightKit.result_text_hist(h)) if res in ["V", "D"] else ""
	row.side = str(GameWorld.date_of(int(h.get("week", 0))).year)
	row.low = String(h.get("event", ""))
	return row


## O dia à esquerda e o que aconteceu ao lado, como numa cronologia impressa.
func _chapter(ch: Array) -> Control:
	var h := UIKit.hbox(14)
	var day := Newspaper.copy(GameWorld.fight_date_text(int(ch[0]), false), 20, true, UIColors.L_RED)
	day.custom_minimum_size.x = 92
	day.size_flags_horizontal = Control.SIZE_FILL
	h.add_child(day)
	var words := Newspaper.copy(String(ch[1]), 22)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(words)
	return UIKit.margin(h, 0, 6, 0, 8)


## O que o jogador pode fazer: o empresário com atleta na rivalidade, o presidente com os dois na
## organização. Um movimento a cada `Rivalry.ACT_WEEKS` semanas.
func _actions(w: GameWorld, fa: Fighter, fb: Fighter, b: Bout) -> void:
	var wait := Rivalry.act_wait(w, fa, fb)
	if w.is_president():
		if not (Org.eligible(w, fa) and Org.eligible(w, fb)):
			return
		if b != null:
			var ev := w.event(b.event_id)
			if ev == null or ev.tier != 2:
				return
			if wait > 0:
				footer().add_child(DuelSheet.warn(I18n.t("O vídeo já está rodando. Outro só daqui a %s.") % Fmt.plural(wait, "semana", "semanas")))
				return
			var t := w.user_team()
			DuelSheet.answers(footer(), [[I18n.t("Lançar o vídeo por %s") % Fmt.money(Rivalry.PROMO_COST), "PrimaryButton", func():
				Rivalry.promo(w, fa, fb)
				GameManager.save_now()
				UIManager.toast("O vídeo saiu. A luta esquentou.", UIColors.ORANGE)
				refresh()]])
			(footer().find_children("*", "Button", true, false)[-1] as Button).disabled = t == null or t.balance < Rivalry.PROMO_COST
			return
		if fa.division != fb.division:
			return
		for ev2: FightEvent in Org.upcoming_events(w):
			if ev2.week - w.week >= 2 and Org.event_bouts(w, ev2).size() < ev2.slots and Matchmaker.ready_to_book(w, fa, ev2.week - w.week) and Matchmaker.ready_to_book(w, fb, ev2.week - w.week):
				DuelSheet.answers(footer(), [[I18n.t("Casar a luta na %s") % ev2.name, "PrimaryButton", UIManager.push.bind("book", {"event": ev2.id, "a": fa.id})]])
				return
		return
	var me: Fighter = fa if w.is_user_fighter(fa) else (fb if w.is_user_fighter(fb) else null)
	if me == null:
		return
	var o: Fighter = fb if me == fa else fa
	var acts: Array = []
	if wait > 0:
		footer().add_child(DuelSheet.warn(I18n.t("%s já mexeu nessa história. De novo só daqui a %s.") % [me.short_name(), Fmt.plural(wait, "semana", "semanas")]))
	else:
		acts.append([I18n.t("Baixar o tom"), "GhostButton", func():
			Rivalry.cool(w, me, o)
			GameManager.save_now()
			UIManager.toast("%s baixou o tom." % me.short_name())
			refresh()])
		acts.append([I18n.t("Botar lenha"), "PrimaryButton", func():
			Rivalry.stoke(w, me, o)
			GameManager.save_now()
			UIManager.toast("%s provocou %s. A luta vende mais; na noite, cabeça quente." % [me.short_name(), o.short_name()], UIColors.ORANGE)
			refresh()])
	if b == null and me.bout_id < 0 and me.division == o.division and not o.retired:
		acts.insert(0, [I18n.t("Desafiar"), "InkButton", UIManager.push.bind("challenge", {"mine": me.id, "target": o.id})])
	if not acts.is_empty():
		DuelSheet.answers(footer(), acts)
