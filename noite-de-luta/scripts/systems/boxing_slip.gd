extends RefCounted
## A cabeça dos dois no ringue. Cada uma tem lugar, velocidade e freio, com os pés plantados, e o soco vai aonde o outro a
## viu. Quem decide se a luva acha o rosto é quanto a cabeça andou desde então: não existe instante de proteção nem sorteio
## de esquiva. Sair cedo demais é parar e ser achado, sair tarde é levar de raspão, ir para o lado do gancho é pior que
## ficar, e baixar em cima do uppercut, pior ainda.
##
## Metros a partir da guarda parada de um atleta de 1,78 m: x para a frente (na direção do outro), y para a esquerda do
## próprio corpo, z para baixo. Só a luta de boxe jogada usa isto; a simulada não passa por aqui.
##
## O rival obedece ao mesmo corpo. Ele não lê o botão: espera o soco que costuma vir depois do anterior, aprende o que a
## pessoa repete, só reage ao que já saiu e paga o mesmo fôlego.

const Striking := preload("res://scripts/systems/direct_striking.gd")
const Footwork := preload("res://scripts/systems/direct_footwork.gd")
const Level := preload("res://scripts/systems/fight_level.gd")

const STEP := 1.0 / 30.0
## Até onde o tronco leva a cabeça para o lado, para trás, para a frente e para baixo. `DIP` é o joelho que cede em toda
## saída, e `BOW` o quanto ela baixa no meio do caminho de um lado para o outro.
const SIDE := 0.24
const BACK := 0.22
const FRONT := 0.16
const DUCK := 0.34
const DIP := 0.05
const BOW := 0.08
## Aceleração e velocidade de pico de um atleta médio inteiro: do meio ao lado em 0,23 s, de um lado ao outro em 0,37 s.
const DRIVE := 20.0
const TOP := 1.8
## Parar custa menos que partir: mesmo sem comando nenhum o pescoço e a cintura seguram a cabeça que já vinha andando.
const BRAKE := 15.0
## Folga além do alcance. Daí em diante é o osso que segura.
const SPARE := 0.04
const SUB := 4
## Passos que cada um guarda da cabeça do outro: dois segundos e meio.
const MEMORY := 75
## Da luva que passa rente ao rosto ao soco que só encontra o ar: centro do rosto ao centro da luva, meia cabeça mais meia
## luva.
const BRUSH := 0.08
const CLEAR := 0.16
## Por baixo do gancho, o alto da cabeça precisa passar do antebraço. O soco que desce pede mais fundo.
const UNDER := 0.20
const UNDER_HIGH := 0.25
## Recuo que tira o queixo da linha do uppercut.
const PULLED := 0.13
## Fôlego por metro andado e por segundo fora do eixo. Sair de sessenta socos num round custa pouco. Balançar sem parar os
## três minutos leva perto de um oitavo do tanque. `PANT` é quanto disso vira cansaço da hora: o tronco cansa devagar.
const COST := 0.0011
const AWAY_COST := 0.0008
const PANT := 0.35
## Segundos entre ver e mandar a mão, do atleta desatento ao que enxerga tudo.
const LAG := Vector2(0.28, 0.13)
## Atraso do último acerto de mira, com o braço já esticando.
const LAST_LOOK := 0.16
## Quanto dura a saída curta: a chegada, um instante e a volta.
const STAY := 0.06

enum Line { JAB, REAR, LEAD_HOOK, REAR_HOOK, UPPER, OVER, BODY, FIRST }

## O soco que vem depois de cada um, para quem cresceu em academia. O que a pessoa de fato faz pesa por cima disto.
const SCHOOL := [
	[.22, .42, .10, .03, .04, .05, .14], [.10, .05, .48, .06, .08, .03, .20], [.08, .40, .10, .08, .12, .05, .17],
	[.08, .06, .42, .03, .14, .02, .25], [.06, .30, .34, .08, .05, .05, .12], [.06, .05, .46, .04, .12, .02, .25],
	[.10, .22, .26, .10, .14, .06, .12], [.50, .14, .10, .04, .05, .05, .12]]
## O que cada estilo faz com a cabeça: gosto por tirá-la do caminho, quanto balança entrando, quanto puxa para trás, quanto
## passa por baixo e quanto sai da linha depois de bater.
const WAYS := {
	"equilibrado": {"will": 0.36, "weave": 0.35, "pull": 0.8, "low": 0.7, "exit": 0.45},
	"pressao": {"will": 0.40, "weave": 1.0, "pull": 0.25, "low": 1.5, "exit": 0.30},
	"distancia": {"will": 0.42, "weave": 0.12, "pull": 2.4, "low": 0.25, "exit": 0.65},
	"contra": {"will": 0.54, "weave": 0.22, "pull": 1.2, "low": 0.6, "exit": 0.60},
	"corpo": {"will": 0.36, "weave": 0.80, "pull": 0.2, "low": 2.0, "exit": 0.30},
	"clinch": {"will": 0.22, "weave": 0.35, "pull": 0.7, "low": 1.2, "exit": 0.20},
}


