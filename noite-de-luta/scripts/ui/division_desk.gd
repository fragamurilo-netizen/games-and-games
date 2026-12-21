class_name DivisionDesk
extends RefCounted
## O calendário do atleta e o caminho ao cinturão usam as mesmas datas da marcação.


static func status(w: GameWorld, f: Fighter) -> String:
	if f.retired:
		return I18n.t("Fim de carreira")
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada":
		var opp := w.fighter(b.other(f.id))
		if opp != null:
			return I18n.t("Contra %s · %s") % [opp.short_name(), GameWorld.fight_date_text(b.week, true)]
	if Reality.busy(f):
		return I18n.t("No reality")
	var week := Matchmaker.free_from(w, f)
	if week > w.week:
		var reason := I18n.t("Descanso")
		if f.suspension > 0:
			reason = I18n.t("Suspensão médica")
		if not f.injury.is_empty():
			reason = String(f.injury.get("name", I18n.t("Lesão")))
		if Doping.free_week(w, f) > w.week:
			reason = I18n.t("Suspensão por doping")
		return I18n.t("%s · retorno a partir de %s") % [reason, GameWorld.week_short(week)]
	if not Matchmaker.can_fight_on(w, f, w.week):
		return I18n.t("Indisponível nesta semana")
	return I18n.t("Livre para lutar")


static func return_card(w: GameWorld, f: Fighter) -> Control:
	if f.retired or f.bout_id >= 0 or Matchmaker.free_from(w, f) <= w.week:
		return null
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label(I18n.t("Volta ao octógono"), "Section"))
	var dates := []
	if f.rest_until > w.week:
		dates.append([I18n.t("Descanso"), f.rest_until])
	if f.suspension > 0:
		dates.append([I18n.t("Suspensão médica"), w.week + f.suspension])
	if not f.injury.is_empty():
		dates.append([I18n.t("Lesão e recondicionamento"), w.week + int(f.injury.get("weeks", 1)) + 2])
	if Doping.free_week(w, f) > w.week:
		dates.append([I18n.t("Antidoping"), Doping.free_week(w, f)])
	var first := Matchmaker.free_from(w, f)
	for item: Array in dates:
		var until := int(item[1])
		card.add_child(UIKit.kv(item[0], GameWorld.week_short(until)))
		card.add_child(UIKit.bar(until - w.week, first - w.week, UIColors.RED if until == first else UIColors.MUTED, 6))
	card.add_child(UIKit.label(I18n.t("Primeira semana possível · %s") % GameWorld.week_text(first), "H3", true))
	if Matchmaker.bookable(w, f) and Matchmaker.can_fight_on(w, f, first):
		card.add_child(UIKit.colored(I18n.t("Já pode negociar uma luta para depois da pausa."), UIColors.GREEN, "Small", true))
	return UIKit.card_panel(card)


static func title_race(w: GameWorld, div: String) -> Control:
	var booked := Titles.booked(w, div)
	var interim := Titles.interim_of(w, div)
	var why := Titles.champion_out(w, div)
	var line := I18n.t("Agenda e fase dos cinco primeiros")
	if booked != null:
		var a := w.fighter(booked.a)
		var b := w.fighter(booked.b)
		line = "%s vs %s · %s" % [a.short_name(), b.short_name(), GameWorld.fight_date_text(booked.week, true)]
	elif interim != null:
		line = I18n.t("Cinturão interino · %s") % interim.display_name()
	elif why != "":
		line = why
	else:
		var queue := Rankings.title_queue(w, div)
		if not queue.is_empty():
			line = I18n.t("Na frente da fila · %s") % queue[0].display_name()
	return UIKit.menu_row("trophy", I18n.t("Disputa pelo cinturão"), line, func(): open_race(w, div))


static func open_race(w: GameWorld, div: String) -> void:
	var box := UIKit.vbox(UITokens.S2)
	box.add_child(UIKit.kicker(Matchmaker.division_title(div), UIColors.ACCENT))
	box.add_child(UIKit.label(I18n.t("Disputa pelo cinturão"), "Title"))
	var champ := w.fighter(int(w.champions.get(div, -1)))
	var interim := Titles.interim_of(w, div)
	var booked := Titles.booked(w, div)
	if booked != null:
		var ev := w.event(booked.event_id)
		var label := I18n.t("Cinturão interino") if booked.interim else I18n.t("Cinturão em jogo")
		if interim != null and champ != null and booked.has(interim.id) and booked.has(champ.id):
			label = I18n.t("Unificação")
		box.add_child(UIKit.ink_link(func(card: VBoxContainer):
			card.add_child(UIKit.kicker(label + "  /  " + GameWorld.fight_date_text(booked.week, true)))
			card.add_child(FightKit.faceoff(w, w.fighter(booked.a), w.fighter(booked.b), 140, true, false, ArenaArt.fight(booked) == ArenaArt.Scene.TITLE))
			card.add_child(UIKit.label(ev.name + " · " + ev.city, "Small", true)), func():
				UIManager.close_modal()
				UIManager.push("event", {"id": booked.event_id})))
	else:
		var note := Titles.champion_out(w, div)
		if champ == null:
			note = I18n.t("Cinturão vago")
		elif interim != null:
			note = I18n.t("Unificação ainda sem data")
		elif note != "":
			note += I18n.t(" · possibilidade de interino")
		else:
			note = I18n.t("Defesa ainda sem data")
		box.add_child(UIKit.label(note, "H3", true))
	if champ != null:
		box.add_child(_row(w, champ, "C"))
	if interim != null:
		box.add_child(_row(w, interim, "CI"))
	box.add_child(UIKit.section_header(I18n.t("Ordem dos desafiantes")))
	box.add_child(UIKit.label(I18n.t("O número mostra o ranking. A fila considera as últimas 78 semanas e a posição de cada rival na data da luta."), "Small", true))
	for f: Fighter in Rankings.title_queue(w, div):
		if f != interim and f != champ:
			box.add_child(_row(w, f, str(w.rank_of(f))))
	box.add_child(UIKit.button(I18n.t("Fechar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(box, true)


static func _row(w: GameWorld, f: Fighter, badge: String) -> Control:
	var h := UIKit.hbox(10)
	var rank := UIKit.label(badge, "Section")
	rank.custom_minimum_size.x = 41
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rank.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(rank)
	h.add_child(FightKit.cutout(w, f, 88))
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UIKit.label(f.display_name(), "Section")
	title.uppercase = true
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(UIKit.fit_font(title, 18))
	var recent := f.record_text()
	if f.streak > 1:
		recent += I18n.t(" · %d vitórias seguidas") % f.streak
	elif f.streak < -1:
		recent += I18n.t(" · %d derrotas seguidas") % -f.streak
	v.add_child(UIKit.label(recent, "Meta"))
	if badge.is_valid_int():
		var claim := Rankings.claim_line(Rankings.claim(w, f))
		if not claim.is_empty():
			v.add_child(UIKit.label(claim, "Small", true))
	v.add_child(UIKit.label(status(w, f), "Small", true))
	h.add_child(v)
	return UIKit.tap_row(h, func():
		UIManager.close_modal()
		UIManager.push("fighter", {"id": f.id}))
