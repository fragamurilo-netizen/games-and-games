extends SceneTree
## godot --headless --path . --script res://tools/boxing_match_probe.gd
## A noite ao vivo, a simulação do circuito e a reprise partilham o sorteio.

const Match := preload("res://scripts/systems/boxing_match.gd")
var failures := 0
var actions := 0
var techniques := {}
var methods := {}
var knockdowns := 0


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


func _round(rd: Dictionary, duration: float) -> void:
	var previous := -1.0
	var got := [{"thrown":0,"landed":0,"body":0,"kd":0}, {"thrown":0,"landed":0,"body":0,"kd":0}]
	var locked := false
	var wait := 0.0
	_check(rd.limit == duration and rd.time <= duration, "Relógio fora do regulamento")
	_check(rd.beats[0].type == "round" and rd.beats[-1].type == ("fim" if rd.end else "fim_round"), "Faltou o sino")
	for beat: Dictionary in rd.beats:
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


func _initialize() -> void:
	for i in 24:
		_night(i, false, false)
	_night(18, true, true)
	_night(77, false, true)
	_styles()
	_skip()
	_check(methods.has("KO") and methods.has("TKO") and methods.has("DU") and knockdowns > 0, "Amostra insuficiente")
	print("Boxe · %d lances, %d socos distintos, %d knockdowns · %s · %d falhas" % [actions, techniques.size(), knockdowns, methods, failures])
	quit(int(failures > 0))
