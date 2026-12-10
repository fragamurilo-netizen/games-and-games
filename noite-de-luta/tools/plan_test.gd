extends SceneTree
## Teste rápido do plano de carreira (CareerPlan): metas por situação, a que o lutador quer,
## cumprir e vencer o prazo (moral, notícia, renovação), a volta pelo save, o selo nas propostas e
## o convite na caixa de entrada.
## godot --headless --path . --script res://tools/plan_test.gd

var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var y := w.year()
	var m := w.month()
	var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired)
	var am: Fighter = free.filter(func(f: Fighter) -> bool: return not f.is_pro())[0]
	var pro: Fighter = free.filter(func(f: Fighter) -> bool: return f.is_pro() and not Promotions.on_roster(w, f))[0]
	for f: Fighter in [am, pro]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 4}
		Alumni.joined(w, f)
	# Metas por situação.
	_ok(CareerPlan.options(w, am) == ["estreia", "vitorias"], "amador: estrear ou duas vitórias")
	_ok(CareerPlan.options(w, pro).has("subir") or CareerPlan.options(w, pro).has("ufc"), "profissional fora do UFC mira subir ou o UFC")
	var champ := w.fighter(int(w.champions.values()[0]))
	_ok(CareerPlan.options(w, champ).has("defesas"), "campeão pode mirar duas defesas")
	_ok(CareerPlan.options(w, am).has(CareerPlan.wish(w, am)), "a meta que ele quer está entre as opções")
	# Combinar.
	var morale0 := am.morale
	var msg := CareerPlan.start(w, am, CareerPlan.wish(w, am))
	_ok(CareerPlan.active(am) and msg != "", "plano combinado com o amador")
	_ok(am.morale > morale0, "combinar o que ele quer sobe a moral")
	_ok(CareerPlan.on_track(w, am), "plano novo está em dia")
	_ok(not CareerPlan.morale_factor(w, am).is_empty(), "plano pesa na moral")
	# Volta pelo save.
	var w2 := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	var am2 := w2.fighter(am.id)
	_ok(CareerPlan.active(am2) and String(am2.plan["g"]) == String(am.plan["g"]), "plano volta pelo save")
	# Atrasado: passou da metade sem progresso.
	am.plan["s"] = w.week - 40
	am.plan["e"] = w.week + 12
	_ok(not CareerPlan.on_track(w, am), "40 semanas sem progresso: atrasado")
	# Cumprir: estreia com vitória.
	CareerPlan.start(w, am, "estreia")
	am.record["w"] = int(am.record["w"]) + 1
	var m1 := am.morale
	var news0 := w.news.size()
	CareerPlan.week(w)
	_ok(String(am.plan.get("res", "")) == "ok", "vitória profissional cumpre a estreia")
	_ok(am.morale > m1, "cumprir sobe a moral")
	_ok(w.news.size() > news0, "cumprir vira notícia")
	_ok(CareerPlan.renew_mod(w, am) > 0.0, "quem cumpriu renova mais fácil")
	# Vencer o prazo.
	CareerPlan.start(w, pro, "ufc")
	pro.plan["e"] = w.week
	var m2 := pro.morale
	CareerPlan.week(w)
	_ok(String(pro.plan.get("res", "")) == "no", "prazo vencido sem contrato: não saiu")
	_ok(pro.morale < m2, "plano que não saiu derruba a moral")
	_ok(CareerPlan.renew_mod(w, pro) < 0.0, "quem viu o plano vencer desconfia na renovação")
	# Selo nas propostas.
	CareerPlan.start(w, pro, "vitorias")
	var o := {"fighter": pro.id, "event": -1}
	_ok(CareerPlan.offer_text(w, pro, o, {}).begins_with("Vencer"), "proposta conta para duas vitórias")
	CareerPlan.start(w, pro, "continental")
	_ok(CareerPlan.offer_text(w, pro, o, {}) == "", "proposta comum não conta para o cinturão do circuito")
	_ok(CareerPlan.offer_text(w, pro, {"fighter": pro.id, "event": -1, "belt": "CONMEBOL"}, {}) != "", "luta de cinturão do circuito conta")
	# Convite na caixa de entrada (aviso, não pendência).
	var free2: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired)
	var nf: Fighter = free2[0]
	nf.team_id = w.user_team_id
	nf.contract = {"cut": 0.2, "fights": 4}
	nf.team_since = w.week - 2
	Inbox.scan(w)
	var found := false
	for it: Dictionary in w.inbox:
		if String(it["key"]).begins_with("plano:%d:" % nf.id):
			found = not bool(it["pend"])
	_ok(found, "lutador sem plano ganha o convite como aviso")
	# Quem sai da equipe perde o plano.
	Signing.release(w, pro, false, "teste")
	CareerPlan.week(w)
	_ok(pro.plan.is_empty(), "quem sai da equipe perde o plano")
	# Algumas semanas de verdade com planos abertos.
	for i in 4:
		Career.advance_week(w, true)
	_ok(true, "4 semanas com planos abertos")
	print("FALHAS %d" % fails)
	quit(1 if fails > 0 else 0)