## Uma cabeça: onde está, para onde vai e por onde passou.
class Head:
	var at := Vector3.ZERO
	var speed := Vector3.ZERO
	## O lugar que o polegar segura. Enquanto ele manda, o plano não vale.
	var held := Vector3.ZERO
	var led := false
	## Lugares já decididos, em ordem de hora: [segundo, lugar]. Sem nenhum, a cabeça volta para a guarda.
	var way: Array = []
	var pace := 1.0
	var _trail: Array[Vector3] = []


	func goal(now: float) -> Vector3:
		if led:
			return held
		var to := Vector3.ZERO
		for mark: Array in way:
			if float(mark[0]) > now:
				break
			to = mark[1]
		return to


	## Acelera até onde ainda consegue frear. De um lado ao outro ela passa um pouco mais baixa, como um pêndulo.
	func flow(now: float, dt: float) -> void:
		var h := dt / SUB
		var push := DRIVE * pace * pace
		for n in SUB:
			var to := goal(now + h * (n + 1))
			to.z += BOW * minf(1.0, absf(speed.y) / 1.4)
			var gap := to - at
			var d := gap.length()
			var wish := gap / d * minf(TOP * pace, sqrt(1.7 * push * d)) if d > 0.0005 else Vector3.ZERO
			speed = speed.move_toward(wish, (push if speed.dot(wish - speed) >= 0.0 else maxf(push, BRAKE)) * h)
			at += speed * h
			var within := at.clamp(Vector3(-BACK - SPARE, -SIDE - SPARE, -SPARE), Vector3(FRONT + SPARE, SIDE + SPARE, DUCK + SPARE))
			for axis in 3:
				if within[axis] != at[axis]:
					at[axis] = within[axis]
					speed[axis] = 0.0


	func remember() -> void:
		_trail.push_front(at)
		if _trail.size() > MEMORY:
			_trail.pop_back()


	## Onde ela estava há `lag` segundos.
	func seen(lag: float) -> Vector3:
		if _trail.is_empty():
			return at
		var k := clampf(lag / STEP, 0.0, _trail.size() - 1.0)
		return _trail[floori(k)].lerp(_trail[ceili(k)], k - floorf(k))


	## Onde ela vai estar daqui a `seconds`, com o que já está decidido.
	func ahead(now: float, seconds: float) -> Head:
		var h := Head.new()
		h.at = at
		h.speed = speed
		h.held = held
		h.led = led
		h.way = way
		h.pace = pace
		while seconds > 0.0001:
			var dt := minf(seconds, STEP)
			h.flow(now, dt)
			now += dt
			seconds -= dt
		return h


	## O balanço está no mesmo compasso? Devolve a volta inteira em passos e quanto ela se repete, de 0 a 1. Quem muda a
	## hora ou o lado não tem compasso nenhum.
	func beat() -> Vector2:
		var found := Vector2.ZERO
		if _trail.size() < 36:
			return found
		var middle := Vector3.ZERO
		for n in 36:
			middle += _trail[n] / 36.0
		var swing := 0.0
		for n in range(0, 36, 3):
			swing += _trail[n].distance_to(middle) / 12.0
		if swing < 0.045:
			return found
		for lap in range(14, mini(46, _trail.size() - 24)):
			var off := 0.0
			for n in range(0, 24, 3):
				off += _trail[n].distance_to(_trail[n + lap]) / 8.0
			var same := 1.0 - off / (0.9 * swing)
			if same > found.y:
				found = Vector2(lap, same)
		return found


	func settle() -> void:
		at = Vector3.ZERO
		speed = Vector3.ZERO
		held = Vector3.ZERO
		led = false
		way.clear()
		_trail.clear()


var heads: Array[Head] = [Head.new(), Head.new()]
## Tombado para a frente atrás do soco que não achou nada, de 0 a 1. Enquanto dura, não há guarda nem cabeça que mexa.
var over := Vector2.ZERO
var _tip := Vector2.ZERO
var _clock := 0.0
## O que acontece quando a luva de quem joga chegar: [segundo, "tomba" ou "sente", de quem, quanto].
var _due: Array = []
var _stun := [0.0, 0.0]
## Peso que ficou carregado: de lado (1 na perna esquerda, -1 na direita), embaixo e atrás.
var _load := [0.0, 0.0]
var _coil := [0.0, 0.0]
var _cocked := [0.0, 0.0]
## Para onde cada um costuma levar a cabeça quando o soco chega, em metros. Quem alterna os lados fica perto de zero.
var _habit: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _busy := [0.0, 0.0]
## O que cada um já viu o outro emendar. Vale para o round: o minuto no banco apaga.
var _book: Array = [{}, {}]
var _last: Array[int] = [Line.FIRST, Line.FIRST]
var _last_at := [-9.0, -9.0]
## O lado de que cada um gosta: 1 esquerda do próprio corpo, -1 direita.
var _fond := [0.0, 0.0]
var _idle := [0.8, 0.8]
## Até quando ele está preso à saída que a finta tirou dele.
var _sold := [-1.0, -1.0]
var _was := -1
## Quanto a pessoa mexe a cabeça na hora em que o soco chega, de 0 a 1. Contra quem não para, o corpo é o alvo.
var restless := [0.0, 0.0]
## Desconfiança de quem foi pego na volta do próprio soco, de 0 a 1: solta menos, finta mais e espera o outro vir.
var wary := [0.0, 0.0]


