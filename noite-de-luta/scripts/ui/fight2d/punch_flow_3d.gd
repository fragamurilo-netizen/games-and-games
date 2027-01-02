extends RefCounted
## Socos de corpo inteiro com movimento de verdade, no MMA e no boxe. Cada soco sai de `data/corpo3d/socos.bin` (boxeadores
## gravados batendo; ver tools/captura/boxe.py) com tudo o que ele tem: o pé que entra, o calcanhar que sobe, a bacia que gira
## antes do ombro, a mão que sai da guarda, bate e volta num movimento só, e a outra mão no queixo.
##
## A luta continua dona do instante do contato, da distância, do alvo e do resultado. Aqui entra o que o corpo faz entre uma
## coisa e outra. O soco nasce da pose que está na tela, com a velocidade que ela tinha: por isso ele sai de uma esquiva, de
## outro soco ou no meio de um passo sem voltar para a guarda. A bacia chega onde a mão alcança o alvo, e o que falta o braço
## corrige na mesma proporção em que avança, sem parada nem puxão.
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Takes := preload("res://scripts/ui/fight2d/takes_3d.gd")
const Flow := preload("res://scripts/ui/fight2d/strike_flow_3d.gd")
const Strike := preload("res://scripts/ui/fight2d/strike_contact_3d.gd")
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const EL := LooseBody.EL
const WR := LooseBody.WR
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
## Até quando, antes do contato, o pé de trás ainda pode pousar, e quanto ele aponta para a frente nessa hora
## (cosseno) no soco da mão da frente e no da mão de trás, que gira o pé inteiro.
const LANDED := -0.014
const AHEAD := Vector2(0.96, 0.99)
## Seno do ângulo entre a sola e a lona com o calcanhar no alto: 33 graus.
const TIPTOE := 0.55
const TO := LooseBody.TO
const PATH := "res://data/corpo3d/socos.bin"
const FPS := 60.0
## Quanto a preparação gravada pode ser apressada para caber no lance. Além disso o soco começa pelo meio dela.
const SQUEEZE := 1.25
## Quem gravou bateu no ar e de leve. Numa luta cada soco sai mais depressa que isso: quantas vezes, por família.
const SNAP := {"jab": 1.34, "jab_longo": 1.25, "jab_corpo": 1.20, "direto": 1.22, "direto_corpo": 1.15, "overhand": 1.06, "uppercut": 1.08, "uppercut_tras": 1.08}
## Segundos da emenda com o que estava na tela, do menor ao maior.
const JOIN := Vector2(0.09, 0.24)
## No treino o braço freia sozinho antes de esticar. Num corpo é o corpo que para a luva: ela chega com a mão ainda correndo, e
## depois do contato volta sem completar o que esticava no ar. Quanto a mais o fim do soco corre, e em quantos segundos.
const DRIVE := Vector2(0.95, 0.032)
## Passo que não vale a pena dar, em pernas.
const IDLE_STEP := 0.085
## Até quanto o corpo vira, em radianos, para pôr na linha do alvo a luva que na gravação bateu de lado.
const OPEN := 0.21
## O passo de quem vem de longe já é do soco: até quantos segundos antes do contato ele sai, e quanto a bacia anda nele, em pernas.
## Mais longe que isso a pessoa primeiro caminha.
const ENTRY := 0.46
const LUNGE := 0.62

## Quanto o peito já passou da linha do alvo no contato de quem bate para valer, em graus. A gravação que virou menos que isso ganha
## o que falta, até `TWIST_MAX`, e a bacia vai junto.
const TWIST := {"jab": 42.0, "jab_longo": 48.0, "jab_corpo": 30.0, "direto": 37.0, "direto_corpo": 28.0, "gancho": 62.0, "gancho_tras": 44.0, "overhand": 46.0, "uppercut": 54.0, "uppercut_tras": 30.0,
	"gancho_corpo": 46.0, "gancho_corpo_tras": 30.0}
const TWIST_MAX := 34.0
## Em quantos segundos a mão volta do alvo para a guarda, e quanto mais depressa que a gravação o resto do corpo volta. Quem
## treinava no ar recolhia sem pressa.
const RECOIL := {"jab": 0.115, "jab_longo": 0.155, "jab_corpo": 0.19, "direto": 0.20, "direto_corpo": 0.20, "gancho": 0.23, "gancho_tras": 0.24}
const SNATCH := 1.28
## Em quantos segundos o braço que bateu chega à guarda quando o lance acaba antes de ele voltar.
const ARM_HOME := 0.17
## Quanto o cotovelo roda em volta da linha do ombro à mão enquanto ela volta, em radianos por segundo.
const ELBOW_TURN := 24.0

static var _book := Takes.new(PATH)
static var _wide_rear := []


## Abre o arquivo uma vez. Pode ser chamado de uma thread enquanto a luta carrega.
static func ready() -> bool:
	return _book.ready()


## As gravações de uma família. Os golpes largos de trás gravados como overhand vêm por baixo e de lado: são cruzados. O overhand
## sai do direto gravado e sobe por cima da guarda em `_arch`.
static func takes(name: String) -> Array:
	if name == "overhand":
		return _book.takes("direto")
	if name == "gancho_tras":
		if _wide_rear.is_empty():
			_wide_rear = _book.takes("gancho_tras") + _book.takes("overhand")
		return _wide_rear
	return _book.takes(name)


## A família gravada do soco deste lance. Vazia: o golpe tem desenho próprio (girados, palmadas e os gestos de
## strike_variation.gd).
static func family(cue: Dictionary) -> String:
	if String(cue.get("tecnica", "")) != "":
		return ""
	return Capture.strike_of(String(cue.get("k", "")), String(cue.get("code", "")), String(cue.get("zone", "head")))


## As gravações do soco `k`, para quem quiser escolher uma delas (`Rig2D.strike_takes`).
static func options(k: String) -> Array:
	var out := []
	if not FightStage2D.CONTACT.has(k):
		return out
	var zone := String(FightEngine.STRIKES[k].zone) if FightEngine.STRIKES.has(k) else "head"
	var list := takes(Capture.strike_of(k, String(FightStage2D.CONTACT[k][0]), zone))
	for n in list.size():
		out.append({"take": n, "quem": String(list[n].quem), "preparo_s": -float(list[n].arma) / FPS})
	return out


## Um soco em curso no corpo de um atleta.
class Punch extends RefCounted:
	var act := -1
	var key := ""
	var name := ""
	var zone := "head"
	var take := {}
	var flip := false
	## O golpe como a conta do alvo o conhece: técnica, zona, resultado. `waiting`: o lance dele ainda está na fila.
	var form: Motion
	var waiting := false
	## O braço que bate (0 é o direito), se ele é o da frente, e o pé da frente.
	var arm := 0
	var lead := false
	var front := 1
	var dir := 1.0
	## Segundos para o contato, negativos antes dele, quantos eram no começo e o instante mostrado.
	var t := 0.0
	var born := -0.3
	var shown := -0.3
	var met := false
	var fresh := true
	## Segundos de gravação por segundo de luta antes do contato e depois dele.
	var rate := 1.0
	var pace := 1.0
	var back := 1.0
	var drive := 1.0
	## Quantos segundos da gravação a mão ainda passa esticando depois do ponto do contato.
	var extra := 0.0
	var wide := false
	## Giro de tronco que se soma ao da gravação no contato, em radianos, e quanto do corpo vai atrás da mão que não achou nada.
	var twist := 0.0
	var loose := 0.0
	## Giro que leva o eixo da gravação ao palco.
	var turn := 0.0
	## Poses do contato e do começo, em direções; a mão em relação ao pescoço nas duas, com os ossos deste atleta.
	var hit := PackedVector3Array()
	var hand0 := Vector3.ZERO
	var chord := Vector3.RIGHT
	var reached := 0.0
	## Ponta da luva e ombro no contato, a partir do chão embaixo da bacia, no eixo da gravação.
	var tip := Vector3.ZERO
	var root := Vector3.ZERO
	## Quanto o braço fecha para a linha do alvo enquanto sai, em volta do ombro. O uppercut gravado subia por fora.
	var tuck := 0.0
	## Para onde o corpo anda: do lugar dele ao alvo.
	var line := Vector3.RIGHT
	## Chão embaixo da bacia no começo e no contato, e quanto ela desce ou sobe para o alvo.
	var hip0 := Vector3.ZERO
	var plant := Vector3.ZERO
	var dip := 0.0
	var solved := false
	## O que falta à luva no contato, no mundo, e para que lado ela vai.
	var miss := Vector3.ZERO
	var way := Vector3.RIGHT
	var go := Vector3.RIGHT
	## Velocidade da bacia quando o soco nasceu, no plano da lona.
	var run := Vector3.ZERO
	## Bola de cada pé: de onde saiu, onde pisa, quando (segundos da gravação) e se já pisou. `after`: o pé de trás que se junta depois.
	var from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var to: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var step: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	var sole: Array[Vector3] = [Vector3.UP, Vector3.UP]
	var stance := Vector3.ZERO
	var followed := false
	var in_air: Array[bool] = [false, false]
	var ball: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	## O que sobra da pose anterior, com a velocidade dela: um lugar por ponto do corpo (em relação à bacia; a bacia, no mundo) e
	## dois para onde sobem a bacia e o peito.
	var off := PackedVector3Array()
	var vel := PackedVector3Array()
	var join := 0.2
	var aged := 0.0
	## De volta à luta: quanto falta, e quanto levaria.
	var leave := -1.0
	var left := 0.24
	var lasting := INF
	## O que a luta ainda precisa andar para ficar debaixo deste corpo.
	var owe := 0.0
	## Quanto as pernas baixaram o corpo no último quadro.
	var sunk := Vector3.ZERO
	var ghost := {}
	## Onde a luva parou na pele.
	var skin := Vector3.INF
	## Segundos de verdade desde o contato.
	var since := 0.0
	var last := PackedVector3Array()
	## Por que lado o braço passa da cabeça que saiu da frente, escolhido uma vez só, e quanto ele se afasta dela agora.
	var aside := Vector3.ZERO
	var swerve := 0.0
	var ups: Array[Vector3] = [Vector3.UP, Vector3.UP]
	var last_goal := PackedVector3Array()


var _now: Array[Punch] = [null, null]
## O soco escolhido para o lance, antes de ele começar: [número do lance, gravação].
var _pick: Array[Array] = [[-1, {}], [-1, {}]]
var _draft: Array[Punch] = [null, null]
var _used: Array[String] = ["", ""]
## Quando a mão de cada lado do atleta bateu pela última vez, no relógio da luta.
var _beat: Array[Vector2] = [Vector2(-9, -9), Vector2(-9, -9)]
var _clock := -1.0
var _step := 0.0
var _calm: Array[float] = [0.0, 0.0]
## O último lance de cada um que esta camada vestiu até o contato.
var _worn: Array[int] = [-1, -1]


## Este atleta tem quem receba o corpo no fim do soco (`stand_3d.gd`): a volta à guarda não é mais desta camada.
var solo: Array[bool] = [false, false]


func clear() -> void:
	_now = [null, null]
	_draft = [null, null]
	_calm = [0.0, 0.0]
	_worn = [-1, -1]
	_pick = [[-1, {}], [-1, {}]]
	_beat = [Vector2(-9, -9), Vector2(-9, -9)]


