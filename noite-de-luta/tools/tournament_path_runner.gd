extends Node
var out_dir := "user://qa-torneio-reconstruido"
var checks := 0
var fails := 0
## Fluxo da Agenda ao card, classificação da chave e premiação, com calendário real.
const Path := preload("res://scripts/systems/tournament_path.gd")
var simulate_managed := false


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		fails += 1
		push_error(label)
	return ok


func _frames(n := 9) -> void:
	for i in n:
		await get_tree().process_frame


func _tap(label: String) -> bool:
	var inside: Node = get_tree().root if UIManager._modals.is_empty() else UIManager._modals.back()
	for b: Button in inside.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and not b.disabled and (b.accessibility_name == label or b.text.to_lower() == label.to_lower() or _line_of(b) == label):
			_check(b.size.y >= 44, "Toque estreito: " + label)
			b.pressed.emit()
			await _frames()
			return true
	return _check(false,"Botão ausente: " + label)


## Com os gritos do córner no rodapé, quem só assiste pula o round pelo menu de pausa.
func _skip_round(fight: FightScreen) -> bool:
	fight._pause_menu()
	await _frames()
	return await _tap("Pular apresentação" if fight._held else "Pular o round")


func _fit(why: String) -> void:
	var sc := UIManager.current().scroll()
	var c := sc.get_child(0) as Control
	_check(c.get_combined_minimum_size().x <= sc.size.x + 3,"Tela sem cortar: " + why)


## O nome da linha do programa ("Última luta"), sem o valor da ponta.
func _line_of(b: Button) -> String:
	return (b as ProgrammeLine).title if b is ProgrammeLine else ""


## O jogador lê isto na tela: num texto, numa linha do programa ou na folha aberta.
func _said(needle: String) -> bool:
	var places: Array[Node] = [UIManager.current()]
	if not UIManager._modals.is_empty():
		places.append(UIManager._modals.back())
	for place in places:
		for label: Label in place.find_children("*", "Label", true, false):
			if label.text.contains(needle) and label.is_visible_in_tree():
				return true
		for name_: Control in place.find_children("*", "Control", true, false):
			if name_ is PosterLabel and name_.is_visible_in_tree() and (name_ as PosterLabel).text.contains(needle):
				return true
		for line: Button in place.find_children("*", "Button", true, false):
			if line is ProgrammeLine and line.is_visible_in_tree() and ((line as ProgrammeLine).title + "|" + (line as ProgrammeLine).value + "|" + (line as ProgrammeLine).note).contains(needle):
				return true
	return false


func _week(y: int, number: int) -> int:
	for i in 105:
		if Leagues.woy(i) == number and int(GameWorld.date_of(i).year) == y:
			return i
	return -1


func _save(w: GameWorld, slot: int) -> GameWorld:
	UIManager.close_all_modals()
	Tutorial.skip(w)
	GameManager.use_slot(slot)
	GameManager.start_career(w)
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames(14)
	if not await _tap("Continuar"):
		return null
	for i in 300:
		if GameManager.world != null and UIManager.current().screen_name == "hub":
			break
		await get_tree().process_frame
	if _check(GameManager.world != null and GameManager.world != w and GameManager.world.week == w.week,"Continua save do papel " + w.role):
		return GameManager.world
	return null


func _visible(label: String) -> bool:
	for b: Button in get_tree().root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and (b.accessibility_name == label or b.text == label or _line_of(b) == label):
			return true
	return false


func _modal_has(text: String) -> bool:
	if UIManager._modals.is_empty():
		return false
	for l: Label in UIManager._modals.back().find_children("*","Label",true,false):
		if l.is_visible_in_tree() and l.text.contains(text):
			return true
	return false


func _event_of(w: GameWorld, week: int) -> FightEvent:
	for e: FightEvent in w.events.values():
		if e.kind == "vfl" and e.week == week:
			return e
	return null


