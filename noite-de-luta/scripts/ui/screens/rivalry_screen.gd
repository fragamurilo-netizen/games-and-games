extends BaseScreen
## Rivalidades (1.68). Sem parâmetros: as rivalidades vivas do mundo, da mais quente para a mais
## fria, e as que marcaram época. Com {a, b}: a página de uma rivalidade, com a encarada, o
## termômetro, o confronto direto, a história dos dois capítulo a capítulo e o que o jogador
## pode fazer (botar lenha, baixar o tom, desafiar; o presidente lança o vídeo ou casa a luta).

const Series := preload("res://scripts/systems/rival_series.gd")
var _limit := 24
var _filter := "todas"


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Rivalidade" if p.has("a") else "Rivalidades"


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var c := reset()
	if params.has("a"):
		var fa := w.fighter(int(params["a"]))
		var fb := w.fighter(int(params["b"]))
		if fa == null or fb == null:
			c.add_child(UIKit.state_block("empty", "Essa rivalidade não existe mais"))
			return
		screen_subtitle = Matchmaker.division_short(fa.division) if fa.division == fb.division else ""
		UIManager.refresh_chrome()
		_page(c, w, fa, fb)
		return
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	_list(c, w)


# --- Lista ------------------------------------------------------------------------------------

func _list(c: VBoxContainer, w: GameWorld) -> void:
	var pres := w.is_president()
	c.add_child(UIKit.segment([["todas", "Todas"], ["minhas", "Da organização" if pres else "Da equipe"], ["series", "Séries"]], _filter, func(k: String):
		_filter = k
		refresh()))
	if _filter == "series":
		var pairs := Series.pairs(w)
		var card := UIKit.card("Card", UITokens.S1)
		var head := UIKit.section_header(I18n.t("Confrontos diretos"))
		var fighters := []
		for pair: Array in pairs.slice(0, _limit):
			fighters.append_array([pair[0], pair[1]])
		Portrait.add_group_button(head, w, fighters)
		card.add_child(head)
		for pair: Array in pairs.slice(0, _limit):
			var data: Dictionary = pair[2]
			card.add_child(_row(w, pair[0], pair[1], 0, data.line, "series", UIColors.GOLD))
		if pairs.is_empty():
			card.add_child(UIKit.label(I18n.t("Ainda não houve revanches."), "Small"))
		if pairs.size() > _limit:
			card.add_child(UIKit.button("Ver mais", "GhostButton", func():
				_limit += 24
				refresh()))
		c.add_child(UIKit.card_panel(card))
		return
	var live: Array = Rivalry.hottest(w, 20.0)
	if _filter == "minhas":
		live = live.filter(func(it: Array) -> bool: return _mine(w, it[0]) or _mine(w, it[1]))
	if live.is_empty():
		c.add_child(UIKit.state_block("empty", "Nenhuma rivalidade acesa", "Provocação, briga na coletiva e luta apertada acendem a próxima."))
	else:
		var card := UIKit.card("Card", UITokens.S1)
		card.add_child(UIKit.label("Acesas agora", "Section"))
		for it: Array in live.slice(0, 24):
			card.add_child(_row(w, it[0], it[1], float(it[2]["heat"]), String(it[2].get("why", "")), "", UIColors.ORANGE))
		c.add_child(UIKit.card_panel(card))
	var gone := _classics(w)
	if _filter == "minhas":
		gone = gone.filter(func(it: Array) -> bool: return _mine(w, it[0]) or _mine(w, it[1]))
	if not gone.is_empty():
		var card2 := UIKit.card("Card", UITokens.S1)
		card2.add_child(UIKit.label("Marcaram época", "Section"))
		for it: Array in gone.slice(0, 10):
			var item: Dictionary = it[2]
			card2.add_child(_row(w, it[0], it[1], float(item.get("h", 0.0)), String(item.get("why", "")), Rivalry.end_text(String(item.get("end", ""))), UIColors.MUTED))
		c.add_child(UIKit.card_panel(card2))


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