## Uma vez por quadro, com o relógio da luta.
func tick(now: float, dt: float) -> void:
	_step = clampf(now - _clock, 0.0, dt) if _clock >= 0.0 and now >= _clock else dt
	_clock = now
	for i in 2:
		_calm[i] = 1.0 if _now[i] != null else move_toward(_calm[i], 0.0, dt / 0.25)


## Quanto a transmissão deve deixar o atleta `i` na guarda porque quem bate é esta camada, de 0 a 1. A mão e a base voltam para uma
## guarda de verdade, e não para o meio do soco desenhado. Até o lance `act` acabar sobra um fio: o soco dele já foi dado.
func calm(i: int, act: int) -> float:
	return maxf(_calm[i], 0.001 if _worn[i] == act else 0.0)


const POSTURE := ["x", "y", "crouch", "torso", "head", "spine", "rib", "tw", "nl_h", "nl_k", "fl_h", "fl_k", "nl_pivot", "fl_pivot", "na_s", "na_e", "fa_s", "fa_e"]


## A pose da transmissão com a postura da guarda por cima. O lugar na lona, a profundidade e o resto ficam.
static func rested(r: Rig2D, w: float) -> Dictionary:
	var out := r.pose.duplicate()
	var base := r.stance()
	for k: String in POSTURE:
		out[k] = lerpf(float(out.get(k, 0.0)), float(base.get(k, 0.0)), w)
	return out


## O mesmo instante da luta sem o soco, para a pose da transmissão.
static func rest(cue: Dictionary) -> Dictionary:
	var out := cue.duplicate()
	for k: String in ["tecnica", "previous", "flank", "watch", "early_return", "intercept"]:
		out.erase(k)
	out.merge({"type": "pausa", "quiet": true, "side": -1, "p": 0.0, "k": "", "code": "", "hit": false, "defense": "", "impact_kind": ""}, true)
	return out


## Este lance é um soco do atleta `i` que esta camada veste?
static func covers(cue: Dictionary, i: int) -> bool:
	return String(cue.get("type", "")) == "golpe" and int(cue.get("side", -1)) == i and String(cue.get("pos", "")) == "solto" and family(cue) != ""


## Quanto a bacia na tela ficou longe de onde a luta conta com ela, no eixo da dupla, para ser acertado neste quadro.
func owed(i: int) -> float:
	var b := _now[i]
	if b == null or b.owe == 0.0 or b.shown == 0.0:
		return 0.0
	var pay := b.owe * (1.0 - exp(-_step * 12.0))
	b.owe -= pay
	return pay


func busy(i: int) -> bool:
	return _now[i] != null


func drop(i: int) -> void:
	_now[i] = null


## Quanto o atleta `i` já se firmou para bater, de 0 a 1: perto do contato o corpo é só do soco.
func grip(i: int) -> float:
	var b := _now[i]
	return smoothstep(-0.20, -0.05, b.t) if b != null and b.leave < 0.0 and not b.met else 0.0


## Quanto a mão que bate manda no próprio caminho contra a separação dos dois corpos, de 0 a 1. Ela larga esse mando aos poucos
## enquanto volta: de uma vez, o braço que passou do outro pulava um palmo para fora dele.
func firm(i: int) -> float:
	var b := _now[i]
	if b == null:
		return 0.0
	return smoothstep(-0.25, -0.10, b.t) if not b.met else 1.0 - smoothstep(0.05, 0.36, b.since)


## O soco nasceu neste quadro?
func began(i: int) -> bool:
	return _now[i] != null and _now[i].fresh


## Quem está com um soco desta camada perto do contato, ou -1, e a quantos segundos dele: o outro é posto em pose antes.
func striker() -> Vector2:
	var out := Vector2(-1.0, 0.40)
	for i in 2:
		var b := _now[i]
		if b != null and b.leave < 0.0 and absf(b.t) < out.y:
			out = Vector2(i, absf(b.t))
	return out


## Os pés do atleta `i` que o soco tem no ar: direito e esquerdo.
func lifted(i: int) -> Array[bool]:
	return _now[i].in_air if _now[i] != null else [false, false] as Array[bool]


## Os pés que esta camada tem na lona (ponta direita e esquerda), para a passada continuar deles. Vazio sem soco.
func feet_back(i: int) -> Array[Vector3]:
	var none: Array[Vector3] = []
	return _now[i].ball if _now[i] != null else none


## A linha da luta girou no octógono: o que está pisado continua no mesmo ponto da lona.
func follow_mat(from: Vector2, to: Vector2) -> void:
	var spin := angle_difference(to.x, from.x)
	for b: Punch in _now:
		if b == null:
			continue
		b.turn += spin
		b.hip0 = FightStage2D.on_mat(b.hip0, from, to)
		b.plant = FightStage2D.on_mat(b.plant, from, to)
		b.miss = b.miss.rotated(Vector3.UP, spin)
		b.way = b.way.rotated(Vector3.UP, spin)
		b.stance = b.stance.rotated(Vector3.UP, spin)
		b.aside = b.aside.rotated(Vector3.UP, spin)
		if b.skin.is_finite():
			b.skin = FightStage2D.on_mat(b.skin, from, to)
		for s in 2:
			b.from[s] = FightStage2D.on_mat(b.from[s], from, to)
			b.to[s] = FightStage2D.on_mat(b.to[s], from, to)
			b.ball[s] = FightStage2D.on_mat(b.ball[s], from, to)
			b.sole[s] = b.sole[s].rotated(Vector3.UP, spin)
			b.ups[s] = b.ups[s].rotated(Vector3.UP, spin)
		for n in b.off.size():
			b.off[n] = b.off[n].rotated(Vector3.UP, spin)
			b.vel[n] = b.vel[n].rotated(Vector3.UP, spin)
		for list: PackedVector3Array in [b.last, b.last_goal]:
			for n in list.size():
				list[n] = FightStage2D.on_mat(list[n], from, to)
		for k: String in b.ghost:
			if b.ghost[k] is Vector3:
				b.ghost[k] = FightStage2D.on_mat(b.ghost[k], from, to)


## Por segundo. Com a cena parada no mesmo instante não há velocidade para medir.
static func _per(dt: float) -> float:
	return 1.0 / dt if dt > 0.0001 else 0.0


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## O corpo do atleta `i` neste quadro. Vazio quando o soco não é desta camada.
## `seen` e `prior` são as duas últimas poses na tela, `line` para onde sobem a bacia e o peito em `goal` e a respiração, `ups` o
## mesmo na tela, `f` a figura dele e `foe` a do outro.
func over(i: int, brain: FightStage2D, r: Rig2D, f: Dictionary, goal: PackedVector3Array, seen: PackedVector3Array, prior: PackedVector3Array, u: float,
		line: Array, ups: Array, foe: Dictionary, dt: float) -> Dictionary:
	var cue := brain.motion_cue()
	var b := _now[i]
	if r.ko or String(cue.get("pos", "")) != "solto" or not ready() or b != null and b.dir != r.dir:
		_now[i] = null
		return {}
	var swing := String(cue.get("type", "")) == "golpe"
	var mine := swing and int(cue.get("side", -1)) == i and not bool(brain._act.get("hit", false))
	# O soco da fila já sai enquanto o anterior volta: é assim que uma combinação encadeia.
	var next := _queued(i, brain, r) if not mine else {}
	var plan := cue if mine else next
	var number := brain._act_n + (0 if mine else 1)
	if not plan.is_empty() and float(plan.p) < float(plan.at) and (b == null or b.act != number and (mine or b.met and b.t > 0.045 or b.leave >= 0.0)) and family(plan) != "":
		var due := _due(brain, plan)
		var take := _chosen(i, brain, plan, number, r, due)
		var starts := not take.is_empty() and due <= -float(take.arma) / FPS / _pace_of(r, family(plan)) + 0.05
		var draft: Punch = null
		if not take.is_empty() and (starts or _coming(brain, mine)):
			draft = _drafted(i, brain, plan, number, r, f, take, goal, u)
		if draft != null and _coming(brain, mine):
			# De longe o passo que entra já é do soco: o pé da frente sai primeiro e o corpo vai junto. Mais longe ainda, ele caminha.
			var leg := Flow.build_of(r, f.body, goal, u).leg
			var need := _need(draft, seen[HIP] if not seen.is_empty() else goal[HIP], r, foe) / leg
			starts = need <= LUNGE and absf(brain._axis.x) < 0.75
			brain._act.hold = not starts
			if starts:
				due = _commit(brain, plan, clampf(0.19 + 0.55 * need, 0.0, ENTRY))
		if starts:
			var was := b
			b = _begin(draft, i, brain, r, f, goal, seen, prior, u, line, ups if ups.size() == 2 else line, foe, due, maxf(dt, 0.0005))
			_draft[i] = null
			b.waiting = not mine
			_now[i] = b
			if was != null:
				b.in_air = was.in_air
	if b == null:
		return {}
	b.fresh = b.aged <= 0.0
	var now := {}
	if b.act == brain._act_n and swing and int(cue.side) == i and String(cue.k) == b.key:
		now = cue
		if b.waiting and not b.met and _coming(brain, true):
			# O soco saiu da fila antes de o lance começar: o lance segue o relógio dele.
			_commit(brain, cue, -b.t)
		b.waiting = false
	elif b.waiting and b.act == number and String(next.get("k", "")) == b.key:
		now = next
	if now.is_empty() and b.leave < 0.0:
		# Outro lance começou. Se é dele ou em cima dele, o corpo é devolvido depressa; se ninguém bate, a mão acaba de voltar.
		var calm := b.t > 0.06 and not b.waiting and (not swing or int(cue.side) != i and _due(brain, cue) > 0.22)
		if not calm:
			_return(b, 0.15 if swing and int(cue.side) == i or b.t < 0.06 else 0.20)
	_advance(i, b, brain, now, _step)
	if b.leave >= 0.0 and (solo[i] or b.leave >= b.left):
		# Com a base em pé mandando (`stand_3d.gd`), o corpo é dela assim que a mão volta: ela continua da pose que está na tela.
		_now[i] = null
		return {}
	var m := Flow.build_of(r, f.body, goal, u)
	return _shape(b, m, r, goal, line, foe, maxf(_step, 0.0005))


## Quanto este atleta apressa a gravação agora: pelo soco, pelo peso dele e pelo cansaço.
static func _pace_of(r: Rig2D, name: String) -> float:
	return float(SNAP.get(name, 1.03)) * clampf(1.0 - 0.34 * (r.inertia - 1.0), 0.92, 1.06) * (1.0 - 0.14 * clampf(r.winded, 0.0, 1.0))