# --- O corpo ------------------------------------------------------------------------------

## O lugar que o polegar pede. x é a direção do outro e y a própria direita, como em todo comando em pé.
static func reach(stick: Vector2) -> Vector3:
	var s := stick.limit_length()
	var low := maxf(0.0, s.x)
	return Vector3(FRONT * low + BACK * minf(0.0, s.x), -SIDE * s.y, DUCK * low + DIP * absf(s.y) * (1.0 - low))


## O quanto um corpo cansado, balançado, pesado ou no meio de um soco ainda obedece.
func _pace(e: FightEngine, i: int) -> float:
	var body: Dictionary = e.s[i]
	var k := 0.66 + (0.45 * e._at(i, "movimentacao") + 0.30 * e._at(i, "velocidade") + 0.25 * e._skill(i, "esquiva")) / 210.0
	k *= clampf(1.0 + (75.0 - float(e.f[i].natural_kg)) * 0.0022, 0.90, 1.05)
	k = clampf(k, 0.80, 1.16) * (0.70 + 0.30 * smoothstep(0.04, 0.42, float(body.st)))
	k *= (1.0 - 0.34 * float(body.rock)) * (1.0 - 0.14 * float(body.winded)) * (1.0 - 0.60 * float(over[i]))
	if i == e.control_side and e.direct_guard in e.Pilot.GUARDS:
		# Com as luvas na testa o tronco gira menos.
		k *= 0.80
	return k * (1.0 - 0.58 * float(_busy[i])) * (0.34 if float(_stun[i]) > 0.0 else 1.0)


func clear() -> void:
	for h: Head in heads:
		h.settle()
	over = Vector2.ZERO
	_tip = Vector2.ZERO
	_due.clear()
	_stun = [0.0, 0.0]
	_load = [0.0, 0.0]
	_coil = [0.0, 0.0]
	_cocked = [0.0, 0.0]
	_busy = [0.0, 0.0]


## Ninguém manda: as duas voltam para a guarda.
func rest(dt: float) -> void:
	_clock += dt
	over = over.move_toward(Vector2.ZERO, dt * 2.0)
	_tip = Vector2.ZERO
	_due.clear()
	for h: Head in heads:
		h.led = false
		h.way.clear()
		h.flow(_clock - dt, dt)
		h.remember()


## O polegar segura a cabeça onde quer. Zero devolve a guarda.
func lead(i: int, stick: Vector2) -> void:
	var h := heads[i]
	h.led = stick != Vector2.ZERO
	if h.led:
		h.held = reach(stick)
		h.way.clear()


## Saída curta: vai, fica um instante e volta sozinha. Sem direção, sai do jab pelo lado de fora.
func dart(e: FightEngine, i: int, stick: Vector2) -> void:
	if stick.length() < 0.35:
		stick = Vector2(0.0, 1.0 if e._stance(1 - i) == 0 else -1.0)
	var to := reach(stick.normalized())
	var h := heads[i]
	h.led = false
	h.way = [[_clock, to], [_clock + _time_to(h, to) + STAY, Vector3.ZERO]]


## Segundos até chegar a `to` com a aceleração deste corpo.
func _time_to(h: Head, to: Vector3) -> float:
	var d := h.at.distance_to(to)
	var push := DRIVE * h.pace * h.pace
	var top := TOP * h.pace
	var ramp := top * top / push
	return 2.0 * sqrt(d / push) if d <= ramp else top / push * 2.0 + (d - ramp) / top


## Fora do eixo, indo ou já lá. As mãos desceram com o tronco.
func evading(i: int) -> bool:
	return heads[i].goal(_clock).length() > 0.05 or heads[i].at.length() > 0.10


func tick(e: FightEngine, dt: float) -> void:
	_clock += dt
	for n in range(_due.size() - 1, -1, -1):
		if float(_due[n][0]) <= _clock:
			var info: Array = _due.pop_at(n)
			if info[1] == "tomba":
				_tip[info[2]] = maxf(_tip[info[2]], info[3])
			else:
				_stun[info[2]] = maxf(float(_stun[info[2]]), info[3])
	_think(e, 1 - e.control_side)
	for i in 2:
		var h := heads[i]
		_stun[i] = maxf(0.0, float(_stun[i]) - dt)
		over[i] = move_toward(over[i], _tip[i], dt * 8.0)
		_tip[i] = move_toward(_tip[i], 0.0, dt * (1.7 + 0.9 * e._support(i)))
		_busy[i] = _working(e, i)
		h.pace = _pace(e, i)
		var from := h.at
		h.flow(_clock - dt, dt)
		h.remember()
		_keep(i, dt)
		var walked := h.at.distance_to(from)
		if walked > 0.0006 or h.at.length() > 0.03:
			var winded := float(e.s[i].effort)
			e._spend(i, COST * walked * (1.0 + 1.1 * h.at.z / DUCK) + AWAY_COST * dt * h.at.length() / SIDE)
			e.s[i].effort = lerpf(winded, float(e.s[i].effort), PANT)
		wary[i] = move_toward(float(wary[i]), 0.0, dt * (0.022 if i == e.control_side else _nerve(e, i)))
		_habit[i] = _habit[i].move_toward(Vector3.ZERO, dt * 0.006)
		restless[i] = move_toward(float(restless[i]), 0.0, dt * 0.02)


