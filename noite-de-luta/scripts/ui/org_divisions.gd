extends RefCounted
## Mesa esportiva da presidência. A fila apresenta o mérito calculado
## pelo ranking. As datas passam pela mesma validação do card manual.


static func list(w: GameWorld, c: VBoxContainer) -> void:
	var rows := []
	var fixed := 0
	var open := 0
	var waiting := 0
	for d: Dictionary in Promotions.divisions(w):
		var div := String(d.id)
		var champ := w.fighter(int(w.champions.get(div, -1)))
		var belt := Org.title_booked(w, div)
		var priority := Org.Eliminators.priority(w, div)
		var active := Org.Eliminators.active(w, div)
		var idle := maxi(0, w.week - champ.last_fight_week) if champ != null else 0
		var status := "%d sem. sem lutar" % idle
		var color := UIColors.MUTED
		var order := 100 - mini(idle, 60)
		if belt != null:
			fixed += 1
			status = GameWorld.fight_date_text(belt.week, false)
			order = 500 + belt.week
			color = UIColors.GREEN
		elif priority >= 0:
			waiting += 1
			status = "Prioridade"
			order = -12
			color = UIColors.RED
		elif champ == null:
			open += 1
			status = "Vago"
			order = -8
			color = UIColors.RED
		elif Titles.interim_of(w, div) != null:
			status = "Unificar"
			order = -4
			color = UIColors.ORANGE
		elif Titles.champion_out(w, div) != "":
			status = "Interino possível"
			color = UIColors.ORANGE
			order = 0
		elif active:
			status = "Eliminatória"
			color = UIColors.BLUE
			order = 4
		elif champ.bout_id >= 0:
			status = "Com luta"
			order = 200
		var h := UIKit.hbox(14)
		if champ != null:
			h.add_child(FightKit.portrait(w, champ, 84))
		else:
			var belt_art := BeltArt.make(OrgLook.top(w), 84, true)
			belt_art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(belt_art)
		var copy := UIKit.vbox(1)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		copy.add_child(UIKit.eyebrow(Matchmaker.division_short(div)))
		copy.add_child(UIKit.fit_font(UIKit.label(champ.short_name() if champ else "Sem campeão", "H3"), 19))
		h.add_child(copy)
		var tag := UIKit.colored(status, color, "Small")
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tag)
		h.add_child(UIKit.icon_rect("forward", 19, UIColors.DIM))
		rows.append([order, UIKit.tap_row(h, UIManager.push.bind("org", {"div":div}))])
	c.add_child(UIKit.ink_card(func(card: VBoxContainer):
		var stats := UIKit.hbox(4)
		stats.add_child(UIKit.stat(str(fixed), "Em disputa", UIColors.GREEN))
		stats.add_child(UIKit.stat(str(open), "Vagos", UIColors.RED))
		stats.add_child(UIKit.stat(str(waiting), "Prioridades", UIColors.GOLD))
		card.add_child(UIKit.eyebrow("Cinturões", UIColors.D_GOLD))
		card.add_child(stats)))
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for row: Array in rows:
		c.add_child(row[1])


static func _booked(w: GameWorld, b: Bout, title: String) -> Control:
	var pair := "%s vs %s" % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()]
	return UIKit.menu_row("clock", title, "%s · %s" % [GameWorld.fight_date_text(b.week, false), pair], UIManager.push.bind("org_event", {"id": b.event_id}))


static func _dates(w: GameWorld, fa: Fighter, fb: Fighter, mode: String) -> Array:
	return preload("res://scripts/systems/career_impact.gd").dates(w,fa,fb,mode)


static func _status(w: GameWorld, f: Fighter) -> String:
	if f.bout_id >= 0:
		return "Com luta marcada"
	if not f.injury.is_empty():
		return "Lesão · %d sem." % int(f.injury.get("weeks", 1))
	if Reality.busy(f):
		return "No reality"
	var free := Matchmaker.free_from(w, f)
	if free > w.week + 1:
		return "Livre em %s" % GameWorld.week_short(free)
	return ""