## O soco deste atleta que está na frente da fila, como se o lance dele já tivesse começado: {} se não há ou se ele ainda não sai.
static func _queued(i: int, brain: FightStage2D, r: Rig2D) -> Dictionary:
	var act: Dictionary = brain._act
	if brain._queue.is_empty() or String(act.get("type", "")) != "golpe" or not bool(act.get("hit", false)) or brain._ended:
		return {}
	var b: Dictionary = brain._queue[0]
	var k := String(b.get("k", ""))
	if String(b.get("type", "")) != "golpe" or int(b.get("side", -1)) != i or String(b.get("pos", "solto")) != "solto" or b.has("flight") or not FightStage2D.CONTACT.has(k):
		return {}
	var own := int(act.side) == i
	if not own and not b.has("intercept"):
		return {}
	var release := FightStage2D._combination_release(act.b, b, 0.695) if own else 0.66
	var code := String(FightStage2D.CONTACT[k][0])
	var at := FightStage2D._contact_time(k)
	var out := {"type": "golpe", "side": i, "k": k, "code": code, "at": at, "p": 0.0, "zone": b.get("z", "head"), "hit": b.get("hit", false), "defense": String(b.get("def", "")),
		"tecnica": b.get("tecnica", ""), "pos": "solto"}
	if not b.has("def") and not bool(out.hit):
		out.defense = brain._defense(b, brain.rigs[1 - i])
	var wait := maxf(0.0, release - float(act.p)) * float(act.dur) + at * float(FightStage2D.DUR.golpe) + FightStage2D.punch_wind(k, true, own and String(act.b.get("k", "")).begins_with("chute"), FightStage2D.DUR.golpe)
	var gap := absf(float(brain.rigs[1].px) - float(brain.rigs[0].px)) - brain._strike_gap(b) - 0.30
	if brain.spatial_view and not brain.boxing:
		wait += clampf(gap / 4.5, 0.0, 0.34) * 0.55
	out.due = wait / maxf(Flow._pace(brain), 0.1)
	return out


## Segundos de verdade até o contato, com a espera que ainda houver. Quem entra de longe só começa quando alcança (`_coming`).
static func _due(brain: FightStage2D, cue: Dictionary) -> float:
	if cue.has("due"):
		return cue.due
	if brain._act.has("flight"):
		return Flow._due(brain, cue)
	return Flow._due(brain, cue) + maxf(0.0, float(brain._act.get("step_in", 0.0))) / maxf(Flow._pace(brain), 0.1)


## O lance dele ainda espera a distância fechar, e ninguém disse quando o soco sai?
static func _coming(brain: FightStage2D, mine: bool) -> bool:
	var act: Dictionary = brain._act
	return mine and float(act.get("step_in", 0.0)) > 0.0 and not act.has("flight") and not act.has("sure")


## O soco sai agora e chega em `seconds`: daqui em diante nada no palco o adianta nem o atrasa. Devolve o tempo que ficou valendo,
## que nunca é menor que o do próprio lance.
static func _commit(brain: FightStage2D, cue: Dictionary, seconds: float) -> float:
	var act: Dictionary = brain._act
	var least := Flow._due(brain, cue)
	act.sure = true
	act.hold = false
	act.creep = 0.0
	act.step_in = maxf(0.0, seconds - least) * maxf(Flow._pace(brain), 0.1)
	return maxf(seconds, least)


## Quanto a bacia, que está em `hip`, ainda precisa andar para a luva alcançar o alvo onde ele está agora.
static func _need(b: Punch, hip: Vector3, r: Rig2D, foe: Dictionary) -> float:
	var surface := _surface(foe)
	if surface.is_empty():
		return 0.0
	var at := _flat(hip)
	var spin := Basis(Vector3.UP, _azimuth(_flat(surface.head) - at) - _azimuth(b.tip))
	var flank := Vector3.BACK if (b.arm == 0) == (r.dir > 0.0) else Vector3.FORWARD
	if b.form.blocked:
		_raised(b, surface, foe)
	var gap := _flat(Strike._point(b.form, surface, at + spin * b.root, at + spin * b.tip, flank, float((foe.joints as Dictionary).U), r.boxing) - at)
	return gap.length() - _flat(b.tip).length()


## O golpe do lance `cue` com o que a conta do alvo precisa saber dele.
static func _form(cue: Dictionary, r: Rig2D, m: Motion = null) -> Motion:
	var out := m if m != null else Motion.new()
	var k := String(cue.k)
	out.technique = k
	out.variant = String(cue.get("tecnica", ""))
	out.part = "a"
	out.lead = String(cue.code).begins_with("L")
	out.strike_side = r.lead() if out.lead else r.rear()
	out.hook = k.begins_with("gancho") or k.begins_with("cruzado")
	out.rising = k.begins_with("uppercut") or k == "jab_ascendente"
	out.hammer = k.begins_with("overhand")
	out.zone = String(cue.zone)
	out.defense = String(cue.get("defense", ""))
	out.landed = bool(cue.hit)
	out.blocked = not out.landed and out.defense in ["block", "cover", "guard", "parry", "check", "shell"]
	return out


## A gravação deste lance: uma da família do soco, com preferência para o jeito de um mesmo boxeador por atleta, para a que cabe no
## tempo que há e, na combinação, para a que foi gravada depois de um soco da mesma mão.
func _chosen(i: int, brain: FightStage2D, cue: Dictionary, number: int, r: Rig2D, due: float) -> Dictionary:
	if int(_pick[i][0]) == number:
		return _pick[i][1]
	var name := family(cue)
	var list := takes(name)
	if list.is_empty():
		return {}
	var out := {}
	var own := int(r.strike_takes.get(String(cue.k), -1))
	if own >= 0 and own < list.size():
		out = list[own]
	else:
		var salt := int(r.face.get("texture_seed", 7))
		var lead := String(cue.code).begins_with("L")
		# Segundos desde o último soco da mesma mão (x) e da outra (y).
		var since := Vector2(_clock - (_beat[i].x if lead else _beat[i].y), _clock - (_beat[i].y if lead else _beat[i].x))
		var chained := minf(since.x, since.y) < 0.60
		var again := since.x < since.y
		var more := _more(brain, i, 1 if cue.has("due") else 0)
		var usual := 0.0
		for c: Dictionary in list:
			usual -= float(c.arma) / FPS / list.size()
		var best := -INF
		for n in list.size():
			var c: Dictionary = list[n]
			var score := brain._hash01(number * 31 + n, 83) + 0.7 * brain._hash01(salt % 977 + String(c.quem).hash() % 991, 41)
			var prep := -float(c.arma) / FPS
			# Mão pesada carrega o golpe e quem vive do jab solta a mão seca: cada um fica com as gravações que têm a cara dele.
			score += (0.0 if name == "jab" else 0.55) * float(r.manner.get("load", 0.0)) * clampf((prep - usual) / 0.12, -1.0, 1.0)
			score -= 5.0 * maxf(0.0, prep / SQUEEZE / _pace_of(r, name) - due)
			score -= 0.8 if String(c.de) == _used[i] else 0.0
			if c.has("antes"):
				var gap := float(c.antes[1]) / FPS
				if chained and (int(c.antes[0]) == 1) == again:
					score += 1.4 - 2.0 * absf(gap - minf(since.x, since.y) - due)
				elif not chained:
					score -= 1.6 * (1.0 - smoothstep(0.26, 0.42, gap))
			if not more:
				score -= 2.2 * (1.0 - smoothstep(0.12, 0.30, float(c.livre) / FPS))
			if score > best:
				best = score
				out = c
	_pick[i] = [number, out]
	_used[i] = String(out.de)
	return out


## Ele já tem outro golpe engatilhado depois deste? `at` é o lugar dele na fila.
static func _more(brain: FightStage2D, i: int, at := 0) -> bool:
	return brain._queue.size() > at and String(brain._queue[at].type) == "golpe" and int(brain._queue[at].side) == i


## O que se sabe do soco antes de ele sair: o braço, o pé da frente e onde a luva está no contato, com os ossos deste atleta.
func _drafted(i: int, brain: FightStage2D, cue: Dictionary, number: int, r: Rig2D, f: Dictionary, take: Dictionary, goal: PackedVector3Array, u: float) -> Punch:
	if _draft[i] != null and _draft[i].act == number:
		return _draft[i]
	var b := Punch.new()
	var m := Flow.build_of(r, f.body, goal, u)
	_draft[i] = b
	b.act = number
	b.key = String(cue.k)
	b.form = _form(cue, r)
	b.form.u = u
	b.name = family(cue)
	b.zone = String(cue.zone)
	b.take = take
	b.lead = String(cue.code).begins_with("L")
	var side := r.lead() if b.lead else r.rear()
	b.arm = 0 if (side == "n") == (r.dir > 0.0) else 1
	b.front = b.arm if b.lead else 1 - b.arm
	# As gravações têm a esquerda na frente.
	b.flip = b.front == 0
	b.dir = r.dir
	b.drive = 0.35 if b.name.begins_with("gancho") or b.name == "overhand" else (0.45 if b.name.begins_with("uppercut") else 1.0)
	b.wide = _in_vain(brain, cue)
	b.hit = _book.sample(take, float(take.hit), b.flip)
	var past := rad_to_deg(_azimuth(b.hit[Takes.CHE_F])) * (1.0 if b.arm == 0 else -1.0)
	b.twist = deg_to_rad(clampf(float(TWIST.get(b.name, 30.0)) - past, 0.0, TWIST_MAX)) * (1.0 if b.arm == 0 else -1.0)
	b.hit = _posed(b, float(take.hit))
	var side_name := "n" if (b.arm == 0) == (r.dir > 0.0) else "f"
	var pad := Strike._padding(r, side_name, u)
	var at := Flow.stack(b.hit, m, -1, Vector3.ZERO, Basis.IDENTITY).at
	b.root = at[SH + b.arm] + Vector3.UP * b.hit[Takes.BASE].y * m.leg
	b.tip = at[WR + b.arm] + at[EL + b.arm].direction_to(at[WR + b.arm]) * pad + Vector3.UP * b.hit[Takes.BASE].y * m.leg
	var off_line := _azimuth(b.tip)
	if absf(off_line) > OPEN:
		# O corpo só vira um pouco para pôr a luva na linha: o resto é o braço que fecha.
		for n in 4:
			b.tuck += clampf(_azimuth(b.root + (b.tip - b.root).rotated(Vector3.UP, b.tuck)), -OPEN, OPEN) - _azimuth(b.root + (b.tip - b.root).rotated(Vector3.UP, b.tuck))
		b.tuck = clampf(b.tuck, -1.0, 1.0)
		b.tip = b.root + (b.tip - b.root).rotated(Vector3.UP, b.tuck)
	b.go = _hand(b, m, b.hit) - _hand(b, m, _posed(b, float(take.hit) - 1.5))
	return b


