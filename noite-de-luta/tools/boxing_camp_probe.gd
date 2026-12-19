extends SceneTree
## godot --headless --script res://tools/boxing_camp_probe.gd
const League := preload("res://scripts/systems/boxing_world.gd")
const Camp := preload("res://scripts/systems/boxing_camp.gd")
var checks := 0
var failures := 0
var path := "user://camp-%d.cpb" % Time.get_ticks_usec()


func _check(value: bool, reason: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(reason)


func _initialize() -> void:
	var l := League.new()
	l.generate(78)
	l.choose(l.ladder[2][10])
	var player := l.w.fighter(l.player)
	var rival := int(l.options()[0])
	var report := Camp.scout(player,l.w.fighter(rival),8)
	var prep := {"drill":report.drill,"plan":report.plan,"finish":"hard","staff":"coach","policy":"late"}
	var rng := l.w.rng.state
	var before := l.pack()
	var offer := l.quote(player.id,rival,"vitoria","normal")
	for camp: String in League.CAMPS:
		for contract: String in League.CONTRACTS:
			for trainer: String in Camp.STAFF:
				var p := prep.duplicate()
				p.staff = trainer
				var row := l.quote(player.id,rival,contract,camp)
				var preview := l.project(row,"manoplas",p)
				_check(preview.blocks.min() > 0 and preview.blocks[0]+preview.blocks[1]+preview.blocks[2] == row.weeks,"Calendário")
				_check(preview.net + row.cost + preview.advance == row.gross,"Balanço")
	_check(before == l.pack() and rng == l.w.rng.state,"Simulações de contrato não alteram o mundo")
	var invalid := prep.duplicate()
	invalid.policy = "off"
	_check(not l.book(rival,"pernas","tv","longo",invalid) and before == l.pack(),"Plano inválido")
	var money := l.balance
	l.balance = 1
	_check(not l.book(rival,"pernas","tv","normal",prep) and l.balance == 1 and rng == l.w.rng.state,"Caixa insuficiente")
	l.balance = money
	var expected := l.project(offer,"manoplas",prep)
	var hands := player.a("maos")
	var cardio := player.a("cardio")
	var original := League.new()
	original.generate(78)
	original.choose(l.player)
	_check(original.book(rival,"manoplas","vitoria","normal"),"Carreira sem prep")
	_check(l.book(rival,"manoplas","vitoria","normal",prep),"Carreira com prep")
	_check(l.w.rng.state == original.w.rng.state and l.pending.seed == original.pending.seed,"Mesmo sorteio")
	_check(l.balance == money - expected.advance and not l.book(rival,"pernas"),"Entrada única")
	_check(is_equal_approx(player.a("maos"),hands+float(expected.gains.maos)) and player.a("cardio") == cardio,"Ganho permanente previsto")
	var weigh := Fighter.from_dict(l.pending.red.duplicate(true))
	_check(is_equal_approx(weigh.a("cardio"),cardio-4),"Efeito temporário do treino pesado")
	_check(l.save(path) and l.restore(path,false) and l.pending.prep == prep and l.balance == money - expected.advance,"Retomada sem segunda cobrança")
	var backup: Dictionary = l.pending.duplicate(true)
	l.pending.advance += 1
	_check(League._decode(l.pack()).is_empty(),"Entrada adulterada")
	l.pending = backup
	for policy: String in Camp.POLICIES:
		l.pending.prep.policy = policy
		var orders := []
		var winner := l.simulate([],orders)
		_check(orders.size() == winner.round and orders[0][0] == Camp.order(prep.plan),"Plano de abertura")
		var match_engine = l.open_match(l.pending)
		match_engine.replay(orders)
		_check(match_engine.result == winner,"Reprise com a política " + policy)
	var outcome := l.simulate()
	var final := l.finish(outcome,[])
	_check(final.plans.size() == outcome.round,"Arquivo de ordens automáticas")
	_check(l.balance == money + final.net and l.finish(outcome,[]).is_empty(),"Pagamento único")
	_check(l.save(path) and l.restore(path,false) and l.carried_load() == final.fatigue,"Preservar carga")
	var replay = l.open_match(l.journal[0])
	replay.replay(l.journal[0].plans)
	_check(replay.result == outcome,"Reprise após carregar")
	var load_next := l.carried_load()
	var next := l.quote(l.player,l.options()[0],"garantia","longo")
	prep.staff = "physio"
	var light := l.project(next,"pernas",prep)
	_check(light.fatigue == maxi(0,load_next-6),"Fisioterapia e camp longo")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Boxe • %d verificações de camp, %d falhas" % [checks,failures])
	quit(int(failures > 0))
