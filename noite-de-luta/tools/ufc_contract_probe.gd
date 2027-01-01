extends SceneTree
## Mercado de uma carreira com o UFC. A consulta não consome sorteios nem altera a agenda.
const GM := preload("res://scripts/autoload/game_manager.gd")
var errors := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)


func _initialize() -> void:
	AppSettings.real_ufc = true
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLACK, 50000000., 2027, "Las Vegas", "UFC APEX", true)
	var trial := Fighter.new()
	trial.id = w.next_id
	trial.birth_year = w.year() - 24
	trial.last_fight_week = w.week
	trial.streak = 4
	trial.record.w = 4
	_check(Promotions.direct_path(w,trial,82) != "", "Quatro decisões pedem mais experiência")
	trial.record.ko_w = 3
	_check(Promotions.direct_path(w,trial,82) == "", "Invicto com três nocautes pode assinar")
	trial.last_fight_week = w.week - 54
	_check(Promotions.direct_path(w,trial,82) != "", "Inatividade adia a entrada")
	trial.last_fight_week = w.week
	trial.birth_year -= 13
	_check(Promotions.direct_path(w,trial,82) != "", "Veterano precisa de cartel")
	trial.record.w = 12
	_check(Promotions.direct_path(w,trial,82) == "", "Veterano em alta")
	var state := w.rng.state
	var next := w.next_id
	var pool := Promotions.prospects(w)
	_check(not pool.is_empty() and Promotions.movements(w).is_empty(), "mercado de abertura")
	if pool.is_empty():
		quit(1)
		return
	for p: Dictionary in pool:
		var athlete := w.fighter(int(p.id))
		_check(Promotions.recruit_block(w, athlete) == "" and athlete.bout_id < 0 and athlete.streak > 0, "prospecto livre %d" % athlete.id)
		_check(not Rival.signed(athlete) and not Leagues.signed(athlete) and not Promotions.on_roster(w, athlete), "sem conflito entre ligas")
	_check(w.rng.state == state and w.next_id == next, "consulta sem alterar o mundo")
	var new_face := w.fighter(int(pool[0].id))
	var div := new_face.division
	var belts := w.cont_belts.duplicate()
	var streak := new_face.streak
	w.cont_belts[Promotions.cont_key(Promotions.circuit_of(new_face), div)] = new_face.id
	for recent in [-1, 0, 1]:
		new_face.streak = recent
		_check((Promotions.recruit_block(w, new_face) == "") == (recent > 0), "fase do campeão regional %d" % recent)
	new_face.streak = streak
	w.cont_belts = belts
	var champ := w.fighter(int(w.champions[div]))
	_check(Promotions.dismiss_block(w, champ) != "", "campeão protegido")
	new_face.bout_id = 123
	_check(Promotions.recruit_block(w, new_face) != "", "revalidar ao assinar")
	new_face.bout_id = -1
	# Quem já lutou no UFC entra no registro como volta.
	var arrival := "volta" if new_face.promo.has("ex") or RealBouts.ufc_passage(w, new_face) else "entrada"
	Promotions.recruit(w, new_face)
	_check(Promotions.on_roster(w, new_face) and not Promotions.movements(w).is_empty(), "contratação")
	Promotions.recruit(w, new_face)
	_check(Promotions.movements(w).size() == 1 and Promotions.movements(w).front().kind == arrival, "contrato único")
	new_face.bout_id = 234
	_check(Promotions.dismiss_block(w, new_face) != "", "luta agendada protege o contrato")
	new_face.bout_id = -1
	Promotions.dismiss(w, new_face)
	_check(not Promotions.on_roster(w, new_face) and Promotions.movements(w).front().kind == "saida", "saída")
	var packed := GM.encode({"week": w.week}, w.to_dict())
	var back := GameWorld.from_dict(GM.decode(packed).data)
	var f := back.fighter(new_face.id)
	_check(JSON.stringify(Promotions.movements(back)) == JSON.stringify(Promotions.movements(w)), "movimentações no arquivo de carreira")
	Promotions.sign_up(back, f, "substituto")
	_check(not Promotions.on_roster(back, f) and not Promotions.dwcs_eligible(back, f), "sem retorno imediato")
	back.week += 28
	_check(Promotions.recruit_block(back, f) != "", "tempo sozinho não basta")
	for i in 2:
		f.history.append({"week": back.week - (1 - i) * 12, "tier": 1, "res": "V", "method": "FIN"})
	f.streak = 2
	f.last_fight_week = back.week
	Promotions.recruit(back, f)
	_check(Promotions.on_roster(back, f) and Promotions.movements(back).front().kind == "volta", "retorno por mérito")
	_review(back, f)
	_short_notice(w, w.fighter(int(pool[-1].id)))
	# Com as outras organizações vivas o extrato guarda o ano inteiro (3.65).
	var keep := 480 if Houses.active(back) else 160
	for i in keep + 1:
		Promotions._log(back, f, "renovacao", str(i), 4)
	_check(Promotions.movements(back).size() == keep and Promotions.movements(back).front().reason == str(keep), "histórico limitado e decrescente")
	print("Contratos UFC · %d atletas no radar · %d falhas" % [pool.size(), errors])
	quit(0 if errors == 0 else 1)


