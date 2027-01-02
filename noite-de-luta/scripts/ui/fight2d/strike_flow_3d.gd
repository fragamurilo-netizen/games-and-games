extends RefCounted
## Golpes de corpo inteiro com movimento de verdade. O chute sai de `data/corpo3d/golpes.bin` (caratecas de contato gravados
## a 200 quadros por segundo; ver tools/captura/carate.py) com tudo o que ele tem: o passo do pé de apoio, o calcanhar que
## gira, o quadril que passa por cima, o tronco que cai para o outro lado, o braço que desce e a perna que volta dobrada.
## Quem recebe também veio da gravação: a perna que sobe para checar, o antebraço que tampa e a mão que desvia o chute de
## frente. O corpo é montado a partir do pé que está na lona, osso por osso, com o tamanho deste atleta.
##
## A luta continua dona do instante do contato, da distância, do alvo e do resultado. Aqui entra só o que o corpo faz entre
## uma coisa e outra: o pé de apoio pisa onde a canela alcança o alvo, o corpo gira na bola desse pé e a perna corrige os
## últimos centímetros no ar.
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Biomech := preload("res://scripts/ui/fight2d/biomech_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Apart := preload("res://scripts/ui/fight2d/apart_3d.gd")
const Takes := preload("res://scripts/ui/fight2d/takes_3d.gd")
const Limbs := preload("res://scripts/ui/fight2d/limbs_3d.gd")
const BASE := Takes.BASE
const PEL_F := Takes.PEL_F
const PEL_U := Takes.PEL_U
const CHE_F := Takes.CHE_F
const CHE_U := Takes.CHE_U
const SKU_F := Takes.SKU_F
const SKU_U := Takes.SKU_U
const LINE := Takes.LINE
const ARM_R := Takes.ARM_R
const ARM_L := Takes.ARM_L
const LEG_R := Takes.LEG_R
const LEG_L := Takes.LEG_L
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const EL := LooseBody.EL
const WR := LooseBody.WR
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
const PATH := "res://data/corpo3d/golpes.bin"
const FPS := 60.0
const FOOT := 0.55
## Quanto da parada da canela no escudo não aparece na luta, em segundos.
const DWELL := 0.08

static var _book := Takes.new(PATH)


## Abre o arquivo uma vez. Pode ser chamado de uma thread enquanto a luta carrega.
static func ready() -> bool:
	return _book.ready()


static func takes(name: String) -> Array:
	return _book.takes(name)


static func _at(c: Dictionary, frame: int, field: int) -> Vector3:
	return _book.at(c, frame, field)


static func sample(c: Dictionary, t: float, flip: bool) -> PackedVector3Array:
	return _book.sample(c, t, flip)


## Medidas do corpo deste atleta no palco.
class Build extends RefCounted:
	var u := 1.0
	var thigh := 1.0
	var shin := 1.0
	var foot := 0.55
	var trunk := 1.0
	var stalk := 0.65
	var upper := 1.0
	var fore := 1.0
	var half := 0.4
	var leg := 2.0
	var shoulder: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


static func build_of(r: Rig2D, body: Human3D, goal: PackedVector3Array, u: float) -> Build:
	var m := Build.new()
	m.u = u
	m.thigh = r.thigh_length * u
	m.shin = r.shin_length * u
	m.leg = m.thigh + m.shin
	m.foot = FOOT * u
	m.trunk = goal[HIP].distance_to(goal[NECK])
	m.stalk = goal[NECK].distance_to(goal[HEAD])
	m.upper = r.upper_arm * u * r.reach_k
	m.fore = r.forearm * u * r.reach_k
	m.half = goal[HP].distance_to(goal[HP + 1]) * 0.5
	for s in 2:
		m.shoulder[s] = body.shoulder_offset(s, u)
	return m


## O corpo em volume: os 17 pontos e para onde sobem a bacia e o peito.
class Body extends RefCounted:
	var at := PackedVector3Array()
	var pel := Vector3.UP
	var che := Vector3.UP
	var look := Vector3.RIGHT


static func _frame(f: Vector3, u: Vector3) -> Basis:
	var y := u.normalized()
	var x := (f - y * y.dot(f)).normalized()
	return Basis(x, y, x.cross(y))


## Monta o corpo com os ossos deste atleta. Com `stand` 0 ou 1 tudo sai da bola daquele pé, que fica em `spot`; com -1 é a
## bacia que fica em `spot`. `turn` leva o eixo da gravação (x é a frente) ao palco.
static func stack(p: PackedVector3Array, m: Build, stand: int, spot: Vector3, turn: Basis) -> Body:
	var out := Body.new()
	var at := PackedVector3Array()
	at.resize(LooseBody.COUNT)
	var pel := _frame(turn * p[PEL_F], turn * p[PEL_U])
	var che := _frame(turn * p[CHE_F], turn * p[CHE_U])
	var hip := spot
	if stand >= 0:
		var l := LEG_R if stand == 0 else LEG_L
		at[TO + stand] = spot
		at[AN + stand] = spot - turn * p[l + 2] * m.foot
		at[KN + stand] = at[AN + stand] - turn * p[l + 1] * m.shin
		at[HP + stand] = at[KN + stand] - turn * p[l] * m.thigh
		hip = at[HP + stand] - pel.z * (m.half if stand == 0 else -m.half)
	at[HIP] = hip
	at[NECK] = hip + turn * p[LINE] * m.trunk
	at[HEAD] = at[NECK] + (turn * p[SKU_U] * 0.5 + turn * p[LINE] * 0.3 + Vector3.UP * 0.2).normalized() * m.stalk
	for s in 2:
		var a := ARM_R if s == 0 else ARM_L
		at[SH + s] = at[NECK] + che * (m.shoulder[s] + p[a] * m.leg * 0.85)
		at[EL + s] = at[SH + s] + turn * p[a + 1] * m.upper
		at[WR + s] = at[EL + s] + turn * p[a + 2] * m.fore
		if s != stand:
			var l := LEG_R if s == 0 else LEG_L
			at[HP + s] = hip + pel.z * (m.half if s == 0 else -m.half)
			at[KN + s] = at[HP + s] + turn * p[l] * m.thigh
			at[AN + s] = at[KN + s] + turn * p[l + 1] * m.shin
			at[TO + s] = at[AN + s] + turn * p[l + 2] * m.foot
	out.at = at
	out.pel = pel.y
	out.che = che.y
	out.look = turn * p[SKU_F]
	return out


## Chute de cada família que a gravação conhece. Os truques, as pisadas e os saltos continuam com o desenho deles.
const ROUND := ["chute_baixo", "chute_panturrilha", "chute_interno", "chute_curto", "chute_medio", "chute_corpo", "chute_costela",
	"chute_troca", "chute_diagonal", "chute_redondo", "chute_alto"]


static func family(k: String) -> String:
	if k == "chute_alto_chicote" or k == "chute_frontal_salto":
		return ""
	if k.begins_with("chute_frontal"):
		return "frontal"
	if k == "chute_rodado":
		return "giratorio"
	for stem: String in ROUND:
		if k.begins_with(stem):
			return "circular"
	return ""


## Quem foi gravado: peso, altura e se é mulher. Cada atleta da luta chuta com o corpo de um deles, o mais parecido.
const CAST := {"B0367": [80.0, 176.0, false], "B0368": [68.0, 172.0, false], "B0369": [88.0, 181.0, false], "B0370": [78.0, 180.0, false],
	"B0371": [78.0, 180.0, false], "B0372": [74.0, 178.0, false], "B0382": [86.0, 184.0, false], "B0391": [80.0, 180.0, false],
	"B0392": [118.0, 192.0, false], "B0398": [62.0, 168.0, true]}


## Em que lista da gravação está o golpe `k`. Contra o escudo o chute de frente empurra, com o joelho ainda dobrado; no rosto ele
## estala, e quem estala são os chutes dados no ar.
static func book(k: String) -> String:
	var kind := family(k)
	if kind == "circular":
		return "baixo"
	return "frontal_ar" if k.begins_with("chute_frontal_rosto") else kind


## As gravações do golpe `k`, para quem quiser escolher uma delas (`Rig2D.strike_takes`).
static func options(k: String) -> Array:
	var out := []
	if family(k) == "":
		return out
	var list := takes(book(k))
	for n in list.size():
		var who: Array = CAST.get(String(list[n].quem), [78.0, 178.0, false])
		out.append({"take": n, "altura_cm": who[1], "peso_kg": who[0], "mulher": who[2]})
	return out


## O atleta gravado que mais parece com este, e o segundo que mais parece, entre os que têm a família `name`.
static func _like(r: Rig2D, name: String, salt: int) -> String:
	var tall: float = 178.0 * r.height_k
	var heavy := 76.0 * pow(r.height_k, 2.0) * r.chest_k
	var order := []
	for c: Dictionary in takes(name):
		var who: Array = CAST.get(String(c.quem), [78.0, 178.0, false])
		var far := absf(float(who[0]) - heavy) / 16.0 + absf(float(who[1]) - tall) / 14.0 + (1.6 if bool(who[2]) != r.fem else 0.0)
		far += 0.9 * fposmod(sin(float(salt % 977) * 12.9898 + float(String(c.quem).hash() % 991)) * 43758.5453, 1.0)
		order.append([far, String(c.quem)])
	order.sort()
	return String(order[0][1]) if not order.is_empty() else ""


static func _take_of(name: String, who: String, pick: int) -> Dictionary:
	var mine := []
	for c: Dictionary in takes(name):
		if String(c.quem) == who:
			mine.append(c)
	return mine[posmod(pick, mine.size())] if not mine.is_empty() else {}


## Um golpe em curso no corpo de um atleta.
class Blow extends RefCounted:
	var act := -1
	var kind := ""
	var low := {}
	var high := {}
	var mix := 0.0
	## As mesmas pernas chutando o ar, para quando não há nada na frente: a perna passa em vez de parar no alvo.
	var air_low := {}
	var air_high := {}
	var air_mix := 0.0
	var air_tall := Vector2.ZERO
	var loose := 0.0
	var wide := false
	## Chuta com a perna da frente?
	var lead := false
	## Onde o alvo estava quando o outro começou a sair.
	var ghost := {}
	var flip := false
	## Lado que chuta (ou que sobe para checar) e o que fica na lona. 0 é a direita.
	var swing := 0
	var stand := 1
	var dir := 1.0
	## Segundos para o contato, negativos antes dele, e quantos eram no começo.
	var t := 0.0
	var born := -0.3
	## O instante mostrado: o do contato aparece exato num quadro, porque o pé anda um palmo entre dois deles.
	var shown := -0.3
	## Quantos segundos de preparação gravada cabem no lance, quanto o contato espera a perna esticar mais, e a pressa da volta.
	var lead_in := 0.34
	var late := 0.0
	var lack := 0.0
	var back := 1.0
	var met := false
	var clean := false
	## A bola do pé de apoio: de onde saiu, onde pisa, e se já pisou.
	var from := Vector3.ZERO
	var spot := Vector3.ZERO
	var fixed := false
	var turn := 0.0
	## Ponto da canela que bate (0 no joelho, 1 no tornozelo, mais que isso no peito do pé).
	var frac := 0.85
	var push := Vector3.ZERO
	var aim := Quaternion.IDENTITY
	## Altura do contato nos dois trechos, em U do palco, para achar a mistura.
	var tall := Vector2.ZERO
	## Os pés como estavam na tela quando o golpe nasceu: ponta e a direção até o tornozelo.
	var hold: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var sole: Array[Vector3] = [Vector3.UP, Vector3.UP]
	var hip0 := Vector3.ZERO
	## Quanto a bacia na tela estava longe de onde a luta conta com ela quando o golpe nasceu. O corpo sai de onde está.
	var trail := Vector3.ZERO
	var w := 0.0
	var leave := -1.0
	var left := 1.0
	var solved := false
	var zone := ""
	## O que a perna está acertando agora, com o corpo do outro onde ele está, e para que lado ela vai.
	var mark := {}
	var way := Vector3.ZERO
	## Defesa em vez de golpe: "checa", "tampa" ou "apara". Nas duas últimas nenhum pé sai da lona e `stand` é -1.
	var guard := ""
	## Estala e volta sem empurrar.
	var snap := false
	## Quantos segundos o lance ainda tem depois do contato, e onde o pé que chutou pisa na volta.
	var rest := INF
	var home := Vector3.ZERO
	## O caminho do quadril de volta ao lugar dele, e a maior distância entre a mão ou a cabeça e a guarda, em U.
	var away := Vector3.INF
	var gap := 0.0
	## Quanto do contrapeso do braço é o do muay thai; o resto é o do karatê gravado.
	var school := 1.0
	## Ver `_idle_arm`.
	var idle := NAN
	var zero := PackedVector3Array()
	var hold_now: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	## Os pés que o golpe tirou da lona neste quadro: o do passo de apoio e o da perna que sobe.
	var loose_feet: Array[bool] = [false, false]
	## Quem erra: quanto o alvo recua para a perna passar na frente do corpo, e a varredura dela (poses gravadas em volta do contato).
	var short := 0.0
	var sweep: Array[PackedVector3Array] = []
	var sweep_mix := -1.0
	## Quanto o pé de apoio está aberto para fora da linha do alvo, em radianos, e o tempo do quadro.
	var open := INF
	var dt := 0.0

	func lift_off() -> float:
		if guard != "":
			return -0.30
		return lerpf(float(low.get("sai", -14)), float(air_low.get("sai", low.get("sai", -14))), loose) / FPS

	func lands() -> float:
		if guard != "":
			return 0.47 if stand >= 0 else 0.34
		return lerpf(float(low.get("volta", 30)), float(air_low.get("volta", low.get("volta", 30))), loose) / FPS


var _now: Array[Blow] = [null, null]
## As duas figuras em cena, para medir a carne de cada uma.
var figs := []
## O relógio da luta: ele freia no impacto e na câmera lenta, e o golpe freia com ele.
var _clock := -1.0
var _step := 0.0


## Este atleta tem quem receba o corpo no fim do chute (`stand_3d.gd`), e a guarda parada dele no lugar que a luta pede: é para ela
## que o quadril e as mãos voltam.
var solo: Array[bool] = [false, false]
var homes: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]


