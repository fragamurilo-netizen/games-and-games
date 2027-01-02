extends RefCounted
## O corpo de quem leva o golpe. A pose da luta (guarda, passada, chute, defesa) é o que o músculo procura; por cima dela o
## corpo é uma corrente de massas. O golpe empurra a parte que tocou, na direção em que a mão ou a canela vinha, e a vizinha
## vem atrás: o crânio gira antes do pescoço, o pescoço puxa o tronco, o tronco leva a bacia e a bacia pede o passo. No corpo
## o tronco fecha sobre o lado atingido e o cotovelo desce para ele. Na perna o joelho entra, o lado dela afunda e o pé sai
## do lugar. Nada disso escolhe resultado: a luta já decidiu, aqui se vê.
##
## Tudo é diferença em relação à pose. Sem golpe a diferença é zero e a pose passa intacta.
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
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

## As partes que se mexem. Até a bacia são giros (eixo vezes ângulo, no mundo); dali em diante, distância em U. Cada mão,
## joelho e pé ocupa dois lugares, direita e esquerda.
enum {SKULL, NAPE, TRUNK, RIBS, PELVIS, HIPS, BASE, HAND, KNEE = 9, SOLE = 11, PARTS = 13}
## Frequência (rad/s) e amortecimento enquanto a pancada leva a parte embora.
const GO: Array[Vector2] = [Vector2(17, 0.80), Vector2(13, 0.85), Vector2(8.5, 0.85), Vector2(10, 0.85), Vector2(10, 0.9), Vector2(7, 0.85),
	Vector2(3.4, 1.0), Vector2(15, 0.8), Vector2(15, 0.8), Vector2(12, 0.8), Vector2(12, 0.8), Vector2(9, 0.9), Vector2(9, 0.9)]
## Os mesmos dois números quando o músculo traz a parte de volta: mais devagar do que foi.
const COME: Array[Vector2] = [Vector2(10, 0.80), Vector2(8, 0.82), Vector2(5.6, 0.85), Vector2(5.2, 0.9), Vector2(6, 0.9), Vector2(5, 0.9),
	Vector2(2.0, 1.0), Vector2(8.5, 0.85), Vector2(8.5, 0.85), Vector2(8, 0.9), Vector2(8, 0.9), Vector2(8, 1.0), Vector2(8, 1.0)]
## Por quantos segundos o corpo segura a postura de defesa que a dor pediu.
const HOLD: Array[float] = [0.30, 0.34, 0.42, 0.46, 0.40, 0.40, 0.50, 0.42, 0.42, 0.40, 0.40, 0.30, 0.30]
## Até onde cada parte vai: o que passa disso a junta segura.
const MOST: Array[float] = [1.10, 0.86, 0.62, 0.62, 0.42, 1.05, 1.90, 1.25, 1.25, 0.75, 0.75, 1.30, 1.30]
const STEP := 1.0 / 180.0
const TOUCH := ["block", "check", "cover", "shell", "guard", "parry"]


## As diferenças de um atleta, com a velocidade de cada uma.
class Body extends RefCounted:
	var x := PackedVector3Array()
	var v := PackedVector3Array()
	## A postura que a dor pede: chega em um décimo de segundo e vai embora sozinha.
	var aim := PackedVector3Array()
	var held := PackedVector3Array()
	## O que a dor vai pedir daqui a pouco: [segundos, parte, postura]. O braço só fecha depois que a canela saiu dali.
	var later: Array = []
	var live := false
	var act := -1
	## Atordoado o músculo demora: 0 inteiro, 1 quase sem perna.
	var daze := 0.0
	var lift: Array[float] = [0.0, 0.0]
	var was: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	## Quanto a cabeça, o peito e a bacia saíram da pose no último quadro.
	var moved: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	## O último golpe: para onde ia no mundo, com que força, e quanto girou a cabeça (positivo é para a esquerda dele).
	var spin := Vector3.ZERO
	var power := 0.0
	var yaw := 0.0
	var since := -9.0

	func _init() -> void:
		x.resize(PARTS)
		v.resize(PARTS)
		aim.resize(PARTS)
		held.resize(PARTS)

	func push(part: int, by: Vector3) -> void:
		v[part] += by

	func ask(part: int, to: Vector3, wait := 0.0) -> void:
		if wait > 0.0:
			later.append([wait, part, to])
		else:
			held[part] += to


