extends BaseScreen
## A noite de luta da organização, ao lado do octógono. O cartaz é o da próxima luta; o card impresso, na ordem em que
## a noite acontece, vai recebendo os resultados. Assistir e simular moram no rodapé. No fim, o presidente escolhe os
## bônus e vê as contas.

const Diary := preload("res://scripts/ui/card_diary_kit.gd")
const Circuit := preload("res://scripts/systems/circuit.gd")

## Os bônus escolhidos para a noite: {"fotn": luta, "potn": [atleta, atleta]}.
var _prize := {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 1500.0


func refresh() -> void:
	var w := world()
	var ev := w.event(int(params["id"]))
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	if ev == null:
		c.add_child(HubKit.idle(I18n.t("Evento não encontrado"), "noite"))
		return
	screen_title = RealOrgs.title_of(w, ev, false).get_slice(" · ", 0)
	screen_subtitle = ev.city
	UIManager.refresh_chrome()
	var fights := Org.event_bouts(w, ev)
	if ev.closed:
		_report(w, ev, fights)
		DuelSheet.answers(footer(), [[I18n.t("Voltar ao início"), "PrimaryButton", UIManager.goto.bind("hub")]])
		return
	if fights.is_empty():
		c.add_child(HubKit.idle(I18n.t("Nenhuma luta no card"), "noite"))
		c.add_child(UIKit.label("Sem lutas, a noite é cancelada e a organização perde prestígio.", "", true))
		DuelSheet.answers(footer(), [[I18n.t("Cancelar a noite"), "PrimaryButton", _close.bind(w, ev, {})]])
		return
	var queue := simulation_queue(w, ev)
	var trouble := FightWeek.pending(w, ev)
	var next: Bout = queue[0] if not queue.is_empty() else null
	var shown: Bout = next if next != null else fights.back()
	var page := beside(_ringside(w, ev, shown, queue, fights.size()), 1.05)
	if not trouble.is_empty():
		WeekKit.incidents_section(w, page, ev, refresh)
		DuelSheet.answers(footer(), [[I18n.t("Resolver"), "PrimaryButton", WeekKit.open_incident.bind(w, trouble[0], refresh)]])
	elif next != null:
		DuelSheet.answers(footer(), [[I18n.t("Assistir"), "GhostButton", _watch.bind(next)], [I18n.t("Simular próxima"), "PrimaryButton", _simulate.bind(w, ev, [next])]])
	else:
		page.add_child(_bonus(w, ev, fights))
		DuelSheet.answers(footer(), [[I18n.t("Fechar a noite"), "PrimaryButton", func(): _close(w, ev, _prize)]])
	var bill := CardBill.of_event(w, ev, null, func(b: Bout): _fight_sheet(w, ev, b), true)
	if bill != null:
		bill.mark(next)
		page.add_child(bill)
	var tail: Array = [Diary.line(w, ev, false)]
	var crew := RealOrgs.announcer(w, ev)
	if crew != "":
		tail.append(ProgrammeLine.make(I18n.t("No microfone"), crew, Callable()))
		var desk := RealOrgs.analyst(w, ev)
		if desk != "":
			tail.append(ProgrammeLine.make(I18n.t("Comentários"), desk, Callable()))
	tail = tail.filter(func(l: Variant) -> bool: return l != null)
	if not tail.is_empty():
		page.add_child(HubKit.index(tail))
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


## A luta da vez, o que acabou de acontecer e o atalho para quem não quer ver luta por luta.
func _ringside(w: GameWorld, ev: FightEvent, shown: Bout, queue: Array, total: int) -> Control:
	var v := UIKit.vbox(10)
	v.name = "NightQueue"
	var poster := HubKit.poster(w, shown, ev, _fight_sheet.bind(w, ev, shown))
	v.add_child(poster)
	var extra := 0.0
	if not queue.is_empty():
		v.add_child(DuelSheet.facts([[I18n.t("A seguir"), I18n.t("Luta %d de %d") % [total - queue.size() + 1, total]]]))
		extra += 52.0
	var last := w.bout(int(params.get("bout", -1)))
	if last != null and last.event_id == ev.id and last.status == "feita" and last != shown:
		var ticket := FightTicket.of_bout(w, last, _how(w, last))
		if ticket != null:
			ticket.name = "Result%d" % last.id
			v.add_child(ticket.open(_fight_sheet.bind(w, ev, last)))
			extra += 150.0
	if queue.size() > 1:
		var before := simulation_queue(w, ev, true)
		var jumps: Array = []
		if before.size() > 1 and before.size() < queue.size():
			jumps.append([I18n.t("Simular até a principal"), "GhostButton", _simulate.bind(w, ev, before)])
		jumps.append([I18n.t("Simular até o fim"), "GhostButton", _simulate.bind(w, ev, queue)])
		v.add_child(HubKit.tapes(jumps))
		extra += 74.0
	if UILayout.side_by_side():
		poster.custom_minimum_size.y = maxf(210.0, HubKit.free_height() - extra)
	return v


## "Miller venceu: TKO R2".
static func _how(w: GameWorld, b: Bout) -> String:
	return I18n.t("Resultado anulado") if bool(b.result.get("overturned", false)) else Circuit.result_line(w, b).replace("  ·  ", ": ")


func _watch(b: Bout) -> void:
	UIManager.push("fight", {"bout": b.id, "spectator": true, "return_to_card": true})


## A folha de uma luta do card: assistir ou simular só ela, antes; depois, o que ela deixou.
func _fight_sheet(w: GameWorld, ev: FightEvent, b: Bout) -> void:
	var lines := BoutSheet.lines(w, ev, b, refresh)
	if b in simulation_queue(w, ev):
		lines.push_front(ProgrammeLine.make(I18n.t("Simular esta luta"), "", func():
			UIManager.close_modal()
			_simulate(w, ev, [b])))
		lines.push_front(ProgrammeLine.make(I18n.t("Assistir"), "", func():
			UIManager.close_modal()
			_watch(b)))
	BoutSheet.open(w, ev, b, [], lines)


func _simulate(w: GameWorld, ev: FightEvent, queue: Array) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 480
	var count := UIKit.label("", "Small")
	var red := PosterLabel.make("", 76, UIColors.TEXT, 112.0)
	var blue := PosterLabel.make("", 76, UIColors.TEXT, 112.0)
	var meter := UIKit.meter(0.0, 9)
	for n: Control in [count, red, blue, meter]:
		v.add_child(n)
	if queue.size() > 1:
		v.add_child(UIKit.button(I18n.t("Parar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, false, false)
	var done := 0
	for b: Bout in queue:
		if b not in simulation_queue(w, ev):
			continue
		count.text = I18n.t("Luta %d de %d") % [done + 1, queue.size()]
		red.text = w.fighter(b.a).short_name()
		blue.text = w.fighter(b.b).short_name()
		meter.value = 100.0 * (done + 1) / queue.size()
		await get_tree().process_frame
		# Voltar no Android equivale a parar entre lutas.
		if not UIManager.has_modal():
			break
		Career.simulate(w, b)
		if b.status == "feita":
			done += 1
			params["bout"] = b.id
	if UIManager.has_modal():
		UIManager.close_modal()
	if done > 0:
		GameManager.save_now()
	refresh()
	scroll_to_top()


## Os bônus da noite: a luta (os dois ganham) e até duas performances. Vem com a sugestão do matchmaker.
func _bonus(w: GameWorld, ev: FightEvent, fights: Array) -> Control:
	if _prize.is_empty():
		var idea := Org.auto_bonuses(w, ev)
		_prize = {"fotn": int(idea["fotn"]), "potn": (idea["potn"] as Array).duplicate()}
	var nights: Array = [[-1, I18n.t("Nenhuma")]]
	var people: Array = [[-1, I18n.t("Ninguém")]]
	for b: Bout in fights:
		if b.status != "feita":
			continue
		nights.append([b.id, "%s vs %s" % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()]])
		var f := w.fighter(int(b.result.get("winner_id", -1)))
		if f != null:
			people.append([f.id, f.short_name()])
	var v := OptionList.new()
	v.name = "Bonus"
	v.head(I18n.t("Bônus da noite: %s para cada") % Fmt.money(Org.BONUS))
	v.add(OptionRow.pick(I18n.t("Luta da noite"), nights, int(_prize["fotn"]), func(id: int): _prize["fotn"] = id))
	var rows: Array[OptionRow] = []
	var choose := func(_id: int) -> void:
		var picked: Array = []
		for r: OptionRow in rows:
			if int(r.value()) >= 0 and int(r.value()) not in picked:
				picked.append(int(r.value()))
		_prize["potn"] = picked
	for i in 2:
		var now: int = int(_prize["potn"][i]) if i < _prize["potn"].size() else -1
		rows.append(OptionRow.pick(I18n.t("Performance da noite"), people, now, choose))
		v.add(rows[i])
	return v


func _close(w: GameWorld, ev: FightEvent, bonuses: Dictionary) -> void:
	Org.close_event(w, ev, bonuses)
	GameManager.save_now()
	if not Org.event_bouts(w, ev).is_empty():
		Sfx.play("cash", -6.0)
		SeasonKit.celebrate_later(0.8)
	refresh()
	scroll_to_top()


func _report(w: GameWorld, ev: FightEvent, fights: Array) -> void:
	var main: Bout = fights.back() if not fights.is_empty() else null
	var poster := HubKit.sized(FightPoster.of_bout(w, main, ev), UILayout.side_by_side())
	if main != null:
		poster.open(_fight_sheet.bind(w, ev, main))
	var page := beside(poster, 1.05)
	page.add_child(OrgKit.accounts(w, ev, ev.report, I18n.t("Contas da noite")))
	var r := ev.report
	var won: Array = []
	var fb := w.bout(int(r.get("fotn", -1)))
	if fb != null:
		won.append([I18n.t("Luta da noite"), "%s vs %s" % [w.fighter(fb.a).short_name(), w.fighter(fb.b).short_name()]])
	for fid: Variant in r.get("potn", []):
		var f := w.fighter(int(fid))
		if f != null:
			won.append([I18n.t("Performance da noite"), f.short_name()])
	if not won.is_empty():
		page.add_child(DuelSheet.facts(won))
	WeekKit.presser_section(w, ev, page, refresh)
	var bill := CardBill.of_event(w, ev, null, func(b: Bout): _fight_sheet(w, ev, b), true)
	if bill != null:
		page.add_child(bill)
