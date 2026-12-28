extends RefCounted
## Uma comissão por lado, válida por um confronto. A memória é da comissão,
## a personalidade é do atleta. Nem uma nem outra altera a ficha salva.

const Read := preload("res://scripts/sports/football_read.gd")
const Lines := preload("res://scripts/sports/football_lines.gd")

var side: int
var lines: Lines
var coach: Rival
var press := 0.5
var urgency := 0.0
var tilt := 0.0
var compact := 0.0
var risk := 0.5
var vision := 0.5
var patience := 1.0
var runway := 0.0
var channel := Vector3.ZERO
var _carrier_id := 0
var _players := {}
var _review := 0.0
var _observed := false


func _init(g: TeamSport, team: int) -> void:
	side = team
	lines = Lines.new(team)
	var person: Dictionary = g.P() if side == 0 else g.foe_p()
	for group: Dictionary in g.staff:
		if int(group.s) == side:
			person = (group.a as Athlete).info
			break
	coach = Rival.new(person, float(g.P().forca) if side == 0 else g.lv())
	_review_team(g)


## Uma observação por ataque que entrou no último terço. Conduzir devagar
## ou rodar dez passes na mesma ala não equivale a dez ataques por lá.
func watch(g: TeamSport, dt: float, turnover: bool) -> void:
	_review -= dt
	if turnover:
		_observed = false
	if not _observed and g.own != null and int(g.own.data.s) != side and g.fixo <= 0.0 and g.prog(side, g.own.p) < 0.34:
		var x := g.own.p.x / g.HW * -g.dz(side)
		coach.saw("direita" if x > 0.38 else ("esquerda" if x < -0.38 else "centro"), "ataque")
		_observed = true
		_review = 0.0
	if _review <= 0.0 or turnover:
		_review_team(g)


## Cansaço, expulsão e troca de desenho entram no próximo ajuste coletivo.
## Nunca sobrescreve a formação ou a escolha de amplitude da pessoa.
func _review_team(g: TeamSport) -> void:
	_review = 0.40
	var margin := float(g.pts[side] - g.pts[1 - side])
	var left := 1.0 - clampf(g.tm / maxf(g.T_all, 1.0), 0.0, 1.0)
	coach.situation(margin, left, g.stage in ["f", "b"] or g.extra > 0)
	urgency = coach.urgency
	var count := 0
	var energy := 0.0
	var opponents := 0
	var central := 0
	for m: Mover in g.M[side]:
		if not m.data.gk and not m.data.has("fora"):
			count += 1
			energy += float(m.data.get("gas", 1.0))
	for o: Mover in g.M[1 - side]:
		if o.data.gk or o.data.has("fora"):
			continue
		opponents += 1
		var base: Vector2 = o.data.base
		if base.y > 0.58 and absf(base.x) < 0.42:
			central += 1
	var fatigue := 1.0 - energy / maxi(count, 1)
	press = clampf(0.24 + 0.56 * coach.trait_of("agressivo") + 0.43 * urgency
		+ 0.13 * (count - opponents) - 0.34 * fatigue, 0.05, 0.98)
	tilt = coach.bias("direita", "esquerda", "ataque")
	compact = clampf(0.35 * (central - 1) + coach.expects("centro", "ataque"), 0.0, 1.0)


## As posições de TeamSport.W já estão na perspectiva de quem defende.
## Quando a bola entra na área, o perigo imediato prevalece sobre o histórico.
func shape(m: Mover, q: Vector2, depth: float) -> Vector2:
	var room := smoothstep(0.08, 0.40, depth)
	var base: Vector2 = m.data.base
	var last_line := 1.0 - smoothstep(0.28, 0.60, base.y)
	q.x = q.x * (1.0 - 0.14 * compact) + 0.095 * tilt * room
	q.y += (press - 0.5) * room * lerpf(0.065, 0.125, last_line)
	q.y = clampf(q.y, 0.025, 0.92)
	return q