var _now: Array[Body] = [Body.new(), Body.new()]
var _clock := -1.0
var _step := 0.0


func clear() -> void:
	# O último golpe fica: a queda do nocaute começa um quadro depois de esta camada sair de cena.
	_now = [_fresh(_now[0]), _fresh(_now[1])]


static func _fresh(was: Body) -> Body:
	var b := Body.new()
	b.act = was.act
	b.spin = was.spin
	b.power = was.power
	b.yaw = was.yaw
	b.since = was.since
	return b


## Uma vez por quadro, com o relógio da luta: ele freia no impacto e na câmera lenta.
func tick(now: float, dt: float) -> void:
	_step = clampf(now - _clock, 0.0, dt) if _clock >= 0.0 and now >= _clock else dt
	_clock = now


## O corpo deixou de ser desta camada (queda, clinch, nocaute). O golpe que o derrubou já passou para lá pela velocidade.
func drop(i: int) -> void:
	if _now[i].live:
		_now[i] = _fresh(_now[i])


func busy(i: int) -> bool:
	return _now[i].live


## Quanto a cabeça (0), o peito (1) e a bacia (2) do atleta estão fora da pose, para quem mira neles.
func moved(i: int, part: int) -> Vector3:
	return _now[i].moved[part]


## Para onde o corpo foi levado: a passada pisa debaixo dele.
func base(i: int) -> Vector3:
	return _now[i].x[BASE]


## Quem bate se firma: do tranco que ainda balançava o corpo fica só a parte `left` (1 deixa tudo). O golpe sai de um corpo inteiro.
func brace(i: int, left: float) -> void:
	var b := _now[i]
	if not b.live or left >= 1.0:
		return
	for n in PARTS:
		b.x[n] *= left
		b.v[n] *= left
		b.aim[n] *= left
		b.held[n] *= left
	for n in 2:
		b.lift[n] *= left
		b.was[n] *= left


func hurry(i: int) -> float:
	return clampf(_now[i].v[BASE].length() * 0.5, 0.0, 1.0)


## O giro da cabeça e a queda lateral dela, para o nocaute que vier em seguida.
func twirl(i: int) -> Vector2:
	var b := _now[i]
	return Vector2(b.x[SKULL].y + b.x[NAPE].y, b.x[NAPE].x)


## O golpe que acabou de chegar, para a queda que vier dele: {way, power, yaw}. Vazio sem golpe.
func blow(i: int) -> Dictionary:
	var b := _now[i]
	return {"way": b.spin, "power": b.power, "yaw": b.yaw} if b.spin != Vector3.ZERO and absf(_clock - b.since) < 0.5 else {}


func follow_mat(from: Vector2, to: Vector2) -> void:
	var spin := angle_difference(to.x, from.x)
	for b: Body in _now:
		for n in PARTS:
			b.x[n] = b.x[n].rotated(Vector3.UP, spin)
			b.v[n] = b.v[n].rotated(Vector3.UP, spin)
			b.aim[n] = b.aim[n].rotated(Vector3.UP, spin)
			b.held[n] = b.held[n].rotated(Vector3.UP, spin)
		for n in 2:
			b.was[n] = b.was[n].rotated(Vector3.UP, spin)


## Com a base em pé mandando (`stand_3d.gd`), quem anda é ela: o empurrão que levaria a bacia e os pés sai daqui e vira passo lá.
## Devolve a velocidade da base e a de cada pé (direito e esquerdo), e quanto cada um já tinha andado, em U.
func shed(i: int) -> Array[Vector3]:
	var b := _now[i]
	var out: Array[Vector3] = [b.v[BASE], b.v[SOLE], b.v[SOLE + 1], b.x[BASE], b.x[SOLE], b.x[SOLE + 1]]
	for n: int in [BASE, SOLE, SOLE + 1]:
		b.v[n] = Vector3.ZERO
		b.x[n] = Vector3.ZERO
	b.lift = [0.0, 0.0]
	return out


