extends RefCounted
## Esquiva com passo. A direção é a do toque, mesmo se a intenção aguardar
## a recuperação do corpo. Os dois cantos usam frente positiva no direcional.
const PULL := Vector2.LEFT
const WEAVE := Vector2.RIGHT
const STEP_TIME := 0.34
## Cabeça segurada fora da linha com os pés plantados, como no boxe. Vale menos que o gesto no tempo
## certo e perde força parada: quem deixa a cabeça no mesmo lugar é achado.
const HOLD := 0.45
const STALE := Vector2(0.55, 1.70)
var path := Vector2.ZERO
var held := 0.0
## Para que lado do próprio corpo a última esquiva levou o peso, e quando.
var loaded := 0.0
var loaded_at := -100.0
var _start := -1.0
var _plant := 0.0
var _seen := Vector2.ZERO
var _repeats := 0.0
var _last := -100.0


static func route(axis: Vector2) -> Vector2:
	if absf(axis.y) >= 0.55 and absf(axis.y) >= absf(axis.x):
		return Vector2(0.0, signf(axis.y))
	if axis.x >= 0.55:
		return WEAVE
	return PULL if axis.x <= -0.55 else Vector2.ZERO


static func clearance(e: FightEngine, path_goal: Vector2) -> float:
	# O mergulho continua possível no bolso. O limite de distância
	# impede o pé de avançar mais quando os dois já estão colados.
	if path_goal == WEAVE:
		return 1.0
	if path_goal == PULL:
		return smoothstep(0.03, 0.33, 1.0 + e._edge(e.control_side, e.space))
	# A faixa usada pelas mensagens e estatísticas satura ao circular. No
	# plano da jaula, o painel que limita o passo gira com o eixo da luta.
	if e._pilot != null and e._pilot._step._ready and path_goal.y != 0.0:
		var base = e._pilot._step
		var origin: Vector2 = base.athlete[e.control_side]
		var turn := Vector2.from_angle(base.floor_turn.x + PI * 0.5)
		var tangent := turn * e._edge(e.control_side, signf(path_goal.y))
		return smoothstep(0.0, 0.28, _end(tangent, origin, e.ring))
	var edge := e._edge(e.control_side, e.lane) * path_goal.y
	return smoothstep(0.0, 0.25, 1.0 - edge)


func begin(e: FightEngine, axis: Vector2) -> String:
	path = route(axis)
	_start = e.t
	held = 0.0
	loaded = -signf(path.y)
	loaded_at = e.t
	if path == Vector2.ZERO:
		return ""
	var i := e.control_side
	var room := clearance(e, path)
	if room < 0.15:
		# O pé não atravessa a cerca. Ainda se pode esquivar com o tronco.
		path = Vector2.ZERO
		return "Sem espaço para o passo"
	_plant = room * e._support(i) * clampf(0.6 + e._at(i,"movimentacao") / 190.,0.65,1.08)
	_plant *= 0.58 + 0.42 * smoothstep(0.05,0.42,float(e.s[i].st))
	if path == WEAVE:
		e._spend(i, 0.0042)
		return "Pêndulo"
	e._spend(i,0.0026)
	return "Recuo curto" if path == PULL else "Saída lateral"


## A mão que pede o gesto continua empurrando: o tronco fica onde está e os pés também.
func keep(e: FightEngine, dt: float) -> void:
	if path == Vector2.ZERO:
		return
	held += dt
	loaded_at = e.t


## Soltou. O pêndulo termina a subida de onde estava, sem repetir a descida.
func let_go(e: FightEngine) -> void:
	if held <= 0.0:
		return
	held = 0.0
	_start = e.t - STEP_TIME * (0.5 if path == WEAVE else 1.0)


## O peso ainda está na perna para onde o corpo foi? 1 na esquerda, -1 na direita, 0 no meio.
func leaning(e: FightEngine) -> float:
	return loaded if e.pos == "solto" and e.t - loaded_at < STEP_TIME + 0.24 else 0.0


## Onde está a cabeça, para o desenho: x na direção do adversário, y para a esquerda do próprio corpo.
func posture(e: FightEngine) -> Vector2:
	if e.pos != "solto" or e.direct_guard != "esquiva" or path == Vector2.ZERO:
		return Vector2.ZERO
	return Vector2(path.x, -path.y) * maxf(_shape(e), smoothstep(0.0, 0.1, held))


## O deslocamento vem do pé de apoio, com aceleração e freio. Não teleporta
## a dupla, não atravessa a cerca e não muda a velocidade do relógio.
func velocity(e: FightEngine) -> Vector2:
	if path == Vector2.ZERO:
		return Vector2.ZERO
	var u := clampf((e.t - _start) / STEP_TIME,0.,1.)
	var pace := 0.96 if path == WEAVE else 1.52
	return path * (pace * _plant * 4.0 * u * (1.0 - u))