func clear() -> void:
	_now = [null, null]


## Uma vez por quadro, com o relógio da luta.
func tick(now: float, dt: float) -> void:
	_step = clampf(now - _clock, 0.0, dt) if _clock >= 0.0 and now >= _clock else dt
	_clock = now


## Está mandando no corpo do atleta `i`?
func busy(i: int) -> bool:
	return _now[i] != null and _now[i].w > 0.0


func drop(i: int) -> void:
	_now[i] = null


## Quanto o atleta `i` já se firmou para chutar, de 0 a 1.
func grip(i: int) -> float:
	var b := _now[i]
	return smoothstep(-0.22, -0.06, b.t) if b != null and b.guard == "" and b.leave < 0.0 and b.t < 0.0 else 0.0


## A perna que está batendo agora (x: 0 a direita, 1 a esquerda, -1 nenhuma) e quanto ela manda (y). Ela tem o peso do corpo
## atrás e não sai do caminho: quem cede é o braço do outro.
func ram(i: int) -> Vector2:
	var b := _now[i]
	if b == null or b.guard != "" or b.leave >= 0.0 or b.wide or b.t < -0.12 or b.t > 0.28:
		return Vector2(-1, 0)
	return Vector2(b.swing, smoothstep(0.5, 1.0, b.w) * smoothstep(-0.12, -0.05, b.t) * (1.0 - smoothstep(0.12, 0.28, b.t)))


## Quem está com um golpe desta camada perto do contato, ou -1. O outro é posto em pose antes dele, para a perna achar o corpo
## onde ele está neste quadro.
func striker() -> Vector2:
	var out := Vector2(-1.0, INF)
	for i in 2:
		var b := _now[i]
		if b != null and b.guard == "" and b.leave < 0.0 and b.t > -0.25 and b.t < 0.42 and absf(b.t) < out.y:
			out = Vector2(i, absf(b.t))
	return out


## Para onde a perna do atleta `i` ia quando encostou, no mundo. Zero quando o golpe dele não é desta camada.
func way_of(i: int) -> Vector3:
	var b := _now[i]
	return b.way if b != null and b.guard == "" and b.leave < 0.0 and absf(b.t) < 0.10 else Vector3.ZERO


## Defesa só de tronco e braços (tampar, aparar): a bacia e os pés continuam de quem os tinha.
func light(i: int) -> bool:
	return _now[i] != null and _now[i].guard != "" and _now[i].stand < 0


## Os pés que esta camada está devolvendo para a passada (ponta direita e esquerda), ou vazio.
func feet_back(i: int) -> Array[Vector3]:
	var none: Array[Vector3] = []
	return _now[i].hold_now if _now[i] != null and _now[i].leave >= 0.0 else none


## Os pés do atleta `i` que o golpe tem no ar ou no meio de um passo: direito e esquerdo.
func lifted(i: int) -> Array[bool]:
	var b := _now[i]
	if b == null or b.w <= 0.0:
		return [false, false]
	return b.loose_feet


## A linha da luta girou no octógono: o que está pisado continua no mesmo ponto da lona.
func follow_mat(from: Vector2, to: Vector2) -> void:
	var spin := angle_difference(to.x, from.x)
	for b: Blow in _now:
		if b == null:
			continue
		b.from = FightStage2D.on_mat(b.from, from, to)
		b.spot = FightStage2D.on_mat(b.spot, from, to)
		b.home = FightStage2D.on_mat(b.home, from, to)
		if b.away.is_finite():
			b.away = b.away.rotated(Vector3.UP, spin)
		b.hip0 = FightStage2D.on_mat(b.hip0, from, to)
		b.turn += spin
		b.push = b.push.rotated(Vector3.UP, spin)
		b.way = b.way.rotated(Vector3.UP, spin)
		for s in 2:
			b.hold[s] = FightStage2D.on_mat(b.hold[s], from, to)
			b.sole[s] = b.sole[s].rotated(Vector3.UP, spin)


## Segundos de verdade até o contato do lance em curso.
static func _due(brain: FightStage2D, cue: Dictionary) -> float:
	var act: Dictionary = brain._act
	if act.has("flight") and not bool(act.get("hit", false)):
		return maxf(0.0, float(act.get("left", 0.0)))
	# De longe o palco gasta o lance um pouco mais devagar (ver `_process` em fight_stage_2d.gd).
	var far: float = [1.12, 1.07, 1.0][clampi(int(brain.st.get("dist", 1)), 0, 2)]
	return ((float(cue.at) - float(cue.p)) * float(cue.seconds) * far + maxf(0.0, float(act.get("wind", 0.0)))) / maxf(_pace(brain), 0.1)


## Segundos do lance que passam em um segundo do relógio da luta.
static func _pace(brain: FightStage2D) -> float:
	var out := brain.time_scale * (FightStage2D.BLOW_PACE if is_equal_approx(brain.time_scale, AppSettings.FIGHT_MOTION[0]) and not brain.boxing else 1.0)
	return out * (1.0 + minf(0.085, 0.034 * maxf(0.0, brain._queue.size() - 2.0))) if brain.time_scale <= 1.0 else out


## As defesas em que o golpe encosta em alguma coisa.
const TOUCH := ["block", "check", "cover", "shell", "guard", "parry"]


## O resultado do golpe de quem joga só existe quando ele chega.
static func _unknown(brain: FightStage2D) -> bool:
	return brain._act.has("flight") and not bool(brain._act.get("hit", false))


static func _in_vain(brain: FightStage2D, cue: Dictionary) -> bool:
	return not _unknown(brain) and not bool(cue.get("hit", false)) and String(cue.get("defense", "")) not in TOUCH