## O soco sai da pose que está na tela e chega em `due` segundos.
func _begin(b: Punch, i: int, brain: FightStage2D, r: Rig2D, f: Dictionary, goal: PackedVector3Array, seen: PackedVector3Array, prior: PackedVector3Array, u: float,
		line: Array, ups: Array, foe: Dictionary, due: float, dt: float) -> Punch:
	var take := b.take
	var m := Flow.build_of(r, f.body, goal, u)
	b.dir = r.dir
	b.t = -due
	b.born = b.t
	b.pace = _pace_of(r, b.name)
	b.rate = clampf(-float(take.arma) / FPS / maxf(due, 0.03), b.pace, b.pace * SQUEEZE)
	b.back = b.pace * (SNATCH if _curved(b.name) else 1.5)
	b.turn = 0.0 if r.dir > 0.0 else PI
	var now := seen if not seen.is_empty() else goal
	var was := prior if not prior.is_empty() else now
	for s in 2:
		b.from[s] = now[TO + s]
		b.to[s] = _flat(now[TO + s])
		b.ball[s] = now[TO + s]
		b.sole[s] = (now[AN + s] - now[TO + s]).normalized()
	b.hip0 = _flat(now[HIP])
	b.run = (_flat(now[HIP] - was[HIP]) * _per(dt)).limit_length(8.0 * u)
	b.plant = b.hip0
	b.stance = _flat(now[TO + b.front] - now[TO + 1 - b.front])
	var tau := _tau(b, b.t)
	var first := _posed(b, float(take.hit) + maxf(tau * FPS, float(take.arma) - 3.0))
	b.hand0 = _hand(b, m, first)
	b.chord = _hand(b, m, b.hit) - b.hand0
	b.extra = _beyond(b, m) * 0.7
	_solve(b, m, r, foe, 1.0)
	_plan_feet(b, m)
	# A emenda: a diferença entre a tela e a gravação no quadro anterior, e a diferença de velocidade. Este já é o primeiro quadro do
	# soco: contada a partir dele, a sobra andava e a gravação não, e o corpo dava um pulo de um palmo.
	b.join = clampf(due * 0.80, JOIN.x, JOIN.y)
	b.off.resize(LooseBody.COUNT + 2)
	b.vel.resize(LooseBody.COUNT + 2)
	var here := _ideal(b, m, goal, tau - dt * b.rate)
	var next := _ideal(b, m, goal, tau)
	for n in LooseBody.COUNT:
		b.off[n] = _far(n, here.at, now)
		b.vel[n] = (_far(n, was, now) - _far(n, here.at, next.at)) * _per(dt)
	b.off[LooseBody.COUNT] = (ups[0] as Vector3).normalized() - here.pel
	b.off[LooseBody.COUNT + 1] = (ups[1] as Vector3).normalized() - here.che
	for n in b.vel.size():
		# Uma troca de câmera ou de lance pode deixar uma velocidade que ninguém tem.
		b.vel[n] = b.vel[n].limit_length(24.0 if _turns(n) else 26.0 * u)
	b.last = now.duplicate()
	b.last_goal = goal.duplicate()
	_beat[i] = Vector2(_clock + due, _beat[i].y) if b.lead else Vector2(_beat[i].x, _clock + due)
	return b


static func _azimuth(v: Vector3) -> float:
	return atan2(-v.z, v.x)


## Cotovelo e punho entram na emenda como giro do osso. Em linha reta a mão que desce da guarda para armar passava por dentro do
## próprio cotovelo e dava a volta nele num tranco.
static func _turns(n: int) -> bool:
	return n >= EL and n < HP


## Onde o ponto `n` está em `p`: a bacia no mundo, cotovelo e punho pela direção do osso, o resto a partir da bacia.
static func _seat(n: int, p: PackedVector3Array) -> Vector3:
	if n == HIP:
		return p[HIP]
	return p[n - 2].direction_to(p[n]) if _turns(n) else p[n] - p[HIP]


## O que leva o ponto `n` da pose `a` à pose `b`: um deslocamento, ou o giro do osso (eixo vezes ângulo).
static func _far(n: int, a: PackedVector3Array, b: PackedVector3Array) -> Vector3:
	var from := _seat(n, a)
	var to := _seat(n, b)
	if not _turns(n):
		return to - from
	var axis := from.cross(to)
	var size := axis.length()
	return axis / size * atan2(size, from.dot(to)) if size > 0.00001 else Vector3.ZERO


## A pose `base` com a sobra `off` por cima.
static func _with(base: PackedVector3Array, off: PackedVector3Array) -> PackedVector3Array:
	var out := base.duplicate()
	out[HIP] = base[HIP] + off[HIP]
	for n in range(1, LooseBody.COUNT):
		if _turns(n):
			var bone := base[n] - base[n - 2]
			var angle := off[n].length()
			out[n] = out[n - 2] + (bone.rotated(off[n] / angle, angle) if angle > 0.00001 else bone)
		else:
			out[n] = out[HIP] + base[n] - base[HIP] + off[n]
	return out


## O soco que vem por fora, com o braço travado no tronco.
static func _curved(name: String) -> bool:
	return name.begins_with("gancho") or name == "overhand"


## A gravação no quadro `frame`, com o giro de tronco de quem bate para valer. No soco que não acha nada o corpo vai atrás da mão.
static func _posed(b: Punch, frame: float) -> PackedVector3Array:
	var p := _book.sample(b.take, frame, b.flip)
	var s := (frame - float(b.take.hit)) / FPS
	var turn := b.twist * smoothstep(-0.17, 0.0, s) * (1.0 - smoothstep(0.06, 0.34, s))
	var over := b.loose * smoothstep(-0.05, 0.10, s) * (1.0 - smoothstep(0.14, 0.46, s))
	if absf(turn) + over < 0.001 and not ELBOW.has(b.name):
		return p
	var hand := 1.0 if b.arm == 0 else -1.0
	var bent := _curved(b.name)
	var chest := turn + hand * over * (0.55 if bent else 0.30)
	var by := Basis(Vector3.UP, chest)
	var under := Basis(Vector3.UP, chest * 0.72)
	p[Takes.CHE_F] = by * p[Takes.CHE_F]
	p[Takes.CHE_U] = by * p[Takes.CHE_U]
	p[Takes.PEL_F] = under * p[Takes.PEL_F]
	p[Takes.PEL_U] = under * p[Takes.PEL_U]
	if b.name == "overhand":
		_arch(b, p, s, hand)
	if ELBOW.has(b.name):
		_fold(p, Takes.ARM_R if b.arm == 0 else Takes.ARM_L, deg_to_rad(float(ELBOW[b.name])) + 0.5 * over)
	# O braço da guarda vem com o peito. O que bate de fora também; o reto continua na linha dele.
	var swing := Basis(Vector3.UP, (turn * 0.85 if bent else 0.0) + hand * over * (1.05 if bent else 0.12))
	for side in 2:
		var a := Takes.ARM_R if side == 0 else Takes.ARM_L
		for n in range(1, 4):
			p[a + n] = (swing if side == b.arm else by) * p[a + n]
	if over > 0.0:
		var lean := Basis(Vector3.BACK, -0.13 * over)
		for n: int in [Takes.LINE, Takes.CHE_F, Takes.CHE_U]:
			p[n] = lean * p[n]
		p[Takes.BASE] += Vector3(0.05, -0.02, 0.0) * over
	return p


## Até quanto o cotovelo abre no soco que vem por fora, em graus. Mais aberto que isso a mão chega por fora, sem o peso do corpo.
const ELBOW := {"gancho": 108.0, "gancho_tras": 114.0, "gancho_corpo": 108.0, "gancho_corpo_tras": 112.0, "overhand": 138.0}


## Fecha o cotovelo do braço `a` até `most` radianos, na direção em que a mão já estava: quem bate chega mais perto em vez de esticar.
static func _fold(p: PackedVector3Array, a: int, most: float) -> void:
	var up := p[a + 1]
	var fore := p[a + 2]
	var open := PI - up.angle_to(fore)
	var over := open - most + 0.20
	if over <= 0.0:
		return
	# Um teto sem quina: começa a fechar onze graus antes dele.
	var shut := over * over / 0.8 if over < 0.4 else over - 0.2
	var axis := up.cross(fore)
	if axis.length() < 0.02 * up.length() * fore.length():
		axis = up.cross(Vector3.DOWN)
	axis = axis.normalized()
	var chord := (up + fore).normalized()
	fore = fore.rotated(axis, shut)
	var back := Quaternion((up + fore).normalized(), chord)
	p[a + 1] = back * up
	p[a + 2] = back * fore
	p[a + 3] = back * p[a + 3].rotated(axis, shut)


## O overhand: a mão sobe por fora, passa por cima da guarda do outro e desce no alvo com o cotovelo alto, enquanto o tronco cai
## para o lado da mão da frente.
static func _arch(b: Punch, p: PackedVector3Array, s: float, hand: float) -> void:
	var a := Takes.ARM_R if b.arm == 0 else Takes.ARM_L
	var lift := smoothstep(-0.34, -0.15, s) * (1.0 - smoothstep(-0.10, 0.01, s))
	var flare := smoothstep(-0.36, -0.14, s) * (1.0 - smoothstep(0.05, 0.26, s))
	var chord := (p[a + 1] + p[a + 2]).normalized()
	var turn := Basis(Vector3.BACK, -0.16 * smoothstep(0.0, 0.10, s) * flare) * Basis(chord, -hand * 1.45 * flare)
	for n in range(1, 4):
		p[a + n] = turn * p[a + n]
	# O alto do arco: o cotovelo sai para o lado na altura do ombro e o punho fica acima dele, na frente da testa.
	var high := p[a + 1].length()
	p[a + 1] = p[a + 1].lerp(Vector3(0.45, 0.28, 0.86 * hand) * high, lift).normalized() * high
	high = p[a + 2].length()
	p[a + 2] = p[a + 2].lerp(Vector3(0.62, 0.80, -0.29 * hand) * high, lift).normalized() * high
	var lean := Basis(Vector3.RIGHT, -hand * 0.24 * flare) * Basis(Vector3.BACK, -0.10 * flare)
	for n: int in [Takes.LINE, Takes.CHE_F, Takes.CHE_U]:
		p[n] = lean * p[n]


## O instante da gravação para o instante `t` do lance.
static func _tau(b: Punch, t: float) -> float:
	if t < 0.0:
		return t * b.rate * (1.0 + DRIVE.x * b.drive * exp(t / DRIVE.y))
	return t if b.wide else t + b.extra * (1.0 - exp(-t / 0.028))


## A mão que bate em relação ao pescoço, no eixo da gravação e com os ossos deste atleta.
static func _hand(b: Punch, m: Flow.Build, p: PackedVector3Array) -> Vector3:
	var a := Takes.ARM_R if b.arm == 0 else Takes.ARM_L
	return Flow._frame(p[Takes.CHE_F], p[Takes.CHE_U]) * (m.shoulder[b.arm] + p[a] * m.leg * 0.85) + p[a + 1] * m.upper + p[a + 2] * m.fore


## Por quantos segundos a mão gravada ainda vai além do ponto do contato antes de voltar a ele.
static func _beyond(b: Punch, m: Flow.Build) -> float:
	var full := b.chord.length_squared()
	for f in range(2, 14):
		var p := _posed(b, float(b.take.hit) + f)
		if (_hand(b, m, p) - b.hand0).dot(b.chord) <= full:
			return float(f) / FPS
	return 0.10


## Quanto a mão já andou da guarda ao alvo, de 0 a 1. É o que reparte a correção: ela cresce com o próprio soco.
static func _advanced(b: Punch, m: Flow.Build, p: PackedVector3Array) -> float:
	return clampf((_hand(b, m, p) - b.hand0).dot(b.chord) / maxf(0.01, b.chord.length_squared()), 0.0, 1.0)


## O golpe vai passar no vazio?
static func _in_vain(brain: FightStage2D, cue: Dictionary) -> bool:
	if cue.has("due"):
		return not bool(cue.hit) and String(cue.defense) not in Flow.TOUCH
	return Flow._in_vain(brain, cue)