## Quem vive de andar para a frente esquece depressa o que levou.
func _nerve(e: FightEngine, i: int) -> float:
	return 0.016 + 0.022 * maxf(0.0, float(e.boxe.STYLE[e.boxe.style[i]].pressao)) + 0.018 * float(e.pers[i].get("boldness", 0.5))


## Com a mão indo ou voltando, o tronco pertence ao soco.
func _working(e: FightEngine, i: int) -> float:
	if i != e.control_side and not e._pilot._flight.is_empty():
		return 1.0
	return smoothstep(0.10, 0.42, float(e._pilot._cool[i])) if e.STRIKES.has(e._pilot._last[i]) else 0.0


## O peso fica carregado um instante depois que a cabeça volta.
func _keep(i: int, dt: float) -> void:
	var at := heads[i].at
	var side := clampf(at.y / (0.72 * SIDE), -1.0, 1.0)
	_load[i] = side if absf(side) >= absf(float(_load[i])) or side * float(_load[i]) < -0.05 else move_toward(float(_load[i]), side, dt / 0.36)
	_coil[i] = maxf(clampf(at.z / (0.72 * DUCK), 0.0, 1.0), float(_coil[i]) - dt / 0.36)
	_cocked[i] = maxf(clampf(-at.x / (0.72 * BACK), 0.0, 1.0), float(_cocked[i]) - dt / 0.36)


## De que mão é o soco, do ponto de vista do corpo de quem bate.
static func left_hand(e: FightEngine, i: int, kind: String) -> bool:
	return (kind in PadMoves.FRONT) == (e._stance(i) == 0)


## Quem saiu para um lado carregou a mão daquele lado, e a outra sai sem o quadril. De baixo sobem o gancho e o uppercut, e
## de trás volta a reta. Tombado não sai força nenhuma do chão.
func power(e: FightEngine, i: int, kind: String) -> float:
	var side := float(_load[i]) if left_hand(e, i, kind) else -float(_load[i])
	var k := 1.0 + (0.10 if side > 0.0 else 0.06) * side
	if Footwork.arc(kind) or Footwork.rising(kind):
		k += 0.05 * float(_coil[i])
	elif Footwork.straight(kind):
		k += 0.05 * float(_cocked[i])
	return k * (1.0 - 0.22 * over[i])


## Inclinado para a frente o braço chega um palmo mais longe; para trás, mais perto.
func lengthen(i: int) -> float:
	return 0.5 * heads[i].at.x


# --- O soco e a cabeça --------------------------------------------------------------------

static func line_of(kind: String, zone: String) -> int:
	if zone != "head":
		return Line.BODY
	if Footwork.rising(kind) or kind == "soco_bolo":
		return Line.UPPER
	if kind.begins_with("overhand"):
		return Line.OVER
	if Footwork.arc(kind):
		return Line.LEAD_HOOK if kind in PadMoves.FRONT else Line.REAR_HOOK
	return Line.JAB if kind in PadMoves.FRONT else Line.REAR


func _eye(e: FightEngine, i: int) -> float:
	return clampf(e._savvy(i) * (0.55 + 0.45 * e._support(i)), 0.1, 1.0)


## A mão do rival saiu: ele mira onde viu a cabeça e espera quem sai sempre para o mesmo lugar. Balançar igual a um
## metrônomo é dar a hora: ele solta onde a cabeça vai estar, não onde está.
func mark(e: FightEngine, att: int, travel: float) -> Vector3:
	var eye := _eye(e, att)
	var h := heads[1 - att]
	var lag := lerpf(LAG.x, LAG.y, eye)
	var aim := h.seen(lag) + _habit[1 - att] * (0.55 * eye)
	var lap := h.beat()
	if lap.y > 0.0 and lap.x * STEP > travel + lag:
		aim = aim.lerp(h.seen(lap.x * STEP - travel), smoothstep(0.15, 0.75, lap.y) * minf(1.0, 0.25 + 0.95 * eye))
	return aim


## O braço ainda corrige um pouco no caminho. Quanto mais longo o soco, mais ele corrige, e mais para o lado que na altura:
## o cotovelo do gancho já subiu.
func _correct(e: FightEngine, att: int, aim: Vector3, seen: Vector3, travel: float) -> Vector3:
	var k := (0.14 + 0.38 * _eye(e, att)) * smoothstep(0.14, 0.36, travel)
	return aim + (seen - aim) * Vector3(k, k, 0.4 * k)