## O corpo do atleta `i` neste quadro. `given` é o que o golpe de corpo inteiro devolveu (vazio na guarda), `goal` a pose sem
## ele, `line` para onde sobem a bacia e o peito nela e a respiração. Devolve `given` intacto quando nada o move.
func over(i: int, brain: FightStage2D, r: Rig2D, f: Dictionary, foe: Dictionary, given: Dictionary, goal: PackedVector3Array, line: Array, u: float,
		flow: RefCounted) -> Dictionary:
	var b := _now[i]
	var cue := brain.motion_cue()
	if String(cue.get("type", "")) == "golpe" and String(cue.get("pos", "")) == "solto" and b.act != brain._act_n \
			and bool(brain._act.get("hit", false)) and float(cue.p) >= float(cue.at):
		b.act = brain._act_n
		if int(cue.side) == 1 - i:
			var rocking := b.live
			_take(i, b, brain, cue, r, f, foe, given.points if given.has("points") else goal, u, flow)
			# No quadro do contato a pele ainda está onde a luva a encontrou. Na combinação, onde o golpe de antes a tinha deixado.
			return _shape(i, b, r, f, given, goal, line, u, flow) if rocking else given
	if not b.live:
		return given
	_advance(b, r, _step)
	if not b.live:
		return given
	return _shape(i, b, r, f, given, goal, line, u, flow)


## A força que chega ao corpo, de 0 a uns 1,6. Um direto limpo e forte vale 1.
static func _force(cue: Dictionary, r: Rig2D) -> float:
	var k := String(cue.k)
	var p := sqrt(clampf(float(cue.get("impulse", 0.49)), 0.0, 1.35)) * 1.11 * lerpf(0.77, 1.13, clampf(float(cue.get("quality", 0.65)), 0.0, 1.0))
	if k.begins_with("jab"):
		p *= 0.60
	match String(cue.get("impact_kind", "")):
		"glance":
			p *= 0.52
		"damped":
			p *= 0.74
	return p * (1.0 + 0.25 * r.winded) / clampf(r.inertia, 0.84, 1.22)