func _advance(i: int, b: Punch, brain: FightStage2D, cue: Dictionary, dt: float) -> void:
	if not cue.is_empty():
		_form(cue, brain.rigs[i], b.form)
		b.wide = _in_vain(brain, cue)
	b.loose = move_toward(b.loose, 1.0 if b.wide else 0.0, dt * 9.0)
	if not b.met and not cue.is_empty() and float(cue.p) < float(cue.at):
		# O contato cai sempre num quadro inteiro. Os quadros que faltam dividem o caminho por igual: sem isso o último passo da
		# mão saía curto ou dobrado.
		var frames := _frames(brain, cue, dt)
		var even := b.t * frames / (frames + 1.0) if b.aged > 0.0 else b.t
		b.t = clampf(even, b.t, b.t + dt * 2.2)
	elif not b.met:
		b.met = true
		_worn[i] = b.act
		b.t = 0.0 if not cue.is_empty() else maxf(b.t, -dt) + dt
		b.lasting = _home(b)
		if not cue.is_empty() and _more(brain, i):
			b.back *= 1.10
	else:
		b.t += dt * b.back
		b.since += dt
	b.shown = b.t
	b.aged += dt
	if b.leave >= 0.0:
		b.leave += dt
	elif b.met and b.t >= b.lasting:
		# Quem parou mais longe da própria guarda demora mais para chegar nela.
		_return(b, 0.28 + 0.20 * smoothstep(0.30, 1.0, b.last[HIP].distance_to(b.last_goal[HIP]) + 0.5 * absf(b.last[HEAD].y - b.last_goal[HEAD].y)))


## Quantos quadros faltam para o contato. O palco gasta a espera e o lance em quadros inteiros, um depois do outro.
static func _frames(brain: FightStage2D, cue: Dictionary, dt: float) -> float:
	var one := maxf(dt, 0.0001)
	var due := _due(brain, cue)
	if cue.has("due") or brain._act.has("flight"):
		return ceilf(due / one - 0.01)
	var out := 0.0
	for k: String in ["step_in", "wind"]:
		var wait := maxf(0.0, float(brain._act.get(k, 0.0))) / maxf(Flow._pace(brain), 0.1)
		out += ceilf(wait / one - 0.01)
		due -= wait
	return out + ceilf(due / one - 0.01)


## Quantos segundos depois do contato a mão gravada está de volta, sem entrar no soco seguinte da gravação.
func _home(b: Punch) -> float:
	var hit := int(b.take.hit)
	var end := mini(int(b.take.n) - 1, hit + int(b.take.livre))
	var base := b.hand0
	for f in range(hit + 5, end):
		var p := _posed(b, float(f))
		var a := Takes.ARM_R if b.arm == 0 else Takes.ARM_L
		var hand := p[a + 1] + p[a + 2]
		var full := b.hit[a + 1] + b.hit[a + 2]
		if hand.length() < full.length() * 0.80 and f > hit + 12 or hand.length() < 1.05:
			return float(f - hit) / FPS
	return maxf(0.10, float(end - hit) / FPS)


func _return(b: Punch, seconds: float) -> void:
	b.leave = 0.0
	b.left = seconds
	b.lasting = -1.0


## As superfícies do outro que um soco procura, no corpo dele como está neste quadro.
static func _surface(foe: Dictionary) -> Dictionary:
	var spots: Array = foe.get("spots", [])
	if spots.size() != 3:
		return {}
	var q: PackedVector3Array = spots[0]
	var r: Rig2D = foe.rig
	var near := r.lead() == "n"
	var guard: RefCounted = foe.get("motion")
	if guard != null and String(guard.ribs_arm) != "":
		near = String(guard.ribs_arm) == "n"
	var s := 0 if near == (r.dir > 0.0) else 1
	return {"head": q[HEAD], "body": q[NECK].lerp(q[HIP], 0.45), "chest": q[NECK].lerp(q[HIP], 0.24), "shoulder": q[SH + s], "elbow": q[EL + s], "wrist": q[WR + s], "arm": s}


## Onde a guarda fecha no contato, medido nas lutas: punho a partir da cabeça e cotovelo a partir do ombro daquele braço, para a
## frente, para cima e para fora.
const SHIELD := {
	"head": [Vector3(0.49, -0.11, 0.50), Vector3(1.15, -0.25, 0.12)],
	"parry": [Vector3(1.15, -0.24, 0.68), Vector3(1.08, -0.50, 0.38)],
	"body": [Vector3(0.28, -0.88, 0.75), Vector3(0.32, -1.16, 0.33)],
}


## A guarda do outro só sobe no último instante. Até lá o soco mira onde ela vai estar, e não a mão que ainda está baixa.
static func _raised(b: Punch, surface: Dictionary, foe: Dictionary) -> void:
	var there := 1.0 - smoothstep(-0.15, -0.04, b.t) if b.solved else 1.0
	if there <= 0.0:
		return
	var q: PackedVector3Array = (foe.spots as Array)[0]
	var out := _flat(q[SH] - q[SH + 1]).normalized()
	var at := Basis(Vector3.UP.cross(out), Vector3.UP, out if int(surface.arm) == 0 else -out).scaled(Vector3.ONE * float((foe.joints as Dictionary).U))
	var form: Array = SHIELD["body" if b.zone == "body" else ("parry" if b.form.defense == "parry" else "head")]
	surface.wrist = (surface.wrist as Vector3).lerp(surface.head + at * (form[0] as Vector3), there)
	surface.elbow = (surface.elbow as Vector3).lerp(surface.shoulder + at * (form[1] as Vector3), there)


## Onde a bacia fica no contato, para onde o corpo vira e o que o braço ainda precisa corrigir. `keen`: quanto da conta nova vale.
func _solve(b: Punch, m: Flow.Build, r: Rig2D, foe: Dictionary, keen: float) -> void:
	var surface := _surface(foe)
	if surface.is_empty():
		return
	if b.form.blocked:
		_raised(b, surface, foe)
	var head: Vector3 = surface.head
	if b.wide:
		# Quem erra bateu onde o outro estava antes de sair.
		if b.ghost.is_empty() or b.t < -0.16:
			b.ghost = surface
		surface = b.ghost
	var foe_u := float((foe.joints as Dictionary).U)
	var flank := Vector3.BACK if (b.arm == 0) == (r.dir > 0.0) else Vector3.FORWARD
	var flat_tip := _flat(b.tip)
	var azimuth := _azimuth(flat_tip)
	var turn := b.turn
	var plant := b.plant
	var target := Vector3.ZERO
	# A bacia anda o que um corpo anda no tempo que há, contando o embalo com que já vinha.
	var time := maxf(0.05, -b.born)
	for n in 3:
		var spin := Basis(Vector3.UP, turn)
		target = Strike._point(b.form, surface, plant + spin * b.root, plant + spin * b.tip, flank, foe_u, r.boxing)
		if b.wide and b.form.defense == "":
			target += (flank * 0.34 + Vector3.UP * 0.12) * foe_u
		if b.wide and b.t > -0.16:
			target = _beside(b, plant + spin * b.root, target, head, flank, _room(r, foe_u))
		var gap := _flat(target - b.hip0)
		var d := maxf(gap.length(), 0.05 * m.u)
		var along := gap / d
		b.line = along
		turn = _azimuth(along) - azimuth
		var ahead := clampf(0.10 + 1.15 * time, 0.16, 0.50) * m.leg + maxf(0.0, b.run.dot(along)) * time * 0.75
		var want := d - flat_tip.length() + _tilt(b, m, target.y)
		# O braço ainda cede um pouco antes de a bacia ir além disso. Quando o golpe entra de longe demais quem corre é ela.
		if want > ahead:
			want = ahead + maxf(0.0, want - ahead - 0.18 * m.u) * (0.35 if b.wide else 1.0)
		plant = b.hip0 + along * clampf(want, -0.14 * m.leg, 1.05 * m.leg)
	# Nunca além do pé da frente. Enquanto ele está no ar ainda alcança um pouco mais, atrás de quem recua.
	var over_foot := (plant - b.to[b.front]).dot(b.line) + 0.06 * m.leg
	if over_foot > 0.0 and b.solved:
		if b.in_air[b.front] and b.t < -0.03:
			var more := clampf(0.80 * m.leg - (b.to[b.front] - _flat(b.from[b.front])).dot(b.line), 0.0, over_foot) * keen
			b.to[b.front] += b.line * more
			over_foot -= more
		plant -= b.line * over_foot
	if b.solved:
		turn = b.turn + clampf(angle_difference(b.turn, turn) * keen, -0.10, 0.10)
		plant = b.plant.lerp(plant, keen)
	else:
		b.turn = turn
	# A emenda da bacia continua do mesmo ponto quando o plano muda.
	if not b.off.is_empty():
		b.off[HIP] -= plant - b.plant
	b.turn = turn
	b.plant = plant
	var spin := Basis(Vector3.UP, turn)
	var miss := target - (plant + spin * b.tip)
	# Alvo mais baixo dobra mais o joelho. Mais alto, o braço sobe.
	var dip := _dip(b, m, miss.y)
	b.dip = dip if not b.solved else lerpf(b.dip, dip, keen)
	miss.y -= b.dip
	miss = miss.limit_length(1.6 * m.u)
	b.miss = miss if not b.solved else b.miss.lerp(miss, keen)
	b.way = ((spin * b.go).normalized() + (target - plant - spin * b.root).normalized() * 0.6).normalized()
	b.solved = true


## Quanto a bacia desce (ou sobe) por um alvo `gap` acima do gravado.
static func _dip(b: Punch, m: Flow.Build, gap: float) -> float:
	return clampf(gap * 0.45, -0.15 * m.leg, (0.07 if b.name == "overhand" else 0.03) * m.leg)


## Quanto o corpo chega mais perto porque o braço aponta mais para cima ou mais para baixo que o gravado. Sem isso ele esticava o
## cotovelo para alcançar.
static func _tilt(b: Punch, m: Flow.Build, high: float) -> float:
	var arm := b.tip - b.root
	var rise := high - b.tip.y
	rise += arm.y - _dip(b, m, rise)
	var size := arm.length_squared()
	return _flat(arm).length() - sqrt(maxf(size - rise * rise, 0.36 * size))


## Os passos do soco. O pé da frente entra com o golpe quando o alvo está longe; o de trás se junta depois, ou vem arrastando
## quando a bacia vai além do que ele alcança. Sem distância para vencer os dois ficam onde estão e só giram na bola.
func _plan_feet(b: Punch, m: Flow.Build) -> void:
	var spin := Basis(Vector3.UP, b.turn)
	var line := b.line
	var start := _tau(b, b.born)
	var rear := 1 - b.front
	var mid := (b.hit[Takes.LEG_R + 3] + b.hit[Takes.LEG_L + 3]) * 0.5 - b.hit[Takes.BASE]
	var shift := b.plant + spin * _flat(mid) * m.leg - _flat(b.from[0] + b.from[1]) * 0.5
	var walk := _window(b, rear, start, 0.05)
	var go := shift if walk != Vector2.ZERO else Vector3.ZERO
	var was := (b.hip0 - _flat(b.from[rear])).dot(line)
	var will := (b.plant - _flat(b.from[rear])).dot(line)
	if will > 0.54 * m.leg:
		# A perna de trás não estica mais que isso: o pé sai antes de ela puxar o corpo para baixo, e pode pousar depois do contato.
		if walk == Vector2.ZERO:
			go = line * (will - 0.50 * m.leg)
		else:
			go += line * maxf(0.0, will - 0.50 * m.leg - go.dot(line))
		var late := clampf((0.50 * m.leg - was) / maxf(0.01, will - was), 0.0, 1.0)
		var leave := clampf(lerpf(start, 0.0, late) - 0.04, start, maxf(start, -0.08))
		if walk == Vector2.ZERO or leave < walk.x:
			walk = Vector2(leave, clampf(leave + 0.17 + 0.50 * go.length() / m.leg, maxf(0.03, walk.y), 0.14))
	_walk(b, m, rear, go, walk, line, start)
	_push_off(b, rear, start)
	walk = _window(b, b.front, start, 0.05)
	# O meio dos pés anda com a bacia: o que o de trás não andou, o da frente anda.
	go = shift * 2.0 - _flat(b.to[rear] - b.from[rear])
	if walk == Vector2.ZERO:
		go *= 0.95
		walk = Vector2(maxf(start, -0.25), -0.02)
	var wide := _flat(b.from[b.front]) + go - b.to[rear]
	if wide.length() > 1.12 * m.leg and wide.dot(line) > 0.0:
		# A base não abre mais do que uma base abre.
		go -= wide.normalized() * minf(wide.length() - 1.12 * m.leg, maxf(0.0, go.dot(line)))
	# Passo comprido sai antes: o pé leva o tempo que um pé leva.
	walk.x = maxf(start + 0.01, minf(walk.x, walk.y - 0.17 - 0.50 * go.length() / m.leg))
	_walk(b, m, b.front, go, walk, line, start)


