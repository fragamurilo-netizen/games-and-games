extends "res://tools/career_diary_runner.gd"
## Provas da Presidência em um mundo que virou de ano pelo calendário real.
const Agreements := preload("res://scripts/systems/rival_commitments.gd")
const JournalTest := preload("res://scripts/systems/card_journal.gd")


func _cash_rows(w: GameWorld, prefix: String) -> Array:
	return w.user_team().ledger.filter(func(row: Dictionary) -> bool: return String(row.label).begins_with(prefix))


func _messages(w: GameWorld, key: String) -> Array:
	return w.inbox.filter(func(row: Dictionary) -> bool: return String(row.key) == key)


func _copy(w: GameWorld) -> GameWorld:
	return GameWorld.from_dict(w.to_dict().duplicate(true))


func _proposal(w: GameWorld, rr: Dictionary, item: Dictionary) -> Dictionary:
	return Agreements.propose(w,rr,int(item.event),int(item.opp),int(item.date),bool(item.title))


func _picks(w: GameWorld, rr: Dictionary, item: Dictionary) -> Array:
	var f := w.fighter(int(rr.f))
	var o := w.fighter(int(item.opp))
	var ev := w.event(int(item.event))
	return [Org.acceptance(w,ev,f,o,bool(item.title),Agreements.MULT)[0],
		Org.acceptance(w,ev,o,f,bool(item.title),Agreements.MULT)[0]]


func _set_refusal(w: GameWorld, chance: float) -> void:
	var r := RandomNumberGenerator.new()
	for seed in range(1,4096):
		r.seed = seed
		var state := r.state
		if r.randf() >= chance:
			w.rng.state = state
			return


func _controls(w: GameWorld, rr: Dictionary, item: Dictionary) -> void:
	var alt := _copy(w)
	var ev := alt.event(int(item.event))
	var f := alt.fighter(int(rr.f))
	var bal := alt.user_team().balance
	var rng := alt.rng.state
	var n := alt.bouts.size()
	var prev := int(f.promo.n)
	f.promo.n = 0
	_check(not _proposal(alt,rr,item).ok and alt.bouts.size() == n and alt.rng.state == rng,
		"Contrato expirado impede negociação, sem simular aceite")
	f.promo.n = prev
	var old_slots := ev.slots
	ev.slots = Org.event_bouts(alt,ev).size()
	_check(not _proposal(alt,rr,item).ok and alt.bouts.size() == n and alt.user_team().balance == bal,
		"Card cheio não reserva dinheiro nem inventa luta")
	ev.slots = old_slots
	var old := f.rest_until
	f.rest_until = alt.week + 20
	_check(not _proposal(alt,rr,item).ok,"Recuperação que passa da data bloqueia o confronto")
	f.rest_until = old
	var stale := item.duplicate()
	stale.date = int(stale.date)+1
	_check(not _proposal(alt,rr,stale).ok and alt.rng.state == rng,"Data mudou desde a abertura do modal")
	stale = item.duplicate()
	stale.title = not bool(stale.title)
	_check(not _proposal(alt,rr,stale).ok and alt.rng.state == rng,"A condição de cinturão não muda silenciosamente")
	alt.user_team().balance = 0.0
	_check(not _proposal(alt,rr,item).ok and alt.rng.state == rng,"Caixa não cobre reserva: não marca")
	alt.user_team().balance = bal
	alt.role = "empresario"
	_check(not _proposal(alt,rr,item).ok,"Empresário não recebe poderes exclusivos da Presidência")
	alt.role = "presidente"
	_set_refusal(alt,float(_picks(alt,rr,item)[0]))
	var no := _proposal(alt,rr,item)
	var after := alt.rng.state
	_check(not no.ok and alt.bouts.size() == n and alt.user_team().balance == bal and not Rival.raid(alt).is_empty(),
		"Recusa real das equipes não debita, não marca e mantém proposta rival em aberto")
	_check(not _proposal(alt,rr,item).ok and alt.rng.state == after,"Reabrir no mesmo dia não sorteia o aceite de novo")