## Um soco de quem joga sai agora e chega daqui a `travel`; o do rival chega agora, mirado em `cast.aim` quando saiu.
## Devolve o que a cabeça fez com ele.
func meet(e: FightEngine, att: int, kind: String, zone: String, cast: Dictionary) -> Dictionary:
	var d := 1 - att
	var travel: float
	var aim: Vector3
	var h := heads[d]
	if att == e.control_side:
		# Quem joga escolheu a hora com o olho. O braço acompanha a cabeça que já vinha andando; a saída que nasce
		# depois do soco é que engana.
		travel = Striking.voyage(e, att, kind)
		aim = h.at.lerp(h.ahead(_clock, travel).at, 0.35 + 0.45 * _eye(e, att))
		_answer(e, d, kind, zone, travel)
		aim = _correct(e, att, aim, h.ahead(_clock, maxf(0.0, travel - LAST_LOOK)).at, travel)
		h = h.ahead(_clock, travel)
	else:
		travel = float(cast.get("total", 0.25))
		aim = _correct(e, att, cast.get("aim", h.seen(0.2)), h.seen(LAST_LOOK), travel)
	var out := judge(e, att, kind, zone, h.at - aim, h)
	if att == e.control_side:
		out["due"] = travel
	return out


## O mesmo, antes de chegar: o desenho já mostra se o soco vai passar.
func foresee(e: FightEngine, att: int, kind: String, zone: String, cast: Dictionary, left: float) -> Dictionary:
	var d := 1 - att
	var travel := float(cast.get("total", 0.25))
	var h := heads[d].ahead(_clock, left)
	var late := heads[d].seen(LAST_LOOK - left) if left < LAST_LOOK else heads[d].ahead(_clock, left - LAST_LOOK).at
	return judge(e, att, kind, zone, h.at - _correct(e, att, cast.get("aim", heads[d].at), late, travel), h)


## `off` é quanto a cabeça saiu de onde a luva vai. `limit` é o máximo que o golpe ainda entrega, `force` o que o encontro
## soma e `odds` o quanto ficou mais fácil acertar.
func judge(e: FightEngine, att: int, kind: String, zone: String, off: Vector3, h: Head) -> Dictionary:
	var at := h.at
	var out := {"def": "", "gap": 0.0, "limit": 1.0, "force": 1.0, "odds": 0.0, "at": at, "why": ""}
	var margin := e._pilot._striking._margin(e, att, kind, zone)
	if zone != "head":
		# O tronco acompanha menos da metade do que a cabeça anda.
		if margin < 0.0:
			return _miss(out, "back", -margin)
		if margin + 0.32 * minf(0.0, at.x) < 0.0:
			return _miss(out, "lean", -margin - 0.32 * at.x)
		out.limit = 1.0 - 0.6 * smoothstep(0.07, 0.15, 0.42 * absf(off.y))
		return out
	var room := margin + at.x
	if room < 0.0:
		return _miss(out, "back" if margin < 0.0 and at.x > -0.08 else "lean", -room)
	out.limit = 0.22 + 0.78 * smoothstep(0.0, 0.10, room)
	var along := off.y if left_hand(e, att, kind) else -off.y
	if Footwork.rising(kind) or kind == "soco_bolo":
		if absf(off.y) >= CLEAR:
			return _miss(out, "slip", absf(off.y) - CLEAR)
		if off.x <= -PULLED:
			return _miss(out, "lean", -PULLED - off.x)
		out.limit = minf(out.limit, 1.0 - 0.85 * maxf(smoothstep(BRUSH, CLEAR, absf(off.y)), smoothstep(0.05, PULLED, -off.x)))
		var low := smoothstep(0.09, 0.24, at.z)
		out.force = 1.0 + 0.20 * low
		out.odds = 0.24 * low
		if low > 0.4:
			out.why = "uppercut"
	elif Footwork.arc(kind):
		var high := kind.begins_with("overhand")
		var need := UNDER_HIGH if high else UNDER
		if absf(off.z) >= need:
			return _miss(out, "roll" if off.z > 0.0 else "slip", absf(off.z) - need)
		if high and along >= 0.20:
			return _miss(out, "slip", along - 0.20)
		out.limit = minf(out.limit, 1.0 - 0.85 * smoothstep(0.45 * need, need, absf(off.z)))
		# Com o arco o rosto cede junto com a luva. Contra ele as duas velocidades se somam.
		out.limit = minf(out.limit, 1.0 - 0.5 * smoothstep(0.06, 0.21, along))
		var into := smoothstep(0.05, 0.19, -along)
		out.force = 1.0 + 0.17 * into
		out.odds = 0.09 * into
		if into > 0.5:
			out.why = "gancho"
	else:
		var miss := Vector2(off.y, off.z).length()
		if miss >= CLEAR:
			return _miss(out, "roll" if off.z > absf(off.y) else "slip", miss - CLEAR)
		out.limit = minf(out.limit, 1.0 - 0.85 * smoothstep(BRUSH, CLEAR, miss))
		out.force = 1.0 + 0.10 * clampf(h.speed.x / TOP, 0.0, 1.0)
	if out.why == "" and at.length() > 0.09:
		out.why = "tarde" if h.speed.length() > 0.55 else "parado"
		out.odds = maxf(out.odds, 0.05)
	return out


static func _miss(out: Dictionary, how: String, gap: float) -> Dictionary:
	out.def = how
	out.gap = gap
	return out