## Fração do gesto para o palco. Zero é repouso, inclusive ao trocar
## de posição. A trajetória e a defesa usam o tempo do motor.
func weave(e: FightEngine) -> float:
	if path != WEAVE or e.direct_guard != "esquiva" or e.pos != "solto":
		return 0.0
	return clampf((e.t - _start) / STEP_TIME, 0.001, 0.5 if held > 0.0 else 1.0)


static func arc(kind: String) -> bool:
	return kind.begins_with("gancho") or kind.begins_with("cruzado") or kind.begins_with("overhand")


static func rising(kind: String) -> bool:
	return kind.begins_with("uppercut") or kind.begins_with("joelhada") or kind in ["cotovelada_ascendente", "cotovelada_subida"]


func _shape(e: FightEngine) -> float:
	var age := e.t - _start
	return smoothstep(0.0,0.12,age) * (1.0 - smoothstep(0.25,STEP_TIME,age))


func _timing(e: FightEngine) -> float:
	if held <= 0.0:
		return _shape(e)
	return maxf(_shape(e), HOLD * (1.0 - 0.62 * smoothstep(STALE.x, STALE.y, held)))


static func straight(kind: String) -> bool:
	return kind.begins_with("jab") or kind.begins_with("direto")


## Entrar em arco acompanha a saída para o mesmo lado. A queda de
## precisão é maior numa reta e no meio do passo. As pernas ficam expostas.
func accuracy(e: FightEngine, kind: String, zone: String) -> float:
	if path == WEAVE:
		var depth := _timing(e) * _plant
		if rising(kind) and zone != "legs":
			# Só enquanto a cabeça está baixa. De volta à postura, o uppercut vale o mesmo que em qualquer hora.
			return 0.26 * depth
		if zone == "head":
			# Só o arco alto passa por cima. A mão reta pode
			# acompanhar a mudança de nível e a guarda se abre.
			var evade := 0.50 if arc(kind) else 0.17
			return -evade * depth + 0.11 * familiarity(e, path)
		return (0.20 if zone == "legs" else 0.15) * depth
	if zone!="head":
		return 0.105 if zone=="legs" else 0.07
	var i := e.control_side
	var shift := _timing(e) * _plant
	var reaches := kind.contains("passo") or kind in ["superman","gancho_gazela"]
	var penalty := 0.12 * e._support(i)
	if straight(kind):
		penalty += (0.20 if path == PULL and reaches else 0.40) * shift
	elif path == PULL:
		penalty += 0.31 * shift if e.STRIKES[kind].skill == "maos" and not reaches else 0.06 * shift
	else:
		# De frente para um ortodoxo, a mão esquerda dele está à minha direita.
		var near_arm := (path.y > 0.0) == (e._stance(1-i) == 0)
		var closes := near_arm if not kind.contains("tras") else not near_arm
		penalty += (-0.16 if closes else 0.13) * shift
	return -penalty + 0.12 * familiarity(e,path)


## Uma reação conta só quando o ataque de fato chega àquela linha.
## A IA não conhece o comando, o direcional nem as ações em espera.
func observe(e: FightEngine) -> void:
	if path == Vector2.ZERO:
		return
	_repeats = minf(3.0, 1.0 + _retained(e)) if path==_seen else 1.0
	_seen = path
	_last = e.t


func _retained(e: FightEngine) -> float:
	return maxf(0., _repeats - 0.105 * maxf(0., e.t - _last - 2.0))


func familiarity(e: FightEngine, way: Vector2) -> float:
	if way == Vector2.ZERO or way != _seen:
		return 0.0
	return clampf(_retained(e)-1.0,0.0,1.5) * e._savvy(1-e.control_side)


func pursuit(e: FightEngine, i: int, roll: float) -> String:
	if float(e.s[i].st)<0.26 or float(e.s[i].rock)>0.20:
		return ""
	var read := familiarity(e,_seen)
	if roll >= read * (0.4 + 0.15 * e._tr(i,"cage")) * e._support(i):
		return ""
	if _seen == WEAVE:
		if e.dist == 0:
			return "jab_corpo_passo"
		if e.dist == 2 and e._tr(i, "plum") > 0.45:
			return "joelhada"
		return "uppercut"
	if e.dist > 0 and e.plans[i].jogo > 0 and e._tr(i,"chain")>0.4:
		return "queda"
	if e.dist == 2 and e._tr(i,"plum")>0.45:
		return "clinch"
	if _seen == PULL or e.dist==0:
		if e.dist<2 and e._tr(i,"low_kicks")>0.44 and float(e.s[i].legs)<0.60:
			return "chute_baixo"
		return "direto_passo" if e.dist<2 else "gancho_costela"
	return "gancho" if (_seen.y > 0.0) == (e._stance(i) == 0) else "gancho_tras"