## O corpo do atleta `i` neste quadro, por cima de `goal`. Vazio quando o golpe não é desta camada.
## `seen` é a última pose na tela, `line` para onde sobem a bacia e o peito em `goal` e a respiração, `foe` a figura do outro.
func over(i: int, brain: FightStage2D, r: Rig2D, body: Human3D, goal: PackedVector3Array, seen: PackedVector3Array, u: float, line: Array,
		foe: Dictionary, dt: float) -> Dictionary:
	var cue := brain.motion_cue()
	var b := _now[i]
	# No golpe girado o desenho vira as costas trocando de lado no meio; aqui quem gira é o corpo.
	var turned := b != null and b.dir != r.dir and (b.kind != "giratorio" or b.leave >= 0.0)
	if r.boxing or r.ko or String(cue.get("pos", "")) != "solto" or not ready() or turned:
		_now[i] = null
		return {}
	var live := String(cue.get("type", "")) == "golpe" and float(cue.p) < float(cue.at) and float(brain._act.get("step_in", 0.0)) <= 0.0
	var mine := String(cue.get("type", "")) == "golpe" and int(cue.get("side", -1)) == i
	if b != null and b.act != brain._act_n and b.leave < 0.0:
		# Outro lance começou: devolve o corpo, depressa se é ele quem bate de novo. Se ninguém está batendo, a perna acaba de descer.
		var calm := b.t > 0.1 and (String(cue.get("type", "")) in ["", "move", "estudo", "pausa", "finta"] or not mine and live and _due(brain, cue) > 0.20)
		if not calm:
			b.leave = 0.0
			b.left = 0.13 if mine or b.t < 0.1 else 0.20
	# O chute brasileiro engana com o joelho antes de subir: esse começo é só do desenho dele.
	if live and family(String(cue.k)) != "" and String(cue.get("tecnica", "")) != "chute_brasileiro" and (b == null or b.act != brain._act_n):
		var fresh: Blow = null
		if mine:
			fresh = _begin(i, brain, cue, r, goal, seen, u)
		elif _due(brain, cue) < 0.44:
			fresh = _raise(brain, cue, r, goal, seen)
		if fresh != null:
			_now[i] = fresh
	b = _now[i]
	if b == null:
		return {}
	_advance(b, brain, cue, _step)
	if b.leave >= 0.0 and (b.w <= 0.0 or solo[i] and b.stand >= 0):
		# Com a base em pé mandando (`stand_3d.gd`), a perna pisou e o corpo é dela: ela continua da pose que está na tela.
		_now[i] = null
		return {}
	if b.trail != Vector3.ZERO:
		# No eixo da dupla quem se acerta é a luta, que passa a contar com ele ali; para o lado ele volta com o golpe.
		var pay := b.trail.x * (1.0 - exp(-_step * 12.0))
		var from := b.trail
		b.trail -= Vector3(pay, 0.0, b.trail.z * (1.0 - exp(-_step * 5.0)))
		brain.stand_at(i, pay)
		if b.trail.length() < 0.01 * u:
			b.trail = Vector3.ZERO
		goal = goal.duplicate()
		for n in goal.size():
			goal[n] += from
	var m := build_of(r, body, goal, u)
	if b.guard != "":
		return _shape(i, b, m, goal, line, foe) if b.stand >= 0 else _shape_cover(b, m, goal, line, foe)
	if b.act == brain._act_n and b.t < 0.40:
		b.mark = _mark(b, cue, foe, m)
		if b.t > 0.0 and not b.mark.is_empty():
			b.mark.rest = _flesh(foe, [Body3D.B_HEAD] + TRUNK + LEGS)
	if b.leave < 0.0 and (b.t < 0.06 or not b.solved):
		_solve(i, b, m, b.mark, cue, foe, dt)
	return _shape(i, b, m, goal, line, foe)


func _begin(i: int, brain: FightStage2D, cue: Dictionary, r: Rig2D, goal: PackedVector3Array, seen: PackedVector3Array, u: float) -> Blow:
	var b := Blow.new()
	b.act = brain._act_n
	b.kind = family(String(cue.k))
	b.zone = String(cue.zone)
	var lead := String(cue.code).begins_with("L")
	var leg := r.lead() if lead else r.rear()
	b.swing = 0 if (leg == "n") == (r.dir > 0.0) else 1
	b.stand = 1 - b.swing
	b.lead = lead
	b.flip = b.swing == 1
	b.school = {"karate": 0.5, "tkd": 0.5, "kyokushin": 0.8, "capoeira": 0.7}.get(r.style_motion.primary, 1.0)
	var salt := int(r.face.get("texture_seed", 7))
	var pick := int(brain._hash01(brain._act_n, 83) * 64.0)
	var first := book(String(cue.k))
	b.snap = first == "frontal_ar"
	b.low = _take_of(first, _like(r, first, salt), pick)
	var own := int(r.strike_takes.get(String(cue.k), -1))
	if own >= 0 and own < takes(first).size():
		b.low = takes(first)[own]
	if b.low.is_empty():
		return null
	var who := String(b.low.quem)
	if b.kind == "circular":
		b.high = _twin("alto", who, r, salt, pick)
		b.air_high = _twin("alto_ar", who, r, salt, pick)
	b.air_low = b.low if b.snap else _twin(first + "_ar", who, r, salt, pick)
	_settle(b, brain, cue, r, goal, seen)
	if not brain._act.has("flight"):
		# A perna já saiu: quem vai receber não continua indo embora dela.
		brain._act.sure = true
	b.lead_in = clampf(0.68 if b.kind == "giratorio" else 0.36, -b.born, maxf(0.1, -b.born) * 1.5)
	b.wide = _in_vain(brain, cue)
	b.loose = 1.0 if b.wide else 0.0
	if b.kind == "frontal":
		b.late = _stretch(b)
	# Com tempo, o pé de apoio abre um pouco o passo: é o que solta o quadril.
	var ease := smoothstep(0.2, 0.5, -b.born)
	b.spot = b.from + Basis(Vector3.UP, b.turn) * Vector3(0.09, 0.0, -0.06 if b.swing == 0 else 0.06) * (r.thigh_length + r.shin_length) * u * ease
	return b


## A gravação de `name` do mesmo atleta `who`, ou de quem mais parece com este.
static func _twin(name: String, who: String, r: Rig2D, salt: int, pick: int) -> Dictionary:
	var c := _take_of(name, who, pick)
	return c if not c.is_empty() else _take_of(name, _like(r, name, salt), pick)


## O que todo lance guarda ao nascer: o relógio e onde o corpo estava na tela.
static func _settle(b: Blow, brain: FightStage2D, cue: Dictionary, r: Rig2D, goal: PackedVector3Array, seen: PackedVector3Array) -> void:
	b.dir = r.dir
	b.t = -_due(brain, cue)
	b.born = b.t
	var now := seen if not seen.is_empty() else goal
	for s in 2:
		b.hold[s] = now[TO + s]
		b.sole[s] = (now[AN + s] - now[TO + s]).normalized()
	b.hip0 = now[HIP]
	var off := (now[HIP] - goal[HIP]) * Vector3(1, 0, 1)
	if off.length() > 0.20 * (goal[HP].distance_to(goal[KN]) + goal[KN].distance_to(goal[AN])):
		b.trail = off
	b.turn = 0.0 if r.dir > 0.0 else PI
	if b.stand >= 0:
		b.from = b.hold[b.stand] * Vector3(1, 0, 1)
		b.spot = b.from


## Que defesa gravada responde a este chute. Com quem joga a mão ou a canela já pode estar armada antes de o golpe chegar.
static func _answer(brain: FightStage2D, cue: Dictionary) -> String:
	var defense := String(cue.get("defense", ""))
	if _unknown(brain):
		var state: Dictionary = brain._direct
		if int(cue.side) == 1 - int(state.get("side", -1)):
			defense = {"checar": "check", "guarda": "block"}.get(String(state.get("guard", "")), "")
			if defense == "check" and float(state.get("check_left", 0.0)) <= 0.0 or defense == "block" and String(cue.zone) != "head":
				defense = ""
	elif bool(cue.get("hit", false)):
		return ""
	if family(String(cue.k)) == "frontal":
		return "apara" if defense in ["parry", "block", "cover", "guard"] and String(cue.zone) == "body" else ""
	if defense == "check":
		return "checa" if String(cue.zone) != "head" else ""
	return "tampa" if defense in ["block", "cover", "guard", "shell"] and String(cue.zone) in ["head", "body"] else ""


## Quem recebe o chute arma a defesa gravada do lado por onde a perna vem.
func _raise(brain: FightStage2D, cue: Dictionary, r: Rig2D, goal: PackedVector3Array, seen: PackedVector3Array) -> Blow:
	var name := _answer(brain, cue)
	if name == "":
		return null
	var b := Blow.new()
	b.act = brain._act_n
	b.guard = name
	b.zone = String(cue.zone)
	var front := 0 if (r.lead() == "n") == (r.dir > 0.0) else 1
	var other: Rig2D = brain.rigs[1 - brain.rigs.find(r)]
	var leg: String = other.lead() if String(cue.code).begins_with("L") else other.rear()
	var swing := 0 if (leg == "n") == (other.dir > 0.0) else 1
	# No arquivo o chute vem sempre da direita do outro. A perna que checa é a da frente; para tampar, a base de quem foi
	# gravado tem de ser a deste atleta diante desse lado.
	b.flip = front == 0 if name != "tampa" else swing == 1
	var ahead := front != 0
	if name == "tampa" and b.flip:
		ahead = not ahead
	var list := []
	for c: Dictionary in takes(name):
		if _left_ahead(c) == ahead or name != "tampa":
			list.append(c)
	if list.is_empty():
		return null
	b.low = list[int(brain._hash01(brain._act_n, 89) * 64.0) % list.size()]
	b.stand = 1 - front if name == "checa" else -1
	b.swing = front
	b.solved = true
	b.fixed = true
	_settle(b, brain, cue, r, goal, seen)
	b.zero = sample(b.low, float(b.low.hit) + b.born * FPS, b.flip)
	return b


## Quem foi gravado estava com o pé esquerdo na frente?
static func _left_ahead(c: Dictionary) -> bool:
	return _at(c, 2, (LEG_L + 3) * 3).x > _at(c, 2, (LEG_R + 3) * 3).x


