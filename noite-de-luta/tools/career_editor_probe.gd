extends SceneTree
## godot --headless --path . --script res://tools/career_editor_probe.gd
## O mesmo elenco fictício usado nas capturas. Nenhum slot é tocado.

const Edit := preload("res://scripts/systems/career_edit.gd")
const Sample := preload("res://tools/media_probe.gd")

var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Falha em ", label)


static func scene_world(president: bool = false) -> GameWorld:
	var w := Sample.scene_world()
	var own := w.user_team()
	own.is_user = true
	own.city = "Recife"
	own.balance = 184500.0
	own.reputation = 71.0
	own.color1 = Color("#073e48")
	own.color2 = Color("#efba58")
	var t := Team.new()
	t.id = w.new_id()
	t.name = "Búfalos do Sul"
	t.short = "BDS"
	t.city = "Curitiba"
	t.reputation = 69.0
	w.teams[t.id] = t
	if president:
		w.role = "presidente"
		own.kind = "organizacao"
		own.name = "Arena do Norte"
		own.short = "ADN"
		own.arena = "Ginásio do Recife"
		own.balance = 4250000.0
		w.tv = {"fee": 110000.0, "fee_ppv": 340000.0, "partner": "x", "until": 51}
	w.goals = {"cash0": own.balance - 3000.0}
	var b: Bout = w.bouts.values()[0]
	var ev := w.event(b.event_id)
	ev.week = w.week + 3
	ev.name = "ADN 82"
	b.week = ev.week
	b.purse_a = {"show": 30000.0, "win": 15000.0}
	b.purse_b = {"show": 40000.0, "win": 20000.0}
	var a := w.fighter(b.a)
	a.team_id = t.id if president else own.id
	a.nickname = "Vendaval"
	a.contract = {"cut": 0.15, "fights": 4, "fee": 125.0}
	a.promo = {"org": "ufc", "k": 1.2}
	a.earn = {"c": 1, "cash": 87500.0}
	w.fighter(b.b).team_id = t.id
	return w


