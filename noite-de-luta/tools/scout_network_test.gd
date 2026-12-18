extends SceneTree
## Teste do departamento de olheiros (ScoutNetwork e ScoutReport), sem tela:
## godot --headless --path . --script res://tools/scout_network_test.gd [-- --dist]
## - rede: casa em 50, região em foco sobe, foco respeita as vagas e cobra por mês;
## - o conhecimento de base acompanha a cobertura;
## - pedido de busca cobra, entrega nomes do filtro, avisa e sobrevive ao save;
## - indicações do mês no empresário e no presidente;
## - relatório e nota não mexem no sorteio do mundo;
## - save antigo (sem as chaves novas) abre igual.
## Com --dist, mostra quantas notas de cada letra o mercado tem.

var checks := 0
var failures := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHOU: ", what)


func _initialize() -> void:
	_manager()
	_president()
	print("Olheiros • %d verificações • %d falhas" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _scout(w: GameWorld, q: int) -> void:
	var t := w.user_team()
	var cands: Array = w.staff_market.filter(func(c: Dictionary) -> bool: return String(c.get("role", "")) == "olheiro")
	_check(not cands.is_empty() and StaffMarket.hire(w, cands[0]) == "", "contrata um olheiro")
	t.staff_of("olheiro")["quality"] = q


func _dist(w: GameWorld, label: String) -> void:
	var count := {}
	var total := 0
	for f: Fighter in w.fighters.values():
		if not ScoutNetwork.available(w, f) or (w.is_president() and not f.is_pro()):
			continue
		var g := ScoutReport.grade(w, f)
		count[g] = int(count.get(g, 0)) + 1
		total += 1
	var ms: Array = []
	for f: Fighter in w.fighters.values():
		if ScoutNetwork.available(w, f) and (f.is_pro() or not w.is_president()):
			ms.append(ScoutReport.margin(w, f))
	ms.sort()
	var pct := PackedStringArray()
	for p: float in [0.1, 0.25, 0.5, 0.75, 0.9, 0.95]:
		pct.append("p%d %.1f" % [int(p * 100), float(ms[int(p * (ms.size() - 1))])])
	print(label, " margem: ", "  ".join(pct))
	var parts := PackedStringArray()
	for g: String in ScoutReport.ORDER + [""]:
		parts.append("%s %d (%.1f%%)" % [g if g != "" else "-", int(count.get(g, 0)), 100.0 * int(count.get(g, 0)) / maxi(1, total)])
	print("%s: %d disponíveis · %s" % [label, total, "  ".join(parts)])


func _manager() -> void:
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var t := w.user_team()
	_check(ScoutNetwork.slots(w) == 0 and ScoutNetwork.brief_block(w, "") != "", "sem olheiro não há rede nem pedido")
	_scout(w, 72)
	var home := ScoutNetwork.home(w)
	_check(home == "CONMEBOL", "casa do Brasil é a América do Sul")
	_check(is_equal_approx(ScoutNetwork.coverage(w, home), ScoutNetwork.HOME_FLOOR), "casa começa em 50")
	_check(ScoutNetwork.coverage(w, "UEFA") == 0.0, "Europa começa sem contatos")
	_check(ScoutNetwork.slots(w) == 2, "olheiro de 72 tem duas regiões em foco")
	# Conhecimento de base: mais na casa que fora.
	var br: Fighter = null
	var eu: Fighter = null
	for f: Fighter in w.fighters.values():
		if f.known > 0.0 or w.is_user_fighter(f):
			continue
		if br == null and ScoutNetwork.region_of(f) == home:
			br = f
		if eu == null and ScoutNetwork.region_of(f) == "UEFA":
			eu = f
	_check(br != null and eu != null and Scouting.knowledge(w, br) > Scouting.knowledge(w, eu), "a casa é mais conhecida que a Europa")
	var k_eu := Scouting.knowledge(w, eu)
	var cost_eu := Scouting.cost_for(w, eu)
	_check(ScoutNetwork.toggle_focus(w, "UEFA") == "", "foco na Europa")
	_check(ScoutNetwork.toggle_focus(w, "AFC") == "", "foco na Ásia")
	_check(ScoutNetwork.toggle_focus(w, "CAF") != "" and ScoutNetwork.focus(w).size() == 2, "terceira região passa das vagas")
	for i in 12:
		ScoutNetwork.week(w)
	_check(ScoutNetwork.coverage(w, "UEFA") > 40.0, "Europa sobe com gente em campo")
	_check(is_equal_approx(ScoutNetwork.coverage(w, home), ScoutNetwork.HOME_FLOOR), "casa fica em 50 sem foco")
	_check(Scouting.knowledge(w, eu) > k_eu, "conhecer a Europa melhora a base")
	_check(Scouting.cost_for(w, eu) <= cost_eu, "viagem fica mais barata com rede")
	var cash := t.balance
	ScoutNetwork.charge(w)
	_check(is_equal_approx(t.balance, cash - 2.0 * ScoutNetwork.MONTHLY), "duas regiões fora de casa cobram por mês")
	_check(ScoutNetwork.toggle_focus(w, "AFC") == "" and ScoutNetwork.focus(w) == ["UEFA"], "tirar o foco")
	var asia := ScoutNetwork.coverage(w, "AFC")
	for i in 20:
		ScoutNetwork.week(w)
	_check(ScoutNetwork.coverage(w, "AFC") < asia - 15.0, "Ásia esfria sem foco")
	# Pedido de busca.
	cash = t.balance
	var cost := ScoutNetwork.brief_cost(w, "UEFA")
	_check(ScoutNetwork.order(w, "M70", "promessa", "UEFA") == "", "pedido aceito")
	_check(is_equal_approx(t.balance, cash - cost), "pedido cobra uma vez")
	_check(ScoutNetwork.brief_block(w, "") != "" if ScoutNetwork.max_briefs(w) == 1 else true, "limite de pedidos")
	var back := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_check(ScoutNetwork.briefs(back).size() == 1 and ScoutNetwork.focus(back) == ["UEFA"], "pedido e foco no save")
	var n := int(ScoutNetwork.briefs(w)[0]["left"])
	var before := (w.scouting.get("finds", []) as Array).size()
	for i in n:
		ScoutNetwork.week(w)
	_check(ScoutNetwork.briefs(w).is_empty(), "pedido termina")
	var got: Array = (w.scouting.get("finds", []) as Array).filter(func(x: Dictionary) -> bool: return String(x.get("src", "")) == "pedido")
	_check(got.size() >= 1 and (w.scouting.get("finds", []) as Array).size() > before, "pedido entrega nomes")
	for x: Dictionary in got:
		var f := w.fighter(int(x["id"]))
		_check(f.division == "M70" and ScoutNetwork.region_of(f) == "UEFA" and w.age_of(f) <= 24 and f.team_id < 0, "nome dentro do filtro")
		_check(Scouting.knowledge(w, f) >= 0.45, "nome do pedido chega com relatório")
	# Indicações do mês e relatório sem sorteio.
	var state := w.rng.state
	Scouting.month(w)
	_check(w.rng.state == state, "indicações do mês não usam o sorteio do mundo")
	var rep := {}
	for x: Dictionary in w.scouting.get("finds", []):
		rep = ScoutReport.build(w, w.fighter(int(x["id"])))
		_check(String(rep.get("grade", "")) in ScoutReport.ORDER, "nota de A a E")
		_check(String(rep.get("fit", "")) != "" and String(rep.get("plus", "")) != "", "relatório com encaixe e pontos fortes")
	_check(w.rng.state == state, "relatório não sorteia")
	_check(ScoutReport.build(w, w.fighters.values()[0]) is Dictionary, "relatório de qualquer um")
	# Save antigo: sem rede, sem pedidos.
	var old := w.to_dict()
	var sc: Dictionary = old["scouting"]
	for key: String in ["rede", "foco", "pedidos", "pedido_seq"]:
		sc.erase(key)
	var w2 := GameWorld.from_dict(JSON.parse_string(JSON.stringify(old)))
	_check(is_equal_approx(ScoutNetwork.coverage(w2, home), ScoutNetwork.HOME_FLOOR) and ScoutNetwork.briefs(w2).is_empty(), "save antigo abre com a casa em 50")
	ScoutNetwork.week(w2)
	Scouting.month(w2)
	_check(true, "save antigo roda a semana")
	if "--dist" in OS.get_cmdline_user_args():
		_dist(w, "empresário (olheiro 72)")
		for f: Fighter in w.fighters.values().filter(func(x: Fighter) -> bool: return not x.retired and x.team_id < 0).slice(0, 2):
			print(f.display_name(), " ", ScoutReport.build(w, f))
	# Uma temporada andando: o mês do empresário indica nomes.
	for i in 16:
		Career.advance_week(w, true)
	var monthly: Array = (w.scouting.get("finds", []) as Array).filter(func(x: Dictionary) -> bool: return String(x.get("src", "")) == "rede")
	_check(not monthly.is_empty(), "rede indica nomes no mês")
	_tips(w, "empresário")


func _president() -> void:
	var w := Org.new_career("Liga Teste", "LT", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027)
	_check(Scouting.quality(w) > 0.0 and ScoutNetwork.slots(w) >= 2, "presidente tem departamento")
	_check(ScoutNetwork.toggle_focus(w, "CONMEBOL") == "", "presidente põe gente na América do Sul")
	for i in 8:
		Career.advance_week(w, true)
	var finds := Scouting.finds(w)
	_check(not finds.is_empty(), "presidente recebe indicações")
	for it: Array in finds:
		var f: Fighter = it[0]
		_check(not Promotions.on_roster(w, f) and f.is_pro(), "indicação fora do elenco")
	_check(ScoutNetwork.order(w, "", "pronto", "") == "", "pedido do presidente")
	var state := w.rng.state
	var any := false
	for it: Array in finds:
		var rep := ScoutReport.build(w, it[0])
		any = any or String(rep.get("fit", "")).begins_with("Hoje")
	_check(any, "encaixe no elenco da categoria")
	_check(w.rng.state == state, "relatório do presidente não sorteia")
	_tips(w, "presidente")
	if "--dist" in OS.get_cmdline_user_args():
		_dist(w, "presidente")
		for it: Array in finds.slice(0, 2):
			print((it[0] as Fighter).display_name(), " ", ScoutReport.build(w, it[0]))


## Destaques e dicas: quem venceu há pouco e está livre, dicas com ação e nada sorteado.
func _tips(w: GameWorld, who: String) -> void:
	var state := w.rng.state
	var hl := ScoutTips.highlights(w, 5)
	_check(not hl.is_empty(), who + ": há destaques")
	for r: Dictionary in hl:
		var f := w.fighter(int(r.id))
		var h: Dictionary = f.history.back()
		_check(ScoutNetwork.available(w, f) and String(h.res) == "V" and w.week - int(h.week) <= ScoutTips.WEEKS, who + ": destaque livre e com vitória recente")
		_check(String(r.why) != "", who + ": destaque com motivo")
	var tips := ScoutTips.tips(w, 5)
	_check(not tips.is_empty(), who + ": há dicas")
	for tip: Dictionary in tips:
		_check(String(tip.t) != "" and String(tip.act) in ["open", "brief", "region", "staff"], who + ": dica com ação")
	_check(ScoutTips.tips(w, 5) == tips, who + ": dicas repetem na mesma semana")
	_check(w.rng.state == state, who + ": destaques e dicas não sorteiam")
	if "--dist" in OS.get_cmdline_user_args():
		print(ScoutTips.title(w), " · ", ScoutTips.signer(w))
		for tip: Dictionary in tips:
			print("  - ", tip.t)
		for r: Dictionary in hl:
			print("  * ", w.fighter(int(r.id)).display_name(), ": ", r.why)
