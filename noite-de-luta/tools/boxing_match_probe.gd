extends SceneTree
## godot --headless --path . --script res://tools/boxing_match_probe.gd
## A noite ao vivo, a simulação do circuito e a reprise partilham o sorteio.

const Match := preload("res://scripts/systems/boxing_match.gd")
var failures := 0
var actions := 0
var techniques := {}
var methods := {}
var knockdowns := 0
var cuts := 0
var guarded := 0


func _check(ok: bool, detail: String) -> void:
	if ok:
		return
	failures += 1
	if failures <= 6:
		push_error(detail)


func _boxer(style: String, female: bool) -> Fighter:
	var f := Fighter.new()
	f.sex = "f" if female else "m"
	f.base = "boxe"
	f.look.bx_style = style
	for key in Fighter.ATTRS:
		f.attrs[key] = 70.0
	return f


func _damage(beat: Dictionary, prev: Dictionary) -> void:
	for i in 2:
		var flows: Array = beat.flows[i]
		var sites: Array = beat.sites[i]
		var bleed := float(beat.bleed[i])
		var total := 0.0
		var severity := 0.0
		for j in 4:
			total += float(flows[j])
			severity += float(sites[j])
			_check(flows[j] >= 0.0 and (sites[j] > 0.0 or flows[j] == 0.0), "Fluxo fora da ferida")
		_check(is_equal_approx(total, bleed) and bleed <= 1.0, "Fluxo total divergente")
		_check(is_equal_approx(severity, beat.cut[i]) and flows[beat.source[i]] == flows.max(), "Foco incorreto")
		if prev.is_empty():
			_check(beat.winded[i] == 0.0, "Fôlego não voltou no intervalo")
			continue
		var hit: bool = beat.type == "golpe" and beat.side != i and bool(beat.hit)
		if not hit or beat.z != "head":
			_check(beat.marks[i] == prev.marks[i] and sites == prev.sites[i] and bleed <= prev.bleed[i], "Dano no rosto sem contato")
		elif beat.cut[i] > prev.cut[i]:
			cuts += 1
			var zone := int(beat.contact_site)
			_check(sites[zone] > prev.sites[i][zone] and flows[zone] > 0.0, "Corte no lugar errado")
		if not hit or beat.z != "body":
			_check(beat.winded[i] <= prev.winded[i], "Perda de fôlego sem golpe no corpo")
		else:
			_check(beat.winded[i] > 0.0, "Contato no tronco sem reação")
	if beat.type == "golpe" and not beat.hit:
		var block: bool = beat.def in ["cover","block","parry"]
		guarded += int(block)
		_check(beat.dmg == 0.0 and (beat.impulse > 0.0) == block, "Erro de transferência na defesa")


func _round(rd: Dictionary, duration: float) -> void:
	var previous := -1.0
	var got := [{"thrown":0,"landed":0,"body":0,"kd":0}, {"thrown":0,"landed":0,"body":0,"kd":0}]
	var locked := false
	var wait := 0.0
	_check(rd.limit == duration and rd.time <= duration, "Relógio fora do regulamento")
	_check(rd.beats[0].type == "round" and rd.beats[-1].type == ("fim" if rd.end else "fim_round"), "Faltou o sino")
	var prev := {}
	for beat: Dictionary in rd.beats:
		_damage(beat, prev)
		prev = beat
		actions += 1
		_check(beat.boxing and beat.pos in ["solto","clinch"] and beat.r == rd.round, "Posição inválida")
		_check(float(beat.t) >= previous and beat.t <= duration, "Tempo voltou")
		previous = beat.t
		if beat.type == "clinch":
			locked = true
		elif beat.type == "solta":
			locked = false
		elif beat.type == "golpe":
			_check(not locked and beat.t >= wait, "Soco na contagem ou com o braço preso")
			var box: Dictionary = got[beat.side]
			box.thrown += 1
			box.landed += int(beat.hit)
			box.body += int(beat.hit and beat.z == "body")
			techniques[beat.k] = true
			_check(beat.z in ["head","body"] and FightEngine.STRIKES[beat.k].zone == beat.z, "Alvo incorreto")
			_check(FightStage2D.STRIKE.has(beat.k) and FightStage2D.CONTACT.has(beat.k), "Sem animação")
			_check(FightEngine.STRIKES[beat.k].skill == "maos" and String(FightStage2D.CONTACT[beat.k][0]).ends_with("a"), "Golpe ilegal")
			_check(beat.stats[beat.side].landed == box.landed and beat.stats[beat.side].thrown == box.thrown, "Placar antecipado")
		elif beat.type == "kd" or (beat.type == "fim" and beat.m == "KO"):
			got[beat.side].kd += 1
			knockdowns += 1
			wait = float(beat.t) + int(beat.count)
			_check((beat.count in [8,9] and beat.type == "kd") or (beat.count == 10 and beat.type == "fim"), "Contagem incorreta")
		else:
			_check(beat.type in ["round","fim_round","fim","medico","estudo","finta"], "Lance estranho ao boxe")
	_check(not locked, "Árbitro não separou o clinch")
	for i in 2:
		for key: String in got[i]:
			_check(got[i][key] == rd.stats[i][key], "Estatística sem lance correspondente")
		_check(rd.damage[i] >= 0 and rd.damage[i] <= 1 and rd.stamina[i] >= 0 and rd.stamina[i] <= 1, "Estado inválido")
	for row: Array in rd.cards:
		_check((row == [0,0] and rd.end) or (maxi(row[0], row[1]) == 10 and mini(row[0], row[1]) >= 7), "Cartão inválido")


