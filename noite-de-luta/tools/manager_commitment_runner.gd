extends "res://tools/career_diary_runner.gd"
## Gera apenas a sobreposição controlada de propostas em save descartável
## e usa a Caixa, as duas ofertas nativas e o calendário real do empresário.
const Manager := preload("res://scripts/systems/manager_commitment.gd")
const Commitments := preload("res://scripts/systems/rival_commitments.gd")


func _copy(w: GameWorld) -> GameWorld:
	return GameWorld.from_dict(w.to_dict().duplicate(true))


func _fallback(w: GameWorld,bid: int,fid: int,prior: Dictionary,expired: bool) -> GameWorld:
	var alt := _copy(w)
	var b := alt.bout(bid)
	var f := alt.fighter(fid)
	if expired:
		# Isola a regra temporal. O percurso de cumprimento avança as
		# semanas pelo simulador normal; esta variante não injeta resultados.
		alt.week = int(prior.due)+1
	var bal := alt.user_team().balance
	var size := alt.bouts.size()
	Career.cancel_bout(alt,b,"Adversário deixou o card")
	var rd := Decisions.find(alt,"liga",fid)
	if expired:
		_check(rd.is_empty() and int(f.league.get("ask",0)) <= alt.week-26,
			"Prazo acabou: não restaura oferta velha, libera negociação futura")
	else:
		_check(not rd.is_empty() and int(rd.due) == int(prior.due) and rd.a == prior.a and rd.o == prior.o and int(rd.wk) == int(prior.wk) and int(rd.id) != int(prior.id) and not Leagues.signed(f),
			"Antes do prazo: volta a mesma proposta sem mudar valor, duração ou prazo")
	_check(alt.user_team().balance==bal and alt.bouts.size()==size and alt.bout(bid).status=="cancelada"
		and Commitments.active(alt).is_empty(),"Não cobra reserva, não transfere atleta nem inventa nova data")
	var reload := _copy(alt)
	Career.cancel_bout(reload,reload.bout(bid),"Tentativa de reabrir a mesma ocorrência")
	Commitments.week(reload)
	_check(reload.decisions.filter(func(d: Dictionary) -> bool: return d.k=="liga" and int(d.f)==fid).size() == (0 if expired else 1)
		and Commitments.history(reload).size()==1 and reload.user_team().balance==bal,"Continuar não duplica mensagem ou ação após cancelamento")
	return reload