## De onde o golpe vem e para onde vai, no mundo. `s` é o membro que bate (0 o direito), `ahead` a frente de quem bate.
static func _line(k: String, s: int, ahead: Vector3, kick: bool) -> Vector3:
	var inward := ahead.cross(Vector3.UP) * (-1.0 if s == 0 else 1.0)
	if k.contains("backfist") or k == "cotovelada_giratoria" or k in FightStage2D.SPINS:
		inward = -inward
	if kick and FightStage2D._straight_kick(k):
		return (ahead + Vector3.UP * 0.06).normalized()
	if k.begins_with("joelhada"):
		return (ahead * 0.80 + Vector3.UP * 0.55 + inward * 0.12).normalized()
	if kick:
		return (inward * 0.94 + ahead * 0.30).normalized()
	if k.begins_with("uppercut") or k == "jab_ascendente":
		return (Vector3.UP * 0.80 + ahead * 0.52 + inward * 0.14).normalized()
	if k.begins_with("overhand"):
		return (ahead * 0.68 + inward * 0.44 - Vector3.UP * 0.48).normalized()
	if k.begins_with("gancho") or k.begins_with("cruzado") or k.begins_with("cotovelada") or k.contains("backfist"):
		return (inward * 0.88 + ahead * 0.44).normalized()
	return (ahead + inward * 0.20 - Vector3.UP * 0.02).normalized()


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## O golpe entra no corpo: aqui só nascem velocidades, e a posição vem com o tempo.
func _take(i: int, b: Body, brain: FightStage2D, cue: Dictionary, r: Rig2D, _f: Dictionary, foe: Dictionary, p: PackedVector3Array, u: float, flow: RefCounted) -> void:
	var landed := bool(cue.get("hit", false))
	var guard := String(cue.get("defense", ""))
	if not landed and guard not in TOUCH or float(cue.get("impulse", 0.49)) <= 0.0:
		return
	var spots: Array = foe.get("spots", [])
	if spots.size() != 3:
		return
	var him: PackedVector3Array = spots[0]
	var before: PackedVector3Array = spots[1]
	var k := String(cue.k)
	var code := String(cue.get("code", ""))
	var rig: Rig2D = foe.rig
	var limb := rig.lead() if code.begins_with("L") else rig.rear()
	var s := 0 if (limb == "n") == (rig.dir > 0.0) else 1
	var kick := code.ends_with("l") or k.begins_with("chute") or k.begins_with("pisao")
	var tip := (AN if kick else WR) + s
	if code.ends_with("e"):
		tip = EL + s
	elif k.begins_with("joelhada"):
		tip = KN + s
	var ahead := _flat(p[HIP] - him[HIP])
	ahead = ahead.normalized() if ahead.length() > 0.05 * u else Vector3(-r.dir, 0, 0)
	var way := _line(k, s, ahead, kick)
	var speed := him[tip] - before[tip]
	if flow != null and flow.way_of(1 - i) != Vector3.ZERO:
		way = flow.way_of(1 - i)
	elif speed.length() > 0.12 * u and speed.normalized().dot(way) > 0.25:
		# A mão diz a verdade sobre a própria linha.
		way = (way + speed.normalized() * 0.7).normalized()
	var level := _flat(way)
	var back := ahead
	var zone := String(cue.zone)
	var power := _force(cue, r)
	var at := him[tip] + way * 0.12 * u
	if not landed:
		_guarded(b, guard, zone, kick, way, power, p)
	elif zone == "head":
		_head(b, k, kick, way, back, at, power, p, u)
	elif zone == "body":
		_trunk(b, k, kick, way, back, at, power, p, u)
	else:
		var front := 0 if (r.lead() == "n") == (r.dir > 0.0) else 1
		_leg(b, front, k, way, back, power, p, u)
	if landed:
		# Quem está para cair perde a perna já nesta pancada.
		b.daze = clampf(b.daze + maxf(0.0, power - 0.95) * (0.7 if zone != "legs" and zone != "leg" else 0.2) + 0.35 * float(brain.rock[i]), 0.0, 1.0)
	if level.length() > 0.01:
		b.spin = way
	b.yaw = clampf(b.v[SKULL].y / 20.0, -1.0, 1.0) if landed else 0.0
	b.power = power
	b.since = _clock
	b.live = true


func _head(b: Body, k: String, kick: bool, way: Vector3, back: Vector3, at: Vector3, power: float, p: PackedVector3Array, u: float) -> void:
	var front := -back
	var level := _flat(way)
	# O crânio gira no topo da coluna, que fica atrás e abaixo do centro dele.
	var lever := ((at - p[HEAD]).limit_length(0.52 * u) / u + front * 0.26 + Vector3.UP * 0.06)
	# O contato é na face que o golpe encontra primeiro, nunca do lado de lá.
	lever -= way * maxf(0.0, lever.dot(way))
	var twist := lever.cross(way)
	var rising := k.begins_with("uppercut") or k == "jab_ascendente" or k.begins_with("joelhada")
	var gain := power * (1.40 if kick else 1.0)
	b.push(SKULL, twist * 37.0 * gain)
	b.push(NAPE, Vector3.UP.cross(way) * 18.5 * gain + Vector3.UP * twist.y * 7.0 * gain)
	if rising:
		# Queixo para o teto, e o corpo sobe um dedo com ele.
		b.push(SKULL, front.cross(Vector3.UP) * 12.0 * gain)
		# O soco sobe, mas a cabeça só tem para onde ir: para trás, com o peito abrindo.
		b.push(NAPE, Vector3.UP.cross(back) * 10.5 * gain)
		b.push(TRUNK, Vector3.UP.cross(back) * 3.4 * gain)
		b.push(HIPS, Vector3.UP * 0.45 * power)
	elif way.y < -0.3:
		b.push(HIPS, Vector3.DOWN * 1.5 * power)
	b.push(TRUNK, Vector3.UP.cross(level) * 3.2 * gain + Vector3.UP * twist.y * 5.2 * gain)
	b.push(PELVIS, Vector3.UP * twist.y * 2.4 * gain)
	b.push(HIPS, level * 1.9 * gain)
	b.push(BASE, level * 1.55 * pow(gain, 1.5))
	for s in 2:
		var out := (p[SH + s] - p[SH + 1 - s]).normalized()
		b.push(HAND + s, (Vector3.DOWN * 2.6 + level * 1.6 + out * 1.5) * gain)
	# O joelho cede um instante depois da cabeça: é a perna que perde o chão numa pancada de verdade.
	b.ask(HIPS, Vector3.DOWN * (1.2 if rising else 1.0) * clampf(power - 0.32, 0.0, 1.0), 0.04 if rising else 0.02)
	# Depois do estalo ele esconde o queixo e ergue as luvas.
	b.ask(NAPE, Vector3.UP.cross(front) * 0.13 * minf(power, 1.2))
	b.ask(RIBS, Vector3.UP.cross(front) * 0.10 * minf(power, 1.2))
	for s in 2:
		b.ask(HAND + s, Vector3.UP * 0.17 * minf(power, 1.1) - (p[WR + s] - p[HEAD]).slide(Vector3.UP).limit_length(0.5 * u) / u * 0.22 * minf(power, 1.1))