func opening(e: FightEngine, kind: String) -> String:
	if path == Vector2.ZERO or _timing(e)*_plant<0.37:
		return ""
	if path == WEAVE:
		return "weave" if arc(kind) and e._last_defense == "roll" and e.dist > 0 else ""
	if e.STRIKES[kind].skill!="maos" or not straight(kind):
		return ""
	if path == PULL:
		return "pull" if not kind.contains("passo") else ""
	return "pivot" if e.dist>0 else ""


## Plano da luta em metros. "space" é a fração do corredor até o painel
## atrás de cada atleta, "distance" é a aproximação (0 longe, 2 curta).
## O mesmo eixo liga os torsos, a mira, os passos e o piso da transmissão.
const FENCE := 3.55
const NORMALS := [Vector2.RIGHT, Vector2.DOWN, Vector2(0.70710678, 0.70710678), Vector2(-0.70710678, 0.70710678)]
var floor_turn := Vector2.ZERO
var athlete := [Vector2.ZERO, Vector2.ZERO]
var floor_speed := [Vector2.ZERO, Vector2.ZERO]
var facing := Vector2(0.0, PI)
var fence_gap := Vector2(FENCE, FENCE)
var cut := Vector2.ZERO
var drift := Vector2.ZERO
var _ready := false


## Trocar o controle ou entrar no clinch limpa leituras e impulsos.
## O chão permanece no mesmo lugar durante a transição.
func reset_step() -> void:
	path = Vector2.ZERO
	_start = -1.0
	_plant = 0.0
	_seen = Vector2.ZERO
	_last = -100.0
	_repeats = 0.0
	held = 0.0
	loaded = 0.0
	loaded_at = -100.0
	cut = Vector2.ZERO
	drift = Vector2.ZERO
	floor_speed.fill(Vector2.ZERO)
	_ready = false


## De volta ao meio, cada um do seu lado, como no gongo. O árbitro recomeça assim depois do médico.
func recenter() -> void:
	reset_step()
	floor_turn = Vector2.ZERO
	athlete = [Vector2.ZERO, Vector2.ZERO]
	facing = Vector2(0.0, PI)
	fence_gap = Vector2(FENCE, FENCE)
	_bound = FENCE


func metres(closeness: float) -> float:
	return 1.24 - 0.34 * closeness


## Qual painel limita o avanço do eixo, dado um deslocamento transversal?
static func _end(forward: Vector2, offset: Vector2, square: bool) -> float:
	var limit := INF
	for j in (2 if square else 4):
		var n: Vector2 = NORMALS[j]
		var rate := n.dot(forward)
		if absf(rate) > 0.00001:
			limit = minf(limit, (FENCE - signf(rate) * offset.dot(n)) / absf(rate))
	return limit


static func wall(p: Vector2, square: bool) -> float:
	var peak := maxf(absf(p.x), absf(p.y))
	if not square:
		peak = maxf(peak, (absf(p.x) + absf(p.y)) * 0.70710678)
	return maxf(0.0, FENCE - peak)


## Até onde os dois se afastam, na régua da distância (0 é o fim do alcance, 2 é colado). Em luta real a
## mediana é um corpo de distância: quase metade do tempo ninguém alcança ninguém.
const FAR := -3.0
## Fora do alcance a pessoa anda. Dentro dele mede, com passos curtos.
const WALKING := 2.4
var _bound := FENCE


static func gait(closeness: float) -> float:
	return lerpf(WALKING, 1.0, smoothstep(-0.9, 0.6, closeness))


## Andar depressa, em metros por segundo. Daí para cima é arrancada, e arrancada dura um passo.
const STRIDE := 0.66


## O mesmo limite na régua da distância por segundo, para o passo deste trecho.
static func top(pace: float) -> float:
	return STRIDE / (0.34 * pace)


