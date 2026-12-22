extends SceneTree
## Contratos, cinturões, ranking e mercado das organizações fora do UFC (Houses, 3.65.0).
##
##   godot --headless --path . --script res://tools/casas_test.gd -- [--semanas=20]

var _bad := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		return
	_bad += 1
	push_error("FALHOU: " + what)


func _initialize() -> void:
	var weeks := 20
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			weeks = int(a.substr(10))
	RealWorld.pending = true
	var w := Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, 2027)
	_opening(w)
	_belts(w)
	_market(w)
	_decisions(w)
	w = GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	var champs := _champs(w)
	for i in weeks:
		Career.advance_week(w, true)
		_rules(w)
	_check(_champs(w) != champs, "algum cinturão muda de mãos em %d semanas" % weeks)
	_saved(w)
	print("casas: %d falhas" % _bad)
	quit(1 if _bad > 0 else 0)


func _champs(w: GameWorld) -> Dictionary:
	var out := {}
	for code: String in Houses.codes():
		for div: String in Houses.divisions(w, code):
			var c := Houses.champion(w, code, div)
			out[code + div] = c.id if c != null else -1
	return out


func _opening(w: GameWorld) -> void:
	_check(Houses.active(w), "ativo no Mundo real")
	for code: String in Houses.codes():
		_check(Houses.name_of(code) != "", "nome de " + code)
		var size := 0
		for div: String in Houses.divisions(w, code):
			for f: Fighter in Houses.roster(w, code, div):
				size += 1
				_check(Houses.contract_left(f) > 0, "%s tem contrato com o %s" % [f.display_name(), code])
			_check(not Houses.ranking(w, code, div).any(func(id: int) -> bool: return Houses.champion(w, code, div) == w.fighter(id)), "campeão fora da fila")
		_check(size > 0, "elenco de " + code)
	# O reinado real vale desde o primeiro dia, com a data e as defesas da história.
	var de_fries := Houses.champion(w, "ksw", "M120")
	_check(de_fries != null and de_fries.last == "De Fries", "campeão pesado do KSW")
	_check(int(Houses.reign_of(w, "ksw", "M120").get("d", 0)) >= 10, "defesas do campeão pesado do KSW")
	_check(int(Houses.reign_of(w, "ksw", "M120").get("s", 0)) < -300, "reinado longo do campeão pesado do KSW")
	_check(Houses.interim(w, "ksw", "M120") != null, "interino pesado do KSW")
	_check(Leagues.champion(w, "zen", "M70") != null and Leagues.champion(w, "zen", "M61") != null, "ONE abre com campeões")
	_check(Houses.lineage(w, "ksw", "M120").size() >= 4, "linhagem do KSW")


## Luta de cinturão pronta, sem passar pelo motor.
func _bout(w: GameWorld, code: String, a: Fighter, b: Fighter, winner: Fighter, inter := false, missed: Array = [], method := "DEC") -> void:
	var x := Bout.new()
	x.id = w.new_id()
	x.week = w.week
	x.a = a.id
	x.b = b.id
	x.division = a.division
	x.belt = Houses.belt_of(code)
	x.belt_interim = inter
	x.status = "feita"
	x.weigh = {"missed": missed}
	x.result = {"winner_id": winner.id if winner != null else -1, "method": method}
	Houses.settle(w, x, winner.id if winner != null else -1)


func _belts(w: GameWorld) -> void:
	var code := "oktagon"
	var div := "M77"
	var champ := Houses.champion(w, code, div)
	var line := Houses.ranking(w, code, div).map(func(id: int) -> Fighter: return w.fighter(id))
	var one: Fighter = line[0]
	var two: Fighter = line[1]
	var before := int(Houses.reign_of(w, code, div).get("d", 0))
	_bout(w, code, champ, one, champ)
	_check(int(Houses.reign_of(w, code, div).d) == before + 1, "defesa contada")
	_bout(w, code, champ, one, null, false, [], "EMP")
	_check(Houses.champion(w, code, div) == champ and int(Houses.reign_of(w, code, div).d) == before + 2, "empate mantém o campeão")
	_bout(w, code, champ, one, one, false, [], "SR")
	_check(Houses.champion(w, code, div) == champ, "sem resultado não troca o dono")
	_bout(w, code, champ, one, one, false, [one.id])
	_check(Houses.champion(w, code, div) == champ, "desafiante fora do peso não leva")
	_bout(w, code, one, two, one, true)
	_check(Houses.interim(w, code, div) == one and Houses.champion(w, code, div) == champ, "interino ao lado do campeão")
	_bout(w, code, champ, one, one)
	_check(Houses.champion(w, code, div) == one and Houses.interim(w, code, div) == null, "unificação")
	_check(String(Houses.book(w, code).hist[div][0].m) in ["perdeu", "unificou"], "reinado fechado com motivo")
	_bout(w, code, one, two, one, false, [one.id])
	_check(Houses.champion(w, code, div) == null, "campeão fora do peso perde o posto")
	_bout(w, code, one, two, two)
	_check(Houses.champion(w, code, div) == two, "vago tem novo dono")
	# Interino sobe quando o campeão sai.
	_bout(w, code, one, champ, champ, true)
	Houses.leave(w, two, "", "dispensado")
	_check(Houses.champion(w, code, div) == champ, "interino promovido")
	_check(RealOrgs.roster_code(w, two) == "", "quem sai fica livre")