func _trunk(b: Body, k: String, kick: bool, way: Vector3, back: Vector3, at: Vector3, power: float, p: PackedVector3Array, u: float) -> void:
	var front := -back
	var level := _flat(way)
	var straight := level.normalized().dot(back)
	var gain := power * (1.22 if kick else 1.0)
	# O alto do corpo fica onde estava enquanto a bacia é levada: ele dobra por cima do golpe.
	var fold := level.cross(Vector3.UP)
	var shove := kick and FightStage2D._straight_kick(k)
	var spine := p[HIP].lerp(p[NECK], 0.55)
	var lever := _flat(at - spine).limit_length(0.8 * u) / u
	lever -= level * maxf(0.0, lever.dot(level))
	var yaw := clampf(lever.cross(way).y, -0.7, 0.7)
	var bend := (4.0 if shove else 5.0) * gain
	# Ele dobra em volta do ponto que apanhou: ali a pele acompanha o golpe, nunca vai contra ele. Quem foge é a bacia.
	var high := clampf((at.y - p[HIP].y) / u, 0.35, 1.5)
	b.push(TRUNK, fold * bend + Vector3.UP * yaw * 5.0 * gain)
	b.push(RIBS, fold * 7.0 * gain)
	b.push(PELVIS, -fold * 2.6 * gain + Vector3.UP * yaw * 2.0 * gain)
	b.push(HIPS, level * (bend * high + (2.6 if shove else 1.6) * gain) + Vector3.DOWN * 1.3 * power)
	b.push(BASE, level * (3.3 if shove else 1.75) * pow(gain, 1.4))
	b.push(NAPE, fold * 5.0 * gain)
	var hold := minf(power, 1.25)
	# Canela e pé levam mais de um décimo para sair de onde bateram. Só então o corpo fecha em cima da dor.
	var wait := 0.13 if kick else 0.03
	b.ask(TRUNK, Vector3.UP.cross(front) * 0.13 * hold, wait)
	b.ask(RIBS, fold * 0.20 * hold + Vector3.UP.cross(front) * 0.16 * hold, wait)
	b.ask(HIPS, Vector3.DOWN * (0.88 if kick else 0.37) * hold + level * 0.10 * hold, wait)
	for s in 2:
		var out := (p[SH + s] - p[SH + 1 - s]).normalized()
		# O lado atingido: é o cotovelo dele que desce para a costela.
		var near := clampf(0.35 - out.dot(level) * 0.95 * (1.0 - 0.6 * maxf(0.0, straight)), 0.0, 1.0)
		b.push(HAND + s, level * 2.2 * gain * near - Vector3.UP * 1.2 * gain * (1.0 - near) * (1.0 if kick else 2.0))
		b.ask(HAND + s, (Vector3.DOWN * 0.62 - out * 0.10 + front * 0.05) * hold * near, wait)