func _flow(w: GameWorld) -> void:
	var f := _sport(w,73)
	var o := _sport(w,69)
	f.team_id = w.user_team_id
	f.contract = {"cut":0.2,"fights":6}
	var ev := _arena(w,"Proposta de card da liga atual",w.week+5)
	w.rankings.M70.append(f.id)
	w.rankings.M70.append(o.id)
	Leagues._offer_user(w,f,"vfl")
	var d := Decisions.find(w,"liga",f.id).duplicate(true)
	_check(not d.is_empty() and Manager.options(w,d).is_empty(),"Proposta externa sozinha não inventa uma data na liga atual")
	var offer := Matchmaker._offer_dict(w,f,o,ev)
	w.offers.append(offer)
	_check(Manager.options(w,d).size()==1,"Uma oferta real da promoção atual vira opção de calendário")
	var alt := _copy(w)
	var before := alt.rng.state
	var not_old := offer.duplicate()
	not_old.show = float(offer.show)+1.0
	var changed := Manager.sign(alt,int(d.id),not_old)
	_check(not changed.ok and String(changed.text).contains("termos") and alt.rng.state==before
		and not Decisions.by_id(alt,int(d.id)).is_empty(),"Aceite de bolsa obsoleta não gasta a luta nem descarta a rival")
	var old := alt.fighter(f.id)
	old.contract.fights = 0
	_check(not Manager.sign(alt,int(d.id),offer).ok and alt.fighter(f.id).bout_id < 0,"Não usa esta escolha se o vínculo com a academia expirou")
	old.contract.fights = 6
	alt.week = int(offer.expires)+1
	_check(not Manager.sign(alt,int(d.id),offer).ok and alt.offers.has(Manager.find_offer(alt,int(offer.id))),
		"Oferta de luta vencida não é marcada nem apagada como efeito colateral")
	var cash := w.user_team().balance
	var promo := f.promo.duplicate(true)
	GameManager.use_slot(1)
	Tutorial.skip(w)
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _frames()
	UIManager.push("inbox")
	await _frames()
	if not await _tap("Decidir") or not await _tap("Comparar datas do contrato atual") or not await _tap(ev.name):
		return
	_check(_modal_has("pela vitória") and not Decisions.by_id(w,int(d.id)).is_empty() and f.bout_id < 0,
		"Conferir a data mostra a bolsa real e não escolhe antes do aceite")
	if not await _tap("Confirmar luta e ficar"):
		return
	var bid := f.bout_id
	var b := w.bout(bid)
	var fid := f.id
	var eid := ev.id
	if not _check(b != null and UIManager.current().screen_name=="event" and int(UIManager.current().params.id)==eid
		and _said("Compromisso assinado") and not Leagues.signed(f) and f.promo==promo and w.user_team().balance==cash,
		"Decisão confirma a luta real, preserva contrato e caixa, abre o Diário"):
		return
	_check(Decisions.by_id(w,int(d.id)).is_empty() and b.purse_of(fid).show==offer.show and b.purse_of(fid).win==offer.win
		and not Manager.sign(w,int(d.id),offer).ok and ev.bouts.count(bid)==1,"Aceita a bolsa atual e não duplica a proposta")
	var resumed := await _save(w,1)
	if not _check(resumed != null and Commitments.active(resumed).has(str(bid)) and resumed.bout(bid).week==ev.week,
		"Continuar reabre a promessa no calendário sem dupla marcação"):
		return
	var cancelled := _fallback(resumed,bid,fid,d,false)
	_fallback(resumed,bid,fid,d,true)
	var cancelled_reloaded := await _save(cancelled,1)
	if not _check(cancelled_reloaded != null, "Continuar também reabre a carreira depois do card cancelado"):
		return
	var restored := Decisions.find(cancelled_reloaded,"liga",fid)
	Inbox.scan(cancelled_reloaded)
	if not _check(not restored.is_empty() and int(restored.a.n)==int(d.a.n) 			and float(restored.a.pay)==float(d.a.pay) and int(restored.due)==int(d.due) 			and Inbox.pending(cancelled_reloaded).size() >= 1,
			"A Caixa reabre a duração, bolsa e prazo originais depois de gravar a anulação"):
		return
	UIManager.push("inbox")
	await _frames()
	if not await _tap("Decidir"):
		return
	_check(_modal_has("Proposta da VFL") and _modal_has("Recusar"), "Oferta restaurada tem a opção de recusar de verdade")
	if not await _tap("Recusar"):
		return
	UIManager.close_all_modals()
	_check(Decisions.find(cancelled_reloaded, "liga", fid).is_empty()
		and not Leagues.signed(cancelled_reloaded.fighter(fid)) and cancelled_reloaded.user_team().balance == cash,
		"Recusar a proposta restaurada não assina nem cobra e fecha a única decisão")
	Career.parallel_fights = true
	while resumed.week < resumed.bout(bid).week:
		Career.advance_week(resumed,true)
		await _frames(1)
		if not _check(Commitments.active(resumed).has(str(bid)),"A semana avança sem confirmar outra luta em nome do empresário"):
			return
	var ctrl := _copy(resumed)
	ctrl.support.erase(Commitments.KEY)
	var replayed := resumed.bout(bid)
	Career.simulate(ctrl,ctrl.bout(bid))
	Career.simulate(resumed,replayed)
	var count := Commitments.history(resumed).size()
	_check(count==1 and Commitments.history(resumed)[0].state=="fulfilled" and Commitments.active(resumed).is_empty() and replayed.status=="feita",
		"A luta na data resolve o compromisso uma única vez")
	_check(resumed.rng.state==ctrl.rng.state and JSON.stringify(replayed.to_dict().res)==JSON.stringify(ctrl.bout(bid).to_dict().res)
		and resumed.user_team().balance==ctrl.user_team().balance,"O contrato condicional não altera resultado, RNG ou dinheiro da luta real")
	Career.simulate(resumed,replayed)
	Inbox.scan(resumed)
	Inbox.scan(resumed)
	var msgs := resumed.inbox.filter(func(row: Dictionary) -> bool: return row.key=="rival_settle:%d" % bid)
	_check(Commitments.history(resumed).size()==count and msgs.size()==1 and int(msgs[0].arg.id)==eid,
		"Ver resultado e atualizar a Caixa não repete a consequência")
	var last := await _save(resumed,1)
	_check(last != null and Commitments.history(last).size()==1 and last.event(eid).bouts.count(bid)==1,
		"O save final preserva a luta, o compromisso e o término")


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture="):
			base_save = arg.substr(10)
	if base_save == "" or GameManager.any_save():
		push_error("Use o save-base empresário 3.31 com um perfil descartável.")
		get_tree().quit(1)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(base_save))
	if not _check(data is Dictionary and data.fighters.size()==1292,"Fixture de empresário gerada pela 3.31 original"):
		get_tree().quit(1)
		return
	get_tree().root.size = Vector2i(320,720)
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	AppSettings.reduce_motion = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames()
	await UIManager.screens_ready()
	AppSettings.real_ufc = false
	RealWorld.pending = false
	await _flow(GameWorld.from_dict(data))
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()
	main.queue_free()
	await _frames()
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Compromisso do empresário · %d verificações · %d falhas" % [checks,fails])
	get_tree().quit(1 if fails else 0)