func _review(w: GameWorld, f: Fighter) -> void:
	w.week += 26
	f.history.clear()
	f.titles_won = 0
	f.promo.l = 3
	f.promo.n = 0
	# Mesmo retrospecto de três derrotas, contra adversários e em condições diferentes.
	for i in 3:
		var b := Bout.new()
		b.id = w.new_id()
		b.a = f.id
		b.b = int(w.champions[f.division])
		b.short_notice = f.id
		b.result = {"rb": 2, "edge": -80}
		w.bouts[b.id] = b
		f.history.append({"week": w.week - (2 - i) * 12, "tier": 2, "res": "D", "method": "DEC", "bout": b.id})
	var state := w.rng.state
	var tough := Promotions._form(w, f, true)
	_check(tough.tests == 3 and tough.relief == 3, "aceitou substituições difíceis")
	Promotions._review(w, f)
	_check(f.promo.get("n") == 2, "nova oportunidade em contrato curto")
	_check(Promotions.on_roster(w, f) and Promotions.movements(w).front().kind == "renovacao", "oposição forte e pouco aviso")
	for hist: Dictionary in f.history:
		var b := w.bout(int(hist.bout))
		b.result = {"rb": 40, "edge": 75}
		b.short_notice = -1
	var normal := Promotions._form(w, f, true)
	var active := Promotions.contract_review(w, f, normal)
	f.promo.n = 0
	var expired := Promotions.contract_review(w, f, normal)
	_check(active.risk < expired.risk and expired.exit, "fim do vínculo pesa mais")
	_check(Promotions.contract_review(w, f, tough).risk == 0, "calendário difícil atenua risco")
	f.bout_id = 123
	_check(not Promotions.contract_review(w, f, normal).exit, "compromisso ativo")
	f.bout_id = -1
	f.titles_won = 1
	_check(not Promotions.contract_review(w, f, normal).exit, "histórico de campeão")
	f.titles_won = 0
	f.promo.l = 0
	_check(not Promotions.contract_review(w, f, normal).exit, "não dispensar após vitória")
	f.promo.l = 2
	f.promo.n = 1
	for h: Dictionary in f.history:
		var bout := w.bout(int(h.bout))
		h.method = "TKO"
		bout.weigh = {"missed":[f.id]}
	var severe := Promotions._form(w, f, true)
	_check(severe.decisive == 3 and severe.misses == 3, "balança e derrotas contundentes")
	_check(Promotions.contract_review(w, f, severe).risk > 0 and Promotions.contract_review(w, f, normal).risk == 0, "revisão antecipada excepcional")
	f.promo.l = 6
	_check(Promotions.contract_review(w, f, severe).exit, "sequência muito longa")
	f.promo.l = 3
	f.promo.n = 0
	_check(state == w.rng.state, "revisão sem consumir sorteio da carreira")
	Promotions._review(w, f)
	_check(Promotions.movements(w).front().reason.begins_with("contrato não renovado"), "motivo de saída")
	_check(not Promotions.on_roster(w, f), "baixa performance e contrato encerrado")


func _short_notice(w: GameWorld, f: Fighter) -> void:
	var ev := Calendar._new_event(w, w.week, 2, "Teste", "Recife", "BRA", 12)
	var b := Bout.new()
	b.id = w.new_id()
	b.division = f.division
	b.event_id = ev.id
	b.a = f.id
	b.b = int(w.champions[f.division])
	b.short_notice = f.id
	b.status = "feita"
	b.result = {"method": "DEC", "winner_id": f.id}
	b.weigh = {"missed": [f.id]}
	Promotions.after_fight(w, b, f.id)
	_check(not Promotions.on_roster(w, f), "não estreia com contrato se falhar na balança")
	b.weigh.missed.clear()
	b.result.overturned = true
	Promotions.after_fight(w, b, f.id)
	_check(not Promotions.on_roster(w, f), "vitória anulada não garante contrato")
	b.result.overturned = false
	Promotions.after_fight(w, b, f.id)
	_check(Promotions.on_roster(w, f) and f.promo.how == "substituto", "substituto que venceu ganha contrato")
