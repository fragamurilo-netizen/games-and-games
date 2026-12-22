extends BaseScreen

const Index := preload("res://scripts/ui/components/league_index.gd")
const PostReport := preload("res://scripts/systems/post_fight_report.gd")
const Cycle := preload("res://scripts/ui/career_cycle_kit.gd")
const Diary := preload("res://scripts/ui/card_diary_kit.gd")
## A noite de luta da organização, ao lado do octógono: o card na ordem em que as lutas
## acontecem (das preliminares à principal). Cada luta dá para assistir na transmissão ou
## simular. No fim, o presidente escolhe os bônus da noite e vê as contas.


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false


func refresh() -> void:
	var w := world()
	var ev := w.event(int(params["id"]))
	var c := reset()
	if ev == null:
		c.add_child(UIKit.state_block("empty", "Evento não encontrado"))
		return
	screen_title = RealOrgs.title_of(w, ev)
	screen_subtitle = "%s · %s" % [ev.city, Broadcast.night_kind(w, ev)]
	UIManager.refresh_chrome()
	var lst := Org.event_bouts(w, ev)
	var journal := Diary.section(w,ev,bool(params.get("diary",false)),func():
		params["diary"] = not bool(params.get("diary",false))
		refresh(), false)
	if journal != null:
		c.add_child(journal)
	var foot := footer()
	UIKit.clear(foot)
	if ev.closed:
		_report(w, ev, c)
		foot.add_child(UIKit.button("Voltar ao início", "PrimaryButton", func(): UIManager.goto("hub")))
		return
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "Nenhuma luta no card", "Sem lutas, a noite é cancelada e a organização perde prestígio.", "Cancelar a noite", func():
			Org.close_event(w, ev, {})
			GameManager.save_now()
			refresh()))
		return
	if WeekKit.incidents_section(w, c, ev, refresh) > 0:
		c.add_child(UIKit.label("Resolva os problemas da semana antes de começar a noite.", "Muted", true))
		foot.add_child(UIKit.button("Resolver", "PrimaryButton", func(): WeekKit.open_incident(w, FightWeek.pending(w, ev)[0], refresh)))
		return
	var pending := simulation_queue(w, ev)
	var crew := RealOrgs.crew(w, ev)
	var total := lst.size()
	var done := total - pending.size()
	var status := UIKit.hbox(5)
	var counter := Index.line(I18n.t("CARD") + "  %02d / %02d" % [done, total], 24, UIColors.TEXT, "headline")
	counter.custom_minimum_size.x = 146
	status.add_child(counter)
	for b: Bout in lst:
		var mark := ColorRect.new()
		mark.color = UIColors.RED if b.status == "feita" else (UIColors.GOLD if b.main_event else UIColors.LINE)
		mark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.custom_minimum_size.y = 9
		status.add_child(mark)
	var fighters := []
	for b: Bout in lst:
		fighters.append(w.fighter(b.a))
		fighters.append(w.fighter(b.b))
	Portrait.add_group_button(status, w, fighters)
	c.add_child(status)
	if crew != "":
		c.add_child(UIKit.label(crew, "Small", true))
	if not pending.is_empty():
		c.add_child(_simulation_bar(w, ev, pending))
	var focus := int(params.get("bout", -1))
	# Mostra o resultado recém-obtido sem alterar a ordem oficial do card.
	var latest := w.bout(focus)
	if latest != null and latest.event_id == ev.id and latest.status == "feita" and latest in lst:
		c.add_child(_result(w, ev, latest))

	for i in lst.size():
		var b: Bout = lst[i]
		if b.status == "feita":
			if b != latest:
				c.add_child(_result(w, ev, b))
			continue
		if not pending.is_empty() and b == pending[0]:
			continue # O destaque e os dois botões fixos já cobrem essa luta.
		var box := UIKit.vbox(UITokens.S1)
		var label := "Luta principal" if b.main_event else ("Co-principal" if i == lst.size() - 2 else "Luta %d" % (i + 1))
		box.add_child(UIKit.label(label, "Caps"))
		box.add_child(OrgKit.bout_row(w,b,Callable(),false,-1.0,false))
		if b.status == "marcada":
			var row := UIKit.hbox(UITokens.S2)
			var bid := b.id
			var watch := UIKit.button("Assistir", "GhostButton", func(): UIManager.push("fight", {"bout": bid, "spectator": true, "return_to_card":true}))
			watch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var sim := UIKit.button("Simular", "InkButton", _simulate.bind(w, ev, [b]))
			sim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(watch)
			row.add_child(sim)
			box.add_child(row)
		c.add_child(box)
	if not pending.is_empty():
		var next: Bout = pending[0]
		var nid := next.id
		var row2 := UIKit.hbox(UITokens.S2)
		var sim_card := UIKit.button(I18n.t("Simular próxima"), "PrimaryButton", _simulate.bind(w, ev, [next]))
		var go := UIKit.button("Assistir", "GhostButton", func(): UIManager.push("fight", {"bout": nid, "spectator": true, "return_to_card":true}))
		for action: Button in [go, sim_card]:
			action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row2.add_child(action)
		foot.add_child(row2)
	else:
		foot.add_child(UIKit.button("Fechar a noite", "PrimaryButton", func(): _bonus_sheet(w, ev)))
	TutorialKit.tip(self, "night")