## O soco terminou. Quem errou tomba atrás dele, quem levou perde o comando da cabeça e o rival guarda para onde ela foi.
func settle(e: FightEngine, att: int, kind: String, zone: String, met: Dictionary, hit: bool, counter: bool) -> void:
	var d := 1 - att
	var when := _clock + float(met.get("due", 0.0))
	if zone == "head":
		var at: Vector3 = met.at
		_habit[d] = _habit[d].lerp(at, 0.30)
		restless[d] = lerpf(float(restless[d]), minf(1.0, at.length() / 0.18), 0.25)
	if hit:
		_due.append([when, "sente", d, (0.14 if zone == "head" else 0.08) + 0.30 * float(e._contact.z)])
		if counter:
			wary[d] = minf(1.0, float(wary[d]) + 0.10 + 0.45 * float(e._contact.z))
		return
	if met.def in ["slip", "roll", "lean"]:
		_due.append([when, "tomba", att, overreach(e, att, kind, met)])


## O quanto o corpo vai atrás da mão que não encontrou nada. O jab volta quase sozinho, o soco que desce leva o atleta junto.
func overreach(e: FightEngine, i: int, kind: String, met: Dictionary) -> float:
	var weight := 0.30
	if kind.begins_with("overhand"):
		weight = 1.0
	elif Footwork.arc(kind):
		weight = 0.82
	elif Footwork.rising(kind):
		weight = 0.70
	elif not kind.begins_with("jab"):
		weight = 0.74
	return clampf(weight * (0.66 + 0.34 * smoothstep(0.0, 0.12, float(met.gap))) * (1.45 - 0.60 * e._support(i)), 0.0, 1.0)


# --- O rival ------------------------------------------------------------------------------

func _ways(e: FightEngine, i: int) -> Dictionary:
	return WAYS[e.boxe.style[i]]


## Vontade de resolver com a cabeça em vez das mãos. Cansado, balançado ou tombado, sobra a guarda.
func _will(e: FightEngine, i: int) -> float:
	var body: Dictionary = e.s[i]
	var own := float(_ways(e, i).will) + 0.28 * e._tr(i, "head_movement") + (e._skill(i, "esquiva") - 68.0) / 130.0
	own *= smoothstep(0.05, 0.32, float(body.st)) * (1.0 - 0.9 * float(body.rock)) * (1.0 - over[i]) * (1.0 - float(_busy[i]))
	return clampf(own * lerpf(0.55, 1.12, float(e.level) / Level.TOP), 0.0, 0.92)


## O soco que ele espera agora, e quanta certeza tem.
func _guess(e: FightEngine, d: int) -> Array:
	var before := _last[1 - d] if _clock - float(_last_at[1 - d]) < 1.05 else Line.FIRST
	var counts: Array = _book[d].get(before, [])
	var total := 0.0
	for n in counts.size():
		total += float(counts[n])
	var best := 0
	var sure := 0.0
	for n in 7:
		var p := (3.0 * float(SCHOOL[before][n]) + (float(counts[n]) if n < counts.size() else 0.0)) / (3.0 + total)
		if p > sure:
			sure = p
			best = n
	return [best, clampf((sure - 0.26) / 0.52, 0.0, 1.0) * _eye(e, d)]


func _learn(e: FightEngine, d: int, line: int) -> void:
	var a := 1 - d
	var before := _last[a] if _clock - float(_last_at[a]) < 1.05 else Line.FIRST
	if not _book[d].has(before):
		_book[d][before] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var row: Array = _book[d][before]
	for n in 7:
		row[n] = float(row[n]) * 0.90
	row[line] = float(row[line]) + float(Level.READ[e.level])
	_last[a] = line
	_last_at[a] = _clock


## Saiu um soco de quem joga. Ou ele já esperava e a cabeça parte junto, ou precisa ver primeiro e quase sempre chega tarde,
## ou resolve com as mãos. Esperar o soco errado é sair para cima do certo.
func _answer(e: FightEngine, d: int, kind: String, zone: String, travel: float) -> void:
	var guess := _guess(e, d)
	var line := line_of(kind, zone)
	_learn(e, d, line)
	if e.rng.randf() >= _will(e, d) or _clock < float(_sold[d]):
		return
	var wait := 0.0
	if e.rng.randf() < float(guess[1]):
		line = guess[0]
		wait = e.rng.randf_range(0.0, 0.07)
	else:
		var quick := clampf((0.6 * e._at(d, "velocidade") + 0.4 * e._at(d, "qi") - 45.0) / 50.0, 0.0, 1.0)
		wait = lerpf(0.29, 0.18, quick) * (1.0 + 0.25 * float(e.s[d].effort)) * e.rng.randf_range(0.88, 1.16)
	if line == Line.BODY or wait >= travel:
		return
	_dodge(e, d, line, wait, travel)
	var p := e._pilot
	if not p._preparing.is_empty() and p._flight.is_empty():
		# Largou o que armava para tirar a cabeça. A resposta sai do lado que a saída carregou.
		p._cancel()
		p._decide[d] = maxf(float(p._decide[d]), travel)


