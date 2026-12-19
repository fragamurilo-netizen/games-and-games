extends "res://tools/tournament_path_runner.gd"
## Botões reais, save-base 3.31 e controles sintéticos de anulação/balança.
const Diary := preload("res://scripts/systems/card_journal.gd")
const Impact := preload("res://scripts/systems/career_impact.gd")
const Cycle := preload("res://scripts/ui/career_cycle_kit.gd")
var base_save := ""


func _action(prefix: String) -> Button:
	var under: Node = get_tree().root if UIManager._modals.is_empty() else UIManager._modals.back()
	for b: Button in under.find_children("*","Button",true,false):
		var label := b.text if b.text != "" else b.accessibility_name
		if b.is_visible_in_tree() and not b.disabled and label.to_lower().begins_with(prefix.to_lower()):
			return b
	return null


func _tap_prefix(prefix: String) -> bool:
	var b := _action(prefix)
	if b == null:
		var under: Node = get_tree().root if UIManager._modals.is_empty() else UIManager._modals.back()
		var live := under.find_children("*","Button",true,false).filter(func(x: Button) -> bool: return x.is_visible_in_tree())
		print("Ações da sonda: ", live.map(func(x: Button) -> String: return x.text if x.text != "" else x.accessibility_name))
	if not _check(b != null,"Ação visível: " + prefix):
		return false
	_check(b.size.y >= 44,"Alvo de toque: " + prefix)
	b.pressed.emit()
	await _frames()
	return true


func _fixture(role: String) -> GameWorld:
	var filename := "1.55.0-presidente-26sem.json.gz" if role=="presidente" else "2.1.0-empresario-26sem.json.gz"
	var bytes := FileAccess.get_file_as_bytes("res://tests/saves/"+filename)
	var decoded: Dictionary = load("res://scripts/autoload/game_manager.gd").decode(bytes.decompress_dynamic(-1,FileAccess.COMPRESSION_GZIP))
	var parsed = decoded.get("data")
	if not _check(parsed is Dictionary,"Legacy fixture decode "+filename):
		return null
	var w := GameWorld.from_dict(parsed)
	w.event_counters["_real"]=1
	w.rng.seed=234
	w.role=role
	w.user_team().is_ufc=role=="presidente"
	return w

func _arena(w: GameWorld,name: String,wk: int) -> FightEvent:
	var e := FightEvent.new()
	e.id = w.new_id()
	e.name = name
	e.tier = 2
	e.week = wk
	e.slots = 5
	e.city = "Recife"
	e.nation = "BRA"
	w.events[e.id] = e
	return e


func _sport(w: GameWorld, base: float, div := "M70") -> Fighter:
	var f := FighterGenerator.make(w,div,base,25,false,"BRA")
	f.team_id = -1
	f.rest_until = -100
	f.last_fight_week = -100
	f.injury.clear()
	f.history.clear()
	f.vida["ram"] = false
	f.promo = {"org":"ufc","n":12,"s":w.week}
	w.fighters[f.id] = f
	return f


func _agenda(w: GameWorld,ev: FightEvent,past := false) -> bool:
	UIManager.goto("hub")
	await _frames()
	UIManager.push("circuito",{"tab":"agenda","scope":"2","past":past})
	await _frames()
	if not await _tap(ev.name):
		return false
	return _check(UIManager.current().params.id == ev.id and UIManager.current().screen_name == ("org_event" if w.is_president() and not past else "event"),
		"Agenda abre a noite certa em " + w.role)


func _play_from_plan(b: Bout, president := false) -> bool:
	if president:
		if not await _tap("Assistir ao confronto"):
			return false
	elif not await _tap("Preparar a luta") or not await _tap("Entrar no octógono"):
		return false
	var fight := UIManager.current()
	if not _check(fight.screen_name == "fight" and fight.params.bout == b.id and fight._stage.visible,"Abriu a luta prevista no 2D padrão"):
		return false
	fight.set_process(false)
	for i in 24:
		if fight._state == "round":
			fight._process(2.0)
			if not await _tap("Pular"):
				return false
			for k in 22:
				if fight._state != "round":
					break
				fight._process(1.0)
		elif fight._state == "corner":
			if not await _tap_prefix("Começar o "):
				return false
		elif fight._state == "recap":
			if not await _tap("Pular reprise"):
				return false
		elif fight._state == "done":
			break
		await _frames(2)
		fight.set_process(false)
	if not _check(b.status == "feita" and b.result.has("career_impact"),"Resultado real gravou impacto de ranking"):
		return false
	return await _tap("Voltar ao card") and _check(UIManager.current().params.get("id") == b.event_id,"Volta ao mesmo card, sem relutar")


