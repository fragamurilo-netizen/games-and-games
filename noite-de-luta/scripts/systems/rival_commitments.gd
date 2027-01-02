extends RefCounted
## Contraproposta da Presidência: um confronto, card, data e reserva reais.
## Não substitui a negociação normal de bolsa nem força as equipes a aceitar.
const KEY := "rival_commitments_v1"
const Journal := preload("res://scripts/systems/card_journal.gd")
const MIN_NOTICE := 3
const MAX_NOTICE := 8
const MULT := 1.25
const HISTORY_MAX := 24
const BREACH_REP := 0.8


static func active(w: GameWorld) -> Dictionary:
	var st: Dictionary = w.support.get(KEY, {})
	return st.get("active", {})


static func history(w: GameWorld) -> Array:
	var st: Dictionary = w.support.get(KEY, {})
	return st.get("history", [])


static func bonus(raid: Dictionary) -> float:
	return snappedf(maxf(0.0, float(raid.get("bonus", 0.0))) * 0.5, 500.0)


static func _same_raid(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() \
		and int(a.get("f", -1)) == int(b.get("f", -2)) \
		and int(a.get("w0", -1)) == int(b.get("w0", -2)) \
		and int(a.get("until", -1)) == int(b.get("until", -2)) \
		and bonus(a) == bonus(b)


static func reason(w: GameWorld, raid: Dictionary) -> String:
	if not w.is_president() or not _same_raid(raid, Rival.raid(w)) or w.week > int(raid.get("until", -1)):
		return "A proposta rival não está mais na mesa."
	if int(raid.get("agenda_attempt", -1)) == w.week:
		return "As equipes já receberam esta contraproposta na semana. A oferta rival continua aberta até o prazo."
	var f := w.fighter(int(raid.f))
	if f == null or not Promotions.on_roster(w, f) or f.retired or Rival.signed(f) or Leagues.signed(f) or int(f.promo.get("n", 0)) <= 0:
		return "A estrela não tem contrato vigente com sua organização."
	if active(w).values().any(func(row: Dictionary) -> bool: return int(row.fighter) == f.id):
		return "Já existe um compromisso ativo para este atleta."
	var t := w.user_team()
	if t == null or t.balance < bonus(raid):
		return "O caixa não cobre a reserva do compromisso."
	return ""


static func _title(w: GameWorld, f: Fighter, o: Fighter) -> bool:
	return w.rank_of(f) == 0 or w.rank_of(o) == 0


static func date_reason(w: GameWorld, ev: FightEvent, f: Fighter, o: Fighter) -> String:
	if ev == null or ev != w.event(ev.id) or ev.tier != 2 or ev.closed or ev.done or ev.report.has("sales") \
		or ev.week < w.week + MIN_NOTICE or ev.week > w.week + MAX_NOTICE:
		return "Escolha uma noite aberta das próximas três a oito semanas."
	if f == null or o == null or f.id == o.id or f.division != o.division:
		return "Confronto indisponível nesta categoria."
	for fighter: Fighter in [f, o]:
		if not Promotions.on_roster(w, fighter) or int(fighter.promo.get("n", 0)) <= 0 or Rival.signed(fighter) or Leagues.signed(fighter):
			return "%s não tem contrato vigente na organização." % fighter.short_name()
	if _title(w,f,o):
		return Org.division_date_reason(w,ev,f,o,"title")
	var priority := Org.Eliminators.priority(w, f.division) if w.support.has(Org.Eliminators.KEY) else -1
	if priority in [f.id,o.id]:
		return "Há prioridade para disputar o cinturão antes deste compromisso."
	return Org.book_reason(w,ev,f,o)


## Até quatro datas, com uma luta elegível em cada. Revalidada no aceite.
static func choices(w: GameWorld, raid: Dictionary) -> Array:
	if reason(w,raid) != "":
		return []
	var f := w.fighter(int(raid.f))
	var opportunities := []
	var opponents := Org.roster(w, f.division)
	for ev: FightEvent in Org.upcoming_events(w):
		if ev.week > w.week + MAX_NOTICE:
			break
		if ev.week < w.week + MIN_NOTICE:
			continue
		var best := {}
		for o: Fighter in opponents:
			if date_reason(w,ev,f,o) != "":
				continue
			var title := _title(w,f,o)
			var sc := float(Org.acceptance(w,ev,f,o,title,MULT)[0]) * float(Org.acceptance(w,ev,o,f,title,MULT)[0])
			if best.is_empty() or sc > float(best.score):
				best = {"event":ev.id,"opp":o.id,"date":ev.week,"title":title,"score":sc}
		if not best.is_empty():
			opportunities.append(best)
			if opportunities.size() == 4:
				break
	return opportunities


static func propose(w: GameWorld, snapshot: Dictionary, event_id: int, opponent_id: int, date: int, title_expected: bool) -> Dictionary:
	var rr := Rival.raid(w)
	if not _same_raid(snapshot,rr):
		return {"ok":false,"text":"A proposta rival mudou. Confira a Caixa de entrada."}
	var error := reason(w,rr)
	if error != "":
		return {"ok":false, "text":error}
	var ev := w.event(event_id)
	var f := w.fighter(int(rr.f))
	var o := w.fighter(opponent_id)
	error = date_reason(w,ev,f,o)
	if error != "" or ev.week != date:
		return {"ok":false,"text":error if error != "" else "O card mudou de semana; confira a nova data antes de negociar."}
	var title := _title(w,f,o)
	if title != title_expected:
		return {"ok":false,"text":"A condição do cinturão mudou; confira os termos do confronto."}
	# A equipe pode recusar. Não desconta dinheiro, não marca data nem encerra
	# a oferta rival se o contrato de luta não for aceito pelos dois lados.
	rr["agenda_attempt"] = w.week
	var booked := Org.offer_bout(w,ev,f,o,title,false,MULT)
	if not bool(booked.get("ok",false)):
		return booked
	var b := w.bout(int(booked.bout))
	var amount := bonus(rr)
	w.user_team().add_money(w.week,"Reserva do compromisso · %s" % f.short_name(),-amount)
	var record := {"bout":b.id,"event":ev.id,"fighter":f.id,"opp":o.id,"date":ev.week,"bonus":amount,
		"at":w.week,"state":"active","title":title,"interim":b.interim,"team":w.user_team_id,
		"rival":Rival.name(w),"names":"%s × %s" % [f.display_name(),o.display_name()]}
	_register(w,record)
	w.rival.erase("raid")
	w.rival["kept"] = int(w.rival.get("kept", 0)) + 1
	var note := "%s aceitou ficar contra a proposta da %s. A luta foi aceita pelas equipes para %s. %s ficam em reserva e só vão ao atleta se o encontro acontecer." \
		% [f.short_name(),record.rival,GameWorld.fight_date_text(ev.week, true, ev.weekday()),Fmt.money(amount)]
	Journal.write(w,ev,b,"compromisso",note,{"date":ev.week,"held":amount})
	return {"ok":true,"text":note,"bout":b.id,"event":ev.id}


static func _register(w: GameWorld, row: Dictionary) -> void:
	var st: Dictionary = w.support.get(KEY, {})
	var pending: Dictionary = st.get("active", {})
	pending[str(int(row.bout))] = row
	st["active"] = pending
	w.support[KEY] = st


static func record_manager(w: GameWorld, ev: FightEvent, b: Bout, f: Fighter, proposal: Dictionary, rival_name: String) -> void:
	var o := w.fighter(b.other(f.id))
	var row := {"bout":b.id,"event":ev.id,"fighter":f.id,"opp":o.id,"date":ev.week,"bonus":0.0,
		"at":w.week,"state":"active","title":b.title,"interim":b.interim,"team":w.user_team_id,
		"manager":true,"proposal":proposal,"rival":rival_name,"names":"%s × %s" % [f.display_name(),o.display_name()]}
	_register(w,row)
	Journal.write(w,ev,b,"compromisso",
		"A oferta da %s ficou em espera: sua equipe confirmou a luta de %s no contrato atual. Não houve renovação, luvas nem mudança de liga." 		% [rival_name,GameWorld.fight_date_text(ev.week, true, ev.weekday())],{"date":ev.week})


static func _same_card(w: GameWorld, rr: Dictionary, b: Bout) -> bool:
	if b == null or b.id != int(rr.bout):
		return false
	var ev := w.event(int(rr.event))
	return ev != null and ev.tier == 2 and ev.id == b.event_id and ev.week == int(rr.date) and b.week == int(rr.date) and ev.bouts.has(b.id) \
		and b.has(int(rr.fighter)) and b.has(int(rr.opp)) 		and bool(rr.title) == b.title and bool(rr.get("interim",false)) == b.interim


static func on_result(w: GameWorld, b: Bout) -> void:
	if not w.support.has(KEY):
		return
	var rr: Dictionary = active(w).get(str(b.id), {})
	if rr.is_empty():
		return
	if b.status == "feita" and w.week == int(rr.date) and _same_card(w,rr,b):
		_close(w,rr,b,"fulfilled","O confronto acordado aconteceu no card e na data combinados; vale independentemente do resultado.")
	else:
		_close(w,rr,b,"changed","O confronto aconteceu fora dos termos combinados.")


static func on_change(w: GameWorld, b: Bout, why: String, org_choice := false) -> void:
	if not w.support.has(KEY):
		return
	var rr: Dictionary = active(w).get(str(b.id), {})
	if rr.is_empty():
		return
	_close(w,rr,b,"breached" if org_choice else "changed",why)


## Repara datas/cards que foram alterados fora do fluxo normal. Não cria
## lutas ou sorteios e não deduz cumprimento de um resultado antigo.
static func week(w: GameWorld) -> void:
	if not w.support.has(KEY):
		return
	for rr: Dictionary in active(w).values():
		var b := w.bout(int(rr.bout))
		if not _same_card(w,rr,b) or b.status != "marcada" or w.week > int(rr.date):
			_close(w,rr,b,"changed","A data venceu ou o card mudou sem o confronto combinado.")


static func _close(w: GameWorld, old: Dictionary, b: Bout, state: String, why: String) -> void:
	var pending := active(w)
	var key := str(int(old.bout))
	if not pending.has(key):
		return
	var row := old.duplicate(true)
	pending.erase(key)
	var st: Dictionary = w.support[KEY]
	var archive: Array = st.get("history",[])
	row["state"] = state
	row["closed"] = w.week
	row["cause"] = why
	archive.append(row)
	st["history"] = archive.slice(maxi(0,archive.size()-HISTORY_MAX))
	var f := w.fighter(int(row.fighter))
	var target := w.event(int(row.event))
	var t := w.team(int(row.team))
	var amount := float(row.bonus)
	var kind := "compromisso_mudou"
	var info := why
	if bool(row.get("manager",false)):
		if state == "fulfilled":
			kind = "compromisso_cumprido"
			info += " A oferta rival ficou recusada. Vale a bolsa do contrato vigente."
		else:
			info += " " + _manager_fallback(w,f,row)
	elif state == "fulfilled":
		kind = "compromisso_cumprido"
		Fortuna.earn(w,f,amount)
		info += " Reserva de %s destinada ao atleta." % Fmt.money(amount)
	elif t != null:
		var short := f.short_name() if f != null else "atleta"
		t.add_money(w.week,"Estorno do compromisso · %s" % short,amount)
		info += " Reserva de %s devolvida. Nenhum novo compromisso foi criado." % Fmt.money(amount)
		if state == "breached":
			kind = "compromisso_quebrado"
			t.reputation = maxf(1.0,t.reputation-BREACH_REP)
			if f != null:
				Morale.bump(w,f,-6.0,"A organização rompeu o compromisso")
				f.promo["rvn"] = mini(int(f.promo.get("rvn",w.week)),w.week-52)
			info += " A organização perde credibilidade e o atleta pode voltar a ouvir a rival."
	if target != null and b != null:
		Journal.write(w,target,b,kind,info,{"date":int(row.date),"settled":amount,"names":String(row.names)})

## Se o acordo não virou luta, restaura os termos enquanto ainda valerem.
## A decisão ganha outro ID (um botão antigo não volta a ser válido), mas
## duração, valor, opções, semana original e prazo não mudam ao abrir o save.
static func _manager_fallback(w: GameWorld, f: Fighter, row: Dictionary) -> String:
	if w.is_president() or w.user_team_id != int(row.team) or f == null or f.retired \
			or not w.is_user_fighter(f) or Leagues.signed(f) or Rival.signed(f) \
			or int(f.contract.get("fights", 0)) <= 0 or not Promotions.on_roster(w, f) \
			or int(f.promo.get("n", 0)) <= 0:
		return "O vínculo com a equipe ou a organização mudou; não foi aberta outra proposta."
	if not Decisions.find(w, "liga", f.id).is_empty():
		return "A proposta mais recente continua na Caixa de entrada."
	var old: Dictionary = row.get("proposal", {})
	if String(old.get("k", "")) != "liga" or int(old.get("f", -1)) != f.id:
		return "A proposta original não está disponível."
	if int(old.get("due", -1)) < w.week:
		f.league["ask"] = mini(int(f.league.get("ask", w.week)), w.week - 26)
		return "A proposta original saiu de validade. O atleta poderá receber novas ofertas, sem assinatura automática."
	if w.decisions.size() >= Decisions.MAX_OPEN:
		f.league["ask"] = mini(int(f.league.get("ask", w.week)), w.week - 26)
		return "A Caixa de entrada está cheia. Nenhuma outra decisão foi encerrada e ele poderá ouvir novas ofertas."
	var terms: Dictionary = (old.get("a", {}) as Dictionary).duplicate(true)
	var options: Array = (old.get("o", []) as Array).duplicate(true)
	# No JSON do save números inteiros aninhados voltam como floats.
	# Recuperamos apenas os tipos desse contrato, sem tocar no formato global.
	terms["n"] = int(terms.get("n", 0))
	terms["pay"] = float(terms.get("pay", 0.0))
	if not Leagues.KINDS.has(String(terms.get("o", ""))) or int(terms.n) <= 0 \
			or float(terms.pay) < 0.0 or options.is_empty():
		return "Os termos da proposta original não estão disponíveis."
	var d := Decisions.add(w, "liga", f.id, String(old.t), String(old.x), options, int(old.d), int(old.due), terms)
	d["wk"] = mini(w.week, int(old.get("wk", w.week)))
	return "A proposta rival voltou à Caixa de entrada com os termos e o prazo originais."
