class_name SessionHook
extends RefCounted
## Gancho no fim da sessão: ao sair da carreira (voltar no Início, "Sair para o menu", "Salvar e
## sair"), uma folha curta com o que vem pela frente: a próxima luta da casa (ou o próximo evento
## da organização), a manchete que o Combate deve dar na semana que vem e quantas decisões esperam.
## "Sair" fecha a carreira e vai para o menu; "Mais uma semana" fecha a folha e vira a semana.


## O que vem pela frente: [[rótulo, texto, cor]] (vazio se não houver nada para contar).
static func lines(w: GameWorld) -> Array:
	var out: Array = []
	if w.is_president():
		var ev := _next_own_event(w)
		if ev != null:
			var main_b := _main_bout(w, ev)
			var who := ("%s vs %s" % [w.fighter(main_b.a).short_name(), w.fighter(main_b.b).short_name()]) if main_b != null else ""
			out.append(["Próximo evento", ("%s, %s: %s" % [ev.name, I18n.t(w.weeks_from_now(ev.week)), who]) if who != "" else ("%s, %s" % [ev.name, I18n.t(w.weeks_from_now(ev.week))]), UIColors.ACCENT])
	else:
		var b := _next_bout(w)
		if b != null:
			var ev := w.event(b.event_id)
			var mine := w.fighter(b.a) if w.is_user_fighter(w.fighter(b.a)) else w.fighter(b.b)
			var opp := w.fighter(b.other(mine.id))
			var when := I18n.t(w.weeks_from_now(b.week) if b.week > w.week else "nesta semana")
			var txt := ("%s vs %s no %s, %s" % [mine.short_name(), opp.short_name(), ev.name, when]) if ev != null else ("%s vs %s, %s" % [mine.short_name(), opp.short_name(), when])
			out.append(["Próxima luta", txt, UIColors.ACCENT])
	var head := Combate.teaser(w)
	if head != "":
		out.append(["No Combate da semana que vem", head, UIColors.TEXT])
	var pend := Inbox.pending(w).size()
	if pend > 0:
		out.append(["Esperando você", Fmt.plural(pend, "decisão", "decisões"), UIColors.GOLD])
	return out


## Folha de saída. `on_leave` roda depois de fechar a carreira (normalmente ir para o menu).
static func open(w: GameWorld, on_leave: Callable, on_stay: Callable = Callable()) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.kicker("Até a próxima", UIColors.GOLD))
	v.add_child(UIKit.label("O progresso fica salvo", "Section"))
	var ls := lines(w)
	if not ls.is_empty():
		var card := UIKit.card("Card", UITokens.S1)
		for l: Array in ls:
			var row := UIKit.vbox(0)
			row.add_child(UIKit.label(String(l[0]), "Caps"))
			row.add_child(UIKit.colored(String(l[1]), l[2], "", true))
			card.add_child(row)
		v.add_child(UIKit.card_panel(card))
	var bar := UIKit.hbox(UITokens.S1)
	var stay := UIKit.button("Mais uma semana" if on_stay.is_valid() else "Ficar", "GhostButton", func():
		UIManager.close_modal()
		if on_stay.is_valid():
			on_stay.call())
	stay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(stay)
	var go := UIKit.button("Sair", "PrimaryButton", func():
		UIManager.close_modal()
		GameManager.close_career()
		on_leave.call())
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(go)
	v.add_child(bar)
	UIManager.show_modal(v, true)


static func _next_bout(w: GameWorld) -> Bout:
	var best: Bout = null
	for f: Fighter in w.user_fighters():
		var b := Camp.bout_of(w, f)
		if b != null and b.status == "marcada" and (best == null or b.week < best.week):
			best = b
	return best


static func _next_own_event(w: GameWorld) -> FightEvent:
	var evs := Org.upcoming_events(w)
	return evs[0] if not evs.is_empty() else null


static func _main_bout(w: GameWorld, ev: FightEvent) -> Bout:
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b != null and b.main_event:
			return b
	return null
