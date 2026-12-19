extends Node
## Teste curto sem renderização, com moradores em lugares e horários fixos.
## godot --headless --path . -- --tool=rodas_test

var sim: SimWorld
var region := RegionSim.new()
var life := LifeSystem.new()
var places := PlaceLife.new()
var _failures := 0
var _checks := 0
var _id := RegionSim.ID0


func _check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FALHA: ", msg)


func _guest(kind: String, center: Vector3, at: Vector3, age := 60, family := -1) -> Person:
	var p := Person.new()
	_id += 1
	p.id = _id
	p.age = age
	p.set_meta("regiao", true)
	p.on_screen = true
	p.pos = center + at
	p.act_until = Clock.minutes + 100.0
	p.mind = Mind.new()
	p.mind.axes = {"extroversao": 0.0}
	var place := {"faz": kind, "pos": p.pos, "centro": center, "dentro": false}
	if family >= 0:
		place["junto"] = true
		place["grupo"] = family
	places.arrive(p, place, p.act_until)
	p.pose = "em_pe"
	p.seat = 0.0
	return p


func _step(group: Array, secs: float) -> void:
	life._clock += secs
	Clock.minutes += secs * Clock.rate
	for p: Person in group:
		p.line_t -= secs
		if p.line_t <= 0:
			p.line = ""
	life._encounters(group, Clock.minutes)


func _trio() -> void:
	var a := _guest("roda", Vector3.ZERO, Vector3.LEFT)
	var b := _guest("roda", Vector3.ZERO, Vector3.RIGHT)
	var c := _guest("roda", Vector3.ZERO, Vector3.BACK)
	a.mind.axes["extroversao"] = 1.0
	a.mind.feel("tristeza", 0.8)
	var goal := a.goal
	var deadline := a.act_until
	var group := [a, b, c]
	var topic: Array
	for item: Dictionary in life.cfg.rodas.assuntos.roda:
		if item.get("humor") == "tristeza":
			topic = item.falas
	_step(group, 0.5)
	_check(a.line == topic[0], "o assunto não respeita o humor de quem fala")
	_check(b.line == "" and c.line == "" and b.pose == "escutar", "a roda fala toda ao mesmo tempo")
	_check(is_equal_approx(b.yaw, -PI / 2), "ouvinte não olha para quem fala")
	places.tick(a, 20.0)
	_check(a.pose == "em_pe_falando" and a.state == Person.ACT, "postura aleatória interrompeu a conversa")
	_step(group, 5.0)
	_check(b.line == topic[1] and a.line == "", "não houve resposta")
	_check(a.mind.met.has(c.id) and c.mind.opinion_of(b.id) > 0.0 and a.mind.emo.tristeza < 0.8, "a conversa não afetou vínculos e humor")
	_step(group, 5.0)
	_check(c.line != "" and a.line == "" and b.line == "", "o terceiro participante ficou calado")
	_step(group, 5.0)
	_check(not a.goal.has("roda_ativa") and a.pose == "em_pe" and is_same(a.goal, goal) and a.act_until == deadline, "não retomou a atividade original")
	_check(int(life.stats.rodas) == 1, "a roda recomeçou sem pausa")


func _interrupt() -> void:
	var a := _guest("turma", Vector3.ZERO, Vector3.LEFT, 15)
	var b := _guest("turma", Vector3.ZERO, Vector3.RIGHT, 16)
	a.mind.axes["extroversao"] = 1.0
	var group := [a, b]
	_step(group, 0.5)
	_check(a.line != "" and not a.mind.met.has(b.id), "registrou amizade antes de ouvir a resposta")
	a.state = Person.FLEE
	a.goal = {"act": "reacao"}
	a.pose = "correr"
	a.say(life.line("crianca_medo"), 3.0)
	var alarm := a.line
	_step(group, 0.5)
	_check(a.line == alarm and a.pose == "correr" and not b.goal.has("roda_ativa"), "o diálogo sobrescreveu a reação de perigo")
	_step(group, 5.0)
	_check(b.line == "" and not b.mind.met.has(a.id), "resposta ou vínculo depois de fuga")
	var kids := [_guest("brincar", Vector3.ZERO, Vector3.LEFT, 6), _guest("brincar", Vector3.ZERO, Vector3.RIGHT, 10)]
	_step(kids, 0.5)
	_check(kids[0].goal.has("roda_ativa"), "crianças não conversam entre si")
	life._raining = true
	_step(kids, 0.5)
	_check(not kids[0].goal.has("roda_ativa") and kids[0].line == "" and kids[1].line == "", "continuaram conversando na chuva")
	life._raining = false