func _test_role(president: bool) -> void:
	var w := scene_world(president)
	var own := w.user_team()
	var b: Bout = w.bouts.values()[0]
	var a := w.fighter(b.a)
	var opponent := w.fighter(b.b)
	var initial := w.rng.state
	var old := a.nickname
	var saved_team := a.team_id
	var old_earn := opponent.earn.duplicate(true)
	var rival := Edit.begin(w, "fighter", opponent.id)
	check(rival.draft.has("show") and not rival.draft.has("cut"), "adversário sem contrato")
	check(old_earn == opponent.earn, "consulta ao patrimônio sem efeito")
	check(Edit.begin(w, "fighter", -10).is_empty(), "identificador inexistente")
	var player := Edit.begin(w, "fighter", a.id)
	var d: Dictionary = player.draft
	d.nickname = "Raio"
	d["team_id"] = -1
	check(Edit.apply(w, player).error != "" and a.nickname == old, "não aceita trocar vínculo")
	d.erase("team_id")
	for value: String in ["-0,2", "1e9", "NaN", "3.258,00", "1.239", "", "100000001"]:
		d.show = value
		check(Edit.apply(w, player).error != "" and a.nickname == old, "valor de bolsa inválido: " + value)
	d.show = "46200,25"
	d.win = "42000"
	d.maos = 94
	d.base = "boxe"
	d.base2 = "boxe"
	check(Edit.apply(w, player).error != "" and a.nickname == old, "estilo duplicado")
	d.base2 = ""
	d.natural_kg = "110"
	check(Edit.apply(w, player).error != "", "peso incompatível")
	d.natural_kg = "76,5"
	d.age = 27
	d.trait_a = "disciplinado"
	d.trait_b = "humilde"
	d.height_cm = 178
	d.reach_cm = 184
	d.stance = "switch"
	d.cash = "180200"
	d.fights = "6"
	d.cut = "17,5"
	d.rate = "130"
	var offer := Edit.preview(w, player)
	check(offer.error == "" and a.nickname == old and not offer.changes.is_empty(), "prévia isolada " + str(offer.error))
	w.week += 1
	check(Edit.apply(w, player).error != "" and a.nickname == old, "semana mudou")
	w.week -= 1
	var done := Edit.apply(w, player)
	check(done.error == "" and a.nickname == "Raio", "confirmar " + str(done.error))
	check(Edit.apply(w, player).error != "", "não reaplica")
	check(a.team_id == saved_team and a.bout_id == b.id and a.record.w == 15, "vínculo, luta, histórico")
	check(b.purse_a.show == 46200.25 and b.purse_b.show == 40000.0, "só a bolsa selecionada")
	check(a.age(w.year(), w.month()) == 27 and a.a("maos") == 94 and a.vida.has("alterna"), "dados esportivos")
	check(a.natural_kg == 76.5 and int(a.vida.get("medidas", 0)) & 4 == 4, "peso marcado")
	check(a.contract.fights == 6 and is_equal_approx(a.contract.cut, 0.175) and a.promo.k == 1.3, "contrato existente")
	b.weigh = {"done": true}
	var weighed := Edit.begin(w, "fighter", a.id)
	weighed.draft.chutes = 15
	check(not weighed.draft.has("show") and Edit.apply(w, weighed).error != "", "proteção após pesagem")
	b.weigh.clear()
	w.event(b.event_id).report.sales = {}
	check(not Edit.begin(w, "fighter", a.id).draft.has("show"), "proteção após venda fechada")
	w.event(b.event_id).report.erase("sales")
	var team := Edit.begin(w, "team", own.id)
	var old_cash := own.balance
	team.draft.balance = "2e12"
	check(Edit.apply(w, team).error != "" and own.ledger.is_empty() and own.balance == old_cash, "sem lançamento inválido")
	team.draft.balance = old_cash
	team.draft.color1 = team.draft.color2
	check(Edit.apply(w, team).error != "", "cores iguais")
	team.draft.color1 = team.original.color1
	team.draft.balance = "2345680,50"
	team.draft.short = "NVA"
	team.draft.name = "Nova Arena"
	team.draft.color1 = "202244"
	team.draft.logo_style = 2
	if president:
		team.draft.tv_ppv = "460000"
	else:
		team.draft.climate = 83.0
		team.draft.spec = "jiujitsu"
	var ok := Edit.apply(w, team)
	check(ok.error == "" and own.balance == 2345680.5, "caixa " + str(ok.error))
	check(own.ledger.size() == 1 and own.ledger.back().value == own.balance - old_cash, "extrato")
	check(w.goals.cash0 == own.balance - 3000.0, "ajuste não é lucro")
	if president:
		check(w.event(b.event_id).name == "NVA 82" and w.tv.fee_ppv == 460000, "nome e TV")
	else:
		check(w.event(b.event_id).name == "ADN 82" and own.climate == 83 and Facilities.spec(own) == "jiujitsu", "academia e clima")
	check(initial == w.rng.state, "nenhum sorteio")
	var restored := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	var saved := restored.fighter(a.id)
	check(saved.nickname == "Raio" and saved.a("maos") == 94.0 and saved.base == "boxe", "persistência da ficha")
	check(saved.team_id == saved_team and saved.bout_id == b.id and restored.bout(b.id).purse_a.show == 46200.25, "persistência da agenda")
	check(restored.user_team().balance == own.balance and restored.user_team().logo_style == 2, "persistência da marca e do caixa")
	check(restored.user_team().name == "Nova Arena" and saved.earn.cash == 180200.0, "persistência dos valores")
	if president:
		restored.user_team().is_ufc = true
		var licensed := Edit.begin(restored, "team", own.id)
		check(not licensed.draft.has("name") and licensed.draft.has("balance"), "identidade licenciada")


func _initialize() -> void:
	_test_role(false)
	_test_role(true)
	print("[editor] ", checks, " verificações · ", failures, " falhas")
	quit(1 if failures > 0 or checks != 71 else 0)