func _season_fixture(w: GameWorld, div: String) -> void:
	var seeds := []
	for old: Fighter in Leagues.roster(w,"vfl",div):
		old.league.clear()
	for i in 10:
		var athlete := FighterGenerator.make(w,div,74 - i,25,false,"USA")
		athlete.team_id = -1
		athlete.history.clear()
		athlete.rest_until = -999
		athlete.last_fight_week = -999
		athlete.vida["ram"] = false
		athlete.league = {"o":"vfl","n":12,"pay":2500.0}
		w.fighters[athlete.id] = athlete
		seeds.append(athlete.id)
	Leagues.state(w,"vfl")["season"] = {"y":w.year(), "b":{div:{"q":seeds.slice(0,8)}}}


func _advance_to(w: GameWorld, target: int) -> void:
	# A virada e o simulador são do jogo, sem inserir nenhum resultado no mata-mata.
	while w.week < target:
		if simulate_managed and not w.is_president():
			for ev: FightEvent in Calendar.events_in_week(w,w.week):
				for id: int in ev.bouts:
					var b := w.bout(id)
					if b != null and b.status == "marcada" and (w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b))):
						Career.simulate(w,b)
		GameManager.advance_week()
		await _frames(2)


func _run_live(b: Bout) -> bool:
	if not await _tap("Preparar a luta") or not await _tap("Assistir"):
		return false
	var fight := UIManager.current()
	if not _check(fight.screen_name == "fight" and fight.params.bout == b.id, "A preparação abriu a luta certa"):
		return false
	fight.set_process(false)
	for i in 20:
		if fight._state == "round":
			fight._process(2.0)
			if not await _skip_round(fight):
				return false
			for tick in 16:
				if fight._state != "round":
					break
				fight._process(1.0)
		elif fight._state == "corner":
			if not await _tap("Começar o %dº round" % (fight._e.round_no + 1)):
				return false
		elif fight._state == "recap":
			if not await _tap("Pular reprise"):
				return false
		elif fight._state == "done":
			break
		await _frames(2)
		fight.set_process(false)
	return _check(b.status == "feita" and await _tap("Voltar ao card") and UIManager.current().params.get("bout") == b.id,
		"A transmissão volta ao confronto resolvido na chave")


func _signature(w: GameWorld, b: Bout) -> String:
	var a := w.fighter(b.a)
	var z := w.fighter(b.b)
	return JSON.stringify([w.rng.state, w.next_id, w.bouts.size(), a.record,z.record,a.earn,z.earn,
		w.user_team().ledger, w.user_team().balance, w.news.size(), w.played_this_week, b.result, Leagues.season(w),
		Leagues.state(w,"vfl").hist])


func _calendar_card(event: FightEvent, bout: Bout, past: bool) -> bool:
	UIManager.goto("hub")
	await _frames()
	UIManager.push("circuito",{"tab":"agenda","scope":"draw","past":past})
	await _frames()
	if not await _tap(RealOrgs.title_of(GameManager.world, event)):
		return false
	_check(UIManager.current().screen_name == "event" and UIManager.current().params.id == event.id
		and UIManager.current().params.bout == bout.id and UIManager.current().params.event_tab == "bracket","Da Agenda ao confronto e à aba certos")
	_fit("Card de torneio")
	return true


func _phase_link(w: GameWorld, b: Bout, stage: String, label: String) -> bool:
	if not await _tap(label):
		return false
	var here := UIManager.current()
	var ok := _check(here.screen_name == "competicao" and here._stage == stage and here._div == b.division,
		"Chave da categoria, edição e fase certas")
	if ok:
		_check(here.screen_title == String(Promotions.ident_of_name(w, Leagues.short_of("vfl")).name)
			and int(here.params.edition) == int(GameWorld.date_of(b.week).year), "Nome da promoção correto no Mundo atual")
		_fit("Fase da competição")
	UIManager.back()
	await _frames()
	return ok