func _row(w: GameWorld, fa: Fighter, fb: Fighter, heat: float, why: String, ended: String, col: Color) -> Control:
	var h := UIKit.hbox(UITokens.S1)
	var pics := UIKit.hbox(-14)
	pics.add_child(FightKit.portrait(w, fa, 56, FightKit.tone_of(w, fa)))
	pics.add_child(FightKit.portrait(w, fb, 56, FightKit.tone_of(w, fb)))
	pics.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pics)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var n := UIKit.label("%s vs %s" % [fa.short_name(), fb.short_name()], "H3")
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(n)
	var series := Series.read(w, fa, fb)
	var caption := "%s · %s" % [Rivalry.label(heat), why if why != "" else "eles têm história"]
	if series.history.size() >= 2:
		caption = "%s · %s" % [series.title, series.score]
	var l := UIKit.colored(caption, UIColors.ink(col), "Small")
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(l)
	var sub := Matchmaker.division_short(fa.division)
	if not series.history.is_empty():
		sub = series.line if series.history.size() >= 2 else "%s · %s" % [series.score, series.title]
	if ended != "" and ended != "series":
		sub += " · " + ended
	var s2 := UIKit.label(sub, "Small")
	s2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(s2)
	h.add_child(v)
	if ended == "":
		var bar := UIKit.bar(heat, 100.0, UIColors.ORANGE, 8)
		bar.custom_minimum_size.x = 64
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(bar)
	var aid := fa.id
	var bid := fb.id
	var row := UIKit.tap_row(h, func(): UIManager.push("rivalidade", {"a": aid, "b": bid}))
	row.custom_minimum_size.y = 84
	return row


# --- Página de uma rivalidade -------------------------------------------------------------------

func _page(c: VBoxContainer, w: GameWorld, fa: Fighter, fb: Fighter) -> void:
	var e := Rivalry.entry(w, fa.id, fb.id)
	var old := Rivalry.archived(fa, fb.id)
	var live := not e.is_empty()
	var heat := float(e.get("heat", 0.0)) if live else float(old.get("h", 0.0))
	var top := UIKit.card("CardHighlight", UITokens.S2)
	top.add_child(FightKit.faceoff(w, fa, fb, 130, false))
	var series := Series.read(w, fa, fb)
	var archive_only := not live and old.is_empty()
	var lv := UIKit.colored(Rivalry.label(heat) if live else ("Confronto direto" if archive_only else "Rivalidade encerrada"), UIColors.ORANGE if live else UIColors.MUTED, "H3")
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(lv)
	if live:
		top.add_child(UIKit.bar(heat, 100.0, UIColors.ORANGE, 12))
	var why := String(e.get("why", "") if live else old.get("why", ""))
	var since := int(e.get("since", w.week) if live else old.get("s", w.week))
	var head := "Desde %s" % GameWorld.fight_date_text(since)
	if why != "":
		head += " · " + why
	var hl := UIKit.label(head, "Small", true)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not archive_only:
		top.add_child(hl)
	else:
		hl.free()
	if not live and not old.is_empty():
		var en := UIKit.label("Terminou: %s, %s." % [Rivalry.end_text(String(old.get("end", ""))), GameWorld.fight_date_text(int(old.get("e", w.week)))], "Small", true)
		en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		top.add_child(en)
	c.add_child(UIKit.card_panel(top))
	# Confronto direto e a próxima luta.
	var duel := UIKit.card("Card", UITokens.S1)
	duel.add_child(UIKit.label("Frente a frente", "Section"))
	var r := [series.wins, series.losses, series.draws]
	if int(r[0]) + int(r[1]) + int(r[2]) == 0:
		duel.add_child(UIKit.label("Ainda não se enfrentaram. Por enquanto é só conversa.", "Small", true))
	else:
		var score := "%s %d × %d %s" % [fa.short_name(), int(r[0]), int(r[1]), fb.short_name()]
		if int(r[2]) > 0:
			score += " · " + Fmt.plural(int(r[2]), "empate", "empates")
		duel.add_child(UIKit.colored(series.title, UIColors.ORANGE, "Caps", true))
		duel.add_child(UIKit.label(score, "H3", true))
		duel.add_child(UIKit.label(series.line, "Small", true))
		if Rivalry.booked(w, fa, fb) == null and not fa.retired and not fb.retired:
			duel.add_child(UIKit.label(I18n.t("Próximo encontro · %s") % series.next, "Small"))
		for hst: Dictionary in series.history:
			var res := String(hst.get("res", ""))
			var who := fa.short_name() if res == "V" else (fb.short_name() if res == "D" else "Empate")
			var fv := UIKit.vbox(0)
			fv.add_child(UIKit.label("%s · %s" % [GameWorld.fight_date_text(int(hst.get("week", 0))), String(hst.get("event", ""))], "Caps"))
			fv.add_child(UIKit.label("%s venceu por %s" % [who, FightKit.result_text_hist(hst)] if res != "E" else "Empate", "", true))
			duel.add_child(fv)
	var b := Rivalry.booked(w, fa, fb)
	if b != null:
		var ev := w.event(b.event_id)
		var kind := String(series.next)
		duel.add_child(UIKit.colored("%s marcada: %s, %s." % [kind if kind != "" else "Luta", ev.name if ev != null else "", w.weeks_from_now(b.week)], UIColors.GOLD, "Small", true))
	c.add_child(UIKit.card_panel(duel))
	# A história, capítulo a capítulo.
	var chs := Rivalry.chapters(w, fa, fb)
	if not chs.is_empty():
		var story := UIKit.card("Card", UITokens.S1)
		story.add_child(UIKit.label("A história", "Section"))
		for ch: Array in chs:
			var v := UIKit.vbox(0)
			v.add_child(UIKit.label(GameWorld.fight_date_text(int(ch[0])), "Caps"))
			v.add_child(UIKit.label(String(ch[1]), "", true))
			story.add_child(v)
		c.add_child(UIKit.card_panel(story))
	columnize(c, 1, 2)
	if live:
		_actions(w, fa, fb, b)
	else:
		hide_footer()