func _once(w: GameWorld,b: Bout) -> String:
	return JSON.stringify([w.rng.state,w.next_id,w.bouts.size(),w.news.size(),w.user_team().balance,w.user_team().ledger,w.played_this_week,
		w.fighter(b.a).record,w.fighter(b.b).record,b.result,b.reel,w.rankings.M70])


func _manager() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(base_save))
	if not _check(data is Dictionary and (data.fighters as Array).size() == 1292 and (data.bouts as Array).size() == 204,"Usa save descartável gerado na 3.31 original"):
		return
	var w := GameWorld.from_dict(data)
	GameManager.use_slot(1)
	Tutorial.skip(w)
	var out := _arena(w,"Card QA original",w.week+1)
	var revised := _arena(w,"Card QA remarcado",w.week+1)
	var a := _sport(w,77)
	var z := _sport(w,69)
	a.team_id = w.user_team_id
	a.contract = {"cut":0.2,"fights":6}
	var original := Matchmaker.make_bout(w,out,a,z,false,true)
	Career.cancel_bout(w,original,"Lesão registrada no treino; atleta poupado de acordo com a comissão.")
	Career.cancel_bout(w,original,"Não deve substituir a primeira causa.")
	var b := Matchmaker.make_bout(w,revised,a,z,false,true)
	_check(Diary.rows(out).size() == 1 and int(Diary.rows(out)[0].bout_next) == b.id and Diary.rows(revised).size() == 1,
		"Remarcação é o exato par confirmado, sem repetir cancelamento")
	GameManager.start_career(w)
	if not await _agenda(w,out) or not await _tap("Diário do Card"):
		return
	_check(_said("Lesão registrada") and _said("Luta cancelada"),"Diário conserva causa registrada mesmo com card vazio")
	if not await _tap("Abrir luta remarcada"):
		return
	if not _check(UIManager.current().params.id == revised.id and UIManager.current().params.bout == b.id and not _visible("Preparar a luta"),
		"Próximo passo aponta para noite real e não libera luta antes da semana"):
		return
	UIManager.goto("hub")
	await _frames()
	var reopened := await _save(w,1)
	if reopened == null:
		return
	w = reopened
	var oid := out.id
	var bid := b.id
	b = w.bout(bid)
	revised = w.event(revised.id)
	_check(int(Diary.rows(w.event(oid))[0].bout_next) == bid,"Continuar retém o Diário e o destino do confronto")
	GameManager.advance_week()
	await _frames()
	w.rankings.M70.erase(b.a)
	w.rankings.M70.erase(b.b)
	w.rankings.M70.insert(2,b.a)
	w.rankings.M70.insert(9,b.b)
	var before := Impact.capture(w,b)
	if not await _agenda(w,revised) or not await _play_from_plan(b):
		return
	var sig := _once(w,b)
	if not await _tap("Ver consequências"):
		return
	_check(_modal_has("Antes → depois") and b.result.career_impact.before == before and b.result.career_impact.after == Impact.capture(w,b),
		"Empresário vê histórico real antes/depois, não ranking inventado")
	if await _tap("Ver classificação atual"):
		_check(UIManager.current().screen_name == "rankings" and UIManager.current().params.div == b.division,"Ranking abre a categoria certa")
	Career.simulate(w,b)
	Career.resolve(w,b,b.result,null)
	_check(_once(w,b) == sig,"Voltar/repetir não recalcula luta, ranking, pagamento ou sorteio")


func _set_happy_rng(w: GameWorld,chances: Array) -> void:
	# Controle de fixture: encontra uma sequência em que as duas equipes aceitem.
	var trial := RandomNumberGenerator.new()
	for seed in range(1,4096):
		trial.seed = seed
		var state := trial.state
		var ok := true
		for chance in chances:
			if trial.randf() >= float(chance):
				ok = false
				break
		if ok:
			w.rng.state = state
			return
	push_error("A fixture não encontrou semente de aceitação")