func _trail(w: GameWorld, which_slot: int) -> void:
	simulate_managed = false
	RealWorld.sync(w)
	var pfl := Leagues.world_tournament(w)
	var div := "M84" if pfl else "M66"
	var year := w.year()
	var qweek := _week(year,20 if pfl else 14)
	var sweek := _week(year,36 if pfl else 30)
	var fweek := _week(year,46)
	w.week = qweek - 2
	Leagues.ensure(w)
	_season_fixture(w,div)
	Calendar.ensure_events(w)
	var quarter_card := _event_of(w,qweek)
	if not _check(quarter_card != null,"Calendário criou a noite da primeira fase"):
		return
	Leagues.book(w)
	var first := Path.spotlight(w,quarter_card)
	if not _check(first != null and first.division == div,"O calendário normal marcou quartas: " + w.role):
		return
	if not w.is_president():
		var athlete := w.fighter(first.a)
		athlete.team_id = w.user_team_id
		athlete.contract = {"cut":0.2, "fee":0.0,"fights":8}
	Tutorial.skip(w)
	GameManager.use_slot(which_slot)
	GameManager.start_career(w)
	var first_id := first.id
	if not await _calendar_card(quarter_card,first,false):
		return
	_check(not _visible("Preparar a luta") and _visible("Ver esta fase na chave"),"Antecipar consulta não começa a luta")
	if not await _phase_link(w,first,"qf","Ver esta fase na chave"):
		return
	await _advance_to(w,qweek)
	first = w.bout(first_id)
	if not w.is_president():
		if not await _calendar_card(quarter_card,first,false) or not await _run_live(first):
			return
	else:
		if not await _calendar_card(quarter_card,first,false):
			return
		_check(_said("ao avançar a semana") and not _visible("Preparar a luta"),"Presidente vê o prazo sem controlar a liga rival")
		await _advance_to(w,qweek + 1)
		if not await _calendar_card(quarter_card,first,true):
			return
	var path := Path.read(w,first)
	if not _check(first.status == "feita" and int(path.qualified) >= 0 and first.has(int(path.qualified)),
		"Vitória/desempate registrado pelo motor e não inferido do ranking"):
		return
	var winner := w.fighter(int(path.qualified))
	var recent := _signature(w,first)
	if not await _tap("Ver consequências"):
		return
	_check(_modal_has(winner.display_name()) and _modal_has("prevista para") and not _visible("Abrir próxima luta da chave"),
		"Fase seguinte ainda não confirmada, sem abrir card fictício")
	_check(not _modal_has("Classificação da carreira") and not _visible("Ver classificação atual"),"Não mistura ranking da organização principal")
	if not await _phase_link(w,first,"sf","Ver fase seguinte"):
		return
	_check(_signature(w,first) == recent,"Consulta e retorno sem duplicar resultado ou saída financeira")
	UIManager.close_all_modals()
	UIManager.goto("hub")
	await _frames()
	await _advance_to(w,sweek - 2)
	var semi_card := _event_of(w,sweek)
	if not _check(semi_card != null,"Calendário criou a semifinal"):
		return
	path = Path.read(w,first)
	var semifinal: Bout = path.target.get("bout")
	if not _check(path.state == "confirmed" and semifinal != null and semifinal.has(winner.id) and semifinal.event_id == semi_card.id,
		"Fase programada abre o confronto certo quando o calendário montar a semifinal"):
		return
	UIManager.push("event",Path.card_route(quarter_card,first))
	await _frames()
	if not await _tap("Ver consequências") or not await _tap("Abrir próxima luta da chave"):
		return
	_check(UIManager.current().params.id == semi_card.id and UIManager.current().params.bout == semifinal.id,"Atalho identifica card e luta confirmada")
	# Dá continuidade ao mesmo universo no disco, não a um novo sorteio da chave.
	var saved := await _save(w,which_slot)
	if saved == null:
		return
	w = saved
	first = w.bout(first_id)
	var reread := Path.read(w,first)
	if not _check(not (reread.target as Dictionary).is_empty() and (reread.target.bout as Bout).id == semifinal.id,
		"Continuar reabre a data/agendamento anterior"):
		return
	# No trecho principal da carreira só a primeira luta precisa ser comandada.
	# Daqui em diante, as lutas da casa também passam pelo motor sem apresentação.
	simulate_managed = true
	await _advance_to(w,fweek + 1)
	var final_event := _event_of(w,fweek)
	if not _check(final_event != null,"Calendário criou a noite da final"):
		return
	var finished := Path.spotlight(w,final_event)
	if not _check(finished != null and finished.division == div and finished.status == "feita","Calendário concluiu finais sem duplicar etapa"):
		return
	var end := Path.read(w,finished)
	var champ := int(end.qualified)
	if not _check(end.state == "title" and champ >= 0 and Leagues.champion(w,"vfl",div).id == champ,
		"Título da edição confirmado pela chave, não pelo ranking"):
		return
	_check(float(end.award) == Leagues.prize(w) and champ == int(Leagues.season(w).b[div].ch),"Prêmio oficial do jogo registrado no resultado")
	var final_signature := _signature(w,finished)
	if not await _calendar_card(final_event,finished,true) or not await _tap("Ver consequências"):
		return
	_check(_modal_has("título da temporada") and _modal_has("Prêmio do título registrado") and _modal_has(Fmt.money(float(end.award))),
		"Final apresenta título e valor reais no modal")
	Career.simulate(w,finished)
	Career.resolve(w,finished,finished.result,null)
	Leagues._bracket_result(w,finished,int(finished.result.winner_id))
	_check(_signature(w,finished) == final_signature,"Reabrir/reprocessar não duplica bolsa, prêmio, histórico, título ou sorteio")
	var archive := GameWorld.from_dict(w.to_dict().duplicate(true))
	Leagues.state(archive,"vfl")["season"] = {"y":year + 1,"b":{}}
	archive.week = (int(finished.week / 8.0) + 6) * 8
	Career._trim(archive)
	var history := archive.bout(finished.id)
	if not _check(history != null and archive.event(finished.event_id) != null, "Limpeza do save preserva a final antiga da liga rival"):
		return
	var old := Path.read(archive,history)
	_check(old.state == "archive" and int(old.qualified) == champ and float(old.award) == float(end.award),
		"Edição seguinte não apaga final e prêmio já registrados")
	var cancelled := archive.bout(finished.id)
	cancelled.result["overturned"] = true
	var no_winner := Path.read(archive,cancelled)
	_check(int(no_winner.qualified) < 0 and no_winner.decision == "void","Resultado anulado não ganha selo de classificação")
	cancelled.result.erase("overturned")
	cancelled.result.erase("tournament")
	_check(int(Path.read(archive,cancelled).qualified) < 0,"Arquivo antigo sem prova não infere quem avançou")
	print("Temporada %d · %s · %s · %d → %d → %d" % [year,w.role,Leagues.short_of("vfl"),first_id,semifinal.id,finished.id])


func _ready() -> void:
	if GameManager.any_save():
		get_tree().quit(1)
		return
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	AppSettings.fight_view = "texto"
	AppSettings.reduce_motion = true
	get_tree().root.size = Vector2i(320,640)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames()
	await UIManager.screens_ready()
	AppSettings.real_ufc = false
	RealWorld.pending = false
	var manager := Career.new_career("Equipe Sertão","SER","BRA","Recife",Color.RED,Color.WHITE,500000.0,7100)
	await _trail(manager,1)
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()
	AppSettings.real_ufc = true
	RealWorld.pending = true
	var president := Org.new_career("UFC","UFC","USA",Color.RED,Color.BLACK,50000000.0,2028,"Las Vegas","UFC APEX",true)
	_check(Leagues.world_tournament(president),"Carreira com o formato PFL de oito categorias")
	await _trail(president,2)
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()
	main.queue_free()
	await _frames()
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Percurso das chaves · %d verificações · %d falhas" % [checks,fails])
	get_tree().quit(1 if fails > 0 else 0)