func _advance(b: Blow, brain: FightStage2D, cue: Dictionary, dt: float) -> void:
	b.dt = dt
	var same: bool = b.act == brain._act_n and String(cue.get("type", "")) == "golpe"
	if not b.met and same and float(cue.p) < float(cue.at):
		b.t = clampf(-_due(brain, cue), b.t, b.t + dt * 3.0)
		b.wide = b.guard == "" and _in_vain(brain, cue)
	else:
		if not b.met:
			b.met = true
			if same:
				b.wide = b.guard == "" and _in_vain(brain, cue)
			# O quadro em que a luta sente o golpe é o do contato.
			b.t = 0.0 if same else maxf(b.t, -dt) + dt
			# Com outro golpe já engatilhado a perna volta mais depressa. Sem outro, ela acaba de descer antes de o lance acabar.
			b.back = 1.35 if b.guard == "" and bool(brain._act.get("linked", false)) else 1.0
			if same:
				b.rest = (1.0 - float(cue.at)) * float(cue.seconds) / maxf(0.1, _pace(brain))
				b.back = maxf(b.back, clampf((b.lands() - b.late) / maxf(0.05, b.rest * 0.84), 1.0, 1.30))
		else:
			b.t += dt * b.back
	b.shown = 0.0 if absf(b.t) <= dt * 0.5 else b.t
	# O gancho com o calcanhar não para na cabeça: ela sai da frente e a perna acaba a volta.
	var through := b.wide or b.kind == "giratorio" and b.met
	b.loose = move_toward(b.loose, 1.0 if through else 0.0, dt / (0.07 if b.wide else 0.13))
	if b.leave < 0.0:
		b.w = smoothstep(0.0, 1.0, clampf((b.t - b.born) / clampf(-0.62 * b.born, 0.07, 0.19), 0.0, 1.0))
		if _tape_time(b, b.t) >= b.lands():
			b.leave = 0.0
			# O pé de apoio muito aberto leva mais tempo para voltar à guarda, e o tronco muito caído também.
			b.left = maxf(clampf(b.gap * 0.30, 0.20, 0.52), (b.open - 0.35) / TURN_MAX * 1.15 if is_finite(b.open) else 0.0) if b.stand >= 0 else 0.30
	else:
		b.leave += dt
		b.w = minf(b.w, 1.0 - smoothstep(0.0, 1.0, b.leave / b.left))


## O instante da gravação para o instante `t` do lance. A preparação começa mais depressa e chega ao contato na velocidade em
## que foi gravada.
static func _tape_time(b: Blow, t: float) -> float:
	if t >= 0.0:
		# O escudo do treino segura a canela um instante. Num corpo ela bate e já volta.
		return t + b.late + (DWELL * (1.0 - b.loose) * smoothstep(0.012, 0.11, t) if b.guard == "" and not b.snap else 0.0)
	var k := clampf(t / minf(b.born, -0.01), 0.0, 1.0)
	return t - maxf(0.0, b.lead_in + b.born) * k * k + b.late * smoothstep(-0.14, 0.0, t)


static func _pair(low: Dictionary, high: Dictionary, mix: float, flip: bool, tau: float) -> PackedVector3Array:
	if high.is_empty() or mix <= 0.001:
		return sample(low, float(low.hit) + tau * FPS, flip)
	var top := sample(high, float(high.hit) + tau * FPS, flip)
	return top if mix >= 0.999 else Takes.mixed(sample(low, float(low.hit) + tau * FPS, flip), top, mix)


static func _posture(b: Blow, tau: float) -> PackedVector3Array:
	if b.loose <= 0.001 or b.air_low.is_empty():
		return _pair(b.low, b.high, b.mix, b.flip, tau)
	var free := _pair(b.air_low, b.air_high, b.air_mix, b.flip, tau)
	return free if b.loose >= 0.999 else Takes.mixed(_pair(b.low, b.high, b.mix, b.flip, tau), free, b.loose)


## A parte da perna que pode tocar o outro: pontos da canela e do pé, ou a sola no chute de frente.
const BLADE: Array[float] = [0.45, 0.62, 0.78, 0.94, 1.10, 1.22, 1.36, 1.52]
## Na sola são quatro pontos: só com o tornozelo e os dedos a cabeça do outro cabia entre um e outro.
const SOLE: Array[float] = [1.0, 1.12, 1.24, 1.36]
## O tornozelo do palco fica na sola, embaixo da junta: quanto ela e os dedos estão acima da sola, em comprimentos de pé.
const ANKLE_UP := 0.655
const TOES_UP := 0.19
## Do meio do pé até a pele, por cima (do tornozelo aos dedos) e pelo lado, em U.
const INSTEP: Array[float] = [0.17, 0.19, 0.18, 0.15, 0.12]
const FOOT_SIDE := 0.24


static func _blade(p: PackedVector3Array, b: Blow, spin: Basis, by: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k: float in (SOLE if b.kind == "frontal" else BLADE):
		out.append(spin * _edge(p, b.swing, k) + by)
	return out


## O raio da perna `p` em cada um desses pontos, do lado que olha para `way`.
func _edge_girth(i: int, b: Blow, u: float, p: PackedVector3Array, way: Vector3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if b.kind == "frontal":
		# Do meio do pé à sola.
		return PackedFloat32Array([0.30 * u, 0.24 * u, 0.18 * u, 0.12 * u])
	var s := b.swing
	var top := (p[KN + s] - p[AN + s]).slide(p[AN + s].direction_to(p[TO + s])).normalized()
	var face := clampf(top.dot(way), 0.0, 1.0)
	for k in BLADE:
		if k <= 1.0:
			out.append(_shin_girth(i, s, k, u, p, way))
			continue
		var at := clampf((k - 1.0) / 0.36, 0.0, 1.0) * (INSTEP.size() - 1)
		var n := mini(int(at), INSTEP.size() - 2)
		var high := lerpf(INSTEP[n], INSTEP[n + 1], at - n)
		out.append(sqrt(pow(high * face, 2.0) + FOOT_SIDE * FOOT_SIDE * (1.0 - face * face)) * u)
	return out


## Um ponto no meio da perna que bate: do joelho (0) à junta do tornozelo (1) e dali pelo meio do pé até os dedos (1.36).
static func _edge(p: PackedVector3Array, s: int, k: float) -> Vector3:
	var foot := p[TO + s] - p[AN + s]
	var size := foot.length()
	var up := (p[KN + s] - p[AN + s]).slide(foot / maxf(size, 0.001)).normalized() * size
	var ankle := p[AN + s] + up * ANKLE_UP
	if k <= 1.0:
		return p[KN + s].lerp(ankle, k)
	return ankle.lerp(p[TO + s] + up * TOES_UP, (k - 1.0) / 0.36)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## O que a perna procura no corpo do outro: a linha de um osso (de `a` a `b`), os volumes de carne em volta dela e de que
## ponto a que ponto da canela serve para bater ali.
func _mark(b: Blow, cue: Dictionary, foe: Dictionary, m: Build) -> Dictionary:
	var spots: Array = foe.get("spots", [])
	if spots.size() != 3:
		return {}
	var p: PackedVector3Array = spots[0]
	var r: Rig2D = foe.rig
	var u := float((foe.joints as Dictionary).U) if foe.has("joints") else m.u
	var front := 0 if (r.lead() == "n") == (r.dir > 0.0) else 1
	var zone := String(cue.get("zone", b.zone)) if b.act >= 0 else b.zone
	var guard := String(cue.get("defense", ""))
	var k := String(cue.get("k", ""))
	if b.kind == "frontal":
		if zone == "head":
			# No rosto, e não na garganta: a bola do pé não entra no vão entre o queixo e o peito.
			var face: Array = _flesh(foe, [Body3D.B_HEAD])
			face.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.43 * u), p[HEAD]))
			return {"a": p[NECK].lerp(p[HEAD], 0.66), "b": p[HEAD], "lo": 1.0, "hi": 1.0, "flesh": face}
		return {"a": p[HIP].lerp(p[NECK], 0.30), "b": p[HIP].lerp(p[NECK], 0.72), "lo": 1.0, "hi": 1.0, "flesh": _flesh(foe, TRUNK)}
	if zone in ["leg", "legs"]:
		if guard == "check" and not bool(cue.get("hit", false)):
			# A canela que checa ainda está subindo: quem chuta pisa para onde ela vai estar, e só no fim olha onde ela está.
			var knee := p[KN + front]
			var ankle := p[AN + front]
			var flesh := _flesh(foe, [Body3D.side_bone(front, Body3D.P_SHIN)])
			var plan := _raised(foe, u)
			if not plan.is_empty():
				var seen := smoothstep(-0.10, -0.012, b.t)
				knee = plan[0].lerp(knee, seen)
				ankle = plan[1].lerp(ankle, seen)
				if seen < 0.7:
					flesh = [_bone(knee, ankle, Apart.volumes_of(foe).leg[3] * 1.06)]
			return {"a": knee.lerp(ankle, 0.12), "b": knee.lerp(ankle, 0.62), "lo": 0.62, "hi": 0.98, "flesh": flesh,
				"stop": _flesh(foe, LEGS + [Body3D.B_PELVIS])}
		if k.begins_with("chute_panturrilha"):
			return {"a": p[KN + front].lerp(p[AN + front], 0.62), "b": p[KN + front].lerp(p[AN + front], 0.22), "lo": 0.66, "hi": 1.06, "flesh": _flesh(foe, [Body3D.side_bone(front, Body3D.P_SHIN)])}
		return {"a": p[KN + front].lerp(p[HP + front], 0.14), "b": p[KN + front].lerp(p[HP + front], 0.62), "lo": 0.58, "hi": 1.04,
			"flesh": _flesh(foe, [Body3D.side_bone(front, Body3D.P_THIGH), Body3D.side_bone(front, Body3D.P_SHIN)]),
			"stop": _flesh(foe, LEGS + [Body3D.B_PELVIS])}
	if zone in ["head", "body"] and guard in ["block", "cover", "shell", "guard"] and not bool(cue.get("hit", false)):
		var s := _near_arm(b, p)
		var arm := [_bone(p[EL + s], p[WR + s].lerp(p[EL + s], -0.35), Apart.volumes_of(foe).arm[3] * 1.05)]
		if zone == "body":
			return {"a": p[EL + s], "b": p[EL + s].lerp(p[WR + s], 0.7), "lo": 0.60, "hi": 1.05, "flesh": arm}
		return {"a": p[EL + s].lerp(p[WR + s], 0.62), "b": p[EL + s].lerp(p[WR + s], 1.15), "lo": 0.72, "hi": 1.18, "flesh": arm}
	if zone == "body":
		# A canela procura a costela por baixo do cotovelo, e não o braço.
		var elbow := p[EL + _near_arm(b, p)].y - 0.30 * u
		var top := clampf((elbow - p[HIP].y) / maxf(0.5 * u, p[NECK].y - p[HIP].y), 0.34, 0.66)
		return {"a": p[HIP].lerp(p[NECK], minf(0.34, top - 0.08)), "b": p[HIP].lerp(p[NECK], top), "lo": 0.60, "hi": 1.06, "flesh": _flesh(foe, TRUNK)}
	return {"a": p[NECK].lerp(p[HEAD], 0.55), "b": p[HEAD] + Vector3.UP * 0.1 * u, "lo": 0.80, "hi": 1.22, "flesh": _flesh(foe, [Body3D.B_HEAD])}