## Por onde sair de cada soco. O lado de que ele gosta pesa, e é isso que dá para aprender e castigar.
func _dodge(e: FightEngine, d: int, line: int, wait: float, travel: float) -> void:
	var w := _ways(e, d)
	var left := line == Line.JAB or line == Line.LEAD_HOOK
	if e._stance(1 - d) == 1:
		left = not left
	# O soco da esquerda do outro chega pela minha direita.
	var outside := -1.0 if left else 1.0
	var deep := e.rng.randf_range(0.86, 1.0)
	var options: Array[Vector3] = []
	var weights: Array = []
	match line:
		Line.LEAD_HOOK, Line.REAR_HOOK:
			options = [Vector3(0.05, 0.13 * outside, DUCK), Vector3(-BACK, 0.0, 0.0)]
			weights = [1.0 + float(w.low), float(w.pull)]
		Line.UPPER:
			options = [Vector3(-BACK, 0.0, 0.0), Vector3(-0.04, SIDE * outside, DIP), Vector3(-0.04, -SIDE * outside, DIP)]
			weights = [0.6 + float(w.pull), 0.8, 0.5]
		Line.OVER:
			options = [Vector3(-BACK, 0.0, 0.0), Vector3(0.04, -0.12 * outside, DUCK)]
			weights = [0.5 + float(w.pull), 0.5 + float(w.low)]
		_:
			options = [Vector3(0.02, SIDE * outside, DIP), Vector3(0.04, -SIDE * outside, DIP), Vector3(-BACK, 0.0, 0.0), Vector3(0.10, 0.06 * outside, 0.27)]
			weights = [1.5, 0.8, float(w.pull), 0.8 * float(w.low)]
	for n in options.size():
		if absf(options[n].y) > 0.05:
			weights[n] = float(weights[n]) * (1.9 if signf(options[n].y) == _love(e, d) else 0.62)
	var to := options[maxi(0, RngUtil.weighted_index(e.rng, weights))] * deep
	heads[d].way = [[_clock, heads[d].goal(_clock)], [_clock + wait, to], [_clock + travel + e.rng.randf_range(0.05, 0.16), Vector3.ZERO]]
	_idle[d] = _clock + travel + 0.5


func _love(e: FightEngine, i: int) -> float:
	if float(_fond[i]) == 0.0:
		_fond[i] = (1.0 if e._stance(1 - i) == 1 else -1.0) * (1.0 if e.rng.randf() < 0.72 else -1.0)
	return _fond[i]


## Caiu na finta: a cabeça sai por um soco que não veio e, por um instante, não tem para onde ir.
func sell(e: FightEngine, d: int) -> void:
	var line := int(_guess(e, d)[0])
	_dodge(e, d, Line.JAB if line == Line.BODY else line, e.rng.randf_range(0.08, 0.16), 0.36)
	_sold[d] = _clock + 0.62


## O que ele faz com a cabeça sem ninguém bater: balança para entrar, sai da linha depois da série e puxa quando o outro avança.
func _think(e: FightEngine, i: int) -> void:
	var h := heads[i]
	if h.led:
		return
	var p := e._pilot
	var phase: int = p._rhythm.phase
	var ended := _was == p._rhythm.Phase.ENTRA and phase == p._rhythm.Phase.SAI
	_was = phase
	if not h.way.is_empty() and _clock < float(h.way.back()[0]):
		return
	h.way.clear()
	var body: Dictionary = e.s[i]
	if float(body.st) < 0.16 or float(body.rock) > 0.34 or over[i] > 0.25 or float(_stun[i]) > 0.0 or e.direct_range < -1.35:
		return
	var w := _ways(e, i)
	var eye := _eye(e, i)
	if ended and e.rng.randf() < float(w.exit) * (0.45 + 0.65 * eye):
		if e.rng.randf() < 0.32 * float(w.pull):
			_go(i, [[0.0, Vector3(-0.17, 0.0, 0.0)], [0.34, Vector3.ZERO]])
		else:
			_go(i, [[0.0, Vector3(0.0, 0.19 * _love(e, i), 0.07)], [0.32, Vector3.ZERO]])
		return
	if _clock < float(_idle[i]) or not p._flight.is_empty() or (not p._preparing.is_empty() and p._winds < 0.34):
		return
	_idle[i] = _clock + e.rng.randf_range(0.9, 3.0) / (0.55 + float(w.weave))
	var side := _love(e, i) * (1.0 if e.rng.randf() < 0.66 else -1.0)
	var closing := p._chase_speed > 0.18 or phase == p._rhythm.Phase.ENTRA
	if closing and e.rng.randf() < float(w.weave):
		# De um lado para o outro por baixo do jab, duas ou três vezes, com o pé entrando.
		var marks := [[0.0, Vector3(0.03, 0.17 * side, 0.10)], [0.19, Vector3(0.08, 0.0, 0.20)], [0.30, Vector3(0.05, -0.17 * side, 0.10)]]
		if e.rng.randf() < 0.5:
			marks.append_array([[0.49, Vector3(0.08, 0.0, 0.20)], [0.60, Vector3(0.05, 0.16 * side, 0.09)]])
		marks.append([float(marks.back()[0]) + 0.20, Vector3.ZERO])
		_go(i, marks)
	elif p._velocity.x > 0.35 and e.direct_range < 0.4 and e.rng.randf() < 0.34 * float(w.pull):
		_go(i, [[0.0, Vector3(-0.15, 0.0, 0.0)], [0.36, Vector3.ZERO]])
	elif e.rng.randf() < 0.30 + 0.5 * float(w.will):
		_go(i, [[0.0, Vector3(0.0, e.rng.randf_range(0.10, 0.17) * side, 0.05)], [e.rng.randf_range(0.26, 0.48), Vector3.ZERO]])


