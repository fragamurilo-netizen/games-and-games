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


func _commission() -> void:
	var l := League.new()
	l.generate(411)
	l.choose(l.ladder[0][4])
	var id := l.player
	var next := int(l.ladder[0][1])
	var champ := int(l.crowns[0])
	var red := l.w.fighter(id)
	var fixed := l.quote(id,next)
	var bonus := l.quote(id,next,"vitoria","longo")
	var tv := l.quote(id,next,"tv","acelerado")
	_check(fixed.stage == "eliminator" and not fixed.title,"Eliminatória do Top 4")
	_check(tv.week < fixed.week and fixed.week < bonus.week and tv.gross > fixed.gross,"Agenda e TV")
	_check(bonus.gross < fixed.gross and bonus.win_bonus + bonus.gross > fixed.gross,"Risco e prêmio")
	_check(not l.book(next,"manoplas","desconhecido"),"Contrato inválido")
	var original := red.a("cardio")
	_check(l.book(next,"sparring","vitoria","longo"),"Contrato longo")
	var weigh_in := Fighter.from_dict(l.pending.red.duplicate(true))
	_check(is_equal_approx(weigh_in.a("cardio"),minf(99.0,original + 3.0)) and red.a("cardio") == original,"Condição temporária")
	var plans := [["contra|alta|medido|gelo","equilibrado"]]
	l.pending.plans = plans
	_check(l.save(path) and l.restore(path,false) and l.pending.plans == plans,"Retomada do canto")
	var outcome := {"winner":0,"method":"DU","round":10}
	var paid := l.finish(outcome,plans)
	_check(paid.bonus == bonus.win_bonus and paid.net == bonus.gross + paid.bonus - bonus.cost,"Liquidação de bônus")
	_check(l.rank_of(id) == 1 and l.reigns[0].challenger == id and l.options()[0] == champ,"Vaga do vencedor")
	_check(l.save(path) and l.restore(path,false) and l.reigns[0].challenger == id,"Preservação da vaga")
	_check(l.book(champ,"forca") and l.pending.stage == "mandatory","Defesa obrigatória")
	l.finish(outcome,[])
	_check(l.crowns[0] == id and l.reigns[0].defenses == 0 and l.reigns[0].since == l.w.week,"Novo reinado")
	var challenger := int(l.reigns[0].challenger)
	if challenger == 0:
		challenger = l.ladder[0][1]
		l._nominate(0,challenger)
	l.cycle = l.reigns[0].due
	_check(l.options() == [challenger] and not l.book(l.ladder[0][2],"forca"),"Sem furar a fila")
	_check(l.book(challenger,"manoplas"),"Defesa marcada")
	l.finish(outcome,[])
	_check(l.reigns[0].defenses == 1 and l.w.fighter(id).title_defenses == 1,"Primeira defesa")
	_check(l.recent(0,id).size() == 3 and l.recent(0,id)[0].stage == "mandatory","Histórico")
	l.reigns[0].challenger = l.ladder[0][5]
	_check(League._decode(l.pack()).is_empty(),"Desafiante inválido no arquivo")


func _initialize() -> void:
	_commission()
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
			_check(l.reigns[d].challenger in [0,l.ladder[d][1]], "Ordem do desafiante")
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