const TRUNK: Array[int] = [Body3D.B_PELVIS, Human3D.B_WAIST, Human3D.B_SPINE, Body3D.B_CHEST]
## Onde vão estar, no contato, o joelho e o tornozelo da perna que sobe para checar. Vazio se a defesa não é a gravada.
func _raised(foe: Dictionary, u: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var c := _now[figs.find(foe)] if figs.size() == 2 and figs.find(foe) >= 0 else null
	if c == null or c.guard != "checa" or c.leave >= 0.0:
		return out
	var m := build_of(foe.rig, foe.body, foe.spots[0], u)
	var at := stack(sample(c.low, float(c.low.hit), c.flip), m, c.stand, c.spot, Basis(Vector3.UP, c.turn)).at
	out.append(at[KN + c.swing])
	out.append(at[AN + c.swing])
	return out


const ARMS: Array[int] = [Body3D.B_SIDE + Body3D.P_UARM, Body3D.B_SIDE + Body3D.P_FARM, Body3D.B_SIDE + 5 + Body3D.P_UARM, Body3D.B_SIDE + 5 + Body3D.P_FARM]
const LEGS: Array[int] = [Body3D.B_SIDE + Body3D.P_THIGH, Body3D.B_SIDE + Body3D.P_SHIN, Body3D.B_SIDE + 5 + Body3D.P_THIGH, Body3D.B_SIDE + 5 + Body3D.P_SHIN]


## A pele medida no corpo do outro, no lugar em que está agora: [parte, do mundo para o eixo dela].
static func _flesh(foe: Dictionary, bones: Array) -> Array:
	var hide: RefCounted = Apart.volumes_of(foe).hide
	var out := []
	for bone: int in bones:
		var part: Array = hide.at(foe, bone)
		if not part.is_empty():
			out.append(part)
	return out


## O corpo inteiro de quem escapou, com as luvas: nada da perna que passa no vazio pode encostar nele.
static func _whole(foe: Dictionary, u: float) -> Array:
	var out := _flesh(foe, [Body3D.B_HEAD] + TRUNK + LEGS)
	var p: PackedVector3Array = foe.spots[0]
	for s in 2:
		var way := p[EL + s].direction_to(p[WR + s])
		out.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.30 * u), p[WR + s] + way * 0.18 * u))
	return out


## Um membro como elipsoide comprido de raio `r`.
static func _bone(a: Vector3, b: Vector3, r: float) -> Transform3D:
	var y := (b - a) * 0.62
	var x := y.cross(Vector3.RIGHT if absf(y.normalized().x) < 0.7 else Vector3.BACK).normalized()
	return Transform3D(Basis(x * r, y, x.cross(y.normalized()) * r), (a + b) * 0.5)


## Quanto a perna (os pontos `leg`, com os raios `thick`) precisa recuar no rumo `way` para só encostar na pele. Negativo é o
## vão que ainda falta para ela encostar; menos infinito, o caminho dela não passa pelo corpo.
static func _clear(flesh: Array, leg: PackedVector3Array, thick: PackedFloat32Array, way: Vector3) -> float:
	return _touch(flesh, leg, thick, way).x


## O mesmo, com o número do ponto da perna que chega primeiro em `y`.
static func _touch(flesh: Array, leg: PackedVector3Array, thick: PackedFloat32Array, way: Vector3) -> Vector2:
	var far := -INF
	var first := 0
	for some: Variant in flesh:
		if some is Array:
			var part: RefCounted = some[0]
			var here: Transform3D = some[1]
			# A malha em repouso e o palco não têm a mesma régua.
			var ruler := here.basis.y.length()
			var go := here.basis * way
			for n in leg.size():
				var deep: float = part.clear(here * leg[n], thick[n] * ruler, go)
				if deep > far:
					far = deep
					first = n
			continue
		var t: Transform3D = some
		for n in leg.size():
			var wide := Transform3D(Basis(t.basis.x * (1.0 + thick[n] / t.basis.x.length()), t.basis.y * (1.0 + thick[n] / t.basis.y.length()),
				t.basis.z * (1.0 + thick[n] / t.basis.z.length())), t.origin).affine_inverse()
			var a := wide.basis * way
			var c := wide * leg[n]
			var half := a.dot(c)
			var root := half * half - a.length_squared() * (c.length_squared() - 1.0)
			if root > 0.0 and (sqrt(root) - half) / a.length_squared() > far:
				far = (sqrt(root) - half) / a.length_squared()
				first = n
	return Vector2(far, first)


## Da junta à pele da canela de quem bate no ponto `k`, do lado que olha para `way`: na frente é osso, atrás e por fora é a
## panturrilha, três vezes mais grossa. Na malha o lado gravado é o direito, com a frente em x e o lado de fora em z.
func _shin_girth(i: int, s: int, k: float, u: float, p: PackedVector3Array, way: Vector3) -> float:
	if figs.size() != 2 or way == Vector3.ZERO:
		return maxf(_limb_girth(i, k, u), 0.175 * u)
	var bone := Body3D.side_bone(s, Body3D.P_SHIN)
	var mine: Array = (Apart.volumes_of(figs[i]).hide as RefCounted).at(figs[i], bone)
	if mine.is_empty():
		return maxf(_limb_girth(i, k, u), 0.175 * u)
	var part: RefCounted = mine[0]
	var j: Dictionary = (figs[i].body as Human3D).joint_pos
	var down := p[KN + s].direction_to(p[AN + s])
	var front := (p[TO + s] - p[AN + s]).slide(down).normalized()
	var outer := down.cross(front) * (1.0 if s == 0 else -1.0)
	var at: Vector3 = (part.back as Transform3D) * (j["l-knee"] as Vector3).lerp(j["l-ankle"], k)
	var side: Vector3 = (part.back as Transform3D).basis * (Vector3(1, 0, 0) * way.dot(front) + Vector3(0, 0, 1) * way.dot(outer))
	return float(part.radius(at + side.normalized() * 0.1)) / (mine[1] as Transform3D).basis.y.length()


## Raio da canela de quem bate no ponto `k` dela (0 é o joelho, 1 o tornozelo).
func _limb_girth(i: int, k: float, u: float) -> float:
	if figs.size() != 2:
		return 0.17 * u
	var leg: PackedFloat32Array = Apart.volumes_of(figs[i]).leg
	return lerpf(leg[3], leg[4], clampf((k - 0.33) / 0.33, 0.0, 1.0)) if k < 0.66 else lerpf(leg[4], leg[5], clampf((k - 0.66) / 0.29, 0.0, 1.0))


## O braço do outro que fica do lado por onde a perna chega.
static func _near_arm(b: Blow, p: PackedVector3Array) -> int:
	var right := Basis(Vector3.UP, b.turn) * Vector3.BACK * (1.0 if b.swing == 0 else -1.0)
	return 0 if (p[SH] - p[SH + 1]).dot(right) > 0.0 else 1


