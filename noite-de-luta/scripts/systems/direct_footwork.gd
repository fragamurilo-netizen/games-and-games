extends RefCounted
## Esquiva com passo. A direção é a do toque, mesmo se a intenção aguardar
## a recuperação do corpo. Os dois cantos usam frente positiva no direcional.
const PULL := Vector2.LEFT
const STEP_TIME := 0.34
var path := Vector2.ZERO
var _start := -1.0
var _plant := 0.0
var _seen := Vector2.ZERO
var _repeats := 0.0
var _last := -100.0


static func route(axis: Vector2) -> Vector2:
	if absf(axis.y) >= 0.55 and absf(axis.y) >= absf(axis.x):
		return Vector2(0.0, signf(axis.y))
	return PULL if axis.x <= -0.55 else Vector2.ZERO


static func clearance(e: FightEngine, path_goal: Vector2) -> float:
	if path_goal == PULL:
		return smoothstep(0.03, 0.33, 1.0 + e._edge(e.control_side, e.space))
	var edge := e._edge(e.control_side, e.lane) * path_goal.y
	return smoothstep(0.0, 0.25, 1.0 - edge)


func begin(e: FightEngine, axis: Vector2) -> String:
	path = route(axis)
	_start = e.t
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
	e._spend(i,0.0026)
	return "Recuo curto" if path == PULL else "Saída lateral"


## O deslocamento vem do pé de apoio, com aceleração e freio. Não teleporta
## a dupla, não atravessa a cerca e não muda a velocidade do relógio.
func velocity(e: FightEngine) -> Vector2:
	if path == Vector2.ZERO:
		return Vector2.ZERO
	var u := clampf((e.t - _start) / STEP_TIME,0.,1.)
	return path * (1.52 * _plant * 4.0 * u * (1.0 - u))


func _timing(e: FightEngine) -> float:
	var age := e.t - _start
	return smoothstep(0.0,0.12,age) * (1.0 - smoothstep(0.25,STEP_TIME,age))


static func straight(kind: String) -> bool:
	return kind.begins_with("jab") or kind.begins_with("direto")


## Entrar em arco acompanha a saída para o mesmo lado. A queda de
## precisão é maior numa reta e no meio do passo. As pernas ficam expostas.
func accuracy(e: FightEngine, kind: String, zone: String) -> float:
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
		var lead := (e._stance(1-i)==1) == (i==0)
		var near_arm := (path.y>0.0)==lead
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
	if e.dist > 0 and e.plans[i].jogo > 0 and e._tr(i,"chain")>0.4:
		return "queda"
	if e.dist == 2 and e._tr(i,"plum")>0.45:
		return "clinch"
	if _seen == PULL or e.dist==0:
		if e.dist<2 and e._tr(i,"low_kicks")>0.44 and float(e.s[i].legs)<0.60:
			return "chute_baixo"
		return "direto_passo" if e.dist<2 else "gancho_costela"
	var lead := (e._stance(i)==1) == (e.control_side==0)
	return "gancho" if (_seen.y>0.)==lead else "gancho_tras"


func opening(e: FightEngine, kind: String) -> String:
	if path == Vector2.ZERO or _timing(e)*_plant<0.37:
		return ""
	if e.STRIKES[kind].skill!="maos" or not straight(kind):
		return ""
	if path == PULL:
		return "pull" if not kind.contains("passo") else ""
	return "pivot" if e.dist>0 else ""
