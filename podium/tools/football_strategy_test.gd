extends Node
## bash tools/run.sh football_strategy_test [--matches]
## Primeiro isola causas nos dois sentidos de jogo. Com --matches também
## termina dois amistosos pelos botões e mede as escolhas do portador.

const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var actions := {}
var elapsed: Array[int] = []
var invalid := 0
var chances := [0, 0]
var nearest := [INF, INF]


func _ready() -> void:
	Sport.draw_anim = false
	Cast.stub = true
	for side in 2:
		_scenarios(side)
	if "--matches" in OS.get_cmdline_user_args():
		var duration: int = Save.opt("dur")
		Save.d.opcoes.dur = 0
		_match("fut_m", "BRA", 13, "4-3-3", "5-4-1", 1.0)
		_match("fut_f", "FRA", 57, "3-5-2", "4-2-3-1", -1.0)
		Save.d.opcoes.dur = duration
	print("Estratégia de futebol · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA ", label)


func _scenarios(side: int) -> void:
	var g := TeamSport.new()
	g.ev = Roster.event("fut_m")
	g._rules()
	g.me = 0
	g.foe = 1
	g.people = [{"forca": 0.80, "estilo": "estrategista"}, {"forca": 0.80, "estilo": "estrategista"}]
	g.HL = g.C.HL
	g.HW = g.C.HW
	g.T_all = 100.0
	g.st = "jogo"
	var label := "Lado %d · " % side
	for team in 2:
		for i in g.F.size():
			var m := Mover.new(Athlete.new(), g.W(team, g.F[i]))
			m.acc = 9.6  # aceleração dos jogadores de campo em TeamSport._movers
			m.a.info = {"forca": 0.72, "estilo": "conservador", "traco": "calmo"}
			m.data = {"s": team, "i": i, "gk": i == 0, "base": g.F[i], "gas": 1.0, "run": 0.0, "stun": 0.0, "cool": 0.0}
			g.M[team].append(m)
			g.all.append(m)
	g.tat.serve()
	g.tat.start_match()
	var plan := g.tat.plans[side]
	var back: Mover = g.M[side][2]
	var striker: Mover = g.M[1 - side][9]
	var axis := -g.dz(side)
	var base := Vector2(-0.17, 0.21)
	striker.p = g.W(side, Vector2(0.7, 0.28))
	g.own = striker
	for frame in 120:
		g.tat.passo(DT)
	_check(plan.coach.evidence("ataque") == 1.0 and plan.tilt == 0.0, label + "um ataque não é um padrão")
	for n in 6:
		g.tat.zera()
		g.tat.passo(DT)
	_check(g.tat.defensive_shape(back, base, 0.40).x > base.x + 0.055, label + "cobre a ala recorrente")
	striker.p.x *= -1.0
	for n in 12:
		g.tat.zera()
		g.tat.passo(DT)
	_check(g.tat.defensive_shape(back, base, 0.40).x < base.x - 0.055, label + "esquece o padrão antigo")
	g.tat.start_match()
	plan = g.tat.plans[side]
	_check(plan.tilt == 0.0 and plan.coach.evidence("ataque") == 0.0, label + "memória zerada no novo jogo")
	g.tm = 96.0
	g.pts[side] = 1
	plan.watch(g, 0.5, false)
	var hold := plan.shape(back, base, 0.55)
	var cautious := plan.challenge_delay(back)
	g.pts[1 - side] = 2
	plan.watch(g, 0.5, false)
	_check(plan.shape(back, base, 0.55).y > hold.y + 0.04 and plan.challenge_delay(back) < cautious, label + "sobe a linha e pressiona perdendo no fim")
	var rested := plan.press
	for mate: Mover in g.M[side]:
		mate.data.gas = 0.32
	plan.watch(g, 0.5, false)
	_check(plan.press < rested - 0.15, label + "cansaço reduz pressão")
	var starting_width := plan.shape(back, base, 0.4).x
	g.M[1 - side][8].data.base = Vector2(-0.18, 0.78)
	plan.watch(g, 0.5, false)
	_check(plan.shape(back, base, 0.4).x > starting_width, label + "fecha o centro contra dois atacantes centrais")
	var m: Mover = g.M[side][6]
	g.own = m
	m.p = Vector3.ZERO
	m.yaw = PI if side == 0 else 0.0
	striker.p = Vector3(3.0, 0, 0)
	striker.v = Vector3.RIGHT * 6.0
	var leaving := plan.assess(g, m, g._pressure(m))
	striker.v *= -1.0
	var closing := plan.assess(g, m, g._pressure(m))
	_check(closing > leaving + 0.40, label + "distingue aproximação de afastamento")
	var risk := plan.risk
	var delay := plan.patience
	var replaced := m.a
	m.a = Athlete.new()
	m.a.info = {"forca": 0.72, "estilo": "explosivo", "traco": "explosivo"}
	replaced.free()
	plan.assess(g, m, g._pressure(m))
	_check(plan.risk > risk + 0.30 and plan.patience < delay, label + "o substituto não herda a personalidade de quem saiu")
	var receiver: Mover = g.M[side][7]
	receiver.p = Vector3(-axis * 9.0, 0, -axis * 4.0)
	# Só o marcador avaliado entra na disputa por esta bola.
	for other: Mover in g.M[1 - side]:
		if other != striker:
			other.p = g.W(1 - side, Vector2(0.0, 0.2))
	striker.p = receiver.p + Vector3.RIGHT * 6.2
	striker.v = Vector3.RIGHT * 6.0
	var safe := plan.pass_value(g, m, receiver, receiver.p, 0.04)
	striker.v *= -1.0
	var contested := plan.pass_value(g, m, receiver, receiver.p, 0.04)
	_check(safe > contested + 0.18, label + "desconta quem chega antes da bola")
	var outlet: Mover = g.M[side][8]
	outlet.p = Vector3(-receiver.p.x, 0, receiver.p.z)
	for mate: Mover in g.M[side]:
		if mate not in [m, receiver, outlet]:
			mate.data.stun = 2.0
	g.bp = m.p
	g.rng.seed = 77
	striker.p = receiver.p + Vector3.RIGHT * 0.9
	_check(g.tat.opcao(m)[0] == outlet, label + "prefere o apoio livre")
	outlet.data.fora = true
	_check(g.tat.opcao(m)[0] != outlet, label + "ignora o companheiro expulso")
	var keeper: Mover = g.M[1 - side][0]
	keeper.p = g.goal_of(side)
	m.p = g.goal_of(side) * 0.72
	var direct := plan.shot_value(g, m, 0.3, [null, 0.0, 0.0])
	keeper.p.x = 3.4
	_check(plan.shot_value(g, m, 0.3, [null, 0.0, 0.0]) > direct, label + "reconhece o goleiro deslocado")
	m.yaw += PI
	_check(plan.shot_value(g, m, 0.3, [null, 0.0, 0.0]) < direct * 0.4, label + "evita chutar de costas")
	for actor: Mover in g.all:
		actor.a.free()
	g.free()