static func _hero(w: GameWorld, div: String, champ: Fighter, belt: Bout) -> Control:
	var head := UIKit.hbox(14)
	var it := Titles.interim_of(w, div)
	var sub := "Top 10 · título vago"
	var clock := ""
	var urgent := false
	if champ != null:
		head.add_child(FightKit.portrait(w, champ, 122))
		sub = "%s   ·   %s" % [champ.record_text(), Fmt.plural(champ.title_defenses, "defesa", "defesas")]
		var idle := maxi(0, w.week - champ.last_fight_week)
		if belt == null:
			clock = _status(w, champ)
			if it != null:
				clock = "Interino · %s" % it.short_name()
			elif champ.bout_id < 0 and idle >= Titles.IDLE_WEEKS:
				clock = "Risco de perder o título em %s" % GameWorld.week_short(champ.last_fight_week + 61)
				urgent = true
			elif clock == "":
				clock = "%d sem. desde a última luta" % idle
	else:
		var vac: Dictionary = w.support.get("vac", {})
		clock = "%d sem. sem campeão" % maxi(0, w.week - int(vac.get(div, w.week)))
	var copy := UIKit.vbox(3)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := "Campeã" if div.begins_with("F") else "Campeão"
	copy.add_child(UIKit.eyebrow(label if champ else "Cinturão", UIColors.D_GOLD))
	copy.add_child(UIKit.fit_font(UIKit.colored(champ.display_name() if champ else "Vago", UIColors.ON_INK, "Section"), 21))
	copy.add_child(UIKit.colored(sub, UIColors.ON_INK_MUTED, "Small"))
	head.add_child(copy)
	var art := BeltArt.make(OrgLook.top(w), 103, champ == null)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(art)
	var panel := UIKit.ink_card(func(card: VBoxContainer):
		card.add_child(head)
		if clock != "":
			card.add_child(UIKit.colored(clock, UIColors.D_ORANGE if urgent else UIColors.ON_INK, "Small", true)))
	return panel


