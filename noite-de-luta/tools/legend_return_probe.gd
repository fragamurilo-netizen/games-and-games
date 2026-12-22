extends SceneTree
## godot --headless -s res://tools/legend_return_probe.gd
const Return := preload("res://scripts/systems/legend_return.gd")
var errors := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		push_error(what)


func _initialize() -> void:
	AppSettings.real_ufc = true
	RealWorld.pending = true
	var w := Org.new_career("UFC","UFC","USA",Color.RED,Color.BLACK,50000000.0,2027,"Las Vegas","UFC APEX",true)
	var f := History.fighter_of(w, "jones")
	var state := w.rng.state
	var cash := w.user_team().balance
	var record := f.record_text()
	print("Jon Jones ", w.age_of(f), " anos · ", Return.divisions(w,f), " · ", Return.block(w,f))
	_check(Return.block(w, f) == "", "Jones pode ouvir a proposta")
	_check(Return.divisions(w, f).has("M120"), "Ex-campeão também pode voltar nos pesados")
	var quote := Return.terms(w, f, "M120", 2)
	print("Condições ", quote)
	_check(quote.reason == "", "Contrato curto")
	_check(Return.terms(w, f, "M84", 1).reason != "", "Não oferecer categoria arbitrária")
	_check(Return.terms(w, f, f.division, 3).reason != "", "Máximo de duas lutas")
	var aldo := History.fighter_of(w, "aldo")
	_check(aldo != null and Return.block(w, aldo) != "", "Aposentadoria definitiva")
	f.birth_year -= 2
	_check(Return.terms(w,f,"M120",2).reason != "" and Return.terms(w,f,"M120",1).reason == "", "Aos 41 aceita conversar só sobre despedida")
	f.birth_year -= 3
	_check(Return.block(w,f) != "", "Limite de idade")
	f.birth_year += 5
	f.vida.catalogo_status = "falecido"
	_check(not Return.candidate(w, f), "Memorial")
	f.vida.erase("catalogo_status")
	f.suspension = 2
	_check(Return.sign_contract(w, f, quote) != "", "Suspensão entre proposta e assinatura")
	f.suspension = 0
	f.injury = {"weeks":1}
	_check(Return.block(w, f) != "", "Lesão")
	f.injury.clear()
	w.user_team().balance = 0.0
	_check(Return.sign_contract(w, f, quote) != "", "Sem caixa")
	w.user_team().balance = cash
	w.week += 1
	_check(Return.sign_contract(w, f, quote) != "", "Proposta vencida")
	w.week -= 1
	_check(w.rng.state == state and f.retired and w.user_team().balance == cash, "Consulta sem efeito na carreira")
	if not quote.reason.is_empty():
		quit(1)
		return
	_check(Return.sign_contract(w, f, quote) == "", "Assina")
	_check(Return.sign_contract(w, f, quote) != "", "Assinatura duplicada")
	_check(is_equal_approx(cash - w.user_team().balance, quote.fee), "Bônus debitado uma vez")
	_check(Promotions.on_roster(w, f) and f.division == "M120" and Org.eligible(w, f), "Entra no elenco")
	_check(f.record_text() == record and w.rank_of(f) > 15, "Cartel preservado, sem furar o top 15")
	_check(Matchmaker.free_from(w,f) >= quote.ready and not Matchmaker.can_fight_on(w,f,quote.ready - 1), "Respeita a preparação")
	_check(Matchmaker.purse(w, f, 2, false).show >= quote.floor, "Bolsa mínima")
	_check(Promotions.movements(w).front().kind == "volta", "Movimentação de retorno")
	var back := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	var loaded := back.fighter(f.id)
	_check(loaded.rest_until == quote.ready and int(loaded.promo.get("legend_n",0)) == 2 and loaded.record_text() == record, "Save da volta")
	_check(RealPhotos.eligible(loaded,back), "Lenda mantém a identidade real após a volta")
	back.week = int(quote.ready) - Matchmaker.BOOK_AHEAD - 1
	Vida.week(back)
	_check(not loaded.promo.has("legend_alert"), "Sem aviso durante a preparação")
	back.week += 1
	Vida.week(back)
	Inbox.scan(back)
	back.week += 1
	Vida.week(back)
	Inbox.scan(back)
	var alerts := back.inbox.filter(func(m: Dictionary): return m.t == "Retorno ao UFC" and m.act == "fighter" and m.arg.id == loaded.id)
	_check(alerts.size() == 1, "Aviso único com atalho para a ficha")
	var ev := Calendar._new_event(back, quote.ready, 2, "Teste", "Recife", "BRA", 12)
	var b := Bout.new()
	b.a = loaded.id
	b.b = -1
	b.event_id = ev.id
	b.result = {"method":"DEC"}
	loaded.streak = 1
	Promotions.after_fight(back, b, b.a)
	_check(int(loaded.promo.n) == 1 and not loaded.retired, "Segunda luta pendente")
	loaded.streak = 2
	Promotions.after_fight(back, b, b.a)
	_check(not loaded.retired and not loaded.promo.has("legend_fee") and int(loaded.promo.n) > 0, "Duas vitórias permitem continuar")
	var other := History.fighter_of(w, "rousey")
	_check(other != null, "Rousey no arquivo")
	if other != null:
		var farewell := Return.terms(w, other, other.division, 1)
		_check(Return.sign_contract(w,other,farewell) == "", "Despedida feminina")
		ev = Calendar._new_event(w, w.week + 30, 2, "Teste", "Recife", "BRA", 12)
		b.a = other.id
		b.event_id = ev.id
		Promotions.after_fight(w,b,b.a)
		_check(other.retired and not Promotions.on_roster(w,other) and Return.block(w,other) != "", "Despedida encerra o vínculo")
	print("Retorno de lendas · %d falhas" % errors)
	quit(int(errors > 0))