func _boundaries() -> void:
	var a := _guest("bar", Vector3.ZERO, Vector3.LEFT, 27)
	var b := _guest("bar", Vector3.ZERO, Vector3.RIGHT, 16)
	_step([a, b], 0.5)
	_check(not a.goal.has("roda_ativa"), "adolescente participou de conversa no bar")
	b.age = 28
	b.pos = Vector3.RIGHT * 6.0
	_step([a, b], 0.5)
	_check(not a.goal.has("roda_ativa"), "conversaram de longe")
	b.pos = Vector3.RIGHT
	b.on_screen = false
	_step([a, b], 0.5)
	_check(not a.goal.has("roda_ativa"), "participante fora da tela")
	b.on_screen = true
	b.act_until = Clock.minutes + 4.0
	_step([a, b], 0.5)
	_check(not a.goal.has("roda_ativa"), "começou conversa na hora de ir embora")
	a = _guest("praca", Vector3.ZERO, Vector3.LEFT, 40, 15)
	b = _guest("praca", Vector3.ZERO, Vector3.RIGHT, 9, 18)
	_step([a, b], 0.5)
	_check(not a.goal.has("roda_ativa"), "misturou passeios de famílias diferentes")
	b.goal.place.grupo = 15
	_step([a, b], 0.5)
	_check(a.goal.has("roda_ativa"), "a família no mesmo passeio não conversa")
	b.on_screen = false
	_step([a], 0.5)
	_check(not a.goal.has("roda_ativa"), "roda permaneceu ativa depois da saída do ouvinte")


func _street() -> void:
	Clock.minutes = 14 * 60
	var a := _guest("porta", Vector3.ZERO, Vector3.LEFT, 40)
	var b := _guest("porta", Vector3.ZERO, Vector3.RIGHT, 46)
	for p: Person in [a, b]:
		p.state = Person.WALK
		p.goal = {"act": "ir", "place": {"dentro": true, "nome": "escola"}, "until": Clock.minutes + 180.0}
	life.cfg.conversa.chance_estranho = 0.0
	_step([a, b], 0.5)
	_check(not life._know(a, b, a.mind), "só passar perto tornou estranhos conhecidos")
	a.set_meta("predio", 2)
	b.set_meta("predio", 2)
	a.mind.axes["extroversao"] = 1.0
	b.mind.axes["extroversao"] = 1.0
	life.cfg.conversa.chance_conhecido = 1.0
	_step([a, b], 0.5)
	_check(a.state == Person.WALK and b.state == Person.WALK and a.line in life.cfg.falas.cumprimento_tarde, "cumprimento fora de hora ou compromisso abandonado")
	b.goal = {"act": "reacao"}
	life._t = 5.0
	life._process(1.0)
	_check(b.line == "", "resposta atrasada interrompeu a reação")
	life._chat(a, b, a.mind, b.mind, life.cfg.conversa, Clock.minutes)
	_check(a.pose == "conversar" and b.pose == "conversar", "vizinhos não pararam para conversar")
	b.state = Person.FLEE
	a.say("", 0.0)
	life._t = 5.0
	life._process(3.0)
	_check(a.line == "", "a conversa continuou sem interlocutor")


func _family_pace() -> void:
	var a := _guest("praca", Vector3.ZERO, Vector3.BACK * 3.5, 42, 45)
	var b := _guest("praca", Vector3.ZERO, Vector3.ZERO, 11, 45)
	for p: Person in [a, b]:
		p.state = Person.WALK
		p.goal["act"] = "ir"
		p.goal.place["passo"] = 0.9
		p.yaw = 0.0
	life.crowd.regroup([a, b])
	_check(a.gait < 0.9 and b.gait > 0.9, "família não ajustou o passo depois de se separar")
	b.halt = true
	life.crowd.regroup([a, b])
	_check(b.halt and is_equal_approx(b.gait, 0.9), "criança acelerou apesar de estar esperando para atravessar")
	b.pos = a.pos + Vector3.RIGHT
	b.halt = false
	life.crowd.regroup([a, b])
	_check(is_equal_approx(a.gait, 0.9) and is_equal_approx(b.gait, 0.9), "a família não retomou o passo normal")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Clock.minutes = 9 * 60
	life.setup(self)
	places.setup(region, JSON.parse_string(FileAccess.get_file_as_string("res://data/life/rotina.json")))
	_trio()
	_interrupt()
	_boundaries()
	_street()
	_family_pace()
	life.free()
	region.free()
	print("rodas_test: %d verificações, %d falhas" % [_checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)