static func detail(screen, w: GameWorld, c: VBoxContainer, div: String) -> void:
	var champ := w.fighter(int(w.champions.get(div, -1)))
	var belt := Org.title_booked(w, div)
	var priority := Org.Eliminators.priority(w, div)
	var qual := Org.Eliminators.bout(w, div)
	var it := Titles.interim_of(w, div)
	c.add_theme_constant_override(&"separation", UITokens.S2)
	c.add_child(_hero(w, div, champ, belt))
	c.add_child(UIKit.button("Radar da divisão", "GhostButton", UIManager.push.bind("rankings", {"div": div, "radar": true})))
	if belt != null:
		c.add_child(_booked(w, belt, "Disputa de cinturão"))
	if qual != null and qual.status == "marcada":
		c.add_child(_booked(w, qual, "Eliminatória"))
	if priority >= 0 and (belt == null or not belt.has(priority)):
		var priority_card := UIKit.card("CardHighlight", 6)
		priority_card.add_child(UIKit.section_header("Prioridade", "Liberar", func():
			UIManager.confirm("Liberar prioridade?", "Os sócios retiram 1 ponto de apoio.", "Liberar", func():
				Org.Eliminators.release(w, div)
				GameManager.save_now()
				screen.refresh())))
		priority_card.add_child(UIKit.kv(w.fighter(priority).display_name(), GameWorld.week_short(qual.week + Org.Eliminators.WEEKS), UIColors.ACCENT))
		priority_card.add_child(UIKit.bar(qual.week + Org.Eliminators.WEEKS - w.week, Org.Eliminators.WEEKS, UIColors.ACCENT))
		priority_card.add_child(UIKit.label("Apoio dos sócios · +1 pela disputa, −1 se o prazo vencer.", "Small", true))
		c.add_child(UIKit.card_panel(priority_card))
	var modes := []
	if belt == null:
		var title := "Cinturão vago" if not champ else ("Unificação" if it else "Defesa")
		if it == null and Titles.champion_out(w, div) != "":
			modes.append(["interim", "Interino"])
		modes.append(["title", title])
	if not Org.Eliminators.active(w, div):
		modes.append(["qualifier", "Eliminatória"])
	if modes.is_empty():
		return
	if not modes.any(func(entry: Array) -> bool: return entry[0] == screen._kind):
		screen._kind = modes[0][0]
		screen._selected.clear()
	var mode: String = screen._kind
	if modes.size() > 1:
		c.add_child(UIKit.segment(modes, mode, func(next: String):
			screen._kind = next
			screen._selected.clear()
			screen.refresh()))
	else:
		c.add_child(UIKit.section(modes[0][1]))
	var locked: Fighter = champ if mode == "title" else null
	var limit := 8 if mode == "interim" else (15 if locked else 10)
	var required := it if locked and it else (w.fighter(priority) if priority >= 0 and w.rank_of(w.fighter(priority)) <= limit else null)
	var roster := Rankings.title_queue(w, div, limit)
	if required != null:
		roster.erase(required)
		roster.push_front(required)
	var must := []
	if locked:
		must.append(locked.id)
	if required:
		must.append(required.id)
	var ids: Array = must.duplicate()
	for fid: int in screen._selected:
		var f := w.fighter(fid)
		if ids.size() < 2 and f in roster and fid not in ids and not (mode == "qualifier" and w.is_interim(f)):
			ids.append(fid)
	screen._selected = ids
	if mode == "qualifier":
		c.add_child(UIKit.label("Dois do top 10. Quem vencer dentro do peso tem %d semanas para fechar a disputa." % Org.Eliminators.WEEKS, "Small", true))
	elif mode == "interim":
		c.add_child(UIKit.label(Titles.champion_out(w, div) + " · Top 8", "Small", true))
	if ids.size() == 2:
		var fa := w.fighter(ids[0])
		var fb := w.fighter(ids[1])
		var reason := Org.division_reason(w, fa, fb, mode)
		var dates := _dates(w, fa, fb, mode)
		if reason.is_empty() and dates.is_empty():
			reason = Matchmaker.face_reason(w, fa, fb, mode in ["title", "interim"])
			if reason.is_empty():
				reason = "Nenhuma data disponível para os dois no calendário atual."
		if not reason.is_empty():
			c.add_child(UIKit.colored(reason, UIColors.ORANGE, "Small", true))
		else:
			if Matchmaker.teammates(fa, fb):
				c.add_child(UIKit.label(I18n.t("Mesma academia · preparação em separado"), "Small", true))
			screen.footer().add_child(UIKit.button("Negociar · %s vs %s" % [fa.short_name(), fb.short_name()], "PrimaryButton", func(): offer(screen, w, fa, fb, mode, dates)))
	var context := "Fila de desafiantes" if ids.size() == 0 else ("Escolha o adversário" if ids.size() == 1 else "Dupla selecionada")
	if locked != null and ids.size() == 2:
		context = "Desafiante"
	c.add_child(UIKit.section_header(context, "Limpar" if ids.size() > must.size() else "", func():
		screen._selected.clear()
		screen.refresh()))
	var rows := []
	for f: Fighter in roster:
		if mode == "qualifier" and w.is_interim(f):
			continue
		if required and locked and f != required:
			continue
		var status := _status(w, f)
		var busy := f.bout_id >= 0 or not f.injury.is_empty() or Reality.busy(f)
		var selected := f.id in ids
		var line := status if status != "" else Rankings.claim_line(Rankings.claim(w, f))
		if line == "":
			line = f.record_text()
		var cb := _choose.bind(screen, f, must, busy)
		var col := UIColors.ORANGE if busy else UIColors.MUTED
		var strip: ColorRect
		if selected:
			var red := int(ids[0]) == f.id
			if ids.size() == 2:
				red = w.rank_of(f) < w.rank_of(w.fighter(ids[1] if red else ids[0]))
			strip = ColorRect.new()
			strip.custom_minimum_size = Vector2(8, 74)
			strip.color = UIColors.CORNER_RED if red else UIColors.CORNER_BLUE
		var row := FightKit.fighter_row(w, f, cb, line, col, "#%d" % w.rank_of(f), null, "", col, strip)
		rows.append(row)
	c.add_child(UIKit.menu_group(rows))
	if rows.is_empty():
		c.add_child(UIKit.state_block("empty", "Sem desafiantes disponíveis"))