func _go(i: int, marks: Array) -> void:
	var way: Array = []
	for mark: Array in marks:
		way.append([_clock + float(mark[0]), mark[1]])
	heads[i].way = way


## Cabeça que mora atrás se alcança com o pé: metros a mais que ele entra antes de soltar a mão.
func lure(e: FightEngine, i: int) -> float:
	var there := 0.5 * (heads[1 - i].seen(0.25).x + _habit[1 - i].x)
	return clampf(-there, 0.0, BACK) * minf(1.0, 0.5 + 0.7 * _eye(e, i))


## Fora do eixo ninguém anda: os pés estão plantados embaixo do tronco.
func planted(i: int) -> float:
	return 1.0 - 0.62 * smoothstep(0.04, 0.16, heads[i].goal(_clock).length())


## Escapou de verdade: a mão que o peso carregou volta primeiro. Vazio quando não há o que aproveitar.
func reply(e: FightEngine, i: int, roll: float) -> String:
	var side := float(_load[i])
	var low := float(_coil[i])
	if maxf(maxf(absf(side), low), float(_cocked[i])) < 0.35 or float(e.s[i].st) < 0.14:
		return ""
	var counters := float(e.boxe.STYLE[e.boxe.style[i]].contra)
	if roll >= (0.42 + 0.46 * counters) * e._support(i) * lerpf(0.72, 1.12, float(e.level) / Level.TOP):
		return ""
	var lead := (side > 0.0) == (e._stance(i) == 0)
	var bag: Array
	if absf(side) >= 0.35:
		bag = [["jab_passo", "gancho_longo"], ["gancho", "gancho", "gancho_figado"], ["gancho_figado", "gancho"]] if lead \
			else [["direto_passo", "overhand_passo"], ["direto", "direto", "direto_corpo", "overhand"], ["uppercut", "gancho_costela", "gancho_tras"]]
	elif low >= 0.35:
		bag = [["jab_corpo_passo"], ["gancho_figado", "uppercut", "gancho"], ["uppercut", "gancho_figado", "gancho_costela"]]
	else:
		bag = [["direto_passo", "jab_passo"], ["direto", "jab"], ["uppercut_curto", "gancho"]]
	var list: Array = bag[e.dist]
	return list[e.rng.randi_range(0, list.size() - 1)]


## Carregado pela saída, ele responde sem armar outra vez.
func loaded(i: int) -> float:
	return maxf(maxf(absf(float(_load[i])), float(_coil[i])), float(_cocked[i]))


## O soco que acha a cabeça onde ela está agora, ou onde ela costuma ir. `kind` fica quando não há o que corrigir.
func retarget(e: FightEngine, i: int, kind: String) -> String:
	var d := 1 - i
	var eye := _eye(e, i)
	if not e.STRIKES.has(kind) or e.STRIKES[kind].zone != "head" or e.rng.randf() > 0.16 + 0.66 * eye:
		return kind
	var there := heads[d].seen(lerpf(LAG.x, LAG.y, eye)) * 0.65 + _habit[d] * 0.8
	return _hunter(e, i, there, kind)


## Antes de entrar: quem repete a mesma saída recebe o soco que mora lá.
func hunt(e: FightEngine, i: int, roll: float) -> String:
	var way := _habit[1 - i]
	if float(e.s[i].st) < 0.20 or float(e.s[i].rock) > 0.20 or roll >= smoothstep(0.05, 0.16, way.length()) * 0.55 * _eye(e, i):
		return ""
	var kind := _hunter(e, i, way * 1.3, "")
	return kind if not kind.is_empty() and e.POOL[e.dist].has(kind) else ""


func _hunter(e: FightEngine, i: int, there: Vector3, otherwise: String) -> String:
	if there.z > 0.15:
		# Baixou a cabeça: a mão sobe.
		return ["jab_corpo_passo", "uppercut", "uppercut"][e.dist]
	if absf(there.y) > 0.10 and e.dist > 0:
		# A cabeça foi para a esquerda dele: quem a encontra é a mão que vem de lá, a minha direita.
		var rear := (there.y > 0.0) == (e._stance(i) == 0)
		return "gancho_tras" if rear else "gancho"
	if there.x < -0.08:
		return ["direto_passo", "direto_passo", "gancho_costela"][e.dist]
	return otherwise


# --- Para a tela --------------------------------------------------------------------------

## O tronco no formato que o desenho já lia: x na direção do outro e y para a esquerda do próprio corpo, de -1 a 1.
func posture(i: int) -> Vector2:
	var at := heads[i].at
	return Vector2(maxf(at.x / FRONT, at.z / DUCK) if at.x > -0.02 else at.x / BACK, at.y / SIDE).limit_length()


## As duas cabeças neste quadro. O passo do motor é fixo; a fração que falta vem da velocidade.
func shown(part: float) -> Array:
	return [heads[0].at + heads[0].speed * part, heads[1].at + heads[1].speed * part]
