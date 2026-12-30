extends SceneTree
## godot --headless --script res://tools/boxing_weeks_probe.gd
## O contrato, a balança, o registro no extrato e a cópia da luta devem
## concordar. Nenhum desses testes altera o arquivo principal do boxe.
const League := preload("res://scripts/systems/boxing_world.gd")
const Camp := preload("res://scripts/systems/boxing_camp.gd")
const Weeks := preload("res://scripts/systems/boxing_weeks.gd")
var _checks := 0
var _failed := 0


func _check(ok: bool, reason: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		if _failed <= 8:
			push_error(reason)


func _prep(cut := "balanced", finish := "timing") -> Dictionary:
	return {"plan":"distancia","drill":"jab","staff":"gym","finish":finish,"policy":"coach","cut":cut}


func _divisions() -> bool:
	var league := League.new()
	league.generate(1877,true)
	var measured := 0
	for d in league.ladder.size():
		var limit := float(League.DIVISIONS[d][2])
		var heavy := limit == 0
		for id: int in league.ladder[d]:
			var athlete := league.w.fighter(id)
			var mass := athlete.natural_kg
			for length in [5,8,12]:
				var plan := Weeks.project(mass,limit,length,_prep("hold" if heavy else "balanced"),0)
				var scale: Dictionary = plan.weigh
				var items: Array = plan.training.sessions
				_check(items.size() == length and items.back().key == "tech","Duração e última semana")
				_check(is_equal_approx(items.back().kg,scale.scale+scale.cut),"Corte sobre a véspera")
				_check(scale.excess == 0 or length == 5,"Agenda normal cobre o porte gerado")
				if heavy:
					_check(is_equal_approx(scale.night,mass) and scale.cut == 0 and scale.penalty == 0,"Pesado sem corte")
				else:
					_check(scale.scale <= limit+0.001 or scale.excess > 0,"Respeita o limite da categoria")
					_check(scale.night >= scale.scale and scale.night <= mass+0.001,"Recuperação do peso")
				measured += 1
	print("Calendário de boxe · %d divisões · %d projeções" % [league.ladder.size(),measured])
	return true


func _training() -> bool:
	var superheavy := Weeks.project(143.6,0,8,_prep("hold"),0)
	_check(is_equal_approx(superheavy.weigh.night,143.6) and superheavy.weigh.excess == 0,"Pesado não tem teto artificial")
	var league := League.new()
	league.generate(44)
	league.choose(league.ladder[5][11])
	var id := league.player
	var other := int(league.options()[0])
	var row := league.quote(id,other)
	var before := league.pack()
	var light := league.project(row,"pernas",_prep("light"))
	var mass := league.project(row,"pernas",_prep("mass"))
	_check(light.weigh.night < mass.weigh.night and light.boost.potencia < mass.boost.potencia,"Porte muda peso e potência")
	_check(light.boost.velocidade > mass.boost.velocidade and mass.training.carry > light.training.carry,"Custo de ganhar massa")
	var p := _prep("hold","hard")
	p.schedule = ["spar","spar","spar","spar","spar","spar","spar","spar"]
	var tough := league.project(row,"pernas",p)
	_check(tough.training.peak >= 75 and tough.training.strain > 0 and tough.gains.defesa > 0,"Carga de sparring acumulada")
	p.schedule = ["base","base","spar","rest","tech","tech","spar","rest"]
	p.finish = "rest"
	var taper := league.project(row,"pernas",p)
	_check(taper.training.sessions[3].load < taper.training.sessions[2].load,"Descarga dissipa carga")
	_check(taper.boost.cardio > tough.boost.cardio and taper.gains.defesa < tough.gains.defesa,"Carga afeta rendimento")
	_check(taper.gains.cardio > 0 and taper.gains.maos > 0,"Trabalho técnico e base")
	p.schedule = ["rest","rest","rest","rest","rest","rest","rest","rest"]
	_check(league.project(row,"pernas",p).gains.is_empty(),"Sem treino não há ganho permanente")
	for invalid in [["base"],Weeks.suggested(5,"rest"),Weeks.suggested(8,"timing"),["base","tech","x","rest","base","base","base","rest"]]:
		p.schedule = invalid
		_check(not league.book(other,"pernas","garantia","normal",p),"Agenda incompatível")
	_check(not league.book(other,"pernas","garantia","normal",_prep()),"Sem corte no pesado")
	_check(league.pack() == before,"Simular ou rejeitar preserva a carreira e o sorteio")
	_check(league.book(other,"pernas","garantia","normal",_prep("mass")),"Assinar no pesado")
	_check(league.pending.weigh == mass.weigh and league.pending.red.look.body_kg == mass.weigh.night,"Porte aplicado na luta")
	_check(league.w.fighter(id).natural_kg == mass.weigh.start,"Porte temporário preserva o peso habitual")
	return true


func _contract() -> bool:
	var league := League.new()
	league.generate(78)
	league.choose(league.ladder[6][11])
	var athlete := league.w.fighter(league.player)
	var other := int(league.options()[0])
	athlete.natural_kg = 55.7
	athlete.rest_until = league.w.week + 4
	var before := league.pack()
	var rush := league.quote(athlete.id,other,"tv","acelerado")
	_check(rush.week == league.w.week+4+2+5,"Repouso e divulgação fora das semanas de treino")
	var miss := league.project(rush,"manoplas",_prep("late"))
	_check(miss.weigh.excess > 0 and miss.weigh.penalty > 0,"Excesso e desgaste na balança")
	_check(not league.book(other,"manoplas","tv","acelerado",_prep("late")) and league.pack() == before,"Acima do peso não assina nem consome caixa")
	_check(league.project(rush,"manoplas",_prep("mass")).is_empty(),"Porte do pesado inaplicável no mosca")
	var p := _prep("gradual","rest")
	p.staff = "physio"
	p.schedule = Weeks.suggested(12,"rest")
	p.schedule[1] = "tech"
	var row := league.quote(athlete.id,other,"tv","longo")
	var plan := league.project(row,"manoplas",p)
	var cash := league.balance
	var hands := athlete.a("maos")
	_check(plan.weigh.excess == 0 and plan.weigh.penalty == 0,"O camp mais longo prepara o peso")
	_check(league.book(other,"manoplas","tv","longo",p),"Camp por semana assinado")
	p.schedule[1] = "base"
	_check(league.pending.training == plan.training and league.pending.prep.schedule[1] == "tech","Agenda congelada ao assinar")
	_check(is_equal_approx(athlete.a("maos"),hands+float(plan.gains.maos)) and league.balance == cash-plan.advance,"Evolução e entrada aplicadas")
	var path := "user://box-weeks-%d.cpb" % Time.get_ticks_usec()
	_check(league.save(path) and league.restore(path,false),"Retomar contrato")
	_check(league.pending.weigh == plan.weigh and league.balance == cash-plan.advance,"Pesagem e pagamento únicos")
	var booked := league.pending.duplicate(true)
	for key in ["weigh","training","weeks","cut","schedule","model"]:
		match key:
			"weigh": league.pending.weigh.scale += 1.0
			"training": league.pending.training.sessions[1].load += 1
			"weeks": league.pending.weeks = 5
			"cut": league.pending.prep.cut = "mass"
			"schedule": league.pending.prep.schedule[1] = "extra"
			"model": league.pending.red.look.body_kg += 1.0
		_check(League._decode(league.pack()).is_empty(),"Recusa alteração em " + key)
		league.pending = booked.duplicate(true)
	var orders := []
	var outcome := league.simulate([],orders)
	var ring = league.open_match(league.pending)
	_check(orders[0][0] == Camp.order(p.plan),"Estratégia inicial preservada")
	ring.run_round(orders[0][0],orders[0][1])
	if orders.size() > 1:
		_check(orders[1][0] == ring.suggest(0).order,"O técnico ajusta o segundo round")
	var done := league.finish(outcome,orders)
	_check(league.balance == cash+done.net and league.finish(outcome,orders).is_empty(),"Pagamento uma vez")
	_check(league.save(path) and league.restore(path,false),"Arquivo do camp após o combate")
	var saved: Dictionary = league.journal[0]
	_check(saved.training == plan.training and saved.weigh == plan.weigh,"Histórico preservado")
	var tv = league.open_match(saved)
	tv.replay(saved.plans)
	_check(tv.result == saved.result,"A TV reproduz os efeitos da preparação")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	return true


func _initialize() -> void:
	for test: Callable in [_divisions,_training,_contract]:
		_check(test.call() == true,test.get_method())
	print("Boxe · semanas e balança · %d verificações · %d falhas" % [_checks,_failed])
	quit(int(_failed > 0))