## Marca o passo do pé `s`, de tamanho `go`, na janela `walk`. Passo curto demais não sai; pé que já vinha no ar pousa.
static func _walk(b: Punch, m: Flow.Build, s: int, go: Vector3, walk: Vector2, line: Vector3, start: float) -> void:
	var fore := clampf(go.dot(line), -0.14 * m.leg, 0.72 * m.leg)
	go = line * fore + (go - line * go.dot(line)).limit_length(0.16 * m.leg)
	var lifted := b.from[s].y > 0.06 * m.u
	if go.length() < IDLE_STEP * m.leg and not lifted:
		b.step[s] = Vector2.ZERO
		b.to[s] = _flat(b.from[s])
		return
	b.to[s] = _flat(b.from[s]) + go
	if lifted:
		walk.x = start
	if walk == Vector2.ZERO:
		walk.y = -0.02
	if walk.y - walk.x < 0.09:
		walk.x = maxf(start, walk.y - 0.16)
		walk.y = maxf(walk.y, walk.x + 0.09)
	b.step[s] = walk


## Quem empurra o soco é o pé de trás: na hora em que a luva chega a bola dele está na lona. O passo que cairia bem nessa hora
## pousa antes dela ou espera por ela.
static func _push_off(b: Punch, s: int, start: float) -> void:
	var walk := b.step[s]
	if walk == Vector2.ZERO or walk.y <= LANDED or walk.x >= 0.0:
		return
	if LANDED - walk.x >= 0.10 or b.from[s].y > 0.02:
		b.step[s] = Vector2(maxf(start, minf(walk.x, LANDED - 0.13)), LANDED)
	else:
		b.step[s] = Vector2(0.004, 0.004 + maxf(0.16, walk.y - walk.x))


## Quando o pé `s` anda na gravação, entre `a` e `z` segundos do contato. Zero quando ele não anda.
func _window(b: Punch, s: int, a: float, z: float) -> Vector2:
	var out := Vector2.ZERO
	for w: Array in b.take.passos[1 - s if b.flip else s]:
		var one := Vector2(float(w[0]) - float(b.take.hit), float(w[1]) - float(b.take.hit)) / FPS
		if minf(one.y, z) - maxf(one.x, a) > 0.04:
			out = Vector2(maxf(one.x, a), minf(one.y, z))
	return out


## O pé de trás se junta ao da frente depois do contato, na base deste atleta.
func _follow_foot(b: Punch, m: Flow.Build, tau: float) -> void:
	if b.followed or tau < 0.03 or b.leave >= 0.0:
		return
	var rear := 1 - b.front
	if b.step[rear] != Vector2.ZERO and tau < b.step[rear].y:
		return
	b.followed = true
	var want := b.to[b.front] - b.stance
	var go := _flat(want - b.ball[rear])
	if go.length() < 0.13 * m.leg:
		return
	var w := _window(b, rear, tau, 0.42)
	if w == Vector2.ZERO or w.x > tau + 0.10:
		w = Vector2(tau + 0.02, tau + 0.24)
	b.from[rear] = _flat(b.ball[rear])
	b.to[rear] = b.from[rear] + go.limit_length(0.56 * m.leg)
	b.step[rear] = Vector2(maxf(w.x, tau), maxf(w.y, maxf(w.x, tau) + 0.16))


## A pose da gravação vestida neste atleta: bacia no caminho do soco e mão livre na guarda dele. O braço que bate ainda é o da
## gravação; quem o leva ao alvo é `_reach`.
func _ideal(b: Punch, m: Flow.Build, goal: PackedVector3Array, tau: float) -> Flow.Body:
	# Antes da armação a pessoa gravada ainda volta de outro soco: ele entra na guarda dela e espera.
	var p := _posed(b, float(b.take.hit) + maxf(tau * FPS, float(b.take.arma) - 3.0))
	var spin := Basis(Vector3.UP, b.turn)
	var gone := _advanced(b, m, p)
	if tau < 0.0:
		b.reached = maxf(b.reached, gone) if b.solved and b.aged > 0.0 else gone
		gone = b.reached
	else:
		b.reached = 1.0 if tau <= 0.0001 else gone
	var hip := b.plant + spin * _flat(p[Takes.BASE] - b.hit[Takes.BASE]) * m.leg
	hip.y = p[Takes.BASE].y * m.leg + b.dip * (smoothstep(0.0, 0.9, gone) if tau < 0.0 else gone)
	var body := Flow.stack(p, m, -1, hip, spin)
	if tau < 0.0:
		_short_load(b, m, body.at, spin.x)
	if b.tuck != 0.0:
		for n: int in [EL + b.arm, WR + b.arm]:
			body.at[n] = body.at[SH + b.arm] + (body.at[n] - body.at[SH + b.arm]).rotated(Vector3.UP, b.tuck * smoothstep(0.0, 1.0, gone))
	Flow._guard_hand(null, m, goal, body.at, 1 - b.arm, 0.62)
	_hold_chin(b, m, body.at, smoothstep(0.1, 0.9, gone))
	return body


## Até onde a mão vai buscar o soco, em U a partir do próprio ombro: para trás e para baixo. Nos exercícios gravados ela sai da
## cintura e de trás do corpo; numa luta isso avisa o outro e abre o queixo.
const LOAD := {"jab": Vector2(0.55, -0.55), "jab_longo": Vector2(0.50, -0.60), "jab_corpo": Vector2(0.45, -0.95), "direto": Vector2(0.20, -0.60),
	"direto_corpo": Vector2(0.20, -0.95), "gancho": Vector2(0.05, -0.75), "gancho_tras": Vector2(-0.05, -0.75), "overhand": Vector2(0.0, -0.70),
	"uppercut": Vector2(0.20, -1.00), "uppercut_tras": Vector2(0.14, -0.98)}
static func _short_load(b: Punch, m: Flow.Build, at: PackedVector3Array, front: Vector3) -> void:
	var least: Vector2 = LOAD.get(b.name, Vector2(0.10, -1.30))
	var a := at[SH + b.arm]
	var rel := (at[WR + b.arm] - a) / m.u
	var deep := rel.dot(front)
	# Um mínimo sem quina.
	var ahead := least.x + 0.16 * log(1.0 + exp((deep - least.x) / 0.16)) - deep
	var up := least.y + 0.16 * log(1.0 + exp((rel.y - least.y) / 0.16)) - rel.y
	if ahead + up < 0.005:
		return
	var hand := a + (rel + front * ahead + Vector3.UP * up) * m.u
	var arm := Motion.solve(a, at[EL + b.arm], hand, at[EL + b.arm] - (a + at[WR + b.arm]) * 0.5, m.upper, m.fore, 0.1, 1.0)
	at[EL + b.arm] = arm[0]
	at[WR + b.arm] = arm[1]


## Leva a luva ao alvo. O que falta a ela cresce com o avanço do próprio soco: a mão continua com uma velocidade só. `sunk` é o
## quanto as pernas tiraram o corpo do lugar.
func _reach(b: Punch, m: Flow.Build, r: Rig2D, at: PackedVector3Array, tau: float, foe: Dictionary, sunk: Vector3, dt: float) -> void:
	var s := b.arm
	var a := at[SH + s]
	var wr := at[WR + s]
	var side := "n" if (s == 0) == (r.dir > 0.0) else "f"
	var pad := Strike._padding(r, side, m.u)
	var tip := wr + at[EL + s].direction_to(wr) * pad
	# Com o braço todo dobrado um dedo de correção jogava o cotovelo para longe: ela espera ele abrir.
	var open := lerpf(smoothstep(0.34, 0.62, a.distance_to(tip) / (m.upper + m.fore + pad)), 1.0, pow(b.reached, 3.0))
	var goal_tip := tip + (b.miss - sunk) * b.reached * open
	if tau >= 0.0 and not b.wide:
		goal_tip = _stopped(b, m, r, foe, at, tip, goal_tip, tau, dt)
	if goal_tip.distance_squared_to(tip) < 0.0000001:
		return
	var pole := at[EL + s] - (a + wr) * 0.5
	var far := a.distance_to(goal_tip) - (m.upper + m.fore + pad) * 0.997
	if far > 0.0:
		# A escápula dá o resto.
		at[SH + s] = a + a.direction_to(goal_tip) * minf(far, 0.22 * m.u)
		a = at[SH + s]
	if tau > 0.0 and b.last.size() == LooseBody.COUNT:
		# Na volta a mão sai do caminho da gravação e o cotovelo gravado pode ficar do outro lado dela: ele roda até lá, sem virar num
		# quadro só.
		var along := a.direction_to(goal_tip)
		var old := (b.last[EL + s] - b.last[SH + s]).slide(along)
		var new := pole.slide(along)
		if old.length() > 0.05 * m.u and new.length_squared() > 0.000001:
			var turn := old.signed_angle_to(new, along)
			pole = old.rotated(along, clampf(turn, -ELBOW_TURN * dt, ELBOW_TURN * dt))
	var bent := Motion.solve(a, at[EL + s], goal_tip, pole, m.upper, m.fore + pad, 0.2, 1.0)
	at[EL + s] = bent[0]
	at[WR + s] = (bent[0] as Vector3) + (bent[0] as Vector3).direction_to(bent[1]) * m.fore


## Enquanto uma mão bate a outra fica no queixo: o que a gravação deixou cair sobe com o avanço do soco.
static func _hold_chin(b: Punch, m: Flow.Build, at: PackedVector3Array, w: float) -> void:
	var s := 1 - b.arm
	var low := at[HEAD].y - at[WR + s].y - 0.48 * m.u
	if low <= 0.0 or w <= 0.0:
		return
	var hand := at[WR + s] + Vector3.UP * low * w
	# Perto do rosto, do lado dele.
	var post := at[HEAD] + _flat(at[WR + s] - at[HEAD]).limit_length(0.72 * m.u)
	hand = hand.lerp(Vector3(post.x, hand.y, post.z), 0.6 * w)
	var bend := at[EL + s] - (at[SH + s] + at[WR + s]) * 0.5 + Vector3.DOWN * 0.3 * m.u
	var arm := Motion.solve(at[SH + s], at[EL + s], hand, bend, m.upper, m.fore, 0.1, 1.0)
	at[EL + s] = arm[0]
	at[WR + s] = arm[1]