## Onde o pé de apoio pisa, para onde o corpo vira, que ponto da canela bate e o que falta a perna corrigir no ar. A conta é
## feita na pose do contato e refeita a cada quadro: o outro também anda.
func _solve(i: int, b: Blow, m: Build, mark: Dictionary, cue: Dictionary, foe: Dictionary, dt: float) -> void:
	if mark.is_empty():
		return
	if b.wide:
		# Quem erra chutou onde o outro estava.
		if b.ghost.is_empty() or b.t < -0.20:
			b.ghost = mark
		mark = b.ghost.duplicate()
		# A ponta do pé passa rente: por dentro de onde o alvo estava se ele saiu, ou um palmo antes se ele nem se mexeu.
		if b.kind != "frontal":
			mark.lo = 1.30
			mark.hi = 1.30
		if String(cue.get("defense", "")) == "":
			mark.miss = 0.55 * m.u
		if b.sweep.is_empty() or absf(b.sweep_mix - b.air_mix) > 0.04:
			b.sweep_mix = b.air_mix
			b.sweep.clear()
			for d: float in SWEEP:
				b.sweep.append(stack(_posture(b, b.late + d), m, b.stand, Vector3.ZERO, Basis.IDENTITY).at)
	if b.tall == Vector2.ZERO and not b.high.is_empty():
		b.tall = _ends(b.low, b.high, b, m)
		b.air_tall = _ends(b.air_low, b.air_high, b, m)
		var level := (mark.a as Vector3).lerp(mark.b, 0.5).y
		b.mix = clampf((level - b.tall.x) / maxf(0.1, b.tall.y - b.tall.x), 0.0, 1.0)
		b.air_mix = clampf((level - b.air_tall.x) / maxf(0.1, b.air_tall.y - b.air_tall.x), 0.0, 1.0)
	if b.kind == "frontal" and not b.met:
		# A sola entra e empurra. De longe ela encosta com a perna quase esticada. O acerto vem antes da conta, que assim vale para a
		# pose que vai para a tela.
		b.late = clampf(b.late + clampf(b.lack, -0.10, 0.10) * 0.5, _stretch(b) * 0.8, 0.046 if b.snap else 0.060)
	var hit := stack(_posture(b, b.late), m, b.stand, Vector3.ZERO, Basis.IDENTITY).at
	var prior := stack(_posture(b, b.late - 0.03), m, b.stand, Vector3.ZERO, Basis.IDENTITY).at
	# Longe do contato a conta chega devagar; perto dele a perna acompanha o alvo sem atraso.
	# Depois dele o corpo de quem bateu segue a sua inércia, e não o do outro, que já está indo embora.
	var keen := 30.0 + 260.0 * smoothstep(-0.12, -0.02, b.t) * (1.0 - smoothstep(-0.005, 0.012, b.t))
	var plant := _plant_end(b)
	var free := _tape_time(b, b.t) < plant and not b.fixed
	if not free:
		b.fixed = true
	var to := Vector3.ZERO
	var way := Vector3.RIGHT
	if b.kind != "frontal":
		# A canela é um cilindro: ela toca de lado, na normal dela, mesmo quando o joelho ainda está esticando.
		var shin := _flat(hit[AN + b.swing] - hit[KN + b.swing]).normalized()
		way = Vector3(shin.z, 0.0, -shin.x)
		# O chute redondo varre para o lado da outra perna; o gancho girado vem de volta.
		if (way.z if b.swing == 0 else -way.z) > 0.0 if b.kind == "circular" else way.dot(_edge(hit, b.swing, 0.85) - _edge(prior, b.swing, 0.85)) < 0.0:
			way = -way
	var hip := hit[HP + b.swing]
	var lo := float(mark.lo)
	var hi := float(mark.hi)
	# A parte que ele quer acertar: o terço de baixo da canela. Mais perto ou mais longe só quando o passo não dá conta.
	var best := clampf(0.86 if b.zone != "head" else 0.98, lo, hi)
	b.frac = clampf(b.frac, lo, hi)
	var along := Vector3.RIGHT
	var bent := b.aim if b.solved else Quaternion.IDENTITY
	var most := 0.80 if b.zone in ["leg", "legs"] else 0.55
	var k := Vector3.ZERO
	var need := 0.0
	for n in 4:
		k = _edge(hit, b.swing, b.frac)
		var spin := Basis(Vector3.UP, b.turn)
		var s := clampf((k.y - (mark.a as Vector3).y) / _safe((mark.b as Vector3).y - (mark.a as Vector3).y), 0.0, 1.0)
		to = (mark.a as Vector3).lerp(mark.b, s)
		# A perna inteira, do joelho à ponta do pé e já na inclinação em que chega, só encosta na pele deste corpo: recua até
		# nenhum ponto dela estar dentro.
		var leg := Basis(bent) * spin
		# Mais que a grossura de uma coxa já é outra parte do corpo atravessada no caminho, e não a pele.
		to -= spin * way * (clampf(_clear(mark.flesh, _blade(hit, b, leg, to - leg * k), _edge_girth(i, b, m.u, hit, way), -(spin * way)), 0.0, 1.05 * m.u) + float(mark.get("miss", 0.0)) + 0.01 * m.u)
		var gap := _flat(to - b.spot)
		var d := gap.length()
		if d < 0.05 * m.u:
			break
		along = gap / d
		if b.wide and b.kind != "frontal":
			if n == 0:
				var short := _pass_by(i, b, m, _whole(foe, m.u), hit, k, to, spin, bent, along)
				b.short = lerpf(b.short, short, 1.0 - exp(-dt * 24.0)) if b.solved else short
			to -= along * b.short
			d = maxf(0.05 * m.u, d - b.short)
		if free:
			var step := b.spot + along * _short(hip, _edge(hit, b.swing, best), Vector3(d, to.y, 0.0)) - b.from
			var back := step.dot(along)
			# Perto demais para a altura do alvo ele recua um palmo enquanto levanta a perna; sem espaço, o joelho bate dobrado.
			var room := (0.38 if b.kind == "frontal" else 0.24) if b.zone == "head" else (0.30 if String(cue.get("defense", "")) == "check" else 0.15)
			if back < -room * m.leg:
				step -= along * (back + room * m.leg)
			# Quem erra não persegue: o passo é o do golpe, e a perna passa pela frente.
			# Com a perna da frente o apoio é o pé de trás, que primeiro junta no da frente.
			# Com tempo e com o outro longe, ele entra no chute com um passo inteiro.
			var stride := lerpf(0.52, 0.80, smoothstep(0.24, 0.34, -b.born))
			b.spot = b.from + step.limit_length(((0.60 if b.wide else 0.85) if b.lead else (0.34 if b.wide else stride)) * m.leg)
			gap = _flat(to - b.spot)
			d = gap.length()
		b.frac = _reach_at(hit, b.swing, hip, Vector3(d, to.y, 0.0), best, lo, hi)
		k = _edge(hit, b.swing, b.frac)
		need = _short(hip, k, Vector3(d, to.y, 0.0))
		b.turn = atan2(-gap.z, gap.x) - atan2(-k.z, k.x)
		spin = Basis(Vector3.UP, b.turn)
		var at := spin * hip + along * clampf(need, -0.14 * m.leg, 0.24 * m.leg)
		bent = _swing_to(spin * (k - hip), to - b.spot - at, most)
	if not b.high.is_empty() and b.tall.y > b.tall.x and b.air_tall.y > b.air_tall.x:
		var off := to.y - k.y
		var rate := dt * 5.0 if b.solved else 1.0
		b.mix = move_toward(b.mix, clampf(b.mix + off / (b.tall.y - b.tall.x), 0.0, 1.0), rate)
		b.air_mix = move_toward(b.air_mix, clampf(b.air_mix + off / (b.air_tall.y - b.air_tall.x), 0.0, 1.0), rate)
	var spin := Basis(Vector3.UP, b.turn)
	var push := along * clampf(need, -0.14 * m.leg, (0.05 if b.wide else 0.24) * m.leg)
	b.lack = need / m.leg
	b.push = push if not b.solved else b.push.lerp(push, 1.0 - exp(-dt * keen))
	var q := _swing_to(spin * (k - hip), to - b.spot - spin * hip - b.push, most)
	b.aim = q if not b.solved else b.aim.slerp(q, 1.0 - exp(-dt * (keen + 10.0)))
	b.way = spin * way
	b.solved = true


## Em que instantes em volta do contato a perna que erra é conferida contra o corpo de quem escapou, em segundos.
const SWEEP: Array[float] = [-0.045, -0.01, 0.025, 0.065, 0.11]


## Quanto a perna que passa no vazio precisa recuar para nenhum ponto dela, do joelho aos dedos, encostar no corpo `flesh` em
## nenhum instante da varredura. Com o ponto `k` da pose do contato em `to`.
func _pass_by(i: int, b: Blow, m: Build, flesh: Array, hit: PackedVector3Array, k: Vector3, to: Vector3, spin: Basis, bent: Quaternion, along: Vector3) -> float:
	var hip := hit[HP + b.swing]
	var leg := Basis(bent) * spin
	var hung := to - leg * (k - hip)
	var need := 0.0
	for p in b.sweep:
		var at := p[HP + b.swing]
		var girth := _edge_girth(i, b, m.u, p, Vector3.ZERO)
		for n in girth.size():
			girth[n] += MISS * m.u
		need = maxf(need, _clear(flesh, _blade(p, b, leg, hung + spin * (at - hip) - leg * at), girth, -along))
	return minf(need, 1.9 * m.u)


## A folga que sobra entre a perna e o corpo de quem escapou, em U: uns quatro centímetros.
const MISS := 0.19


## Quanto depois da marca do escudo a sola do chute de frente encosta, em segundos. No peito ela chega com o joelho ainda dobrado e
## empurra; no rosto a perna já está quase esticada.
static func _stretch(b: Blow) -> float:
	return 0.034 if b.snap else 0.018


## O giro no quadril que leva a perna da direção `from` para `to`, até `most` radianos.
static func _swing_to(from: Vector3, to: Vector3, most: float) -> Quaternion:
	var angle := from.angle_to(to)
	return Quaternion(from.cross(to).normalized(), minf(angle, most)) if angle > 0.0005 and angle < 3.1 else Quaternion.IDENTITY


## A que altura passa a canela no mais baixo e no mais alto dos dois chutes gravados, com os ossos deste atleta.
static func _ends(low: Dictionary, high: Dictionary, b: Blow, m: Build) -> Vector2:
	var ends := Vector2.ZERO
	for n in 2:
		var c := low if n == 0 else high
		ends[n] = _edge(stack(sample(c, float(c.hit), b.flip), m, b.stand, Vector3.ZERO, Basis.IDENTITY).at, b.swing, 0.9).y
	return ends


static func _safe(v: float) -> float:
	return v if absf(v) > 0.001 else 0.001


## O ponto da canela que chega a `to` sem o quadril sair do lugar; `best` quando ele serve.
static func _reach_at(p: PackedVector3Array, s: int, hip: Vector3, to: Vector3, best: float, lo: float, hi: float) -> float:
	if hi - lo < 0.001:
		return lo
	var off := _short(hip, _edge(p, s, best), to)
	if absf(off) < 0.02:
		return best
	var a := best if off > 0.0 else lo
	var c := hi if off > 0.0 else best
	for n in 7:
		var mid := (a + c) * 0.5
		if _short(hip, _edge(p, s, mid), to) > 0.0:
			a = mid
		else:
			c = mid
	return (a + c) * 0.5


## Quanto o quadril `hip` ainda precisa andar para a perna, girando nele, pôr o ponto `k` em `to`. Os três saem da bola do pé
## de apoio; `to` está na linha do alvo (x é a distância). Chute mais baixo que o gravado alcança menos longe.
static func _short(hip: Vector3, k: Vector3, to: Vector3) -> float:
	var front := _flat(k).normalized()
	var off := k - hip
	# No plano de quem olha de cima, `front` é a linha do alvo: sobra o que não está nela.
	var across := Vector3(0.0, to.y - hip.y, 0.0) - (_flat(hip) - front * front.dot(hip))
	var ahead := to.x - front.dot(hip)
	return ahead - sqrt(maxf(0.0, off.length_squared() - across.length_squared()))


## Quando o pé de apoio acaba de pisar, no relógio da gravação.
static func _plant_end(b: Blow) -> float:
	return clampf(0.15 - b.lead_in, -0.24, -0.09)