func _night(seed_v: int, female: bool, mixed: bool) -> void:
	var a := _boxer("pressao" if mixed else "equilibrado", female)
	var b := _boxer("contra" if mixed else "equilibrado", female)
	var n := 10 if female else 8
	var e := Match.new()
	e.setup(a,b,n,seed_v)
	var plans := []
	var history := []
	var cumulative := [[0,0],[0,0],[0,0]]
	while e.result.is_empty():
		var plan: String = Match.PLANS[(e.round_no+seed_v) % Match.PLANS.size()] if mixed else "equilibrado"
		var rd := e.run_round(plan)
		_round(rd, 120.0 if female else 180.0)
		plans.append(rd.plans)
		for j in 3:
			for i in 2:
				cumulative[j][i] += rd.cards[j][i]
		if mixed:
			history.append(rd)
	var r := e.result
	methods[r.method] = int(methods.get(r.method,0)) + 1
	_check(cumulative == r.cards, "Erro na soma do placar")
	if r.method not in ["KO","TKO"]:
		_check(r.round == n and r.time == e.limit, "Decisão antecipada")
		var votes := [0,0]
		for row: Array in r.cards:
			if row[0] != row[1]:
				votes[0 if row[0] > row[1] else 1] += 1
		_check(r.winner == (0 if votes[0] >= 2 else 1 if votes[1] >= 2 else -1), "Decisão discorda dos cartões")
	else:
		_check(r.count == (10 if r.method == "KO" else 0), "Interrupção irregular")
	_check(e.run_round().is_empty() and e.run_all() == r, "Partida avançou depois do resultado")
	e.setup(a,b,n,seed_v)
	if mixed:
		_check(e.replay(plans) == history and e.result == r, "A reprise mudou o resultado ou o gesto")
		# Cartões e golpes conferidos no pacote exportado de 3.6.0.
		# Uma regressão no sorteio pode manter a paridade CPU × TV
		# e ainda assim mudar a história dos jogadores antigos.
		var legacy: Array = [r.method, r.cards, r.stats[0].landed, r.stats[1].landed]
		if seed_v == 18:
			_check(legacy == ["EMP", [[95,95],[95,95],[95,95]], 92, 110], "Reprise de dez rounds de 3.6")
		elif seed_v == 77:
			_check(legacy == ["DM", [[75,75],[77,74],[76,74]], 113, 119], "Reprise de oito rounds de 3.6")
	else:
		_check(e.run_all() == r, "Resultado diferente sem animação")


func _skip() -> void:
	var a := _boxer("distancia", false)
	var b := _boxer("pressao", false)
	for commands: Array in [[], [["contra","corpo"], ["pressao","clinch"]]]:
		var e := Match.new()
		e.setup(a,b,12,17)
		for pair in commands:
			if e.result.is_empty():
				e.run_round(pair[0],pair[1])
		var result := e.run_all()
		e.setup(a,b,12,17)
		var film := e.replay(commands)
		_check(result == e.result and film.size() == result.round, "O placar mudou na TV")
		_check(film[-1].beats[-1].type == "fim", "Faltou a última imagem")


func _styles() -> void:
	var totals := {}
	for style: String in Match.PLANS:
		var stats := {"thrown":0, "jabs":0, "body_thrown":0, "counters":0, "clinches":0}
		for seed_v in 18:
			var e := Match.new()
			e.setup(_boxer(style, false), _boxer("equilibrado",false), 4, seed_v, {"record":false})
			for _r in 4:
				if not e.result.is_empty():
					break
				var rd := e.run_round(style)
				for key in stats:
					stats[key] += rd.stats[0][key]
		totals[style] = stats
	_check(totals.pressao.thrown > totals.equilibrado.thrown, "Pressão sem volume")
	_check(totals.distancia.jabs > totals.corpo.jabs, "Sem jab de longa distância")
	_check(totals.corpo.body_thrown > totals.pressao.body_thrown, "Plano de tronco sem referência")
	_check(totals.contra.counters > totals.equilibrado.counters, "Contrador sem resposta")
	_check(totals.clinch.clinches > totals.equilibrado.clinches, "Sem amarração")