## No corpo de alguém a luva para na pele. Dali ela sai parada, acompanha o alvo por um instante e ganha velocidade de volta até
## entrar no caminho da gravação. O soco curvo, que no ar seguia para o outro lado, recolhe dali mesmo.
func _stopped(b: Punch, m: Flow.Build, r: Rig2D, foe: Dictionary, at: PackedVector3Array, tip: Vector3, want: Vector3, tau: float, dt: float) -> Vector3:
	if b.leave >= 0.0:
		return want
	if tau <= 0.0001:
		var surface := _surface(foe)
		if surface.is_empty():
			return want
		var flank := Vector3.BACK if (b.arm == 0) == (r.dir > 0.0) else Vector3.FORWARD
		b.skin = Strike._point(b.form, surface, at[SH + b.arm], tip, flank, float((foe.joints as Dictionary).U), r.boxing)
		return b.skin
	if not b.skin.is_finite():
		return want
	# Ela volta do ponto do contato para a guarda deste atleta, com uma partida só: não para na pele nem passa pela guarda de quem foi
	# gravado, que treinava com a mão baixa.
	var home := b.last_goal[WR + b.arm] - b.last_goal[HEAD]
	home.y = clampf(home.y, -0.95 * m.u, -0.20 * m.u)
	var rest := at[HEAD] + home
	# Uma mão não entra no próprio ombro.
	var post := at[SH + b.arm]
	if post.distance_to(rest) < 1.12 * m.u:
		rest = post + post.direction_to(rest) * 1.12 * m.u
	var out := b.skin.lerp(rest, smoothstep(0.0, float(RECOIL.get(b.name, 0.22)) / b.pace, b.since))
	out -= b.way * maxf(0.0, (out - b.skin).dot(b.way))
	return out


## Um passo da emenda: `x` e a velocidade `v` chegam juntos a zero daqui a `left` segundos.
static func _fade(off: PackedVector3Array, vel: PackedVector3Array, n: int, left: float, dt: float) -> void:
	if left <= dt or left <= 0.0001:
		off[n] = Vector3.ZERO
		vel[n] = Vector3.ZERO
		return
	var s := dt / left
	var x := off[n]
	var v := vel[n]
	off[n] = x * (1.0 + s * s * (2.0 * s - 3.0)) + v * left * s * (1.0 + s * (s - 2.0))
	vel[n] = x * 6.0 * s * (s - 1.0) / left + v * (1.0 + s * (3.0 * s - 4.0))


## A mão que volta com pressa não dobra o cotovelo além do que ele dobra: ela para na frente do ombro.
static func _unfold(p: PackedVector3Array, m: Flow.Build) -> void:
	for s in 2:
		var a := p[SH + s]
		var d := a.distance_to(p[WR + s]) / m.u
		if d >= 0.95 or d < 0.001:
			continue
		var hand := a + a.direction_to(p[WR + s]) * (0.70 + 0.25 * d / 0.95) * m.u
		var arm := Motion.solve(a, p[EL + s], hand, p[EL + s] - (a + p[WR + s]) * 0.5, m.upper, m.fore, 0.1, 1.0)
		p[EL + s] = arm[0]
		p[WR + s] = arm[1]


## Ossos do tamanho certo, da bacia para as pontas.
static func _bones(p: PackedVector3Array, m: Flow.Build) -> void:
	p[NECK] = p[HIP] + p[HIP].direction_to(p[NECK]) * m.trunk
	p[HEAD] = p[NECK] + p[NECK].direction_to(p[HEAD]) * m.stalk
	for s in 2:
		p[EL + s] = p[SH + s] + p[SH + s].direction_to(p[EL + s]) * m.upper
		p[WR + s] = p[EL + s] + p[EL + s].direction_to(p[WR + s]) * m.fore
		p[KN + s] = p[HP + s] + p[HP + s].direction_to(p[KN + s]) * m.thigh
		p[AN + s] = p[KN + s] + p[KN + s].direction_to(p[AN + s]) * m.shin


func _shape(b: Punch, m: Flow.Build, r: Rig2D, goal: PackedVector3Array, line: Array, foe: Dictionary, dt: float) -> Dictionary:
	var tau := _tau(b, b.shown)
	var out := PackedVector3Array()
	var pel: Vector3
	var che: Vector3
	var w := 1.0
	var gone := 0.0
	if b.leave >= 0.0:
		if b.leave <= dt * 1.5 or b.off.is_empty():
			# A volta começa: a diferença agora é contra a guarda da luta.
			for n in LooseBody.COUNT:
				b.vel[n] = b.vel[n] - _far(n, b.last_goal, goal) * _per(dt)
				b.off[n] = _far(n, b.last_goal, b.last)
			b.off[LooseBody.COUNT] = b.ups[0] - (line[0] as Vector3).normalized()
			b.off[LooseBody.COUNT + 1] = b.ups[1] - (line[1] as Vector3).normalized()
			b.vel[LooseBody.COUNT] = Vector3.ZERO
			b.vel[LooseBody.COUNT + 1] = Vector3.ZERO
			for n in b.vel.size():
				b.vel[n] = b.vel[n].limit_length(20.0 if _turns(n) else 20.0 * m.u)
		var rest := b.left - b.leave + dt
		for n in b.off.size():
			# O braço que volta depressa assenta logo na guarda. Com o tempo do resto do corpo o embalo dele jogava o cotovelo
			# para trás das costas antes de voltar.
			_fade(b.off, b.vel, n, minf(rest, ARM_HOME - b.leave + dt) if n in [EL + b.arm, WR + b.arm] else rest, dt)
		out = _with(goal, b.off)
		pel = ((line[0] as Vector3).normalized() + b.off[LooseBody.COUNT]).normalized()
		che = ((line[1] as Vector3).normalized() + b.off[LooseBody.COUNT + 1]).normalized()
		w = 1.0 - smoothstep(0.0, 1.0, b.leave / b.left)
	else:
		if b.t < 0.0 or b.shown == 0.0:
			var keen := 1.0 if b.shown == 0.0 else 1.0 - exp(-dt * (16.0 + 260.0 * smoothstep(-0.10, -0.015, b.t)))
			_solve(b, m, r, foe, keen)
			for s in 2:
				# Enquanto o pé não sai do chão ele ainda escolhe onde pisar.
				if b.step[s] != Vector2.ZERO and tau < b.step[s].x:
					_plan_feet(b, m)
					break
		_follow_foot(b, m, tau)
		var body := _ideal(b, m, goal, tau)
		out = body.at
		pel = body.pel
		che = body.che
		gone = b.reached if tau < 0.0 else 1.0 - smoothstep(0.10, 0.34, tau)
		var rest := b.join - b.aged + dt
		for n in b.off.size():
			_fade(b.off, b.vel, n, (-b.born - b.aged + dt) if n == HIP else rest, dt)
		if b.off[HIP] != Vector3.ZERO or rest > 0.0:
			out = _with(out, b.off)
			pel = (pel + b.off[LooseBody.COUNT]).normalized()
			che = (che + b.off[LooseBody.COUNT + 1]).normalized()
	_bones(out, m)
	if b.leave >= 0.0:
		_unfold(out, m)
	var sunk := _feet(b, m, out, goal, tau, w, dt)
	if b.leave < 0.0:
		_reach(b, m, r, out, tau, foe, sunk, dt)
	if b.wide and b.leave < 0.0 and b.t > -0.12:
		_clear(b, m, r, foe, out, dt)
	if b.leave < 0.0 and b.aged > maxf(b.join, -b.born):
		# Guardada para a volta: a velocidade do corpo na tela.
		for n in LooseBody.COUNT:
			b.vel[n] = _far(n, b.last, out) * _per(dt)
	if b.shown == 0.0 or b.leave >= 0.0 and b.leave <= dt * 1.5:
		b.owe = out[HIP].x - goal[HIP].x
	b.last = out.duplicate()
	b.last_goal = goal.duplicate()
	b.ups = [pel, che]
	var sight := out[HEAD] - out[NECK]
	var spots: Array = foe.get("spots", [])
	if spots.size() == 3:
		sight = out[HEAD].direction_to(spots[0][HEAD])
	var touch := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	touch[b.arm] = _knuckles(b, out, gone) * w
	# Quem bate fecha o punho; a mão que espera na guarda fica meio solta dentro da luva.
	var palms := Vector3(0.05, 0.05, w)
	palms[1 - b.arm] = 0.0 if r.boxing else 0.13
	return {"points": out, "roll": 0.0, "gaze": sight * w, "spine": [pel, che], "palms": palms, "touch": touch, "w": w, "air": float(line[2])}


## Para onde vai o dorso da mão que bate: de lado na guarda, para cima no soco reto, para a frente no gancho e no uppercut.
static func _knuckles(b: Punch, p: PackedVector3Array, gone: float) -> Vector3:
	var spin := Basis(Vector3.UP, b.turn)
	var out := spin.z * (1.0 if b.arm == 0 else -1.0)
	var ahead := spin.x
	var rest := out + ahead * 0.85
	var hit := Vector3.UP + out * 0.35
	if b.name.begins_with("uppercut"):
		hit = ahead + out * 0.25 + Vector3.DOWN * 0.1
	elif b.name.begins_with("gancho_corpo"):
		hit = ahead * 0.8 + out * 0.6
	elif b.name.begins_with("gancho"):
		hit = ahead * 0.75 + Vector3.UP * 0.65 + out * 0.2
	elif b.name == "overhand":
		hit = Vector3.UP * 0.8 + ahead * 0.4 - out * 0.25
	var fore := p[EL + b.arm].direction_to(p[WR + b.arm])
	var back := rest.normalized().lerp(hit.normalized(), smoothstep(0.15, 0.85, gone)).slide(fore)
	return back.normalized() if back.length() > 0.05 else Vector3.ZERO


## Velocidade com que o pé que soltou alcança o corpo, em U por segundo (5 m/s).
const TOW := 24.0