func _leg(b: Body, s: int, k: String, way: Vector3, back: Vector3, power: float, p: PackedVector3Array, u: float) -> void:
	var front := -back
	var level := _flat(way).normalized()
	var calf := k.contains("panturrilha")
	var other := _flat(p[TO + 1 - s] - p[TO + s]).limit_length(1.0 * u) / u
	var drop := front * (1.0 if s == 0 else -1.0)
	b.push(KNEE + s, level * (10.0 if calf else 14.0) * power)
	b.push(SOLE + s, level * (14.0 if calf else 9.0) * pow(power, 1.25))
	b.push(PELVIS, drop * 4.2 * power + Vector3.UP * level.cross(front).y * 1.8 * power)
	b.push(HIPS, level * 1.7 * power + Vector3.DOWN * (2.5 if calf else 3.2) * power)
	# O corpo de cima ainda não soube: ele tomba contra o chute.
	b.push(TRUNK, level.cross(Vector3.UP) * 2.9 * power)
	b.push(NAPE, level.cross(Vector3.UP) * 1.8 * power)
	b.push(BASE, level * 0.95 * pow(power, 1.4))
	# Meio segundo sem confiar nela: o peso vai para a outra.
	b.ask(HIPS, other * 0.20 * minf(power, 1.2) + Vector3.DOWN * 0.06 * power)
	b.ask(PELVIS, drop * 0.05 * power)
	for n in 2:
		b.push(HAND + n, Vector3.DOWN * 2.0 * power - level * 1.0 * power)


## O golpe que parou no braço, na canela ou na mão que desviou. A guarda é empurrada contra o corpo e o corpo acompanha.
func _guarded(b: Body, guard: String, zone: String, kick: bool, way: Vector3, power: float, p: PackedVector3Array) -> void:
	var level := _flat(way)
	if guard == "check":
		b.push(BASE, level * 0.8 * power)
		b.push(HIPS, level * 1.3 * power)
		b.push(TRUNK, level.cross(Vector3.UP) * 1.6 * power)
		return
	var gain := power * (0.40 if guard == "parry" else 1.0) * (1.25 if kick else 0.78)
	for s in 2:
		var out := (p[SH + s] - p[SH + 1 - s]).normalized()
		var near := clampf(0.55 - out.dot(level) * 0.9, 0.12, 1.0)
		b.push(HAND + s, way * 6.0 * gain * near)
	if guard == "parry":
		return
	var high := 1.0 if zone == "head" else 0.45
	b.push(TRUNK, Vector3.UP.cross(level) * 2.5 * gain * high + level.cross(Vector3.UP) * 1.6 * gain * (1.0 - high))
	b.push(NAPE, Vector3.UP.cross(level) * 5.4 * gain * high)
	b.push(SKULL, Vector3.UP.cross(level) * 2.0 * gain * high)
	b.push(HIPS, level * 1.8 * gain)
	b.push(BASE, level * 1.5 * pow(gain, 1.3))