func _weight_control(w: GameWorld) -> void:
	var sandbox := GameWorld.from_dict(w.to_dict().duplicate(true))
	var e := _arena(sandbox,"Balança QA",sandbox.week)
	var a := _sport(sandbox,68,"M77")
	var z := _sport(sandbox,66,"M77")
	var bout := Org.book(sandbox,e,a,z,false,false,1.0)
	var spot := {"id":sandbox.new_id(),"kind":"peso","event":e.id,"bout":bout.id,"fighter":a.id,
		"opp":z.id,"week":sandbox.week,"kg":78.0,"limit":77.0,"refused":[]}
	sandbox.incidents.append(spot)
	bout.weigh = {"missed":[a.id],"kg":[78.0,77.0],"limit":77.0}
	var extra := FightWeek.catch_extra(sandbox,spot)
	var start := float(bout.purse_of(z.id).show)
	_set_happy_rng(sandbox,[FightWeek.catch_chance(sandbox,spot,true)])
	var res := FightWeek.catchweight(sandbox,spot,true)
	_check(res.ok and float(bout.purse_of(z.id).show) == start+extra and Diary.rows(e).size() == 1
		and Diary.rows(e)[0].kind == "combinado" and float(Diary.rows(e)[0].extra) == extra,
		"Peso combinado registra bolsa extra efetivamente prometida uma vez")
	_check(not FightWeek.catchweight(sandbox,spot,true).ok and float(bout.purse_of(z.id).show) == start+extra,
		"Reabrir acordo de peso não promete a bolsa duas vezes")