func _market(w: GameWorld) -> void:
	var held: Fighter = null
	var pick: Fighter = null
	for f: Fighter in Houses.roster(w, "aca", "M70"):
		if f.bout_id < 0 and Houses.contract_left(f) > 1 and not Houses.holds_belt(w, f):
			held = f
			break
	_check(not Houses.can_leave(w, held) and not Promotions._outside(w, held), "o UFC respeita o contrato do ACA")
	_check(Houses.block_text(w, held) != "", "aviso do contrato")
	for div: String in Houses.divisions(w, "lfa"):
		var c := Houses.champion(w, "lfa", div)
		if c != null and c.bout_id < 0 and Promotions.has_division(w, div) and not Doping.suspended(c):
			pick = c
			break
	_check(pick != null and Houses.can_leave(w, pick), "vitrine tem saída para o UFC")
	var div := pick.division
	Promotions.sign_up(w, pick, "cinturao")
	_check(Promotions.on_roster(w, pick), "campeão da LFA assina com o UFC")
	_check(Houses.champion(w, "lfa", div) != pick and String(Houses.book(w, "lfa").hist[div][0].m) == "ufc", "cinturão da LFA fica vago pelo UFC")
	_check(String(Promotions.movements(w)[0].get("x", "")) == "lfa", "origem no extrato do UFC")
	_check(String(Houses.movements(w, "lfa")[0].x) == "ufc", "destino no extrato da LFA")
	Promotions.release(w, pick, "dispensa")
	Houses.join(w, pick, "ksw", "veio do UFC")
	_check(Houses.of(w, pick) == "ksw", "ex-UFC contratado")
	for m: Dictionary in Promotions.movements(w):
		if int(m.id) == pick.id and m.kind == "saida":
			_check(String(m.get("x", "")) == "ksw", "destino de quem saiu do UFC")
			break


func _decisions(w: GameWorld) -> void:
	var mine: Fighter = Houses.roster(w, "cw", "M66").filter(func(f: Fighter) -> bool: return f.bout_id < 0)[0]
	mine.team_id = w.user_team_id
	mine.vida["casa"]["n"] = 0
	Houses._offer_user(w, mine, "cw", true)
	var d: Dictionary = Decisions.find(w, "casa", mine.id)
	_check(not d.is_empty(), "renovação chega ao empresário")
	Decisions.resolve(w, int(d.id), 0)
	_check(Houses.contract_left(mine) >= 3, "renovação aceita")
	mine.vida["casa"]["n"] = 0
	Houses._offer_user(w, mine, "cw", true)
	Decisions.resolve(w, int(Decisions.find(w, "casa", mine.id).id), 1)
	_check(Houses.of(w, mine) == "", "sair ao fim do contrato")
	mine.team_id = -1


## O que tem de valer em qualquer semana.
func _rules(w: GameWorld) -> void:
	for code: String in Houses.codes():
		for div: String in Houses.divisions(w, code):
			var c := Houses.champion(w, code, div)
			var r := Houses.reign_of(w, code, div)
			_check((c == null) == r.is_empty() and (c == null or int(r.id) == c.id), "livro igual ao cinturão (%s %s, semana %d)" % [code, div, w.week])
			_check(c == null or Houses.interim(w, code, div) != c, "campeão não é interino da própria casa")
	for b: Bout in w.bouts.values():
		if b.status != "marcada" or b.belt == "":
			continue
		var code := Houses.code_of_belt(b.belt)
		_check(RealOrgs.host_code(w.event(b.event_id)) == code, "cinturão na noite da casa")
		for id: int in [b.a, b.b]:
			_check(RealOrgs.roster_code(w, w.fighter(id)) == code, "disputa entre atletas da casa (%s, semana %d)" % [code, w.week])
	for f: Fighter in w.fighters.values():
		if f.vida.has("casa"):
			_check(not Promotions.on_roster(w, f) and not Leagues.signed(f), "%s com dois contratos" % f.display_name())


func _saved(w: GameWorld) -> void:
	var back := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	Houses.dirty()
	_check(_champs(back) == _champs(w), "campeões depois de carregar")
	for code: String in ["ksw", "cw", "one"]:
		for div: String in Houses.divisions(w, code):
			_check(Houses.ranking(back, code, div) == Houses.ranking(w, code, div), "ranking depois de carregar (%s %s)" % [code, div])
			_check(Houses.lineage(back, code, div).size() == Houses.lineage(w, code, div).size(), "linhagem depois de carregar")
