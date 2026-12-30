extends SceneTree
## godot --headless --path . --script res://tools/direct_career_test.gd
## A luta é jogada até o fim. Reabrir o card não pode repetir bolsa, cartel ou estatísticas.
## Usa os bytes do save de verdade em memória e não toca nos espaços do jogador.

const GM := preload("res://scripts/autoload/game_manager.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")

var _failures := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		push_error(what)


func _initialize() -> void:
	var w := Career.new_career("Vale", "VAL", "BRA", "Recife", Color.RED, Color.WHITE, 250000, 2027)
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.name = "CagePulse"
	ev.week = w.week
	ev.tier = 1
	ev.city = "Recife"
	ev.nation = "BRA"
	w.events[ev.id] = ev
	var me := FighterGenerator.make(w, "M70", 74.0)
	var rival := FighterGenerator.make(w, "M70", 72.0)
	me.team_id = w.user_team_id
	me.contract = {"cut": 0.2, "fights": 5}
	w.fighters[me.id] = me
	w.fighters[rival.id] = rival
	var b := Matchmaker.make_bout(w, ev, me, rival)
	var e := Career.engine_for(w, b, true)
	var before := []
	for f: Fighter in e.f:
		var stats := CareerStats.ensure(f)
		before.append([f.fights(), f.history.size(), stats.n, stats.sa, stats.sl])
	var side := 0 if b.a == me.id else 1
	e.set_control(side)
	while not e.is_over():
		e.begin_round()
		for second in 301:
			var key := "jab" if e.pos == "solto" and second % 3 == 0 else "guarda"
			if not e.direct_step(1.0, Vector2.ZERO, key):
				break
		_check(not e.round_live, "O round precisa terminar pelo motor")
		if not e.is_over():
			e.between_rounds()
			if not e.finished:
				for i in 2:
					e.apply_corner(i)
	var result := e.finalize()
	_check(e.s[side].total.sig_att > 0, "O jogador lançou golpes")
	var balance := w.user_team().balance
	Career.resolve(w, b, result, e)
	var paid := w.user_team().balance
	_check(paid > balance, "A academia recebeu a parte dela")
	Career.resolve(w, b, result, e)
	var saved := GM.encode({"team": w.user_team().name}, w.to_dict())
	var loaded := GameWorld.from_dict(GM.decode(saved).data)
	var done := loaded.bout(b.id)
	_check(done != null and done.status == "feita", "Resultado preservado no save")
	if done == null:
		quit(1)
		return
	Career.resolve(loaded, done, result, e)
	Career.simulate(loaded, done)
	_check(is_equal_approx(loaded.user_team().balance, paid), "Bolsa paga uma única vez")
	_check(int(loaded.fighter(me.id).contract.fights) == 4, "Contrato descontou uma luta")
	_check(done.result.method == result.method and int(done.result.winner_id) == int(b.result.winner_id), "Método e vencedor")
	_check(done.result.rstats.size() == e.round_stats.size(), "Parciais por round")
	for i in 2:
		var f := loaded.fighter(e.f[i].id)
		var old: Array = before[i]
		var total: Dictionary = e.s[i].total
		_check(f.fights() == old[0] + 1 and f.history.size() == old[1] + 1, "Cartel e histórico de " + f.short_name())
		var row: Dictionary = f.history.back()
		_check(int(row.bout) == b.id and int(row.opp) == b.other(f.id), "Histórico aponta para a luta certa")
		_check(int(row.st[1]) == total.sig_att and int(row.st[0]) == total.sig_land, "Histórico de golpes")
		_check(f.stats.n == old[2] + 1 and f.stats.sa == old[3] + total.sig_att and f.stats.sl == old[4] + total.sig_land, "Acumulado da carreira")
		_check(f.stats.get("zh") == total.head and f.stats.get("zb") == total.body and f.stats.get("zl") == total.legs, "Alvos medidos na luta")
		_check(CareerStats.targets(f) == CareerStats.targets(e.f[i]), "Gráfico de alvos após carregar")
		_check(Bout._pack_stats(done.result.stats[i]) == Bout._pack_stats(total), "Números do card")
		var legacy := f.to_dict()
		legacy.st = legacy.st.slice(0, 14)
		var previous := Fighter.from_dict(legacy)
		_check(previous.to_dict().st == legacy.st and not previous.stats.has("zh"), "Totais antigos sem inventar alvos")
	_check(done.home_reel and Reel.playable(loaded, done), "Replay disponível no arquivo")
	_check(done.reel.size() == b.reel.size(), "Quantidade de destaques")
	for clip: Array in done.reel:
		var beats := Reel.unpack(clip)
		_check(not beats.is_empty() and beats.back().get("direct", false), "Destaque do controle direto")
		_check(beats.front().has("stamina") and beats.back().has("head"), "Estado dos atletas no replay")
	print("Carreira após controle direto · %s R%d · %d falhas" % [result.method, result.round, _failures])
	quit(int(_failures > 0))
