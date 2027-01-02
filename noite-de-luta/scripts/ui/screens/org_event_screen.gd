extends "res://scripts/ui/screens/event_screen.gd"
## A noite da liga na mesa do presidente: o mesmo cartaz, com o card impresso, e as linhas que decidem a noite
## (interesse, contas, sede, ordem do card). Tocar numa luta abre a folha dela: por que ela vende, subir, descer, virar
## a principal ou sair do card.


func refresh() -> void:
	super.refresh()
	var w := world()
	var ev := w.event(int(params["id"]))
	if ev != null and _open(ev) and ev.week > w.week:
		TutorialKit.tip(self, "org_event")
		Tutorial.mark(w, "org_event")


static func _open(ev: FightEvent) -> bool:
	return not (ev.closed or ev.done)


func _empty_words() -> String:
	return I18n.t("Card vazio. Comece pela luta principal: ela é quase todo o hype da noite.")


func _lines(w: GameWorld, ev: FightEvent, fights: Array, main: Bout) -> Array:
	var open := _open(ev)
	var out: Array = []
	if ev.closed:
		out.append(_money(I18n.t("Contas da noite"), ev.report, ev.ppv))
	elif open:
		if not fights.is_empty() and not ev.report.has("sales"):
			out.append(DuelSheet.hype_line(Hype.event(w, ev)))
		var pr := Org.projection(w, ev)
		out.append(_money(I18n.t("Previsão das contas"), pr, ev.ppv))
		var cap := maxi(1, int(pr.get("capacity", 1)))
		var want := float(pr.get("demand", 0)) / cap
		out.append(ProgrammeLine.make(I18n.t("Sede e ingressos"), I18n.t("%d%% da casa") % int(minf(100.0, want * 100.0)), UIManager.push.bind("venue", {"id": ev.id}),
			UIColors.ORANGE if want < 0.75 else Color(0, 0, 0, 0)))
	var tail := super._lines(w, ev, fights, main).filter(func(l: Variant) -> bool: return l != null)
	# O interesse do público já abre a lista, com as contas.
	for l: ProgrammeLine in tail:
		if l.title == I18n.t("Interesse do público"):
			l.queue_free()
			continue
		out.append(l)
	for b: Bout in fights:
		if b == Org.Eliminators.bout(w, b.division):
			out.append(ProgrammeLine.make(I18n.t("Eliminatória"), Matchmaker.division_short(b.division), UIManager.push.bind("org", {"div": b.division})))
	if open and ev.manual:
		out.append(ProgrammeLine.make(I18n.t("Ordenar o card pela organização"), "", func():
			ev.manual = false
			Card.sort(w, ev, true)
			Card.ensure_main(w, ev)
			GameManager.save_now()
			refresh()))
	return out


static func _money(title: String, r: Dictionary, ppv: bool) -> Control:
	var profit := float(r.get("profit", 0.0))
	return ProgrammeLine.make(title, Fmt.money(profit), func():
		var v := UIKit.vbox(UITokens.S1)
		v.custom_minimum_size.x = 560
		v.add_child(UIKit.label(title, "Title"))
		OrgKit.money_rows(v, r, ppv)
		UIManager.show_modal(v, true), UIColors.GREEN if profit >= 0.0 else UIColors.RED)


func _foot(w: GameWorld, ev: FightEvent) -> void:
	if not _open(ev):
		return
	if ev.week == w.week:
		DuelSheet.answers(footer(), [[I18n.t("Ir para a noite"), "PrimaryButton", UIManager.push.bind("night", {"id": ev.id, "bout": int(params.get("bout", -1))})]])
		return
	var full := Org.event_bouts(w, ev).size() >= ev.slots
	if full:
		return
	DuelSheet.answers(footer(), [[I18n.t("Completar"), "InkButton", func():
		var n := Org.auto_fill(w, ev)
		GameManager.save_now()
		UIManager.toast("O matchmaker fechou %s." % Fmt.plural(n, "luta", "lutas") if n > 0 else "Ninguém disponível para completar o card.")
		refresh()], [I18n.t("Adicionar luta"), "PrimaryButton", UIManager.push.bind("book", {"event": ev.id})]])


## As bolsas entram nos fatos da luta: quem paga é a casa.
func _facts(w: GameWorld, ev: FightEvent, b: Bout) -> Array:
	var list := super._facts(w, ev, b)
	for i in 2:
		var f := w.fighter([b.a, b.b][i])
		var purse: Dictionary = [b.purse_a, b.purse_b][i]
		list.append([I18n.t("Bolsa de %s") % f.short_name(), "%s + %s" % [Fmt.money(float(purse["show"])), Fmt.money(float(purse["win"]))]])
	return list


func _sheet_lines(w: GameWorld, ev: FightEvent, b: Bout) -> Array:
	var out: Array = []
	var open := b.status == "marcada" and _open(ev)
	if open and ev.week > w.week:
		var lst := Card.bouts(w, ev)
		var i := lst.find(b)
		var top := lst.size() - 1
		if i >= 0 and i < top and Card.can_swap(w, ev, lst, i, top):
			out.append(ProgrammeLine.make(I18n.t("Tornar a luta principal"), I18n.t("Cinco rounds"), func(): _reorder(Card.set_main(w, ev, b))))
		if i < top - 1 and Card.can_swap(w, ev, lst, i, i + 1):
			out.append(ProgrammeLine.make(I18n.t("Subir no card"), "", func(): _reorder(Card.move(w, ev, b, 1))))
		if Card.can_swap(w, ev, lst, i, i - 1):
			out.append(ProgrammeLine.make(I18n.t("Descer no card"), "", func(): _reorder(Card.move(w, ev, b, -1))))
	out.append_array(super._sheet_lines(w, ev, b))
	if open:
		out.append(ProgrammeLine.make(I18n.t("Tirar do card"), "", func():
			UIManager.close_modal()
			UIManager.confirm("Tirar a luta do card?", "%s vs %s sai da %s. A organização perde um pouco de prestígio." % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name(), RealOrgs.title_of(w, ev)], "Remover", func():
				Org.cancel(w, b)
				GameManager.save_now()
				refresh()), UIColors.RED))
	return out


func _reorder(why: String) -> void:
	UIManager.close_modal()
	if why != "":
		UIManager.toast(why, UIColors.RED)
		return
	GameManager.save_now()
	Sfx.play("tab", -6.0)
	refresh()
