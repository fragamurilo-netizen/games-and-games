extends SceneTree
## Sonda do assistente: começa uma academia do zero, contrata um assistente da qualidade pedida,
## delega tudo e deixa a semana andar sozinha por N anos (o jogador não toca em nada). Mostra,
## ano a ano, o caixa, a reputação, o elenco, as lutas, os cinturões, o staff, a estrutura e
## quantas decisões ele tomou e errou. Serve para ver se o assistente é justo: o bom tem de
## render bem sem passar do jogador atento (tools/season_probe.gd), o fraco tem de custar caro.
## godot --headless --path . --script res://tools/assistant_probe.gd -- --years=6 --q=60 [--seed=2027] [--areas=propostas,camp]


func _initialize() -> void:
	var years := 6
	var q := 60.0
	var seed_v := 2027
	var areas := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--years="):
			years = int(a.substr(8))
		elif a.begins_with("--q="):
			q = float(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--areas="):
			areas = a.substr(8)
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, seed_v)
	w.tut["on"] = false
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var cand := StaffMarket.make(w, "assistente", q, r)
	w.staff_market.append(cand)
	var err := StaffMarket.hire(w, cand)
	if err != "":
		print("não contratou: ", err)
	var s := Assistant.who(w)
	print("semente %d, %d anos, assistente %s (média %d, salário %s): %s" % [seed_v, years, String(s["name"]), int(s["quality"]), Fmt.money(float(s["wage"])), str(s["attrs"])])
	if areas == "":
		Assistant.set_all(w, true)
	else:
		for k: String in areas.split(","):
			Assistant.set_area(w, k, true)
	var wins := 0
	var losses := 0
	var draws := 0
	var fights := 0
	var calls := 0
	var slips := 0
	var by_area := {}
	var seen := 0
	for i in years * 52:
		var y0 := w.year()
		Career.advance_week(w, false)
		# Lutas da casa que ninguém resolveu (não deveria sobrar nenhuma com o córner delegado).
		for b: Bout in Career.pending_user_bouts(w):
			if b.week < w.week:
				print("luta esquecida: ", b.id)
		var lg: Array = w.assist.get("log", [])
		var fresh: Array = lg.filter(func(e: Dictionary) -> bool: return int(e.get("n", 0)) > seen)
		for e: Dictionary in fresh:
			var a := String(e.get("a", ""))
			if a == "":
				continue
			calls += 1
			var st: Array = by_area.get(a, [0, 0])
			st[0] += 1
			if int(e.get("k", 0)) < 0 and not bool(e.get("r", false)):
				slips += 1
				st[1] += 1
			by_area[a] = st
			if bool(e.get("r", false)):
				fights += 1
				if int(e["k"]) > 0:
					wins += 1
				elif int(e["k"]) < 0:
					losses += 1
				else:
					draws += 1
		seen = int(w.assist.get("n", 0))
		if w.year() != y0:
			var t := w.user_team()
			var belts := 0
			for f: Fighter in w.user_fighters():
				if w.rank_of(f) == 0:
					belts += 1
			var lv := 0
			for k: String in Facilities.KEYS:
				lv += Facilities.level(t, k)
			print("%d: caixa %s · rep %.1f · elenco %d · cartel no córner %d-%d-%d · campeões %d · staff %d · estrutura %d · decisões %d, erros %d" % [y0, Fmt.money(t.balance), t.reputation, w.user_fighters().size(), wins, losses, draws, belts, t.staff.size(), lv, calls, slips])
			var cls: Array = Business.CLASS_ORDER.filter(func(k: String) -> bool: return Business.class_open(w, k)).map(func(k: String) -> String: return "%s %d" % [k, Business.class_students(w, k)])
			var sp := Business.sponsor(w)
			print("   negócios: preço %s · alunos %d/%d · turmas %s · loja %d (%s) · patrocínio %s · líquido %s/sem · total %s/sem" % [Business.price(w), Career.students(w), Career.student_demand(w), str(cls), Business.store_level(w), Fmt.money(Business.store_income(w)), ("%s %s" % [String(sp["name"]), Fmt.money(Business.weekly(sp))]) if not sp.is_empty() else "-", Fmt.money(Business.net(w)), Fmt.money(Career.weekly_net(w))])
			print("   equipe: ", ", ".join(w.user_fighters().map(func(f: Fighter) -> String: return "%s %s %s" % [f.short_name(), f.record_text(), w.rank_text(f)])))
	print("por área [decisões, erros]: ", by_area)
	print("últimas anotações:")
	for e: Dictionary in Assistant.recent(w, 12):
		print("   sem %d  %-12s %+d  %s" % [int(e["wk"]), String(e.get("a", "")), int(e.get("k", 0)), String(e["t"])])
	print("caixa de entrada pendente: ", Inbox.pending(w).map(func(m: Dictionary) -> String: return String(m["key"])))
	var js := JSON.stringify(w.to_dict())
	var w2 := GameWorld.from_dict(JSON.parse_string(js))
	print("save recarregado: áreas %s, diário %d" % [str(w2.assist.get("areas", {})), (w2.assist.get("log", []) as Array).size()])
	quit()