## O que o jogador pode fazer: o empresário com atleta na rivalidade, o presidente com os dois na
## organização. Um movimento a cada `Rivalry.ACT_WEEKS` semanas.
func _actions(w: GameWorld, fa: Fighter, fb: Fighter, b: Bout) -> void:
	var foot := footer()
	var wait := Rivalry.act_wait(w, fa, fb)
	if w.is_president():
		if not (Org.eligible(w, fa) and Org.eligible(w, fb)):
			hide_footer()
			return
		if b != null:
			var ev := w.event(b.event_id)
			if ev == null or ev.tier != 2:
				hide_footer()
				return
			if wait > 0:
				foot.add_child(UIKit.margin(UIKit.label("O vídeo já está rodando. Outro só daqui a %s." % Fmt.plural(wait, "semana", "semanas"), "Small", true), 16, 4, 16, 4))
				return
			var t := w.user_team()
			var btn := UIKit.button("Lançar o vídeo da rivalidade (%s)" % Fmt.money(Rivalry.PROMO_COST), "PrimaryButton", func():
				Rivalry.promo(w, fa, fb)
				GameManager.save_now()
				UIManager.toast("O vídeo saiu. A luta esquentou.", UIColors.ORANGE)
				refresh())
			btn.disabled = t == null or t.balance < Rivalry.PROMO_COST
			foot.add_child(btn)
			return
		var target: FightEvent = null
		for ev2: FightEvent in Org.upcoming_events(w):
			if ev2.week - w.week >= 2 and Org.event_bouts(w, ev2).size() < ev2.slots and Matchmaker.ready_to_book(w, fa, ev2.week - w.week) and Matchmaker.ready_to_book(w, fb, ev2.week - w.week):
				target = ev2
				break
		if target == null or fa.division != fb.division:
			hide_footer()
			return
		var tid := target.id
		var aid := fa.id
		foot.add_child(UIKit.button("Casar a luta na %s" % target.name, "PrimaryButton", func(): UIManager.push("book", {"event": tid, "a": aid})))
		return
	var me: Fighter = fa if w.is_user_fighter(fa) else (fb if w.is_user_fighter(fb) else null)
	if me == null:
		hide_footer()
		return
	var o: Fighter = fb if me == fa else fa
	if wait > 0:
		foot.add_child(UIKit.margin(UIKit.label("%s já mexeu nessa história. De novo só daqui a %s." % [me.short_name(), Fmt.plural(wait, "semana", "semanas")], "Small", true), 16, 4, 16, 4))
	else:
		var row := UIKit.hbox(UITokens.S1)
		var hot := UIKit.button("Botar lenha", "PrimaryButton", func():
			Rivalry.stoke(w, me, o)
			GameManager.save_now()
			UIManager.toast("%s provocou %s. A luta vende mais; na noite, cabeça quente." % [me.short_name(), o.short_name()], UIColors.ORANGE)
			refresh(), "bolt")
		hot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(hot)
		var calm := UIKit.button("Baixar o tom", "GhostButton", func():
			Rivalry.cool(w, me, o)
			GameManager.save_now()
			UIManager.toast("%s baixou o tom." % me.short_name())
			refresh())
		calm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(calm)
		foot.add_child(row)
	if b == null and me.bout_id < 0 and me.division == o.division and not o.retired:
		var mid := me.id
		var oid := o.id
		foot.add_child(UIKit.button("Desafiar %s" % o.short_name(), "GhostButton", func(): UIManager.push("challenge", {"mine": mid, "target": oid})))
