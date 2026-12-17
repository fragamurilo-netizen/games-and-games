extends BaseScreen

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
	screen_title = ev.name
	screen_subtitle = "%s · %s" % [ev.city, "pay-per-view" if ev.ppv else "Fight Night"]
	UIManager.refresh_chrome()
	var lst := Org.event_bouts(w, ev)
	var journal := Diary.section(w,ev,bool(params.get("diary",false)),func():
		params["diary"] = not bool(params.get("diary",false))
		refresh(), false)
	if journal != null:
		c.add_child(journal)
	var focus := Cycle.spotlight(w,ev,int(params.get("bout",-1)))
	if focus != null:
		var feature := Cycle.featured(w,ev,focus,true)
		if feature != null:
			c.add_child(feature)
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
	var pending := lst.filter(func(b: Bout) -> bool: return b.status == "marcada")
	for i in lst.size():
		var b: Bout = lst[i]
		var box := UIKit.vbox(UITokens.S1)
		var label := "Luta principal" if b.main_event else ("Co-principal" if i == lst.size() - 2 else "Luta %d" % (i + 1))
		box.add_child(UIKit.label(label, "Caps"))
		if b.status == "feita" and Cycle.Impact.applies(w,ev,b):
			box.add_child(OrgKit.bout_row(w,b,Cycle.show.bind(w,ev,b)))
		else:
			box.add_child(OrgKit.bout_row(w,b,func(): pass))
		if b.status == "marcada":
			var row := UIKit.hbox(UITokens.S2)
			var bid := b.id
			var watch := UIKit.button("Assistir", "GhostButton", func(): UIManager.push("fight", {"bout": bid, "spectator": true, "return_to_card":true}))
			watch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var sim := UIKit.button("Simular", "PrimaryButton", _simulate.bind(w, ev, [b]))
			sim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(watch)
			row.add_child(sim)
			box.add_child(row)
		c.add_child(box)
	if not pending.is_empty():
		var next: Bout = pending[0]
		var nid := next.id
		var row2 := UIKit.hbox(UITokens.S2)
		var sim_card := UIKit.button("Simular", "PrimaryButton", _simulation_menu.bind(w, ev))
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


func _matchup(w: GameWorld, b: Bout) -> String:
	return "%s × %s" % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()]


func _simulation_menu(w: GameWorld, ev: FightEvent) -> void:
	var queue := simulation_queue(w, ev)
	if queue.is_empty():
		refresh()
		return
	var before_main := simulation_queue(w, ev, true)
	var opts := [{"text":"Simular próxima luta", "style":"PrimaryButton", "cb":_simulate.bind(w, ev, [queue[0]])}]
	if before_main.size() > 1 and before_main.size() < queue.size():
		opts.append({"text":"Parar antes da principal · %d lutas" % before_main.size(), "style":"GhostButton", "cb":_simulate.bind(w, ev, before_main)})
	if queue.size() > 1:
		opts.append({"text":"Simular até o fim · %d lutas" % queue.size(), "style":"GhostButton", "cb":_simulate.bind(w, ev, queue)})
	opts.append({"text":"Cancelar", "style":"GhostButton"})
	UIManager.dialog("Simular", "A seguir · %s\nOs resultados serão salvos. Você escolhe os bônus no fim da noite." % _matchup(w, queue[0]), opts)


func _simulate(w: GameWorld, ev: FightEvent, queue: Array) -> void:
	var progress := UIKit.vbox(UITokens.S2)
	progress.custom_minimum_size.x = 480
	var count := UIKit.label("Simular", "Section", true)
	var pair := UIKit.label("", "Small", true)
	progress.add_child(count)
	progress.add_child(pair)
	if queue.size() > 1:
		progress.add_child(UIKit.button("Parar simulação", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(progress, false, false)
	var done := []
	for b: Bout in queue:
		if b not in simulation_queue(w, ev):
			continue
		count.text = "Simulando luta %d de %d" % [done.size() + 1, queue.size()]
		pair.text = _matchup(w, b)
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
		GameManager.save_now()
	refresh()
	if done.is_empty():
		return
	var summary := UIKit.vbox(UITokens.S2)
	summary.custom_minimum_size.x = 520
	summary.add_child(UIKit.label("Resultados da simulação", "Section", true))
	for b: Bout in done:
		summary.add_child(UIKit.label(_matchup(w, b), "Small", true))
		summary.add_child(UIKit.label(Cycle.result_line(w, b), "Section", true))
		summary.add_child(UIKit.label(AthleteKit.rtm_line(b.result, b.rounds), "Muted", true))
		if b.result.get("method", "") == "DEC" or b.result.has("ballots"):
			summary.add_child(UIKit.label("Juízes · " + FightKit.cards_text(b), "Small", true))
		if Cycle.Impact.applies(w, ev, b):
			summary.add_child(UIKit.button("Ver consequências", "GhostButton", Cycle.show.bind(w, ev, b)))
	var left := simulation_queue(w, ev)
	if not left.is_empty():
		summary.add_child(UIKit.label("A seguir · " + _matchup(w, left[0]), "Small", true))
		summary.add_child(UIKit.button("Simular", "PrimaryButton", func():
			UIManager.close_modal()
			_simulation_menu(w, ev)))
		var next_id: int = left[0].id
		summary.add_child(UIKit.button("Assistir à próxima", "GhostButton", func():
			UIManager.close_modal()
			UIManager.push("fight", {"bout":next_id, "spectator":true, "return_to_card":true})))
	elif FightWeek.pending(w, ev).is_empty():
		summary.add_child(UIKit.button("Escolher bônus", "PrimaryButton", func():
			UIManager.close_modal()
			_bonus_sheet(w, ev)))
	summary.add_child(UIKit.button("Voltar ao card", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(summary)


## Bônus da noite: a luta da noite (os dois lutadores ganham) e duas performances. Vem com a
## sugestão do matchmaker; o presidente troca se quiser.
func _bonus_sheet(w: GameWorld, ev: FightEvent) -> void:
	var sug := Org.auto_bonuses(w, ev)
	var state := {"fotn": int(sug["fotn"]), "potn": (sug["potn"] as Array).duplicate()}
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label("Bônus da noite", "Section"))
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