## O recorte respeita a ordem do card, inclusive quando uma luta já foi assistida.
static func simulation_queue(w: GameWorld, ev: FightEvent, stop_before_main := false) -> Array:
	var queue := []
	if ev.closed or not FightWeek.pending(w, ev).is_empty():
		return queue
	for b: Bout in Org.event_bouts(w, ev):
		if b.status != "marcada":
			continue
		if stop_before_main and b.main_event:
			break
		queue.append(b)
	return queue


func _duel(w: GameWorld, b: Bout, result := false, compact := false) -> Control:
	var row := UIKit.hbox(2)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	ArenaArt.mount(row, ArenaArt.fight(b))
	ArenaArt.shade(row, 0.06, 0.42, true)
	var side := 106 if compact else 148
	var middle := UIKit.vbox(0)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	var a := w.fighter(b.a)
	var z := w.fighter(b.b)
	var winner := int(b.result.get("winner_id",-1)) if result and not PostReport.voided(b) else -1
	var title := I18n.t("Principal" if b.main_event else "A seguir")
	if result:
		title = I18n.t("Resultado")
	elif b.title or b.interim or b.bmf:
		title = I18n.t("Cinturão")
	var label := Index.line(title.to_upper(), 19, Color("#FFCF7C"), "headline")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(label)
	for f: Fighter in [a, z]:
		var name_line := UIKit.hbox(6)
		var flag := UIKit.flag(f.nation, 26)
		flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var corner := ColorRect.new()
		corner.custom_minimum_size = Vector2(5, 22)
		corner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		corner.color = UIColors.CORNER_RED if f == a else UIColors.CORNER_BLUE
		name_line.add_child(corner)
		name_line.add_child(flag)
		var line := Index.line(f.short_name().to_upper(), 28 if compact else 33, Color("#7AF2AE") if f.id == winner else Color.WHITE, "poster")
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		name_line.add_child(line)
		middle.add_child(name_line)
	var foot := Matchmaker.division_short(b.division) + " · %d R" % b.rounds
	if result:
		foot = "R%d · %s" % [int(b.result.get("round", b.rounds)), b.result.get("method","")]
	var detail := Index.line(foot.to_upper(), 19, Color("#ECEEF2"), "headline")
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(detail)
	var left := FightKit.cutout(w, a, side)
	var right := FightKit.cutout(w, z, side, true)
	# A caixa de progresso usa o modo compacto sem resultado.
	if result or not compact:
		FightKit.profile_target(left,a)
		FightKit.profile_target(right,z)
	row.add_child(left)
	row.add_child(middle)
	row.add_child(right)
	ArenaArt.rail(row, UIColors.CORNER_RED, UIColors.CORNER_BLUE)
	return row


func _simulation_bar(w: GameWorld, ev: FightEvent, queue: Array) -> Control:
	var panel := UIKit.card("Card", UITokens.S1)
	panel.name = "NightQueue"
	var next: Bout = queue[0]
	panel.add_child(_duel(w, next))
	var before_main := simulation_queue(w, ev, true)
	if queue.size() > 1:
		var choices := UIKit.hbox(8)
		if before_main.size() > 1 and before_main.size() < queue.size():
			var stop := UIKit.button(I18n.t("Antes da principal · %d") % before_main.size(), "GhostButton", _simulate.bind(w, ev, before_main))
			stop.tooltip_text = I18n.t("Parar antes da luta principal")
			stop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UIKit.shrink_button(stop)
			choices.add_child(stop)
		var finish := UIKit.button(I18n.t("Até o fim · %d") % queue.size(), "InkButton", _simulate.bind(w, ev, queue))
		finish.accessibility_name = I18n.t("Simular até o fim · %d") % queue.size()
		finish.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.shrink_button(finish)
		choices.add_child(finish)
		panel.add_child(choices)
	return UIKit.card_panel(panel)


func _result(w: GameWorld, ev: FightEvent, b: Bout) -> Control:
	var panel := UIKit.card("Card", 6)
	panel.name = "Result%d" % b.id
	panel.add_child(_duel(w, b, true, true))
	panel.add_child(UIKit.label(Cycle.result_line(w, b), "Section", true))
	panel.add_child(UIKit.label(AthleteKit.rtm_line(b.result, b.rounds), "Small", true))
	if b.result.get("method", "") == "DEC" or b.result.has("ballots") or (int(b.result.get("winner_id", -1)) < 0 and not b.result.get("cards", []).is_empty()):
		panel.add_child(UIKit.label(I18n.t("Juízes · %s") % FightKit.cards_text(b), "Small", true))
	if Cycle.Impact.applies(w, ev, b):
		panel.add_child(Cycle.impact_rows(w, b))
		Cycle._next_defense(w, b, panel)
		panel.add_child(UIKit.button(I18n.t("Detalhes"), "TextButton", Cycle.show.bind(w, ev, b)))
	return UIKit.card_panel(panel)