func _decision(m: Mover, choice: Dictionary, usec: int, g: TeamSport) -> void:
	elapsed.append(usec)
	var side := int(m.data.s)
	nearest[side] = minf(nearest[side], m.dist(g.goal_of(side)))
	chances[side] += int(g._quality(m) > 0.0)
	var name_ := str(choice.get("acao", ""))
	actions[name_] = int(actions.get(name_, 0)) + 1
	if name_ == "passa":
		var target: Mover = choice.get("alvo")
		if target == null or target == m or target.data.s != m.data.s or target.data.has("fora") or target.busy() or not choice.has("alto"):
			invalid += 1
	elif name_ not in ["chuta", "finta", "segue"]:
		invalid += 1


func _match(id: String, country: String, sd: int, first: String, second: String, width: float) -> void:
	seed(sd)
	actions.clear()
	elapsed.clear()
	invalid = 0
	chances = [0, 0]
	nearest = [INF, INF]
	var event := Roster.event(id).duplicate(true)
	event["amistoso"] = true
	var g := TeamSport.new()
	var hud := Hud.new()
	add_child(g)
	add_child(hud)
	hud.sport = g
	hud.set_process(false)
	g.setup(event, Roster.make(event, country, sd), hud, sd + 77)
	g.game_plan = width
	Cast.wait(Cast.start(g.specs()))
	g.build()
	g.trocas.forma(0, first)
	g.trocas.forma(1, second)
	g.tat.monitor = _decision.bind(g)
	Ctl.clear()
	Ctl.bot_on = true
	g.phase = "play"
	g._open()
	var attempts := [0, 0]
	var saves := [0, 0]
	for frame in int((2.0 * g.T_reg + 150.0) / DT):
		Ctl.poll(DT)
		g.step(DT)
		if g.pen.is_empty():
			for side in 2:
				attempts[side] = g.stats.chutes[side]
				saves[side] = g.stats.defesas[side]
		if not g.live:
			break
	_check(not g.live and g.tm >= g.T_reg - DT, id + " · encerra sem intervenção")
	_check(invalid == 0 and not elapsed.is_empty() and actions.has("passa"), id + " · decisões válidas")
	elapsed.sort()
	var total := 0
	for sample: int in elapsed:
		total += sample
	var count := maxi(elapsed.size(), 1)
	var p95 := 0 if elapsed.is_empty() else elapsed[ceili(count * 0.95) - 1]
	print("%s %s %s x %s %s · placar %s · %.1f s · %d decisões, %d inválidas · média %.1f µs, p95 %d µs · %s · chutes %s, defesas %s" %
		[id, country, first, g.foe_p().pais, second, g.pts, g.tm, elapsed.size(), invalid, float(total) / count, p95, actions, attempts, saves])
	print("Distância mínima ao gol %.1f / %.1f m · decisões em alcance %s · pênaltis %s" % [nearest[0], nearest[1], chances, g.pen.get("g", [])])
	Ctl.clear()
	Ctl.bot_on = false
	g.free()
	hud.free()
	Sfx.stop_loops()