func _shape(i: int, b: Blow, m: Build, goal: PackedVector3Array, line: Array, foe: Dictionary) -> Dictionary:
	var tau := _tape_time(b, b.shown)
	var spin := Basis(Vector3.UP, b.turn)
	# O passo do pé de apoio.
	var t0 := -b.lead_in
	var s := smoothstep(t0, _plant_end(b), tau)
	var ball := b.from.lerp(b.spot, s)
	var walk := b.from.distance_to(b.spot)
	ball.y = lerpf(maxf(0.0, b.hold[b.stand].y), 0.0, s) + sin(PI * s) * minf(0.16 * m.u, maxf(0.0, walk - 0.06 * m.u) * 0.30)
	var body := stack(_posture(b, tau), m, b.stand, ball, spin)
	var at := body.at
	var other := b.swing
	# Para onde o joelho de apoio aponta na gravação. Medido depois de o quadril andar, ele ficava para trás da perna e ela dobrava
	# ao contrário na volta do chute.
	var knee_way := at[KN + b.stand] - (at[HP + b.stand] + at[AN + b.stand]) * 0.5
	# O quadril vai além do apoio o que falta para alcançar. Na volta ele já procura o lugar onde a luta tem este atleta.
	var carry := b.push * smoothstep(-0.26, -0.03, tau) * (1.0 - smoothstep(0.06, 0.34, tau))
	var land := b.lands()
	var mine := solo[i] and homes[i].size() == LooseBody.COUNT
	var keep := homes[i] if mine else goal
	var away := _flat(keep[HIP] - at[HIP]).limit_length(0.62 * m.leg)
	var near := _flat(ball - at[HIP])
	if mine:
		# O corpo volta para cima dos próprios pés: entre o de apoio e o lugar em que o outro vai pisar. Quem se acerta com isso é a
		# luta (`on_feet_3d.gd`), e não a bacia, que chegava meia perna à frente dos dois.
		away = near + (_landing(b, m, ball) - ball) * 0.44
		away += (_flat(keep[HIP] - at[HIP]) - away).limit_length(0.10 * m.leg)
	else:
		away = near + (away - near).limit_length(0.52 * m.leg)
	b.away = b.away.lerp(away, 1.0 - exp(-b.dt * 14.0)) if b.away.is_finite() else away
	carry += b.away * smoothstep(0.10, maxf(0.24, land), tau)
	for n in LooseBody.COUNT:
		if n not in [KN + b.stand, AN + b.stand, TO + b.stand]:
			at[n] += carry
	# A perna corrige os últimos centímetros girando no quadril.
	var fix := Quaternion.IDENTITY.slerp(b.aim, smoothstep(-0.20, 0.0, tau) * (1.0 - smoothstep(0.05, 0.28, tau)))
	for n: int in [KN, AN, TO]:
		at[n + other] = at[HP + other] + fix * (at[n + other] - at[HP + other])
	_recoil(b, at, spin, land)
	if b.kind == "circular":
		_point_foot(b, at, tau)
	# Antes de sair o pé que chuta é da lona, e na volta ele pisa onde a perna gravada o deixa.
	var rise := b.lift_off() - 0.03 if b.guard == "" else b.born
	var off := smoothstep(rise, rise + 0.12, tau)
	# A luta dá à volta menos tempo do que a gravação leva: o pé desce no tempo dela, e o tronco acaba de voltar no dele.
	var down := maxf(smoothstep(land - 0.20, land - 0.03, tau), smoothstep(b.rest - 0.17, b.rest * 0.97, b.t) if is_finite(b.rest) else 0.0)
	if down < 0.6:
		# De volta à base de onde saiu: atrás do apoio no chute da perna de trás, à frente dele no da perna da frente.
		var place := _flat(at[TO + other]).lerp(_landing(b, m, ball), (0.92 if mine else 0.8) if b.kind != "giratorio" else 0.0)
		# Nunca mais longe do quadril do que a perna alcança.
		var under := _flat(at[HP + other])
		b.home = under + (place - under).limit_length((0.60 if mine else 0.44) * m.leg)
	var out := LooseBody.blend(goal, at, b.w)
	b.gap = maxf(goal[HEAD].distance_to(at[HEAD]), maxf(goal[WR].distance_to(at[WR]), goal[WR + 1].distance_to(at[WR + 1]))) / m.u
	var hip_up := (line[0] as Vector3).normalized().slerp(body.pel, b.w)
	var chest_up := (line[1] as Vector3).normalized().slerp(body.che, b.w)
	var toes: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var soles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	toes[b.stand] = ball
	soles[b.stand] = b.sole[b.stand].slerp((at[AN + b.stand] - at[TO + b.stand]).normalized(), smoothstep(0.0, 1.0, minf(1.0, s * 1.2)))
	var swing_sole := (at[AN + other] - at[TO + other]).normalized()
	toes[other] = b.hold[other].lerp(at[TO + other], off).lerp(b.home, down)
	soles[other] = b.sole[other].slerp(swing_sole, off).slerp(b.sole[other], down)
	if b.leave >= 0.0:
		for n in 2:
			toes[n] = goal[TO + n].lerp(toes[n], b.w)
			soles[n] = (goal[AN + n] - goal[TO + n]).normalized().slerp(soles[n], b.w)
	soles[b.stand] = _pivot(b, soles[b.stand], spin, tau)
	_sink(out, toes, soles, m, other, down * b.w)
	_sink(out, toes, soles, m, b.stand)
	for n in 2:
		_stand_on(out, n, toes[n], soles[n], m, (knee_way * b.w + _knee_way(goal, n) * (1.0 - b.w)) if n == b.stand else Vector3.ZERO)
	_arms(b, m, keep, out, spin, tau)
	var rib := LooseBody._basis(out[NECK] - out[HIP], out[SH] - out[SH + 1]).transposed()
	for n in 2:
		Biomech.socket(rib, out, n, b.w)
	if b.leave < 0.0:
		_stop_at_skin(i, b, m, out)
	if b.wide and off > 0.5 and down < 0.9 and foe.get("spots", []).size() == 3:
		_keep_off(i, b, m, out, foe)
	b.hold_now = [out[TO], out[TO + 1]]
	b.loose_feet[b.stand] = s > 0.0 and s < 1.0 and walk > 0.05 * m.u
	# Ele também sai quando o corpo já foi longe demais para a perna alcançar onde ele estava.
	b.loose_feet[other] = off > 0.0 and down < 1.0 or b.leave < 0.0 and down < 1.0 and out[TO + other].distance_to(toes[other]) > 0.01 * m.u
	var sight: Vector3 = body.look
	var spots: Array = foe.get("spots", [])
	if spots.size() == 3 and b.kind != "giratorio":
		sight = out[HEAD].direction_to(spots[0][HEAD])
	return {"points": out, "roll": 0.0, "gaze": sight * b.w, "spine": [hip_up, chest_up], "palms": Vector3(0.06, 0.06, b.w), "w": b.w, "air": float(line[2])}


## Onde o pé que chutou pisa na volta: na base de onde ele saiu, medida do pé de apoio.
static func _landing(b: Blow, m: Build, ball: Vector3) -> Vector3:
	return _flat(ball) + _flat(b.hold[b.swing] - b.from).limit_length(0.62 * m.leg)


static func _knee_way(p: PackedVector3Array, s: int) -> Vector3:
	return p[KN + s] - (p[HP + s] + p[AN + s]) * 0.5


## O pé de apoio gira na bola do pé. No contato do chute rodado o calcanhar já está virado para o alvo, que é o que solta o
## quadril, sem passar do que um quadril aguenta nem girar mais depressa do que um pé gira na lona.
const TURN_MAX := deg_to_rad(930.0)
const PIVOT := {"leg": Vector2(93.0, 103.0), "legs": Vector2(93.0, 103.0), "body": Vector2(96.0, 127.0), "head": Vector2(116.0, 126.0),
	"frontal": Vector2(27.0, 48.0)}
static func _pivot(b: Blow, sole: Vector3, spin: Basis, tau: float) -> Vector3:
	var ahead := -_flat(sole)
	if b.kind == "giratorio" or ahead.length() < 0.03:
		return sole
	var side := -1.0 if b.stand == 0 else 1.0
	var was := spin.x.signed_angle_to(ahead, Vector3.UP) * side
	var want := was
	if b.guard == "":
		# Quanto mais alto o chute rodado, mais o calcanhar vira para o alvo. No de frente o pé abre menos da metade disso.
		var span: Vector2 = (PIVOT.frontal if b.kind == "frontal" else PIVOT.get(b.zone, PIVOT.body)) * (PI / 180.0)
		# A abertura é em relação à linha da luta; a perna pode estar indo buscar um alvo ao lado dela.
		span += Vector2.ONE * clampf(spin.x.signed_angle_to(Vector3.RIGHT * b.dir, Vector3.UP) * side, -0.45, 0.45)
		want = clampf(was, span.x * smoothstep(-0.20, -0.02, tau) * (1.0 - smoothstep(0.12, 0.44, tau)) - PI * (1.0 - b.w), span.y)
	b.open = move_toward(b.open, want, TURN_MAX * b.dt) if is_finite(b.open) else was
	return sole.rotated(Vector3.UP, (b.open - was) * side)


## No chute de canela o pé vai esticado, na linha dela. Alguns dos gravados contra o escudo levavam o pé dobrado, e contra outra canela
## quem batia primeiro era o pé.
static func _point_foot(b: Blow, at: PackedVector3Array, tau: float) -> void:
	var k := smoothstep(-0.20, -0.05, tau) * (1.0 - smoothstep(0.10, 0.26, tau))
	if k <= 0.001:
		return
	var shin := at[KN + b.swing].direction_to(at[AN + b.swing])
	var foot := at[TO + b.swing] - at[AN + b.swing]
	var open := shin.angle_to(foot)
	var want := clampf(open, FOOT_LINE.x, FOOT_LINE.y)
	if absf(want - open) > 0.001 and open > 0.01:
		at[TO + b.swing] = at[AN + b.swing] + foot.rotated(shin.cross(foot).normalized(), (want - open) * k)


## Do menor ao maior ângulo entre a canela e o pé esticado.
const FOOT_LINE := Vector2(0.31, 0.87)


## Num corpo a canela bate e volta: o joelho dobra já no ricochete e o pé desce antes do joelho. No treino, contra o escudo, a
## perna ficava esticada e dava para segurar.
static func _recoil(b: Blow, at: PackedVector3Array, spin: Basis, land: float) -> void:
	if b.guard != "" or b.kind == "giratorio" or b.t <= 0.0:
		return
	# Quando não acha nada ela ainda passa um instante, e aí o joelho dobra para o corpo acabar o giro.
	var k := smoothstep(0.005 + 0.02 * b.loose, 0.105, b.t) * (1.0 - smoothstep(0.20, maxf(0.30, land), b.t)) * (1.0 - 0.12 * b.loose)
	if k <= 0.001:
		return
	var knee := at[KN + b.swing]
	var shin := at[AN + b.swing] - knee
	var fold := (Vector3.DOWN - spin.x * 0.30).normalized()
	var turn := Quaternion.IDENTITY.slerp(_swing_to(shin, fold, 1.75), 0.80 * k)
	for n: int in [AN, TO]:
		at[n + b.swing] = knee + turn * (at[n + b.swing] - knee)