static func _choose(screen, f: Fighter, must: Array, busy: bool) -> void:
	var ids: Array = screen._selected
	if busy or f.id in must:
		UIManager.push("fighter", {"id": f.id})
		return
	if f.id in ids:
		ids.erase(f.id)
	else:
		if ids.size() == 2:
			ids.pop_back()
		ids.append(f.id)
	screen.refresh()


static func offer(screen, w: GameWorld, fa: Fighter, fb: Fighter, mode: String, dates: Array) -> void:
	var box := UIKit.vbox(12)
	var items := []
	if w.rank_of(fa) > w.rank_of(fb):
		var first := fa
		fa = fb
		fb = first
	for e: FightEvent in dates:
		items.append([str(e.id), "%s · %s" % [GameWorld.fight_date_text(e.week,false),e.name]])
	var state := {"event": dates[0], "mult":1.0}
	var details := UIKit.vbox(7)
	box.add_child(UIKit.eyebrow({"title":"Cinturão", "interim":"Interino", "qualifier":"Eliminatória"}[mode]))
	box.add_child(FightKit.faceoff(w, fa, fb, 126, true, false, mode != "qualifier"))
	box.add_child(UIKit.scroll_tabs(items, str(dates[0].id), func(key: String):
		state.event = w.event(int(key))
		_cost(details, w, fa, fb, mode, state)))
	box.add_child(details)
	var offers := []
	for i in Org.PURSE_STEPS.size():
		offers.append([str(i), Org.PURSE_NAMES[i]])
	box.add_child(UIKit.segment(offers, "0", func(key: String):
		state.mult = Org.PURSE_STEPS[int(key)]
		_cost(details, w, fa, fb, mode, state)))
	_cost(details, w, fa, fb, mode, state)
	box.add_child(UIKit.button("Enviar proposta", "PrimaryButton", func():
		var result := Org.division_offer(w, state.event, fa, fb, mode, state.mult)
		UIManager.close_modal()
		GameManager.save_now()
		if result.ok:
			Sfx.play("sign", -4.0)
			screen._selected.clear()
		screen.refresh()
		UIManager.toast(result.text, UIColors.GREEN if result.ok else UIColors.RED)))
	UIManager.show_modal(box, true)


static func _cost(box: VBoxContainer, w: GameWorld, fa: Fighter, fb: Fighter, mode: String, state: Dictionary) -> void:
	UIKit.clear(box)
	var e: FightEvent = state.event
	var p := 1.0
	var key := "%d:%d" % [mini(fa.id, fb.id), maxi(fa.id, fb.id)]
	var block: Dictionary = w.bout_block.get(key, {})
	var refused := int(block.get("until", -1)) > w.week and float(state.mult) <= float(block.get("mult", 1.0))
	box.add_child(UIKit.section_header(e.name, e.city, UIManager.push.bind("org_event", {"id": e.id})))
	box.add_child(UIKit.kv(Fmt.plural(e.week - w.week, "semana de camp", "semanas de camp"), "%d/%d lutas" % [Org.event_bouts(w, e).size(), e.slots]))
	box.add_child(UIKit.eyebrow("Bolsa + bônus de vitória"))
	for f: Fighter in [fa, fb]:
		var purse := Org.table_purse(w, f, mode == "title")
		var show := snappedf(float(purse.show) * state.mult, 500.0)
		var win := snappedf(float(purse.win) * state.mult, 500.0)
		if mode == "interim":
			show = snappedf(show * Titles.PURSE_K, 500.0)
			win = snappedf(win * Titles.PURSE_K, 500.0)
		p *= float(Org.acceptance(w, e, f, fb if f == fa else fa, mode != "qualifier", state.mult)[0])
		box.add_child(UIKit.kv(f.short_name(), "%s + %s" % [Fmt.money(show), Fmt.money(win)]))
	if refused:
		p = 0.0
		box.add_child(UIKit.colored("Proposta recusada. Aumente a bolsa ou aguarde a próxima semana.", UIColors.RED, "Small", true))
	else:
		box.add_child(UIKit.kv("Aceite das equipes", "%d%%" % roundi(p * 100.0), UIColors.GREEN if p >= 0.6 else UIColors.ORANGE))
	box.add_child(UIKit.bar(p, 1.0, UIColors.GREEN if p >= 0.6 else UIColors.ORANGE))