func _advance(b: Body, r: Rig2D, dt: float) -> void:
	var tired := clampf(0.55 * float(r.winded) + 0.75 * b.daze, 0.0, 1.0)
	var tone := lerpf(1.0, 0.62, tired)
	var left := dt
	while left > 0.00001:
		var h := minf(left, STEP)
		left -= h
		for n in range(b.later.size() - 1, -1, -1):
			b.later[n][0] -= h
			if float(b.later[n][0]) <= 0.0:
				b.held[int(b.later[n][1])] += b.later[n][2] as Vector3
				b.later.remove_at(n)
		var felt := PackedVector3Array()
		felt.resize(PARTS)
		for n in PARTS:
			b.aim[n] = b.aim[n].lerp(b.held[n], 1.0 - exp(-h / 0.075))
			b.held[n] *= exp(-h / HOLD[n])
			var off := b.x[n] - b.aim[n]
			var way := GO[n] if off.dot(b.v[n]) > 0.0 else COME[n]
			var w := way.x * (tone if n < HAND else lerpf(1.0, tone, 0.5))
			felt[n] = -off * w * w - b.v[n] * 2.0 * way.y * w
		# O músculo que segura uma parte puxa a vizinha para o mesmo lado.
		felt[NAPE] -= felt[SKULL] * 0.06
		felt[TRUNK] -= felt[NAPE] * 0.075
		felt[PELVIS] -= felt[TRUNK] * 0.16
		for n in PARTS:
			b.v[n] += felt[n] * h
			b.x[n] += b.v[n] * h
			var far := b.x[n].length()
			if far > MOST[n]:
				var dir := b.x[n] / far
				b.x[n] = dir * MOST[n]
				b.v[n] -= dir * maxf(0.0, b.v[n].dot(dir))
		for s in 2:
			# O pé arrancado do lugar sai da lona; voltando, também.
			var quick := clampf(b.v[SOLE + s].length() * 0.045, 0.0, 0.34) * smoothstep(0.02, 0.10, b.x[SOLE + s].length())
			b.lift[s] = lerpf(b.lift[s], quick, 1.0 - exp(-h / 0.030))
		b.daze *= exp(-h / 0.9)
	var size := 0.0
	for n in PARTS:
		size = maxf(size, maxf(b.x[n].length_squared(), b.held[n].length_squared()) + b.v[n].length_squared() * 0.02)
	if size < 0.000016 and b.later.is_empty():
		var act := b.act
		b._init()
		b.live = false
		b.act = act
		b.x.fill(Vector3.ZERO)
		b.v.fill(Vector3.ZERO)
		b.aim.fill(Vector3.ZERO)
		b.held.fill(Vector3.ZERO)
		b.moved = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		b.was = [Vector3.ZERO, Vector3.ZERO]