func _simulate(w: GameWorld, ev: FightEvent, queue: Array) -> void:
	var progress := UIKit.vbox(UITokens.S2)
	progress.custom_minimum_size.x = 480
	var count := UIKit.label("Simular", "Section", true)
	var pair := UIKit.vbox(0)
	var meter := UIKit.bar(0, maxi(queue.size(),1), UIColors.RED, 9)
	progress.add_child(count)
	progress.add_child(pair)
	progress.add_child(meter)
	if queue.size() > 1:
		progress.add_child(UIKit.button("Parar simulação", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(progress, false, false)
	var done := []
	for b: Bout in queue:
		if b not in simulation_queue(w, ev):
			continue
		count.text = "Simulando luta %d de %d" % [done.size() + 1, queue.size()]
		UIKit.clear(pair)
		pair.add_child(_duel(w, b, false, true))
		meter.value = done.size() + 1
		await get_tree().process_frame
		# Voltar no Android equivale a parar entre lutas.
		if not UIManager.has_modal():
			break
		if b.status == "marcada":
			Career.simulate(w, b)
			if b.status == "feita":
				done.append(b)
	if UIManager.has_modal():
		UIManager.close_modal()
	if not done.is_empty():
		params["bout"] = done.back().id
		GameManager.save_now()
	refresh()
	scroll_to_top()


## Bônus da noite: a luta da noite (os dois lutadores ganham) e duas performances. Vem com a
## sugestão do matchmaker; o presidente troca se quiser.
func _bonus_sheet(w: GameWorld, ev: FightEvent) -> void:
	var sug := Org.auto_bonuses(w, ev)
	var state := {"fotn": int(sug["fotn"]), "potn": (sug["potn"] as Array).duplicate()}
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label("Bônus da noite", "Section"))
	if Org.real_presidency(w):
		v.add_child(UIKit.kicker(Org.president(w)))
	v.add_child(UIKit.label("US$ %s mil para cada. Bônus dá fama a quem recebe e mostra que a organização paga bem." % str(int(Org.BONUS / 1000.0)), "Small", true))
	v.add_child(UIKit.label("Luta da noite", "Caps"))
	var g := ButtonGroup.new()
	var fl := UIKit.flow(8)
	for b: Bout in Org.event_bouts(w, ev):
		var bid := b.id
		fl.add_child(UIKit.chip("%s vs %s" % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()], bid == int(state["fotn"]), g, func(): state["fotn"] = bid))
	v.add_child(fl)
	v.add_child(UIKit.label("Performance da noite (até duas)", "Caps"))
	var fl2 := UIKit.flow(8)
	for b: Bout in Org.event_bouts(w, ev):
		var wid := int(b.result.get("winner_id", -1))
		if wid < 0:
			continue
		var f := w.fighter(wid)
		var ch := UIKit.chip(f.short_name(), (state["potn"] as Array).has(wid), null, func(): pass)
		ch.toggled.connect(func(on: bool):
			var lst: Array = state["potn"]
			if on and not lst.has(wid):
				if lst.size() >= 2:
					ch.set_pressed_no_signal(false)
					UIManager.toast("São duas performances por noite.")
					return
				lst.append(wid)
			elif not on:
				lst.erase(wid))
		fl2.add_child(ch)
	v.add_child(fl2)
	v.add_child(UIKit.button("Pagar e fechar a noite", "PrimaryButton", func():
		Org.close_event(w, ev, state)
		GameManager.save_now()
		UIManager.close_modal()
		Sfx.play("cash", -6.0)
		refresh()
		SeasonKit.celebrate_later(0.8)))
	UIManager.show_modal(v, true)


func _report(w: GameWorld, ev: FightEvent, c: VBoxContainer) -> void:
	var r := ev.report
	c.add_child(OrgKit.money_card(r, "Contas da noite", ev.ppv))
	var bonus := UIKit.card("Card", UITokens.S1)
	bonus.add_child(UIKit.label("Bônus", "Section"))
	var fb := w.bout(int(r.get("fotn", -1)))
	if fb != null:
		bonus.add_child(UIKit.kv("Luta da noite", "%s vs %s" % [w.fighter(fb.a).short_name(), w.fighter(fb.b).short_name()]))
	for fid in r.get("potn", []):
		var f := w.fighter(int(fid))
		if f != null:
			bonus.add_child(UIKit.kv("Performance da noite", f.display_name()))
	if fb == null and (r.get("potn", []) as Array).is_empty():
		bonus.add_child(UIKit.label("Nenhum bônus pago.", "Muted"))
	c.add_child(UIKit.card_panel(bonus))
	WeekKit.presser_section(w, ev, c, refresh)
	c.add_child(UIKit.section_header("Resultados"))
	var ids: Array = Org.event_bouts(w, ev).map(func(b: Bout) -> int: return b.id)
	ids.reverse()
	for bid: int in ids:
		c.add_child(OrgKit.bout_row(w, w.bout(bid)))
	columnize(c, 0, 2, 0)
