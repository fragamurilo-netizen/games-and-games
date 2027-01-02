extends BaseScreen
## Uma noite de lutas vista de fora (empresário, fã): o cartaz com o card inteiro na mesma folha e, embaixo, as
## linhas do programa (encarada, horários, interesse do público, liga). Tocar numa luta abre a folha dela: por que
## ela vende, o que favorece cada um e o caminho até os dois.

const Editorial := preload("res://scripts/ui/event_type_kit.gd")
const UfcCard := preload("res://scripts/ui/ufc_card.gd")
const Cycle := preload("res://scripts/ui/career_cycle_kit.gd")
const Diary := preload("res://scripts/ui/card_diary_kit.gd")
const Tournament := preload("res://scripts/ui/tournament_path_kit.gd")
const ReignArt := preload("res://scripts/ui/title_art_kit.gd")
const Report := preload("res://scripts/systems/post_fight_report.gd")
const Film := preload("res://scripts/ui/screens/film_screen.gd")


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Evento"
	show_nav = false
	max_content_width = 1500


func refresh() -> void:
	var w := world()
	var ev := w.event(int(params["id"]))
	var c := reset()
	hide_footer()
	if ev == null:
		c.add_child(UIKit.state_block("empty", "Evento não encontrado"))
		return
	screen_title = RealOrgs.title_of(w, ev, false).get_slice(" · ", 0)
	UIManager.refresh_chrome()
	var fights := Card.bouts(w, ev)
	var main := _headliner(w, fights)
	var poster := HubKit.sized(FightPoster.of_bout(w, main, ev), HubKit.wide())
	if main != null:
		poster.open(_bout_sheet.bind(w, ev, main))
	var parts: Array = []
	# A noite do Contender Series é uma cena só: quem ficou com contrato, na mesma tela em que se escolhe (presidente).
	var series := ContenderKit.cabe(w, ev)
	var bill := null if series else CardBill.of_event(w, ev, main, func(b: Bout): _bout_sheet(w, ev, b), HubKit.wide())
	if series:
		var side := HubKit.wide()
		var scene := ContenderKit.noite(w, ev, func(b: Bout): _bout_sheet(w, ev, b), refresh, not side)
		if side:
			parts.append([HubKit.ACT, poster])
			parts.append([HubKit.LOOK, scene])
		else:
			poster.cut_low()
			var roll := UIKit.vbox(0)
			roll.add_child(poster)
			roll.add_child(scene)
			parts.append([HubKit.LOOK, roll])
	elif HubKit.wide() or bill == null:
		parts.append([HubKit.LOOK, poster])
		parts.append([HubKit.ACT, bill])
	else:
		# Em pé, o card continua na mesma folha do cartaz.
		poster.cut_low()
		var sheet := UIKit.vbox(0)
		sheet.add_child(poster)
		sheet.add_child(bill)
		parts.append([HubKit.LOOK, sheet])
	if fights.is_empty():
		parts.append([HubKit.LOOK, UIKit.label(_empty_words(), "", true)])
	parts.append([HubKit.LOOK, _reigns(w, ev, fights)])
	parts.append([HubKit.LOOK, _followed(w, ev)])
	parts.append([HubKit.LOOK if HubKit.wide() else HubKit.ACT, HubKit.index(_lines(w, ev, fights, main))])
	parts.append([HubKit.LOOK, _old_card(w, ev)])
	HubKit.arrange(c, parts)
	_foot(w, ev)
	# Quem chega por uma notícia de corte ou troca já encontra o diário aberto.
	if bool(params.get("diary", false)):
		params["diary"] = false
		Diary.show.call_deferred(w, ev)


func _empty_words() -> String:
	return I18n.t("As lutas desta noite ainda não foram anunciadas.")


## A luta que assina o cartaz: a principal ou, com o card aberto, o último confronto anunciado.
static func _headliner(w: GameWorld, fights: Array) -> Bout:
	var pick: Bout = null
	for b: Bout in fights:
		if w.fighter(b.a) != null and w.fighter(b.b) != null and (pick == null or not pick.main_event):
			pick = b
	return pick


func _lines(w: GameWorld, ev: FightEvent, fights: Array, main: Bout) -> Array:
	var out: Array = []
	if ev.kind == "dwcs" and ContenderSeries.fechada(w, ev) and not fights.is_empty() and Film.ready_for(w, ev, fights.back(), "contratos"):
		out.append(ProgrammeLine.make(I18n.t("Ver o anúncio dos contratos"), "", Film.open.bind(w, ev, fights.back(), "contratos")))
	elif main != null:
		for it: Array in Film.week(w, ev, main):
			out.append(ProgrammeLine.make(String(it[1]), "", Film.open.bind(w, ev, main, it[0])))
	if fights.any(func(b: Bout) -> bool: return not b.reel.is_empty()):
		out.append(ProgrammeLine.make("CagePulse TV", I18n.t("Melhores momentos"), UIManager.push.bind("highlights", {"event": ev.id})))
	if ev.kind == "vfl" and fights.any(func(b: Bout) -> bool: return b.lg.begins_with("vfl:")):
		out.append(ProgrammeLine.make(I18n.t("Chave do torneio"), Leagues.event_line(w, ev).get_slice(" · ", 0) if Leagues.event_line(w, ev).length() < 30 else "", func():
			var v := UIKit.vbox(UITokens.S2)
			v.custom_minimum_size.x = 560
			v.add_child(EventKit.tournament(w, ev, func(b: Bout):
				UIManager.close_modal()
				_bout_sheet(w, ev, b)))
			UIManager.show_modal(v, true)))
	if not fights.is_empty() and not ev.done and ev.week >= w.week:
		var h := Hype.event(w, ev)
		out.append(DuelSheet.hype_line(h))
	out.append(Diary.line(w, ev))
	out.append(ProgrammeLine.make(I18n.t("Horários e regras"), Promotions.venue(w, ev), _details.bind(w, ev, fights)))
	var ident := Promotions.identity(w, ev)
	out.append(ProgrammeLine.make(I18n.t("A liga"), String(ident.get("name", Rankings.tier_name(ev.tier))), UIManager.push.bind("competicao", {"series": Promotions.series_route(ident)})))
	if main != null:
		out.append(ProgrammeLine.make(I18n.t("Salvar o cartaz"), "", func():
			Moment.save(func() -> Control: return Moment.night_poster(w, ev, main), "cartaz-" + ev.name)))
	return out