## Cada um anda com as próprias pernas: quem está plantado fica no lugar enquanto o outro entra, sai ou
## marca o compasso. Antes a dupla inteira escorregava e o passo do rival empurrava o jogador parado.
## `mine` e `his` são os passos para a frente de cada um e `closed` o que a distância de fato mudou.
## Dois que andam para o mesmo lado atravessam a lona no passo de gente, não no de quem mede.
func walk(e: FightEngine, side: int, mine: float, his: float, closed: float) -> void:
	var a := mine
	var b := his
	var over := a + b - closed
	if absf(over) > 0.00001:
		if a * over > 0.0 and b * over > 0.0:
			# Os dois contra o mesmo limite: ninguém atravessa nem empurra.
			a *= closed / (a + b)
			b = closed - a
		elif a * over > 0.0 and (e.play_rules or over > 0.0):
			a = closed - b
		else:
			# Sem a zona de fora a régua acaba no fim do alcance: quem sai leva o outro atrás no mesmo passo.
			b = closed - a
	var together := minf(absf(a), absf(b)) * signf(a) if a * b < 0.0 else 0.0
	var gap := metres(e._pilot.distance)
	var was := metres(e._pilot.distance - closed)
	var stride := WALKING / (gait(e._pilot.distance) if e.play_rules else 1.0) - 1.0
	var center := e.space * (_bound - 0.5 * was) + e._edge(side, (0.5 * (a - b) + stride * together) * (metres(0.0) - metres(1.0)))
	e.space = clampf(center / (_bound - 0.5 * gap), -1.0, 1.0)


## Passo para trás mais largo que ainda cabe antes das costas encostarem na tela, na régua da distância
## por segundo. Quem recua freia no último meio metro, não desliza até ela.
func brink(e: FightEngine, i: int, closeness: float, pace: float) -> float:
	var room := maxf(0.0, 1.0 + e._edge(i, e.space)) * (_bound - 0.5 * metres(closeness))
	return 4.0 * room / ((metres(0.0) - metres(1.0)) * pace)


## A mira da mão reta não acompanha o alvo depois do último apoio.
## O atleta que corta acompanha a saída e reduz a rotação relativa.
func advance_floor(e: FightEngine, dt: float, across: Vector2, gap: float, locked: int) -> void:
	var lead := across.x - across.y
	var yaw := wrapf(floor_turn.x - atan2(lead * dt, gap), -PI, PI)
	# Ao sair da grade a linha muda, mas o pivô é o meio da dupla, não o centro geométrico da arena, que
	# pode estar a vários metros. O meio anda com os passos e só depois a linha nova o mede: sem isso
	# cada giro arrastava os dois pela lona.
	var line := Vector2.from_angle(floor_turn.x)
	var beside := Vector2(-line.y, line.x)
	var midpoint: Vector2 = beside * (((athlete[0] + athlete[1]) * 0.5).dot(beside) + (across.x + across.y) * dt * 0.5) + line * e.space * (_bound - 0.5 * gap)
	var axis := Vector2.from_angle(yaw)
	var normal := Vector2(-axis.y, axis.x)
	var lateral := clampf(midpoint.dot(normal), -1.95, 1.95)
	var offset := normal * lateral
	var along: float = midpoint.dot(axis)
	_bound = _end(axis * signf(along), offset, e.ring) if along != 0.0 else FENCE
	e.space = clampf(along / (_bound - 0.5 * gap), -1.0, 1.0)
	if absf(e.space) > 0.9999:
		e.space = signf(e.space)
	var center := offset + axis * e.space * (_bound - 0.5 * gap)
	floor_turn = Vector2(yaw, lateral)
	for i in 2:
		var point := center - axis * e._edge(i, gap * 0.5)
		var last: Vector2 = athlete[i]
		floor_speed[i] = (point - last) / dt if _ready else Vector2.ZERO
		athlete[i] = point
		fence_gap[i] = wall(point, e.ring)
		var target := yaw + PI * i
		var tracking := 5.9 * e._support(i)
		if not _ready:
			facing[i] = target
		elif i != locked:
			facing[i] = lerp_angle(facing[i], target, 1.0 - exp(-tracking * dt))
		drift[i] = lerpf(drift[i], across[i], 1.0 - exp(-4.8 * dt))
	_ready = true


## Avançar para o lado que o adversário já tomou fecha a porta.
## Sem passos laterais, correr em linha reta não reduz o ângulo.
func intercept(across: Vector2, pressure: Vector2) -> void:
	for i in 2:
		var track := signf(across[1 - i]) * across[i]
		var committed := smoothstep(0.03, 0.54, pressure[i])
		cut[i] = smoothstep(0.04, 0.40, track) * committed


func off_axis(i: int) -> float:
	return absf(sin(facing[i] - floor_turn.x)) if _ready else 0.0

## Apoio curto com a panturrilha dolorida, menos explosão depois da série.
func reserve(e: FightEngine, i: int) -> float:
	var tired := 1.0 - smoothstep(0.10, 0.65, float(e.s[i].st))
	return 1.0 - 0.23 * tired - 0.13 * float(e.s[i].winded) - 0.20 * minf(1.0, float(e.s[i].sting))


func brakes(e: FightEngine, i: int) -> float:
	var kg := maxf(float(e.night_mass[i]), float(e.f[i].natural_kg))
	return clampf(1.0 + (77.0 - kg) * 0.006, 0.68, 1.17) * (0.52 + 0.48 * e._support(i))