func _broken(source: GameWorld, bid: int, neutral: bool) -> void:
	var w := _copy(source)
	var b := w.bout(bid)
	var row: Dictionary = Agreements.active(w)[str(bid)]
	var f := w.fighter(int(row.fighter))
	var cash := w.user_team().balance
	var rep := w.user_team().reputation
	var rnd := w.rng.state
	if neutral:
		Career.cancel_bout(w,b,"Arena indisponível por decisão independente")
	else:
		Org.cancel(w,b)
	var result: Dictionary = Agreements.history(w).back()
	_check(String(result.state) == ("changed" if neutral else "breached") and Agreements.active(w).is_empty(),"Rompimento por decisão e imprevisto externo são tratados separadamente")
	_check(w.user_team().balance == cash + float(row.bonus) and _cash_rows(w,"Estorno do compromisso").size() == 1 and w.rng.state == rnd,
		"Estorno é integral e um único; não consome sorteio")
	_check(is_equal_approx(w.user_team().reputation, rep if neutral else maxf(1.0,maxf(1.0,rep-Agreements.BREACH_REP)-0.4)),
		"Só romper voluntariamente afeta reputação")
	_check(neutral or int(f.promo.get("rvn",999)) <= w.week-52,"Rompimento reabre interesse rival sem forçar a transferência")
	_check(b.status == "cancelada" and w.fighter(b.a).bout_id < 0 and w.fighter(b.b).bout_id < 0,"Cancelamento não agenda luta sucessora por conta própria")
	var again := _copy(w)
	var f2 := again.fighter(f.id)
	var snapshot := [again.user_team().balance,again.user_team().reputation,f2.morale]
	Career.cancel_bout(again,again.bout(bid),"Tentativa de duplicar cancelamento")
	Agreements.week(again)
	Inbox.scan(again)
	Inbox.scan(again)
	var diary := JournalTest.rows(again.event(int(row.event)))
	var target := "compromisso_mudou" if neutral else "compromisso_quebrado"
	_check(diary.filter(func(entry: Dictionary) -> bool: return entry.kind == target).size() == 1
		and _messages(again,"rival_settle:%d" % bid).size() == 1 and snapshot == [again.user_team().balance,again.user_team().reputation,f2.morale],
		"Recarregar preserva o Diário, uma entrada na Caixa e nenhuma cobrança repetida")


func _watch_case(w: GameWorld, bid: int, eid: int) -> GameWorld:
	Career.parallel_fights = true
	while w.week < w.event(eid).week:
		Career.advance_week(w,true)
		if not _check(Agreements.active(w).has(str(bid)), "Compromisso segue no calendário até o card contratado"):
			return w
		await _frames(1)
	var b := w.bout(bid)
	var row: Dictionary = Agreements.active(w)[str(bid)]
	var plain := _copy(w)
	plain.support.erase(Agreements.KEY)
	Career.simulate(plain,plain.bout(bid))
	Career.simulate(w,b)
	var f := w.fighter(int(row.fighter))
	var copy_f := plain.fighter(f.id)
	var earn := float(f.earn.get("c",0.0))
	var cash := w.user_team().balance
	var r := w.rng.state
	_check(b.status == "feita" and String(Agreements.history(w).back().state) == "fulfilled","O confronto real no card cumpre a promessa independentemente do vencedor")
	_check(is_equal_approx(earn-float(copy_f.earn.get("c",0.0)),float(row.bonus)) and _cash_rows(w,"Estorno do compromisso").is_empty(),
		"A reserva chega uma vez ao atleta na luta, sem reembolso indevido")
	_check(w.rng.state == plain.rng.state and JSON.stringify(b.to_dict().res) == JSON.stringify(plain.bout(bid).to_dict().res),
		"Compromisso não mexe no motor ou resultado após a luta estar marcada")
	Agreements.on_result(w,b)
	Career.simulate(w,b)
	_check(cash == w.user_team().balance and earn == float(f.earn.get("c",0.0)) and r == w.rng.state,
		"Reabrir o resultado não repete pagamento ou sorteio")
	Career.advance_week(w,true)
	var done_ev := w.event(eid)
	_check(done_ev.closed and _cash_rows(w,"Reserva do compromisso").size() <= 1 and _cash_rows(w,"Estorno do compromisso").is_empty()
		and Agreements.history(w).filter(func(dep: Dictionary) -> bool: return int(dep.bout) == bid).size() == 1,
		"Encerrar o card e virar a semana preserva a destinação única da reserva")
	var continued := await _save(w,1)
	if continued != null:
		var ev := continued.event(eid)
		var journal := JournalTest.rows(ev)
		Inbox.scan(continued)
		_check(Agreements.active(continued).is_empty() and ev.bouts.count(bid) == 1
			and journal.filter(func(entry: Dictionary) -> bool: return entry.kind == "compromisso_cumprido").size()==1
			and _messages(continued,"rival_settle:%d" % bid).size()==1,"Continuar conserva a luta original, resultado e liquidação única")
		UIManager.push("event",{"id":eid,"bout":bid,"diary":true})
		await _frames()
		_check(_said("Compromisso cumprido") and _said("Reserva de"),"O Diário mostra por que foi cumprido e o destino da reserva")
		return continued
	return w