## O que a noite mudou nos cinturões.
func _reigns(w: GameWorld, ev: FightEvent, fights: Array) -> Control:
	if not ev.done:
		return null
	var v := UIKit.vbox(2)
	for b: Bout in fights:
		if b.status != "feita":
			continue
		var track := Report.title(w, b)
		if track.is_empty() or not bool(track.known) or bool(track.void):
			continue
		for action: Array in track.events:
			var kind := String(action[0])
			var f := w.fighter(int(action[1]))
			if kind not in ["won", "defended", "retained"] or f == null or v.get_child_count() >= 4:
				continue
			v.add_child(PosterLabel.make(ReignArt.result_headline(kind, f.short_name()), 34, UIColors.TEXT, 92.0))
			v.add_child(UIKit.label(String(track.label), "Small", true))
	if v.get_child_count() == 0:
		v.free()
		return null
	return v


## A luta que o jogador acompanha: depois dela, quanto o ranking andou; antes, quando ela abre.
func _followed(w: GameWorld, ev: FightEvent) -> Control:
	var chosen := w.bout(int(params.get("bout", -1)))
	if Tournament.Path.valid(chosen) and chosen.event_id == ev.id and ev.kind == "vfl" and ev.bouts.has(chosen.id) \
			and chosen.status in ["marcada", "feita"] and w.fighter(chosen.a) != null and w.fighter(chosen.b) != null:
		return Tournament.featured(w, ev, chosen)
	var b := Cycle.spotlight(w, ev, int(params.get("bout", -1)))
	return Cycle.featured(w, ev, b) if b != null and b.status == "feita" else null


## Preparar a luta da casa é a ação da tela; sem ela, não há rodapé.
func _foot(w: GameWorld, ev: FightEvent) -> void:
	var b := Cycle.spotlight(w, ev, int(params.get("bout", -1)))
	if w.is_president() or b == null or b.status != "marcada":
		return
	if Cycle.openable(w, ev, b):
		DuelSheet.answers(footer(), [[I18n.t("Preparar a luta"), "PrimaryButton", Cycle.prepare.bind(w, ev, b)]])


func _old_card(w: GameWorld, ev: FightEvent) -> Control:
	if not ev.done or ev.week >= w.week - 38 or (w.is_president() and ev.tier == 2 and ev.week >= w.week - 104):
		return null
	if ev.kind == "vfl":
		return UIKit.label("Card antigo: as finais da temporada ficam no arquivo por cinco anos.", "Muted", true)
	return UIKit.label("Noite antiga: do card ficam guardadas as lutas de cinturão%s." % ("" if w.is_president() else " e as da sua equipe"), "Muted", true)


func _bout_sheet(w: GameWorld, ev: FightEvent, b: Bout) -> void:
	BoutSheet.open(w, ev, b, _facts(w, ev, b), _sheet_lines(w, ev, b))


func _facts(w: GameWorld, ev: FightEvent, b: Bout) -> Array:
	return BoutSheet.facts(w, ev, b)


func _sheet_lines(w: GameWorld, ev: FightEvent, b: Bout) -> Array:
	return BoutSheet.lines(w, ev, b, refresh)


## Horário, transmissão, regras da casa e a fase da competição.
func _details(w: GameWorld, ev: FightEvent, fights: Array) -> void:
	var ident := Promotions.identity(w, ev)
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Horários e regras"), "Title"))
	var channel := String(OrgLook.of(ident).get("channel", ""))
	var list: Array = [[I18n.t("Arena"), Promotions.venue(w, ev)], [I18n.t("Cidade"), "%s, %s" % [ev.city, DataDB.nation_name(ev.nation)]],
		[I18n.t("Data"), GameWorld.fight_date_text(ev.week, true, ev.weekday())]]
	if not ev.done:
		for block: Dictionary in Broadcast.blocks(ev, w):
			if String(block.k) != "early" or fights.size() > Card.main_card_size(ev) + 4:
				list.append([I18n.t(String(block.name)), "%dh" % posmod(int(block.hour), 24)])
		list.append([I18n.t("Transmissão"), channel])
	list.append([I18n.t("Lutas"), "%d" % fights.size() if ev.done or ev.slots <= 0 else I18n.t("%d de %d") % [fights.size(), ev.slots]])
	v.add_child(DuelSheet.facts(list))
	for text: String in [Leagues.event_line(w, ev), Promotions.profile_line(w, ev), " · ".join(Promotions.rules_lines(Promotions.rules(w, ev))), "" if ev.done else Broadcast.week_line(w, ev)]:
		if text != "":
			v.add_child(UIKit.label(text, "Small", true))
	if Promotions.org_key(w, ev) == "ufc":
		UfcCard.agenda_link(v, w, ev)
	UIManager.show_modal(v, true)