## Os pés do soco: cada um na bola dele, no passo ou girando no lugar, com o calcanhar que a gravação levanta. Devolve quanto o
## corpo saiu do lugar para as pernas alcançarem.
func _feet(b: Punch, m: Flow.Build, out: PackedVector3Array, goal: PackedVector3Array, tau: float, w: float, dt: float) -> Vector3:
	var toes: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var soles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var start := _tau(b, b.born)
	if b.leave < 0.0:
		_release(b, m, out, tau)
	for s in 2:
		var ball := b.from[s]
		var walk := b.step[s]
		b.in_air[s] = false
		if walk != Vector2.ZERO:
			var k := clampf((tau - walk.x) / maxf(0.03, walk.y - walk.x), 0.0, 1.0)
			var e := smoothstep(0.0, 1.0, k)
			ball = b.from[s].lerp(b.to[s], e)
			var size := _flat(b.to[s] - b.from[s]).length()
			ball.y = b.from[s].y * (1.0 - e) + sin(PI * k) * clampf(size * 0.26, 0.05 * m.u, 0.20 * m.u)
			b.in_air[s] = k > 0.0 and k < 1.0
		else:
			ball.y = b.from[s].y * (1.0 - smoothstep(start, start + 0.08, tau))
		b.ball[s] = ball
		toes[s] = ball
		var was := (out[AN + s] - out[TO + s])
		var own := was.normalized() if was.length() > 0.01 else b.sole[s]
		if b.leave >= 0.0:
			own = (goal[AN + s] - goal[TO + s]).normalized()
			soles[s] = own.slerp(b.sole[s], w)
		else:
			# Da tela para a gravação, e o que a gravação gira depois disso.
			soles[s] = b.sole[s].slerp(own, smoothstep(0.0, 1.0, clampf(b.aged / maxf(0.08, b.join * 1.3), 0.0, 1.0)))
	if b.leave < 0.0 and b.aged > b.join * 1.3:
		b.sole = [soles[0], soles[1]]
	var push := 1 - b.front
	var turned := _driven(soles[push], b.line, AHEAD.x if b.arm == b.front else AHEAD.y, smoothstep(-0.28, -0.06, tau) * (1.0 - smoothstep(0.06, 0.34, tau)) * w)
	if not turned.is_equal_approx(soles[push]):
		# A coxa gira com o pé: o joelho de trás entra junto.
		var middle := (out[HP + push] + out[AN + push]) * 0.5
		var yaw := _flat(soles[push]).signed_angle_to(_flat(turned), Vector3.UP)
		out[KN + push] = middle + (out[KN + push] - middle).rotated(Vector3.UP, yaw * 0.85)
		soles[push] = turned
	for s in 2:
		if b.in_air[s]:
			var free := toes[s]
			_tow(out, s, toes, soles, m)
			# O pé que acabou de soltar corre atrás do corpo; ele não aparece lá.
			if tau > 0.0:
				toes[s] = free + (toes[s] - free).limit_length(TOW * m.u * dt)
			if toes[s] != free:
				# No começo do passo muda de onde ele saiu; perto do fim ele pousa mais perto do corpo. Nunca volta num pulo.
				var e := smoothstep(0.0, 1.0, clampf((tau - b.step[s].x) / maxf(0.03, b.step[s].y - b.step[s].x), 0.0, 1.0))
				if e < 0.5:
					b.from[s] += _flat(toes[s] - free) / (1.0 - e)
				else:
					b.to[s] += _flat(toes[s] - free) / e
			b.ball[s] = toes[s]
	var sunk := _settle(out, toes, soles, m)
	if tau > 0.0 and b.leave < 0.0 and b.sunk.length() > sunk.length():
		# A perna que esticou e baixou o corpo devolve a altura aos poucos, e não no quadro em que o pé solta.
		var held := (b.sunk - sunk) * exp(-dt * 22.0)
		for n in LooseBody.COUNT:
			out[n] += held
		sunk += held
	b.sunk = sunk
	for s in 2:
		Flow._stand_on(out, s, toes[s], soles[s], m)
	return sunk


## O corpo já está longe do pé que ficou: o passo dele começa agora, antes de a perna esticada puxar a bacia para baixo.
static func _release(b: Punch, m: Flow.Build, p: PackedVector3Array, tau: float) -> void:
	var s := 1 - b.front
	var walk := b.step[s]
	if b.in_air[s] or walk != Vector2.ZERO and tau >= walk.x or tau > -0.13 and tau < 0.004:
		return
	var far := (_flat(p[HIP]) - _flat(b.from[s])).dot(b.line)
	# Se no contato a bacia já terá ido longe demais, ele não espera a perna esticar: sai a tempo de pousar antes da luva.
	var will := maxf(far, (b.plant - _flat(b.from[s])).dot(b.line)) if tau < 0.0 else far
	if far < (0.50 if will < 0.58 * m.leg else 0.34) * m.leg:
		return
	far = will
	var go := _flat(b.to[s] - b.from[s])
	if walk == Vector2.ZERO or go.dot(b.line) < far - 0.46 * m.leg:
		go = b.line * (far - 0.40 * m.leg)
		b.to[s] = _flat(b.from[s]) + go
	b.step[s] = Vector2(tau - 0.001, maxf(walk.y if walk != Vector2.ZERO else 0.0, tau + 0.16 + 0.40 * go.length() / m.leg))
	if tau < 0.0:
		b.step[s].y = LANDED


## Um pé no ar não segura ninguém: se a bacia se afasta, ele vai atrás.
static func _tow(p: PackedVector3Array, s: int, toes: Array[Vector3], soles: Array[Vector3], m: Flow.Build) -> void:
	var hip := p[HP + s]
	var ankle := toes[s] + soles[s].normalized() * m.foot
	var most := 0.985 * m.leg
	var gap := _flat(ankle - hip)
	var room := sqrt(maxf(0.04 * most * most, most * most - pow(hip.y - ankle.y, 2.0)))
	if gap.length() > room:
		toes[s] -= gap.normalized() * (gap.length() - room)


## A bacia foi além do que uma perna alcança: primeiro o calcanhar daquele pé sobe, depois o corpo desce reto. Só quando nem
## isso basta ele fica para trás.
static func _settle(p: PackedVector3Array, toes: Array[Vector3], soles: Array[Vector3], m: Flow.Build) -> Vector3:
	var most := 0.992 * m.leg
	var sunk := Vector3.ZERO
	var along := [_flat(soles[0]), _flat(soles[1])]
	for s in 2:
		soles[s] = _arched(soles[s], along[s])
		# O passo gravado entra com a ponta do pé no alto; com ela já na lona, o calcanhar não desce mais do que a lona.
		soles[s].y = maxf(soles[s].y, -maxf(0.0, toes[s].y) / m.foot)
		soles[s] = soles[s].normalized()
	for turn in 2:
		for s in 2:
			var hip := p[HP + s]
			for lift in 3:
				if hip.distance_to(toes[s] + soles[s].normalized() * m.foot) <= most:
					break
				soles[s] = _arched(soles[s].normalized().slerp(toes[s].direction_to(hip), 0.22), along[s])
			var ankle := toes[s] + soles[s].normalized() * m.foot
			if hip.distance_to(ankle) <= most:
				continue
			var gap := _flat(hip - ankle)
			var step := Vector3.ZERO
			if gap.length() > 0.80 * most:
				step = -gap.normalized() * (gap.length() - 0.80 * most)
				gap += step
			step.y = ankle.y + sqrt(maxf(0.0, most * most - gap.length_squared())) - hip.y
			step.y = minf(step.y, 0.0)
			for n in LooseBody.COUNT:
				p[n] += step
			sunk += step
	return sunk


## O pé que empurra roda na bola dele até apontar para a frente: o calcanhar sai para fora e a perna termina atrás do soco.
static func _driven(sole: Vector3, line: Vector3, ahead: float, w: float) -> Vector3:
	var along := -_flat(sole)
	if w <= 0.0 or along.length() < 0.02:
		return sole
	var now := along.normalized()
	var aim := now.dot(line)
	if aim >= ahead:
		return sole
	var off := now.signed_angle_to(line, Vector3.UP)
	return sole.rotated(Vector3.UP, (off - signf(off) * acos(ahead)) * w)


## O calcanhar sobe até onde o tornozelo de alguém vai: o pé fica na ponta, e nunca passa da vertical.
static func _arched(sole: Vector3, along: Vector3) -> Vector3:
	var d := sole.normalized()
	if d.y <= TIPTOE and d.dot(along) > 0.0 or along.length() < 0.02:
		return d
	return along.normalized() * sqrt(1.0 - TIPTOE * TIPTOE) + Vector3.UP * TIPTOE


## A que distância do centro da cabeça passa o braço que errou: o raio dela mais meia luva.
static func _room(r: Rig2D, foe_u: float) -> float:
	return (0.73 if r.boxing else 0.69) * foe_u


## O soco que errou sai para `target`, mas a cabeça já foi para `head`: ele passa rente, pelo lado que escolheu, ou fica curto
## quando ela foi para trás.
static func _beside(b: Punch, from: Vector3, target: Vector3, head: Vector3, flank: Vector3, room: float) -> Vector3:
	for n in 2:
		var d := from.direction_to(target)
		var size := from.distance_to(target)
		var along := (head - from).dot(d)
		var g := from + d * clampf(along, 0.0, size) - head
		if g.length() >= room or along <= 0.05 * size:
			break
		if along > size and g.slide(d).length() < 0.5 * g.length():
			target += g.normalized() * (room - g.length())
			continue
		_choose_side(b, g.slide(d), flank, room, (head - (b.ghost.head as Vector3)).slide(d) if b.ghost.has("head") else Vector3.ZERO)
		var a := b.aside.slide(d).normalized()
		target += a * (sqrt(maxf(0.0, room * room - (g - a * g.dot(a)).length_squared())) - g.dot(a)) * size / clampf(along, 0.5 * size, size)
	return target


## Por fora da cabeça, por cima dela ou por dentro: a mão foi aonde a cabeça estava, e passa do lado contrário ao que ela tomou.
## Depois do contato o lado não muda mais. Quem quase não saiu faz o braço abrir para fora.
static func _choose_side(b: Punch, gap: Vector3, flank: Vector3, room: float, fled: Vector3) -> void:
	if b.aside != Vector3.ZERO and b.met:
		return
	var side := -fled if fled.length() > 0.16 * room else gap + flank * maxf(0.0, 0.14 * room - gap.length())
	if b.aside == Vector3.ZERO or fled.length() > 0.16 * room:
		b.aside = side.normalized()


## O soco que errou passa rente: a luva e o antebraço contornam a cabeça que saiu da linha, sempre pelo mesmo lado dela, também
## enquanto a mão volta.
func _clear(b: Punch, m: Flow.Build, r: Rig2D, foe: Dictionary, out: PackedVector3Array, dt: float) -> void:
	var surface := _surface(foe)
	if surface.is_empty():
		return
	var head: Vector3 = surface.head
	var room := _room(r, float((foe.joints as Dictionary).U))
	var s := b.arm
	var sh := out[SH + s]
	var el := out[EL + s]
	var wr := out[WR + s]
	var line := el.direction_to(wr)
	var tip := wr + line * Strike._padding(r, "n" if (s == 0) == (r.dir > 0.0) else "f", m.u)
	var close := Geometry3D.get_closest_point_to_segment(head, el, tip)
	var g := close - head
	var need := 0.0
	var a := Vector3.ZERO
	if g.length() < room or b.aside != Vector3.ZERO:
		_choose_side(b, g.slide(line), Vector3.BACK if (s == 0) == (r.dir > 0.0) else Vector3.FORWARD, room, (head - (b.ghost.head as Vector3)).slide(line) if b.ghost.has("head") else Vector3.ZERO)
		a = b.aside.slide(line).normalized()
		var off := (g - a * g.dot(a)).length_squared()
		if off < room * room:
			need = maxf(0.0, sqrt(room * room - off) - g.dot(a))
	b.swerve += (need - b.swerve) * (1.0 - exp(-dt * (130.0 if need > b.swerve else 16.0)))
	if b.swerve < 0.002 * m.u:
		return
	var swerve := b.swerve
	for n in 3:
		# O braço gira no ombro: o ponto que passa rente anda menos que a mão.
		var goal := wr + a * swerve * clampf(sh.distance_to(wr) / maxf(0.01, sh.distance_to(close)), 1.0, 1.6)
		var arm := Motion.solve(sh, el, goal, el - (sh + wr) * 0.5, m.upper, m.fore, 0.1, 1.0)
		el = arm[0]
		wr = arm[1]
		line = el.direction_to(wr)
		close = Geometry3D.get_closest_point_to_segment(head, el, wr + line * Strike._padding(r, "n" if (s == 0) == (r.dir > 0.0) else "f", m.u))
		swerve = room - close.distance_to(head)
		if b.swerve < need * 0.9 or swerve < 0.01 * m.u:
			break
	out[EL + s] = el
	out[WR + s] = wr