func _president_flow(w: GameWorld) -> void:
	# Apenas estado da fixture, para que caixa bancário de simulação automática
	# não varie com as despesas da carreira antes do teste de negociação.
	w.user_team().balance = 40000000.0
	Tutorial.skip(w)
	var rr := Rival.raid(w).duplicate()
	var options := Agreements.choices(w,rr)
	if not _check(w.week >= 52 and Rival.alive(w) and not rr.is_empty() and not options.is_empty(),
		"A liga nasceu após virada real e oferece pelo menos uma data elegível (semana %d)" % w.week):
		print("Diagnóstico da temporada: ",w.week," nome ",Rival.name(w)," oferta ",rr," motivo ",Agreements.reason(w,rr))
		return
	var selected: Dictionary = options[0]
	var ev := w.event(int(selected.event))
	print("Temporada real: ", w.week," · ",Rival.name(w)," · ",ev.name," · ",ev.week)
	_controls(w,rr,selected)
	var wallet := w.user_team().balance
	GameManager.use_slot(1)
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _frames()
	UIManager.push("inbox")
	await _frames()
	if not await _tap("Responder") or not await _tap("Negociar data no card"):
		return
	_check(_modal_has("as duas equipes") or _modal_has("reserva"),"A folha da rival explica a reserva e a data antes de marcar")
	if not await _tap(ev.name):
		return
	_check(_modal_has("Só se as duas equipes aceitarem") and w.user_team().balance==wallet and Agreements.active(w).is_empty(),
		"A confirmação mostra os termos e abrir o card não debita nem assina")
	_set_happy_rng(w,_picks(w,rr,selected))
	if not await _tap("Enviar contraproposta"):
		return
	var pending := Agreements.active(w)
	if not _check(pending.size()==1 and UIManager.current().screen_name=="org_event" and int(UIManager.current().params.id)==ev.id
		and _said("Compromisso assinado") and w.user_team().balance==wallet-Agreements.bonus(rr) and Rival.raid(w).is_empty(),
		"Ações reais da Caixa aceitam o acordo voluntário e abrem o Diário do card certo"):
		return
	var bid := int((pending.values()[0] as Dictionary).bout)
	var count := w.bouts.size()
	_check(not _proposal(w,rr,selected).ok and w.bouts.size()==count and _cash_rows(w,"Reserva do compromisso").size()==1,
		"Proposta já assinada não duplica luta nem reserva")
	_check(_messages(w,"rival_comp:%d" % bid).size() <= 1,"A fila não duplica a mensagem de compromisso ativo")
	var again := await _save(w,1)
	if not _check(again != null and Agreements.active(again).has(str(bid)) and again.bout(bid).week == int(selected.date),
		"Continuar mantém compromisso, atletas e data do card real"):
		return
	Inbox.scan(again)
	Inbox.scan(again)
	var m := _messages(again,"rival_comp:%d" % bid)
	_check(m.size()==1 and int(m[0].arg.id)==ev.id and not Inbox.interrupts(m[0]),"Fila tem destino real sem travar o avanço")
	UIManager.push("inbox")
	await _frames()
	if await _tap("Abrir Diário do Card"):
		_check(UIManager.current().screen_name == "org_event" and int(UIManager.current().params.id)==ev.id
			and _said("Compromisso assinado"),"A Caixa reabre o Diário exato sem remarcar")
	_broken(again,bid,false)
	_broken(again,bid,true)
	await _watch_case(again,bid,ev.id)


func _ready() -> void:
	var fresh := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture="):
			base_save = arg.substr(10)
		elif arg.begins_with("--current="):
			fresh = arg.substr(10)
	if base_save == "" or fresh == "" or GameManager.any_save():
		push_error("Informe fixtures descartáveis: 3.31 avançada e base reconstruída 3.32, em perfil vazio.")
		get_tree().quit(1)
		return
	var original = JSON.parse_string(FileAccess.get_file_as_string(base_save))
	var current = JSON.parse_string(FileAccess.get_file_as_string(fresh))
	if not _check(original is Dictionary and current is Dictionary,
			"As duas fixtures foram lidas através da interface nativa de save"):
		get_tree().quit(1)
		return
	var w := GameWorld.from_dict(original)
	var reconstructed := GameWorld.from_dict(current)
	_check(reconstructed.is_president() and reconstructed.week == w.week and reconstructed.bouts.size()==w.bouts.size()
		and Agreements.active(reconstructed).is_empty() and not Agreements.choices(reconstructed,Rival.raid(reconstructed)).is_empty(),
		"Save 3.32 reconstruído lê a mesma oportunidade sem migração destrutiva")
	get_tree().root.size = Vector2i(360,780)
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	AppSettings.reduce_motion = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames()
	await UIManager.screens_ready()
	AppSettings.real_ufc = false
	RealWorld.pending = false
	await _president_flow(w)
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()
	main.queue_free()
	await _frames()
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Compromisso de card · %d verificações · %d falhas" % [checks,fails])
	get_tree().quit(1 if fails > 0 else 0)