static func _turn(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion(v / a, a) if a > 0.00001 else Quaternion.IDENTITY


func _shape(i: int, b: Body, r: Rig2D, f: Dictionary, given: Dictionary, plain: PackedVector3Array, line: Array, u: float, flow: RefCounted) -> Dictionary:
	var g: PackedVector3Array = given.points if given.has("points") else plain
	var ups: Array = given.spine if given.has("spine") else line
	var p := g.duplicate()
	var pelvis := _turn(b.x[PELVIS])
	var trunk := _turn(b.x[TRUNK])
	var ribs := _turn(b.x[RIBS]) * trunk
	var nape := _turn(b.x[NAPE]) * _turn(b.x[TRUNK] * 0.55 + b.x[RIBS] * 0.45)
	var skull := _turn(b.x[SKULL]) * nape
	p[HIP] = g[HIP] + (b.x[HIPS] + b.x[BASE]) * u
	p[NECK] = p[HIP] + trunk * (g[NECK] - g[HIP])
	p[HEAD] = p[NECK] + nape * (g[HEAD] - g[NECK])
	for s in 2:
		p[HP + s] = p[HIP] + pelvis * (g[HP + s] - g[HIP])
		p[SH + s] = p[NECK] + ribs * (g[SH + s] - g[NECK])
	_legs(b, r, p, g, u, flow.ram(i) if flow != null else Vector2(-1, 0))
	var motion: Motion = f.get("motion")
	for s in 2:
		var rest := p[NECK] + ribs * (g[WR + s] - g[NECK])
		# A mão tem peso: quando o peito é arrancado ela fica um instante para trás.
		var shift := rest - g[WR + s]
		b.x[HAND + s] -= ((shift - b.was[s]) / u).limit_length(0.5) * 0.62
		b.was[s] = shift
		var hand := rest + b.x[HAND + s].limit_length(MOST[HAND]) * u
		if motion != null and motion.part in ["a", "e"] and (0 if (motion.strike_side == "n") == (r.dir > 0.0) else 1) == s:
			# A mão que está batendo continua indo para onde mira.
			hand = hand.lerp(g[WR + s], smoothstep(0.15, 0.9, maxf(motion.travel, motion.contact)))
		var guide := ribs * (g[EL + s] - (g[SH + s] + g[WR + s]) * 0.5)
		var arm := Motion.solve(p[SH + s], p[SH + s] + ribs * (g[EL + s] - g[SH + s]), hand, guide, g[SH + s].distance_to(g[EL + s]), g[EL + s].distance_to(g[WR + s]), 0.1, 1.0)
		p[EL + s] = arm[0]
		p[WR + s] = arm[1]
	b.moved = [p[HEAD] - g[HEAD], p[NECK].lerp(p[HIP], 0.5) - g[NECK].lerp(g[HIP], 0.5), p[HIP] - g[HIP]]
	var out := given.duplicate()
	out.points = p
	out.spine = [pelvis * (ups[0] as Vector3), ribs * (ups[1] as Vector3)]
	if not given.has("points"):
		out.roll = 0.0
		out.gaze = Vector3.ZERO
		out.palms = Vector3.ZERO
		out.w = 0.0
		out.air = float(line[2])
	# No eixo vezes ângulo, para caber na fita.
	var q := skull if skull.w >= 0.0 else -skull
	out.turn = q.get_axis() * q.get_angle() if q.get_angle() > 0.0001 else Vector3.ZERO
	out.stem = g[HEAD] - g[NECK]
	return out


## As pernas seguram o que a pancada levou: o pé fica onde pisa e o joelho responde; se a bacia fugiu demais, o calcanhar sobe
## e só depois ela para.
static func _legs(b: Body, r: Rig2D, p: PackedVector3Array, g: PackedVector3Array, u: float, ram: Vector2) -> void:
	var thigh: Array[float] = [g[HP].distance_to(g[KN]), g[HP + 1].distance_to(g[KN + 1])]
	var shin: Array[float] = [g[KN].distance_to(g[AN]), g[KN + 1].distance_to(g[AN + 1])]
	var feet: Array[Vector3] = [g[AN], g[AN + 1]]
	var toes: Array[Vector3] = [g[TO], g[TO + 1]]
	var pull := Vector3.ZERO
	var loose: Array[float] = [0.0, 0.0]
	for s in 2:
		var shift := b.x[SOLE + s] * u
		shift.y = b.lift[s] * u
		loose[s] = smoothstep(0.35 * u, 1.1 * u, g[TO + s].y)
		if int(ram.x) == s:
			loose[s] *= 1.0 - ram.y
		shift = shift.lerp(p[HP + s] - g[HP + s], loose[s])
		feet[s] += shift
		toes[s] += shift
		if loose[s] > 0.5:
			continue
		var reach := (thigh[s] + shin[s]) * 0.994
		if p[HP + s].distance_to(feet[s]) > reach:
			var sole := (feet[s] - toes[s])
			var size := sole.length()
			if size > 0.05 * u and toes[s].y < 0.25 * u:
				var flat := _flat(sole)
				if flat.length_squared() > 0.0004:
					flat = flat.normalized()
					var low := asin(clampf(sole.y / size, 0.0, 1.0))
					for n in 6:
						low = minf(low + 0.17, 1.05)
						feet[s] = toes[s] + (flat * cos(low) + Vector3.UP * sin(low)) * size
						if p[HP + s].distance_to(feet[s]) <= reach:
							break
			var gap := p[HP + s].distance_to(feet[s]) - reach
			if gap > 0.0:
				pull += p[HP + s].direction_to(feet[s]) * gap
	if pull != Vector3.ZERO:
		pull = pull.limit_length(0.9 * u)
		for n: int in [HIP, NECK, HEAD, SH, SH + 1, HP, HP + 1]:
			p[n] += pull
	for s in 2:
		var mid := (g[HP + s] + g[AN + s]) * 0.5
		var guide := g[KN + s] - mid
		if guide.length() < 0.08 * u:
			guide = (g[TO + s] - g[AN + s]).normalized() * 0.08 * u
		guide += b.x[KNEE + s] * u
		var leg := Motion.solve(p[HP + s], p[HP + s] + g[KN + s] - g[HP + s], feet[s], guide, thigh[s], shin[s], 0.1, 1.0)
		p[KN + s] = leg[0]
		p[AN + s] = leg[1]
		p[TO + s] = toes[s] + (leg[1] as Vector3) - feet[s]