func _president() -> void:
	var w := Org.new_career("Liga Sul QA","LSQ","BRA",Color.RED,Color.BLACK,50000000.0,2103,"Recife")
	GameManager.use_slot(2)
	Tutorial.skip(w)
	# Carreira do Presidente nasce com cards pré-marcados. Nesta fixture isolada
	# removemos uma eventual defesa anterior antes de testar uma categoria aberta.
	w.interim.erase("M70")
	Org.Eliminators.entries(w).erase("M70")
	for booked: Bout in w.bouts.values().duplicate():
		if booked.division == "M70" and booked.status == "marcada" and (booked.title or booked.interim):
			Career.cancel_bout(w,booked,"A categoria usa outra fila nesta carreira de teste.")
	var today := _arena(w,"Noite da comissão",w.week)
	var champ := _sport(w,81)
	champ.record["w"] = maxi(1,int(champ.record["w"]))
	var a := _sport(w,76)
	var z := _sport(w,72)
	w.champions.M70 = champ.id
	w.rankings.M70 = [a.id,z.id]
	var b := Org.book(w,today,a,z,false,true,1.0)
	var hurt := _sport(w,64,"M77")
	var keep := _sport(w,64,"M77")
	var drop := Org.book(w,today,hurt,keep,false,false,1.0)
	FightWeek.injury(w,drop,hurt,"Corte no treino","no camp")
	var incident: Dictionary = FightWeek.pending(w,today)[0]
	var paid := float(drop.purse_of(keep.id).show)
	var cash := w.user_team().balance
	var ledger := w.user_team().ledger.size()
	var later := _arena(w,"Defesa futura QA",w.week+10)
	GameManager.start_career(w)
	if not await _agenda(w,today):
		return
	_check(_said("pendência no card") and _said("corte no treino"),"Presidente vê pendência e causa antes de simular")
	if not await _tap("Resolver pendências") or not await _tap("Resolver") or not await _tap_prefix("Cancelar e pagar"):
		return
	if not _check(drop.status == "cancelada" and Diary.rows(today).size() == 1 and float(Diary.rows(today)[0].cost) == paid
			and w.user_team().balance == cash-paid and w.user_team().ledger.size() == ledger+1,
		"O pagamento aprovado saiu uma vez e está no Diário"):
		return
	var after := w.user_team().balance
	if not _check(not FightWeek.cancel_injury(w,incident,true).ok and w.user_team().balance == after and Diary.rows(today).size() == 1,
		"Repetir uma ocorrência resolvida não paga nem grava duas vezes"):
		return
	_check(_said("Pago pela organização"),"Diário mostra o custo sem reabrir decisão")
	var before := Impact.capture(w,b)
	if not await _play_from_plan(b,true):
		return
	if not await _tap("Ver consequências"):
		return
	_check(_modal_has("Antes → depois") and b.result.career_impact.before == before and _action("Ver classificação atual") != null,
		"Presidente vê consequência no ranking a partir do card")
	var picked := Impact.next_defense(w,b.division)
	if not _check(not picked.is_empty(),"Sistema indica desafiante elegível na mesma divisão"):
		print("Defesa na sonda: actual=",w.champions.M70," esperado=",champ.id," titular elegível=",Org.eligible(w,champ),
			"interino=",Titles.interim_of(w,"M70")," defesa marcada=",Org.title_booked(w,"M70")," ranking=",w.rankings.M70,
			" desafio=",Org.division_reason(w,champ,a,"title"),"/",Org.division_reason(w,champ,z,"title"))
		return
	var contender := w.fighter(int(picked.candidate))
	var bad := _arena(w,"Data sem descanso",w.week+1)
	bad.slots = 0
	_check(not Org.division_date_reason(w,bad,champ,contender,"title").is_empty() and Org.division_date_reason(w,later,champ,contender,"title").is_empty(),
		"Uma data lotada/cedo demais não aparece como disponível")
	if not await _tap("Revisar próxima defesa") or not await _tap_prefix("Negociar ·"):
		return
	var options := Impact.dates(w,champ,contender,"title")
	if not _check(not options.is_empty(),"A negociação cita apenas cards válidos"):
		return
	var scheduled: FightEvent = options.front()
	var signature := _once(w,b)
	var no := Org.division_offer(w,bad,champ,contender,"title",1.0)
	_check(not no.ok and _once(w,b) == signature,"Tentativa inválida de defesa não consome sorteio nem dinheiro")
	_set_happy_rng(w,[Org.acceptance(w,scheduled,champ,contender,true,1.0)[0],Org.acceptance(w,scheduled,contender,champ,true,1.0)[0]])
	if not await _tap("Enviar proposta"):
		return
	var defense := Org.title_booked(w,b.division)
	if not _check(defense != null and defense.event_id == scheduled.id and defense.has(contender.id) and defense.has(champ.id),
		"Proposta pelo menu assinou a defesa no card efetivamente disponível"):
		return
	var defense_id := defense.id
	_check(not Org.division_offer(w,later,champ,contender,"title",1.0).ok and Org.title_booked(w,b.division).id == defense_id,
		"Não duplicou a defesa quando outra sessão tentou negociar")
	var event_id := today.id
	var bout_id := b.id
	var loaded := await _save(w,2)
	if loaded == null:
		return
	b = loaded.bout(bout_id)
	today = loaded.event(event_id)
	_check(Org.title_booked(loaded,b.division).id == defense_id and Diary.rows(today).size() == 1,
		"Reabrir preserva defesa, Diário e pagamento já efetuado")
	var voided := GameWorld.from_dict(loaded.to_dict().duplicate(true))
	var invalid := voided.bout(bout_id)
	invalid.result.overturned = true
	Cycle.show(voided,voided.event(event_id),invalid)
	await _frames()
	_check(_modal_has("Resultado anulado") and not _modal_has("Vitória de"),"Controle: anulação não ganha rótulo de vitória")
	UIManager.close_all_modals()
	_weight_control(loaded)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture="):
			base_save = arg.substr(10)
	if base_save == "" or GameManager.any_save():
		push_error("Informe fixture original legível e perfil descartável.")
		get_tree().quit(1)
		return
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	AppSettings.fight_view = "2d"
	AppSettings.reduce_motion = true
	get_tree().root.size = Vector2i(320,640)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames()
	await UIManager.screens_ready()
	AppSettings.real_ufc = false
	RealWorld.pending = false
	await _manager()
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()
	AppSettings.real_ufc = false
	RealWorld.pending = false
	await _president()
	UIManager.close_all_modals()
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()
	main.queue_free()
	await _frames()
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Diário e liga principal · %d verificações · %d falhas" % [checks,fails])
	get_tree().quit(1 if fails > 0 else 0)