## O Mover conserva a vaga quando há substituição. A leitura pertence
## a quem entrou, inclusive se trocar de posição na pausa seguinte.
func player(m: Mover) -> Rival:
	var id := m.a.get_instance_id()
	if not _players.has(id):
		var person := m.a.info
		_players[id] = Rival.new(person, float(person.get("forca", 0.6)))
	return _players[id]


## Atualiza a percepção a cada decisão do portador, nunca a cada quadro.
## A pressão sobe antes do contato se o marcador fecha em velocidade.
func assess(g: TeamSport, m: Mover, pressure: float) -> float:
	var mind := player(m)
	_carrier_id = m.a.get_instance_id()
	var cond: Dictionary = m.a.info.get("cond", {})
	var experience := float(cond.get("experiencia", 0.5))
	var confidence := float(cond.get("confianca", 0.55))
	var fatigue := 1.0 - float(m.data.get("gas", 1.0))
	mind.situation(float(g.pts[side] - g.pts[1 - side]), 1.0 - g.tm / maxf(g.T_all, 1.0), g.stage in ["f", "b"] or g.extra > 0)
	var nerves := mind.nerves() * (1.0 - 0.55 * experience)
	vision = clampf(0.64 * g.action_skill(m, "visao") + 0.24 * mind.trait_of("adapta")
		+ 0.12 * experience - 0.19 * nerves - 0.10 * fatigue, 0.08, 1.0)
	var ahead := m.p + m.v * 0.29
	for rival: Mover in g.M[1 - side]:
		if rival.data.has("fora") or float(rival.data.stun) > 0.3 or rival.dist(m.p) > 7.0:
			continue
		var gap := ahead.distance_to(rival.p + rival.v * 0.29)
		pressure = maxf(pressure, (1.0 - smoothstep(1.0, 3.3, gap)) * (0.42 + 0.58 * vision))
	var depth := g.prog(side, m.p)
	var ahead_goal := m.p.direction_to(g.goal_of(side))
	var lane := g._lane(m, m.p + ahead_goal * 10.0)
	channel = Vector3.ZERO
	# Na saída, testa os espaços ao lado da primeira linha de pressão
	# antes de recuar ou atravessar o campo inteiro com um passe.
	if depth < 0.75 and lane < 3.0 and pressure < 0.48:
		for sign_x: float in [-1.0, 1.0]:
			var dir := (ahead_goal + Vector3.RIGHT * sign_x * 0.83).normalized()
			var target := m.p + dir * 8.0
			if absf(target.x) > g.HW - 1.4 or dir.z * g.dz(side) < 0.42:
				continue
			var open := g._lane(m, target)
			if open > maxf(lane + 0.75, 2.48):
				lane = open
				channel = dir
	runway = smoothstep(1.7, 4.0, lane) * (1.0 - pressure)
	risk = clampf(0.70 * mind.trait_of("risco") + 0.30 * coach.trait_of("risco")
		+ 0.35 * urgency + 0.24 * (confidence - 0.55) - 0.13 * fatigue
		- (1.0 - smoothstep(0.16, 0.5, depth)) * (0.13 + 0.24 * experience), 0.02, 0.98)
	patience = clampf(0.8 + 0.34 * mind.trait_of("paciencia") - 0.23 * urgency
		+ 0.12 * nerves - 0.18 * pressure * vision, 0.52, 1.40)
	return pressure


func can_cut_inside(m: Mover) -> bool:
	return _carrier_id == m.a.get_instance_id() and runway > 0.58