func _injuries() -> void:
	var boxer := Match.Boxer.new(_boxer("contra", false))
	boxer.face_hit(0, 0.86, 0.98, 0.32)
	var first := boxer.active
	boxer.advance(21.0)
	var rested := boxer.active
	boxer.face_hit(3, 0.92, 0.94, 0.0)
	_check(first > rested and rested == boxer.active, "Contato no lábio reabriu supercílio")
	boxer.face_hit(0, 0.92, 0.94, 0.0)
	_check(boxer.active > rested and boxer.sites[0] == 0.32, "Falhou a reabertura local")
	var flow := boxer.active
	boxer.start("pressao", 2, 180.0)
	_check(is_equal_approx(boxer.flows[0], flow * 0.24) and boxer.sites[0] == 0.32, "Tratamento no intervalo")
	_check(FightDamage.bruise(0, 1, 0.6, 1) > FightDamage.bruise(0, 1, 0.6, 0.1), "Contusão de raspão")
	_check(FightDamage.breath_loss("gancho_figado", 0.7, 1) > FightDamage.breath_loss("jab_peito", 0.7, 1), "Alvo no tronco")


func _corner() -> void:
	var a := _boxer("distancia", false)
	var b := _boxer("contra", false)
	a.reach_cm = 190
	b.reach_cm = 179
	var bid := Match.command("pressao","alta","forte","gelo")
	_check(Match.valid_plan(bid,true) and not Match.valid_plan(bid,false), "Plano moderno em reprise antiga")
	_check(not Match.valid_plan("pressao|alta|forte|dopagem",true) and not Match.valid_plan({},true), "Ordem inválida aceita")
	var fast := 0
	var slow := 0
	var savings := 0.0
	var penalties := 0
	for seed_v in 12:
		var e := Match.new()
		e.setup(a,b,6,seed_v,{"corner":true})
		_check(e.read_corner(0).reason == "longo" and e.read_corner(1).reason == "curto", "Alcance ignorado")
		var logbook := []
		var orders := []
		while e.result.is_empty():
			var request := bid if e.round_no == 0 else Match.command("clinch","fechada","medido","corte")
			var suggestion := e.read_corner(1)
			var rd := e.run_round(request)
			_check(rd.plans == [request, suggestion.order], "O canto leu a instrução do adversário")
			for beat: Dictionary in rd.beats:
				if beat.get("sanction") == "point":
					penalties += 1
					_check(beat.type == "solta" and e._pair[beat.offender].warning, "Desconto sem advertência")
			for row: Array in rd.cards:
				if row != [0,0]:
					_check(maxi(int(row[0])+rd.stats[0].deductions, int(row[1])+rd.stats[1].deductions)==10, "Desconto na papeleta")
			logbook.append(rd)
			orders.append(rd.plans)
		var result := e.result
		fast += int(logbook[0].stats[0].thrown)
		savings -= float(logbook[0].stamina[0])
		e.setup(a,b,6,seed_v,{"corner":true})
		_check(e.replay(orders) == logbook and e.result == result, "Ordens do canto alteradas na reprise")
		e.setup(a,b,6,seed_v,{"corner":true})
		e.run_round(bid)
		var partial := e.run_all()
		e.setup(a,b,6,seed_v,{"corner":true})
		e.replay(orders.slice(0,1))
		_check(e.result == partial, "Canto automático divergiu na TV")
		e.setup(a,b,6,seed_v,{"corner":true,"record":false})
		var careful := e.run_round("pressao|alta|medido|gelo")
		slow += int(careful.stats[0].thrown)
		savings += float(careful.stamina[0])
	_check(fast > slow and savings > 0.0 and penalties > 0,"Ritmo ou arbitragem sem efeito")
	var e := Match.new()
	e.setup(a,b,6,11,{"corner":true})
	e.run_round()
	e._pair[0].stats.counters = 7
	e._pair[0].stats.landed = 11
	e._pair[0].stats.kd = 0
	_check(e.read_corner(1).reason == "resposta", "O canto não percebeu os contragolpes")
	var read := e.read_corner(1)
	e.cards = [[7,10],[7,10],[7,10]]
	_check(e.read_corner(1) == read,"Canto teve acesso ao placar")
	for care: String in Match.CARE:
		var red := Match.Boxer.new(a)
		red.stamina = 0.38
		red.swell = 0.76
		red.bleed = 0.50
		red.corner(["corpo","alta","regular",care],2,180)
		_check((red.stamina > 0.49) == (care == "folego"),"Recuperação de fôlego")
		_check((red.swell < 0.7) == (care == "gelo"), "Gelo sem efeito")
		_check((red.bleed < 0.1) == (care == "corte"),"Tratamento do corte")
	print("Canto · 12 reprises · %d socos em ritmo alto, %d ao poupar · %d descontos" % [fast,slow,penalties])


func _initialize() -> void:
	_corner()
	_injuries()
	for i in 24:
		_night(i, false, false)
	_night(18, true, true)
	_night(77, false, true)
	_styles()
	_skip()
	_check(methods.has("KO") and methods.has("TKO") and methods.has("DU") and knockdowns > 0, "Amostra insuficiente")
	_check(cuts > 0 and guarded > 0, "Amostra sem defesas e cortes")
	print("Boxe · %d lances, %d socos distintos, %d knockdowns · %d cortes, %d bloqueios · %s · %d falhas" % [actions, techniques.size(), knockdowns, cuts, guarded, methods, failures])
	quit(int(failures > 0))
