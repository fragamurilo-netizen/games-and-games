extends SceneTree
## godot --headless --path . --script res://tools/campanha_probe.gd
## Somente a sonda de integração usa o resultado do motor. As demais
## injetam veredictos para cobrir todas as saídas em uma execução.
const Campaign := preload("res://scripts/systems/campaign_run.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Store := preload("res://scripts/systems/mode_file.gd")
var checks := 0
var errors := 0
var path := "user://sonda-campanha-%d.sav" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, goal: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 10:
			printerr("FALHA " + goal)


func _new(seed_: int, div := "M77", style := "boxe") -> Campaign:
	return Campaign.create(Campaign.prospect(seed_, div, style), seed_, path)


func _resume(run: Campaign) -> Campaign:
	var phase: String = run.state.phase
	_check(run.save(), "Salvar " + phase)
	var next: Campaign = Campaign.restore(path)
	_check(next != null and next.state == run.state and not next.recovered, "Retomar " + phase)
	return next if next != null else run


func _settle(w: GameWorld, side: int, method: String) -> void:
	var b: Bout = w.bouts.values()[0]
	b.status = "feita"
	b.result = {"winner_id": [b.a, b.b, -1][side], "method": method, "round": 2, "time": 71.2,
		"detail": "decisão dividida" if method == "DEC" else "", "stats": [{"sig_land": 25}, {"sig_land": 32}]}


func _play(run: Campaign, side: int, method: String, offer := 0, focus := 0, choice := "respect") -> void:
	_check(run.advance() and run.choose(offer) and run.train(focus) and run.advance(choice), "Preparar luta")
	var w := run.card_for()
	if w == null:
		_check(false, "Entrar no palco")
		return
	_settle(w, side, method)
	_check(run.record(w) and run.advance() and run.advance(), "Consumir resultado")


func _road() -> void:
	var run := _new(447)
	var selected: Fighter = null
	for i in 8:
		_check(run.state.phase == "opening" and run.state.stage == i, "Abrir capítulo %d" % i)
		_check((i < 2) != run.state.signed, "Contrato depois da seletiva")
		run = _resume(run)
		_check(run.advance() and run.state.phase == "offer", "Chegar às propostas")
		run = _resume(run)
		var offers := run.options()
		_check(offers.size() == 2 and offers[1].weeks < offers[0].weeks and offers[1].pay > offers[0].pay and offers[1].fans > offers[0].fans, "Risco e retorno")
		_check(run.opponent(0).display_name() != run.hero().display_name(), "Adversário válido")
		_check((run.opponent(0).face_seed == run.opponent(1).face_seed) == (i == 6), "Só há um campeão")
		var index := 1 if i in [1, 4] else 0
		_check(run.choose(index) and not run.choose(index), "Assinar uma única vez")
		if i == 1:
			selected = run.rival()
		if i in [3, 7]:
			_check(run.event().rematch and run.rival().face_seed == selected.face_seed, "Rival da seletiva")
		run = _resume(run)
		var focus := i % 4
		var camp: Dictionary = run.camps()[focus]
		var skill: String = Campaign.TRAIN[focus][0]
		var old := run.hero().a(skill)
		_check(run.train(focus) and not run.train(focus), "Camp sem duplicar")
		_check(is_equal_approx(run.state.fatigue, camp.fatigue) and run.hero().a(skill) > old, "Treino e desgaste")
		run = _resume(run)
		var choice := "heat" if i % 2 == 0 else "respect"
		_check(not run.advance("erro") and run.advance(choice), "Resposta da pesagem")
		run = _resume(run)
		var w := run.card_for()
		var b: Bout = w.bouts.values()[0]
		_check(b.division == "M77" and b.rounds == (5 if i >= 5 else 3) and b.title == (i >= 6), "Regras da etapa")
		_check(w.fighter(b.a).face_seed == run.hero().face_seed and w.fighter(b.b).face_seed == run.rival().face_seed, "Atletas certos")
		_check((choice == "heat") == (b.press.k == "provocar"), "Encarada da transmissão")
		_check(not run.record(w), "Abandono antes do gongo não dá resultado")
		if run.state.rank > 0:
			_check(w.rank_of(w.fighter(b.a)) == run.state.rank, "Ranking no placar")
		if b.title:
			_check(w.champions[b.division] == (b.b if i == 6 else b.a), "Detentor no início")
		var old_cash: int = run.state.cash
		var old_fans: int = run.state.fans
		_settle(w, 0, ["KO", "FIN", "DEC", "TKO"][focus])
		_check(run.record(w) and not run.record(w), "Resultado uma única vez")
		_check(run.state.stage == i and run.state.phase == "after", "Fica no palco do capítulo")
		var latest: Dictionary = run.state.log.back()
		_check(run.state.cash == old_cash + latest.pay and run.state.fans == old_fans + latest.fans, "Balanço fecha")
		_check(latest.choice == choice and latest.rival == run.rival().display_name(), "Memória da história")
		run = _resume(run)
		_check(run.advance() and run.state.phase == "recap", "Resumo")
		run = _resume(run)
		_check(run.advance(), "Passagem de capítulo")
		if i < 7:
			_check(run.state.week == latest.week + latest.rest, "Tempo até a próxima negociação")
	run = _resume(run)
	_check(run.state.phase == "end" and run.state.ending == "defended" and run.state.rank == -1, "Defesa do cinturão")
	_check(run.hero().titles_won == 1 and run.hero().title_defenses == 1 and run.hero().record.w == 11, "Cartel e títulos")
	_check(not run.advance() and run.card_for() == null, "Fim não concede nova luta")
	print("Defesa · %d lutas · %d fãs · US$ %d · %s" % [run.state.log.size(), run.state.fans, run.state.cash, run.hero().record_text()])


func _forks() -> void:
	var run := _new(284, "F57", "bjj")
	var other := _new(284, "F57", "bjj")
	_check(run.state == other.state, "Propostas reproduzíveis")
	var first := run.rival().face_seed
	_play(run, 2, "EMP")
	_check(run.state.stage == 0 and run.hero().record.d == 1 and run.state.log.back().result == "draw", "Empate")
	_play(run, 2, "SR")
	_check(run.state.stage == 0 and run.hero().record.nc == 1 and run.state.log.back().result == "nc", "Sem resultado")
	_check(run.rival().face_seed == first and run.event().rematch, "Nova data contra a mesma pessoa")
	_play(run, 1, "TKO")
	_check(run.state.losses == 1 and run.rival().face_seed == first, "Pedir revanche")
	_check(run.state.log.back().rest >= 16, "Afastamento após interrupção")
	_check(run.opponent(1).face_seed != first, "Outro caminho")
	_play(run, 0, "FIN", 1, 3)
	_check(run.state.losses == 0 and run.state.stage == 1, "Voltar a vencer")
	for i in 5:
		_play(run, 0, "DEC")
	_check(run.state.stage == 6, "Disputa de título")
	var champ := run.rival().face_seed
	_play(run, 1, "FIN")
	_check(run.state.stage == 5 and run.state.rank == 4, "Nova eliminatória")
	_play(run, 0, "KO")
	_check(run.rival().face_seed == champ and run.event().rematch, "Disputar de novo contra a campeã")
	_play(run, 0, "DEC")
	var challenger := run.rival().face_seed
	_play(run, 1, "DEC")
	_check(run.state.stage == 6 and run.state.rank == 1 and run.rival().face_seed == challenger, "Pedir o cinturão de volta")
	_play(run, 0, "KO")
	_play(run, 0, "FIN")
	_check(run.state.ending == "defended" and run.hero().titles_won == 2, "Reconquista")
	for i in 3:
		_play(other, 1, "KO")
	_check(other.state.ending == "cut" and other.state.phase == "end" and other.hero().record.l == 3, "Fim após três derrotas seguidas")
	print("Retornos · empate, luta anulada, revanche, nova eliminatória, reconquista e três derrotas")


func _preparation() -> void:
	var calm := _new(709, "M84", "muay_thai")
	var hot := _new(709, "M84", "muay_thai")
	var rested := _new(709, "M84", "muay_thai")
	for run: Campaign in [calm, hot, rested]:
		run.advance()
		run.choose(1)
		var before := run.hero()
		run.train(3 if run == rested else 0)
		run.advance("heat" if run == hot else "respect")
		var w := run.card_for()
		var mine := w.fighter(w.bouts.values()[0].a)
		_check(mine.a("cardio" if run == rested else "maos") > before.a("cardio" if run == rested else "maos"), "O treino chegou ao motor")
		_settle(w, 0, "TKO")
		run.record(w)
	_check(calm.state.fatigue < hot.state.fatigue and calm.state.rivalry < hot.state.rivalry, "Custo da provocação")
	_check(calm.state.fans < hot.state.fans and calm.state.fatigue > rested.state.fatigue, "Fama e recuperação")
	_check(calm.hero().a("maos") > rested.hero().a("maos"), "Evolução permanente do foco")


func _integrity() -> void:
	var run := _new(780)
	_check(not run.choose(0) and not run.train(0) and run.card_for() == null, "Respeitar a ordem")
	_check(run.advance() and not run.choose(-1) and not run.choose(2), "Recusar oferta inexistente")
	_check(run.choose(0) and not run.train(4) and not run.train(-1), "Recusar treino inexistente")
	_check(run.train(1) and run.advance("respect"), "Treino de chão")
	var a := run.card_for()
	var b := run.card_for()
	var bout: Bout = a.bouts.values()[0]
	var snap := run.state.duplicate(true)
	a.fighter(bout.a).attrs.maos = 18.
	_check(run.state == snap and b.fighter(bout.a).a("maos") != 18., "Mundos isolados")
	_settle(a, 0, "TKO")
	_check(run.record(a) and run.advance() and run.advance(), "Segunda luta")
	_check(run.advance() and run.choose(1) and run.train(0) and run.advance("heat") and not run.record(a), "Não reutilizar resultado anterior")
	run = _resume(run)
	var before := run.state.duplicate(true)
	var w := run.card_for()
	_settle(w, 0, "DEC")
	_check(run.record(w) and run.save(), "Salvar resultado")
	var broken := run.state.duplicate(true)
	broken.stage = -1
	_check(Store.write(path, broken), "Gravar arquivo de teste incompatível")
	var restored: Campaign = Campaign.restore(path)
	_check(restored != null and restored.recovered and restored.state == before, "Recuperar versão válida")
	_check(restored.save(), "Reparar principal")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_8(0)
	f.close()
	restored = Campaign.restore(path)
	_check(restored != null and restored.recovered and restored.state == before, "Recuperar arquivo interrompido")
	Campaign.forget(path)
	_check(Campaign.restore(path) == null, "Limpar apenas o arquivo da sonda")


func _fight() -> void:
	var run := _new(731, "M70", "wrestling")
	run.advance()
	run.choose(0)
	run.train(1)
	run.advance("heat")
	var w := run.card_for()
	var bout: Bout = w.bouts.values()[0]
	var engine := Night.engine(w, bout, false)
	var result := engine.run_all()
	Night.settle(w, bout, engine, result)
	_check(run.record(w), "Resultado integral do motor de luta")
	var row: Dictionary = run.state.log.back()
	_check(row.method == result.method and row.round == result.round and row.time == result.time, "Placar integral do motor")
	print("Motor · %s · %s no round %d" % [row.result, row.method, row.round])


func _run() -> void:
	if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
		quit(1)
		return
	_road()
	_forks()
	_preparation()
	_integrity()
	_fight()
	Campaign.forget(path)
	print("Campanha · %d verificações · %d falhas" % [checks, errors])
	quit(int(errors > 0))
