extends "res://tools/career_diary_runner.gd"
## Oferta real da presidência; condições de borda são controles qualificáveis.
func _booking_signature(w: GameWorld, ev: FightEvent) -> String:
	return JSON.stringify([w.rng.state,w.next_id,w.bouts.size(),ev.bouts,w.user_team().balance,w.user_team().ledger]).sha256_text()


func _blocked(w: GameWorld, ev: FightEvent, a: Fighter, b: Fighter, needle: String) -> void:
	var sig := _booking_signature(w, ev)
	var why := Org.offer_block(w, ev, a, b, false, false, 1.0)
	var result := Org.offer_bout(w, ev, a, b, false, false, 1.0)
	_check(not result.ok and result.text == why and why.to_lower().contains(needle.to_lower()), needle + " → " + why)
	_check(_booking_signature(w,ev)==sig, "Recusa sem sorteio, bolsa ou evento extra: " + needle)


func _run() -> void:
	var w := Org.new_career("Farol Match QA","FMQ","BRA",Color.BLACK,Color.GOLD,5000000.0,1913,"Recife")
	Tutorial.skip(w)
	var ev := _arena(w,"Farol · Agenda da presidência",w.week+8)
	var a := _sport(w,77.0)
	var b := _sport(w,72.0)
	var check_other := _sport(w,71.0,"M77")
	w.rankings.M70 = [a.id,b.id]
	# Campeão desocupado em outra luta não se confunde com uma vaga em jogo.
	var ch := _sport(w,80.0)
	w.champions.M70=ch.id
	b.rest_until=ev.week+1
	_blocked(w,ev,a,b,"descanso")
	b.rest_until=-100
	b.promo["rv"]=true
	_blocked(w,ev,a,b,"outra promoção")
	b.promo.erase("rv")
	_blocked(w,ev,a,check_other,"mesma categoria")
	_blocked(w,ev,a,a,"dois atletas")
	var other := _arena(w,"Outra noite QA",w.week+7)
	var marked := Matchmaker.make_bout(w,other,b,_sport(w,68.0),false,false)
	_blocked(w,ev,a,b,"luta marcada")
	Career.cancel_bout(w,marked,"Fixture: outro card sem janela.")
	b.rest_until=-100
	var first := ev.slots
	ev.slots=0
	_blocked(w,ev,a,b,"cheio")
	ev.slots=first
	ev.report.sales={}
	_blocked(w,ev,a,b,"já começou")
	ev.report.erase("sales")
	_check(Org.offer_block(w,ev,a,b,true,false,1.0).contains("campe"),"Luta comum não é título sem o campeão")
	w.role="empresario"
	_blocked(w,ev,a,b,"só a presidência")
	w.role="presidente"
	_check(Org.offer_block(w,ev,a,b,false,false,1.0).is_empty(),"A dupla elegível continua disponível")
	GameManager.use_slot(1)
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _frames()
	UIManager.push("book",{"event":ev.id,"div":"M70","a":a.id})
	await _frames()
	if not await _tap(b.display_name()):
		return
	_check(_modal_has("não é o resultado") and _modal_has("Disponíveis nesta data") and _modal_has("#1  ×  #2"),
		"Painel expõe fonte da chance, fila e preparação na data concreta")
	var action := _action("Oferecer a luta")
	if not _check(action!=null,"Envio acessível enquanto a dupla é válida"):
		return
	var before := _booking_signature(w,ev)
	b.rest_until=ev.week+1
	action.pressed.emit()
	await _frames()
	_check(action.disabled and _modal_has("descanso") and _booking_signature(w,ev)==before,"Estado mudou dentro da oferta: trava o botão sem consumir RNG")
	b.rest_until=-100
	UIManager.close_all_modals()
	await _frames()
	if not await _tap(b.display_name()):
		return
	_set_happy_rng(w,[Org.acceptance(w,ev,a,b,false,1.0)[0],Org.acceptance(w,ev,b,a,false,1.0)[0]])
	if not await _tap("Oferecer a luta"):
		return
	var booked := w.bout(a.bout_id)
	if not _check(booked!=null and booked.id==b.bout_id and booked.status=="marcada" and booked.event_id==ev.id,
		"Oferta feita pelo menu agenda exatamente uma luta na data válida"):
		return
	var id := booked.id
	var restored := await _save(w,1)
	_check(restored!=null and restored.event(ev.id).bouts.count(id)==1 and restored.bout(id).week==ev.week,"Continuar retém semana, dois atletas e uma única reserva")

	if restored != null:
		_team_title(restored, ch.id)


func _team_title(w: GameWorld, holder_id: int) -> void:
	var champ := w.fighter(holder_id)
	var rival := _sport(w, 79.0)
	var ev := _arena(w, "Defesa QA", w.week + 12)
	var team: Team = w.teams.values().filter(func(t: Team) -> bool: return not t.is_user).front()
	champ.team_id = team.id
	rival.team_id = team.id
	var existing := Org.title_booked(w, champ.division)
	if existing != null:
		_check(Org.division_date_reason(w, ev, champ, rival, "title") != "", "Respeita a defesa já marcada")
		Career.cancel_bout(w, existing, "Teste de nova defesa")
	w.champions[champ.division] = champ.id
	w.rankings[champ.division] = [rival.id]
	var before := _booking_signature(w, ev)
	var block := Org.offer_block(w, ev, champ, rival, false, true, 1.0)
	_check("academia" in block and _booking_signature(w, ev) == before, "Dupla da mesma equipe barrada na luta comum")
	var why := Org.division_date_reason(w, ev, champ, rival, "title")
	if not _check(why == "", "Defesa disponível para o número um " + why):
		return
	_set_happy_rng(w, [Org.acceptance(w, ev, champ, rival, true, 1.0)[0], Org.acceptance(w, ev, rival, champ, true, 1.0)[0]])
	var reply := Org.division_offer(w, ev, champ, rival, "title", 1.0)
	if not _check(reply.ok, "Colegas aceitaram a disputa " + reply.text):
		return
	var bout := w.bout(reply.bout)
	_check(bout.title and bout.rounds == 5 and champ.bout_id == rival.bout_id, "Defesa em cinco rounds")
	champ.camp["partner"] = rival.id
	_check(Camp.partner(w, champ) == null, "Os adversários não fazem sparring juntos")


func _ready() -> void:
	if not OS.get_user_data_dir().contains("CagePulse-QA-MatchPrez") or GameManager.any_save():
		get_tree().quit(90)
		return
	Portraits.process_mode=Node.PROCESS_MODE_DISABLED
	AppSettings.reduce_motion=true
	AppSettings.real_ufc=false
	RealWorld.pending=false
	get_tree().root.size=Vector2i(320,720)
	var main: Node=load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames()
	await UIManager.screens_ready()
	await _run()
	UIManager.close_all_modals()
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()
	main.queue_free()
	await _frames()
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main=null
	print("Casamento da presidência: ",checks," verificações; ",fails," falhas")
	get_tree().quit(1 if fails>0 else 0)
