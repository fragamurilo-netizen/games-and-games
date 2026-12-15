extends SceneTree
## godot --headless --path . --script res://tools/boxing_world_probe.gd
const League := preload("res://scripts/systems/boxing_world.gd")
var failures := 0
var shows := 0
var path := "user://sonda-boxe-%d.cpb" % Time.get_ticks_usec()


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		if failures <= 5:
			push_error(detail)


func _initialize() -> void:
	var l := League.new()
	l.generate(78)
	_check(l.w.fighters.size() == 112, "Divisões")
	for d in l.ladder.size():
		var candidate: int = l.ladder[d][1]
		l.choose(candidate)
		var title := l.quote(candidate,l.crowns[d])
		_check(title.title and title.rounds == (10 if d >= 6 else 12) and l.options().has(l.crowns[d]), "Desafiante")
		l.player = 0
	l.choose(l.ladder[6][1])
	var first := l.player
	var before := l.balance
	var next_id := l.w.next_id
	# Garante um veterano elegível apesar das idades aleatórias do elenco inicial.
	l.w.fighter(l.ladder[0][13]).birth_year = l.w.year() - 42
	_check(l.save(path), "Criar circuito")
	for night in 32:
		var opp: int = l.options()[0]
		_check(not l.book(l.ladder[2][3],"pernas"), "Categoria errada")
		_check(l.book(opp,League.CAMP.keys()[night % 4]), "Preparação")
		_check(not l.book(opp,"pernas"), "Treino duplicado")
		var plans := [["distancia","pressao"],["corpo","contra"]]
		var outcome := l.simulate(plans)
		plans.resize(mini(outcome.round,plans.size()))
		var win: int = outcome.winner
		var previous_champ: int = l.crowns[6]
		var row := l.finish(outcome,plans)
		_check(l.finish(outcome,plans).is_empty() and l.balance == before + row.net, "Pagamento único")
		before = l.balance
		if row.title:
			_check(l.crowns[6] == (previous_champ if win < 0 else [first,opp][win]), "Título")
		_check(l.archive.size() == 16 and l.journal.size() == mini(10,night+1), "Arquivo")
		var booked := {first:true,opp:true}
		for match_row in l.archive:
			for id in [match_row.a,match_row.b]:
				_check(not booked.has(id), "Dois combates na mesma noite")
				booked[id] = true
		for d in l.ladder.size():
			_check(l.crowns[d] == l.ladder[d][0] and l.ladder[d].size() == 14,"Ranking")
		if night % 8 == 0 or night == 31:
			_check(l.save(path) and l.restore(path), "Reabertura")
			for bout in l.archive + l.journal:
				var engine = l.open_match(bout)
				engine.replay(bout.plans)
				_check(engine.result == bout.result, "Reprodução dos cartões e estatísticas")
				shows += 1
	_check(l.w.next_id > next_id and l.w.fighters.size() == 112 and first == l.player, "Renovação")
	_check(l.export_copy(path+".copia") and l.restore(path+".copia",false), "Cópia externa")
	_check(l.book(l.options()[0],"sparring") and l.save(path), "Reserva")
	var bytes := l.pack()
	bytes[111] ^= 8
	_check(League._write(path,bytes) and not l.restore(path,false), "Verificação da assinatura de integridade")
	_check(l.restore(path) and l.loaded_backup and l.cycle == 32 and l.pending.is_empty(), "Cópia de segurança")
	l.book(l.options()[0],"pernas")
	l.pending.plans = [["pressao"]]
	_check(League._decode(l.pack()).is_empty(),"Instruções incompletas")
	for suffix in ["",".bak",".copia",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Boxe • 32 noites, 512 lutas paralelas, %d reprises, %d falhas" % [shows,failures])
	quit(int(failures > 0))