## Usa a mesma chegada acelerada e a mesma bola rolando da partida.
## O defensor que já corre na direção do destino pode chegar primeiro
## mesmo quando a linha entre passador e receptor ainda está livre.
func pass_value(g: TeamSport, m: Mover, receiver: Mover, target: Vector3, gain: float, through := false) -> float:
	var length := m.dist(target)
	var pass_info := TeamSport.ground_pass(length, through, g.turf_drag)
	var flight := minf(2.7, pass_info.y)
	var direction := m.p.direction_to(target)
	var exposure := 0.0
	var nearby := 0
	var deadline := flight + 0.55
	for o: Mover in g.M[1 - side]:
		if o.data.has("fora"):
			continue
		# Se o passe for longo, o adversário pode cruzar a linha no meio
		# do percurso sem chegar perto do destino calculado para a bola.
		var along := (o.p - m.p).dot(direction)
		if length > 10.0 and along > 2.5 and along < length - 1.8:
			var cut := m.p + direction * along
			if o.dist(cut) < 9.0:
				var meet := Read.arrival(o, cut, float(g.C.sprint) * o.pace, 0.55)
				var time := BolaCampo.demora(along, pass_info.x, g.turf_drag)
				var reacts := maxf(0.26, float(o.data.stun))
				exposure = maxf(exposure, smoothstep(-0.17, 0.24, time - meet - reacts))
		if o.dist(target) > 20.0:
			continue
		var arrival := Read.arrival(o, target, float(g.C.sprint) * o.pace, 0.58)
		var reaction := 0.22 - 0.14 * smoothstep(0.0, 4.5, o.v.dot(o.p.direction_to(target)))
		deadline = minf(deadline, arrival + maxf(reaction, float(o.data.stun)))
		if not o.data.gk and o.dist(target) < 9.0:
			nearby -= 1
	for mate: Mover in g.M[side]:
		if mate != m and not mate.data.gk and not mate.data.has("fora") and mate.dist(target) < 9.0:
			nearby += 1
	var danger := 1.0 - smoothstep(-0.27, 0.31, deadline - flight)
	var facing := Vector3(sin(m.yaw), 0.0, cos(m.yaw)).dot(m.p.direction_to(target))
	var value := -danger * (1.65 - risk * 0.55) + 0.17 * clampi(nearby, -2, 2)
	value -= exposure * (1.28 - 0.56 * risk)
	# Um passe que elimina um setor e aproxima da meta vale mais que
	# uma bola lateral da mesma distância, sobretudo em campo aberto.
	var progress := (m.dist(g.goal_of(side)) - target.distance_to(g.goal_of(side))) / 15.0
	value += clampf(progress, -1.0, 1.0) * (0.55 + 0.72 * risk) * (1.0 - 0.44 * danger)
	value += gain * (risk - 0.5) * 4.0 + 0.24 * (float(receiver.data.get("gas", 1.0)) - 0.75)
	value += 0.65 * g.side_plan(side) * (absf(target.x) - absf(m.p.x)) / g.HW
	return value * vision - (1.0 - vision) * maxf(0.0, -facing) * 0.92


## Um chute de costas, sem ângulo ou com passe claro para alguém melhor
## colocado perde prioridade. O goleiro deslocado abre o canto oposto.
func shot_value(g: TeamSport, m: Mover, q: float, option: Array) -> float:
	if q <= 0.0:
		return 0.0
	var goal := g.goal_of(side)
	var keeper: Mover = g.M[1 - side][0]
	var facing := Vector3(sin(m.yaw), 0.0, cos(m.yaw)).dot(m.p.direction_to(goal))
	var offset := absf(keeper.p.x + keeper.v.x * 0.12)
	var opening := smoothstep(0.35, float(g.C.gw), offset)
	var factor := 0.57 + 0.38 * risk + 0.35 * g.action_skill(m, "finalizacao") + opening * 0.32 * vision
	factor *= lerpf(0.18, 1.0, smoothstep(-0.64, 0.64, facing))
	var receiver: Mover = option[0]
	if receiver != null and float(option[2]) > 1.5:
		var surplus := g._quality(receiver) - q
		factor *= 1.0 - smoothstep(0.04, 0.32, surplus) * vision * (0.93 - 0.46 * risk)
	return q * factor


func challenge_delay(m: Mover) -> float:
	var aggression := player(m).trait_of("agressivo")
	var fatigue := 1.0 - float(m.data.get("gas", 1.0))
	return clampf(1.34 - 0.42 * press - 0.29 * aggression + 0.30 * fatigue, 0.65, 1.52)