## Os braços do chute. A mão do apoio cuida do queixo enquanto a outra desce e vai para trás, no contrapeso da perna; no chute de
## frente as duas ficam na guarda. Quem vem do karatê e do taekwondo guarda mais do gesto gravado.
func _arms(b: Blow, m: Build, goal: PackedVector3Array, p: PackedVector3Array, spin: Basis, tau: float) -> void:
	_guard_hand(b, m, goal, p, b.stand, {"frontal": 0.92, "giratorio": 0.55}.get(b.kind, 0.80) * b.w)
	if b.kind == "frontal":
		_guard_hand(b, m, goal, p, b.swing, 0.85 * b.w)
		return
	if b.kind != "circular":
		return
	var s := b.swing
	# Fora do balanço a mão volta para a guarda da luta, e não para a do treino.
	_guard_hand(b, m, goal, p, s, 0.85 * b.w * smoothstep(0.08, 0.46, tau))
	# O braço do lado que chuta desce e vai para trás rente às costelas. Quase todos os gravados já fazem isso, no peito que cai para o
	# outro lado: só ganha o balanço quem chutou com a mão parada na guarda.
	var k := smoothstep(-0.20, -0.02, tau) * (1.0 - smoothstep(0.08, 0.46, tau)) * b.w * b.school * _idle_arm(b)
	if k <= 0.001:
		return
	_mix_arm(p, s, SWUNG, k)


## O braço que equilibra o chute, no quadro do peito: rumo da mão, dobra e volta do cotovelo. Média dos gravados no contato.
const SWUNG := [Vector3(-0.43, -0.74, 0.52), 0.78, 0.0]


## Quanto a mão do lado que chuta ficou na guarda na gravação: 0 balançou, 1 não saiu do lugar.
static func _idle_arm(b: Blow) -> float:
	if is_nan(b.idle):
		var p := _posture(b, 0.0)
		var a := ARM_R if b.swing == 0 else ARM_L
		b.idle = smoothstep(1.05, 1.60, p[a + 1].angle_to(p[a + 2]))
	return b.idle


## Leva o braço `s` da pose `p` até `arm` (como em `Limbs.arm_of`), junta a junta.
static func _mix_arm(p: PackedVector3Array, s: int, arm: Array, k: float) -> void:
	var side := 1.0 if s == 0 else -1.0
	var rib := LooseBody.chest_of(p)
	var now := Limbs.arm_of(rib, p[SH + s], p[EL + s], p[WR + s], side)
	var put := Limbs.arm_at(rib, p[SH + s], Limbs.mix(now, arm, k), p[SH + s].distance_to(p[EL + s]), p[EL + s].distance_to(p[WR + s]), side)
	p[EL + s] = put[0]
	p[WR + s] = put[1]


## Leva a mão `s` para onde ela guarda o rosto na guarda deste atleta, com peso `keep`.
static func _guard_hand(_b: Blow, m: Build, goal: PackedVector3Array, p: PackedVector3Array, s: int, keep: float) -> void:
	if keep <= 0.001:
		return
	var rest := goal[WR + s] - goal[HEAD]
	rest.y = clampf(rest.y, -0.44 * m.u, 0.10 * m.u)
	# Ela não fica esquecida lá na frente: perto do rosto, a um antebraço dele no máximo.
	var far := rest.length() / m.u
	if far > 0.90:
		rest *= (1.04 - 0.14 * exp((0.90 - far) / 0.14)) / far
	var hand := p[HEAD] + rest
	var bend := goal[EL + s] - (goal[SH + s] + goal[WR + s]) * 0.5 + Vector3.DOWN * 0.25 * m.u
	var arm := Motion.solve(p[SH + s], (p[SH + s] + hand) * 0.5 + bend, hand, bend, p[SH + s].distance_to(p[EL + s]), p[EL + s].distance_to(p[WR + s]), 0.1, 1.0)
	_mix_arm(p, s, Limbs.arm_of(LooseBody.chest_of(p), p[SH + s], arm[0], arm[1], 1.0 if s == 0 else -1.0), minf(1.0, keep))


## No treino o escudo anda para trás com a canela. Num corpo ela para na pele: a perna abre no quadril, ou dobra no joelho no
## chute de frente, o que for preciso para não entrar. No contato ela também fecha o vão que a conta deixou.
func _stop_at_skin(i: int, b: Blow, m: Build, at: PackedVector3Array) -> void:
	if b.guard != "" or b.mark.is_empty() or b.t < -0.06 or b.t > 0.40 or b.loose > 0.98 or b.way == Vector3.ZERO:
		return
	# Na volta a perna desce na frente do corpo inteiro dele, e não só da parte que acertou.
	var flesh: Array = b.mark.get("stop", b.mark.flesh) if b.t < 0.01 or b.mark.get("rest", []).is_empty() else b.mark.rest
	var edge := _blade(at, b, Basis.IDENTITY, Vector3.ZERO)
	var touch := _touch(flesh, edge, _edge_girth(i, b, m.u, at, b.way), -b.way)
	var deep := touch.x
	if deep < 0.0:
		deep = maxf(deep, -0.34 * m.u) * smoothstep(-0.06, -0.01, b.t) * (1.0 - smoothstep(0.015, 0.05, b.t)) if deep > -1.2 * m.u and not b.wide else 0.0
	deep = minf(deep, 1.3 * m.u) * (1.0 - b.loose)
	if deep == 0.0:
		return
	var hip := at[HP + b.swing]
	if b.kind == "frontal":
		var ankle := at[AN + b.swing] - b.way * deep
		var toe := at[TO + b.swing] - at[AN + b.swing]
		var bend := at[KN + b.swing]
		var limb := Motion.solve(hip, bend, ankle, bend - (hip + at[AN + b.swing]) * 0.5, m.thigh, m.shin, 0.1, 1.0)
		at[KN + b.swing] = limb[0]
		at[AN + b.swing] = limb[1]
		at[TO + b.swing] = (limb[1] as Vector3) + toe
		return
	# Gira no quadril o ponto da perna que chega primeiro, e confere de novo: na volta do giro outro ponto pode chegar antes.
	for pass_by in 2:
		var tip := edge[int(touch.y)] - hip
		var turn := Quaternion(tip.normalized(), (tip - b.way * deep).normalized())
		for n: int in [KN, AN, TO]:
			at[n + b.swing] = hip + turn * (at[n + b.swing] - hip)
		if deep < 0.0 or pass_by == 1:
			break
		edge = _blade(at, b, Basis.IDENTITY, Vector3.ZERO)
		touch = _touch(flesh, edge, _edge_girth(i, b, m.u, at, b.way), -b.way)
		deep = minf(touch.x, 0.5 * m.u) * (1.0 - b.loose)
		if deep <= 0.01 * m.u:
			break


## O chute que errou não encosta em ninguém: o que o passo e a mira não resolveram o joelho resolve, dobrando.
func _keep_off(i: int, b: Blow, m: Build, at: PackedVector3Array, foe: Dictionary) -> void:
	var s := b.swing
	var along := _flat((foe.spots[0] as PackedVector3Array)[HIP] - at[HP + s]).normalized()
	var girth := _edge_girth(i, b, m.u, at, Vector3.ZERO)
	for n in girth.size():
		girth[n] += 0.5 * MISS * m.u
	var deep := minf(_clear(_whole(foe, m.u), _blade(at, b, Basis.IDENTITY, Vector3.ZERO), girth, -along), 1.5 * m.u)
	if deep <= 0.0:
		return
	var hip := at[HP + s]
	var toe := at[TO + s] - at[AN + s]
	var bend := at[KN + s]
	var limb := Motion.solve(hip, bend, at[AN + s] - along * deep, bend - (hip + at[AN + s]) * 0.5, m.thigh, m.shin, 0.1, 1.0)
	at[KN + s] = limb[0]
	at[AN + s] = limb[1]
	at[TO + s] = (limb[1] as Vector3) + toe


## Tampar e aparar: o tronco, a cabeça e os braços são os da gravação, a bacia anda o que andou nela e os pés seguem onde a
## luta os tem.
func _shape_cover(b: Blow, m: Build, goal: PackedVector3Array, line: Array, foe: Dictionary) -> Dictionary:
	var p := sample(b.low, float(b.low.hit) + b.shown * FPS, b.flip)
	var spin := Basis(Vector3.UP, b.turn)
	var shift := (spin * (p[BASE] - b.zero[BASE]) * m.leg).limit_length(0.24 * m.leg)
	var body := stack(p, m, -1, goal[HIP] + shift, spin)
	var out := LooseBody.blend(goal, body.at, b.w)
	var toes: Array[Vector3] = [goal[TO], goal[TO + 1]]
	var soles: Array[Vector3] = [goal[AN] - goal[TO], goal[AN + 1] - goal[TO + 1]]
	for n in 2:
		_sink(out, toes, soles, m, n)
	for n in 2:
		_stand_on(out, n, toes[n], soles[n], m)
	b.hold_now = [out[TO], out[TO + 1]]
	var sight := body.look
	var spots: Array = foe.get("spots", [])
	if spots.size() == 3:
		sight = (body.look + out[HEAD].direction_to(spots[0][HEAD])).normalized()
	return {"points": out, "roll": 0.0, "gaze": sight * b.w, "w": b.w, "air": float(line[2]), "palms": Vector3(0.04, 0.04, b.w),
		"spine": [(line[0] as Vector3).normalized().slerp(body.pel, b.w), (line[1] as Vector3).normalized().slerp(body.che, b.w)]}


## O corpo desce para a perna de apoio alcançar o pé, em vez de o pé sair do lugar.
static func _sink(p: PackedVector3Array, toes: Array[Vector3], soles: Array[Vector3], m: Build, stand: int, weight := 1.0) -> void:
	var ankle := toes[stand] + soles[stand].normalized() * m.foot
	var far := (p[HP + stand].distance_to(ankle) - 0.992 * m.leg) * weight
	if far <= 0.0:
		return
	var step := p[HP + stand].direction_to(ankle) * far
	for n in LooseBody.COUNT:
		p[n] += step


## Resolve a perna `s` para a ponta do pé ficar em `toe`, com o pé apontando por `sole` (da ponta ao tornozelo). `way` é para onde
## o joelho aponta; zero: para onde ele já está.
static func _stand_on(p: PackedVector3Array, s: int, toe: Vector3, sole: Vector3, m: Build, way := Vector3.ZERO) -> void:
	var ankle := toe + sole.normalized() * m.foot
	var bend := p[KN + s]
	var limb := Motion.solve(p[HP + s], bend, ankle, way if way != Vector3.ZERO else _knee_way(p, s), m.thigh, m.shin, 0.1, 1.0)
	p[KN + s] = limb[0]
	p[AN + s] = limb[1]
	p[TO + s] = (limb[1] as Vector3) - sole.normalized() * m.foot
