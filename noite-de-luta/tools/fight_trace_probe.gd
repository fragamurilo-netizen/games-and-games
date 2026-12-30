extends SceneTree
## Regressão da leitura de intenção e dos contatos antes da apresentação.
var errors := 0
var reads := 0
var rich := 0
var evasions := 0
var blocks := 0
var expired := 0
var outcomes := {}


func check(value: bool, info: String) -> void:
	if value:
		return
	if errors < 6:
		printerr(info)
	errors += 1


func engine(a: Fighter, b: Fighter, number: int, live: bool) -> FightEngine:
	var e := FightEngine.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = number
	e.setup(a,b,3,false,dice,{"adjustments":true,"narrate":live,"capture":live,"diagnostics":live})
	e.set_plan(0, FightPlan.DEFAULT.merged({"distancia":0,"postura":0,"contra":1},true))
	e.set_plan(1, FightPlan.DEFAULT.merged({"distancia":2,"postura":2,"jogo":2},true))
	return e


func inspect(e: FightEngine) -> void:
	for clip: Array in e.reel.pack():
		for row: Array in clip[1]:
			check(not row[10].has("read"),"Diagnóstico na fita curta")
	var last_id := 0
	for b: Dictionary in e.beats:
		check(b.id == last_id+1,"ID repetido")
		last_id = b.id
		if not b.has("read"):
			check(b.type not in ["golpe","gnp","queda","fin"],"Decisão sem diagnóstico")
			continue
		var decision: Dictionary = b.read
		reads += 1
		var before := 1.0
		for option: Dictionary in decision.options:
			check(option.score <= before and option.score >= 0.0,"Ranking incorreto")
			before = option.score
		rich += int(decision.options.size() == 3)
		if b.type not in ["golpe","gnp"]:
			continue
		if decision.has("reach_m") and decision.reach_m < decision.target_m:
			expired += 1
			check(b.impact_kind == "miss","Golpe entra fora do alcance")
		if b.impact_kind == "miss":
			evasions += 1
			check(not b.hit and b.impulse == 0.0 and b.recoil == 0.0 and not b.has("dmg"),"Erro gera impacto")
		elif b.impact_kind == "block":
			blocks += 1
			check(not b.hit and b.impulse > 0.0,"Bloqueio sem contato")


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 9711
	var a := FighterGenerator.make(w,"M77",74.0)
	var b := FighterGenerator.make(w,"M77",74.0)
	a.southpaw = true
	a.height_cm = 189
	a.reach_cm = 194
	b.height_cm = 173
	b.reach_cm = 174
	cards(a,b)
	var e := engine(a,b,7021,true)
	e.begin_round()
	e.dist = 0
	e.mover = 1
	e.movement = "recuar"
	e._strike(1,0,false,"direto",0,"head")
	var miss: Dictionary = e.beats.back()
	check(miss.type == "golpe" and miss.impact_kind == "miss" and e.s[1].total.sig_land == 0,"Alvo fora da janela")
	check(e.s[0].head == 0.0 and e.s[0].guard_load == 0.0,"O erro afeta a guarda")
	for channel in 4:
		e._observe(0,channel,true)
		check(e._expect(0,channel) == 0.0,"Conclusão com uma ocorrência")
		e._observe(0,channel,true)
		var prior := e._expect(0,channel)
		e._observe(0,channel,false)
		check(prior > 0.0 and e._expect(0,channel) < prior,"Evidência contrária ignorada")
	for k in 16:
		var quick := engine(a,b,7021+k,false)
		var live := engine(a,b,7021+k,true)
		var result := quick.run_all()
		check(live.run_all() == result and live.rng.state == quick.rng.state and live.round_stats == quick.round_stats,"Divergência na semente %d" % (7021+k))
		outcomes[result.method] = outcomes.get(result.method,0) + 1
		inspect(live)
	check(rich > 0 and expired > 0 and blocks > 0,"Cobertura insuficiente")
	print("16 pares · leituras ",reads," · com três opções ",rich," · esquivas ",evasions," · fora do alcance ",expired," · bloqueios ",blocks," · resultados ",outcomes," · erros ",errors)
	quit(1 if errors else 0)


## Critérios ABC. Reduzir o ruído nesta bancada isola as evidências.
func cards(a: Fighter, b: Fighter) -> void:
	var cases := [
		[{"pressure":265.0,"ctrl":205.0,"sig_att":86,"sig_land":18,"dmg":1.3},{"sig_att":9,"sig_land":5,"dmg":6.4},0,[9,10]],
		[{"ctrl":211.0,"sub_att":7},{"sub_lock":2,"sub_att":2},0,[9,10]],
		[{"dmg":7.0},{"dmg":7.0},0,[10,10]],
		[{"dmg":8.0},{"dmg":2.0},1,[9,9]],
		[{"kd":2,"dmg":24.0},{"dmg":1.1},0,[10,8]]]
	for row: Array in cases:
		var e := engine(a,b,74,true)
		e.begin_round()
		for j: Dictionary in e.judges:
			j.noise = 0.0
		for side in 2:
			e.round_stats[0][side].merge(row[side],true)
		e.incidents.points[0] = row[2]
		e._score_round()
		for card: Array in e.cards:
			check(card[0] == row[3],"Papeleta divergente " + str(card))
		if row[2] > 0:
			e.begin_round()
			check(e.incidents.points[0] == 0,"Dedução repetida")
	for rnd in [2,3]:
		var e := engine(a,b,5711,true)
		for k in rnd:
			e.begin_round()
			e.round_stats.back()[0].dmg = 12.0
			if k+1 < rnd:
				e._score_round()
		e.t = 37.5
		e.incidents._stop(e,0,"cabeca")
		if rnd == 2:
			check(e.finished and e.result.method == "SR","Falta acidental precoce")
		else:
			check(e.finished and e.result.method == "DEC" and e.result.detail.contains("técnica") and e.result.time == e.t and e.result.rcards[0].size() == 3,"Decisão técnica sem round parcial")
	# Mesma chave quase fechada, o ajuste só vale se couber no relógio.
	for left in [0.799, 0.8]:
		var e := engine(a,b,93,true)
		e.begin_round()
		e.t = e.ROUND_S-left
		e.top = 0
		e.gpos = "costas"
		e.pos = "chao"
		var hold := FightEngine.Submission.new()
		hold.attacker = 0
		hold.sid = "mata_leao"
		hold.next = 1
		hold.count = 2
		hold.hazard = 1.0
		hold.balance = 0.8
		e._submission = hold
		e.step_round()
		if left < 0.80:
			check(not e.finished and e._submission == null and e.cards[0].size() == 1,"Ataque após o gongo")
		else:
			check(e.finished and e.result.method == "FIN" and e.result.time == e.ROUND_S and e.cards[0].is_empty(),"Finalização no limite do tempo")
	print("Critérios · pressão, ameaça, empate, dedução, domínio, sem resultado, decisão técnica e limite da chave")
