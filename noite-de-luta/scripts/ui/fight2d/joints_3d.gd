extends RefCounted
## O que o joelho, o tornozelo e a pele de um corpo fazem. Última conta da pose em pé, seja de quem for o corpo neste quadro
## (base, soco, chute, golpe desenhado, clinch):
##   - joelho que dobra para trás: ele só sai da frente da bacia o que um quadril gira;
##   - pé de curupira: a ponta do pé só sai da frente do joelho o que a canela e o tornozelo giram juntos. Com o pé na lona quem
##     se acerta é o joelho; só o que ele não alcança vira o pé, na bola dele;
##   - braço e perna que davam meia-volta em volta deles mesmos: quase esticado, o membro não diz para que lado dobra, e a malha
##     trocava de lado num quadro. Agora ela guarda o lado em que estava e gira na pressa de gente.
## Os limites saem dos atletas gravados (caratecas, boxeadores e lutadores, 19 mil quadros): o joelho fica entre 31 graus para
## dentro e 76 para fora da frente da bacia, e o pé entre 50 para dentro e 60 para fora do joelho, com a maior parte do tempo bem
## aquém disso. Prova: tools/juntas_probe.gd. Medida nas lutas gravadas: `tools/captura/laboratorio.py torto`.
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Limbs := preload("res://scripts/ui/fight2d/limbs_3d.gd")
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
const SH := LooseBody.SH
const EL := LooseBody.EL
const WR := LooseBody.WR

## Até onde, em graus: para dentro e para fora. De `EASY` em diante a junta resiste, e não passa do limite.
const KNEE := Vector2(36.0, 74.0)
const FOOT := Vector2(38.0, 48.0)
const EASY := 10.0
## Graus por segundo que a dobra do joelho gira em volta da perna e o pé em volta da canela. Nos gravados, 720 no mais depressa.
const KNEE_PACE := 860.0
const FOOT_PACE := 1000.0
## O cotovelo em volta da linha que vai do ombro ao punho, medido da descida natural dele (`Limbs.droop`). Nos gravados, de 49 para
## dentro a 51 graus para fora em 98% do tempo, e nunca além de 81.
const ELBOW := Vector2(70.0, 72.0)
const ELBOW_PACE := 900.0
## Graus por segundo que a malha de um braço ou de uma perna quase esticada rola em volta do osso.
const ROLL_PACE := 1080.0
## Com a perna dobrada menos que isto, em graus, ela ainda não diz para onde o joelho aponta.
const STRAIGHT := Vector2(7.0, 20.0)
## Quanto o pé costuma abrir em relação ao joelho, em graus: é dele que a perna esticada tira a frente.
const REST := 8.0


class Memory extends RefCounted:
	var knee := PackedFloat32Array([NAN, NAN])
	var foot := PackedFloat32Array([NAN, NAN])
	var elbow := PackedFloat32Array([NAN, NAN])
	var tick := -9


var _legs: Array[Memory] = [Memory.new(), Memory.new()]
## De cada atleta, a frente de cada osso de braço e de perna no último quadro e o rumo dele: [rumos, frentes, quadro].
var _rolls: Array = [[], []]


func clear() -> void:
	_legs = [Memory.new(), Memory.new()]
	_rolls = [[], []]


func drop(i: int) -> void:
	_legs[i] = Memory.new()


## A lona gira embaixo da dupla: tudo aqui é medido no próprio corpo, menos o rumo dos ossos.
func follow_mat(from: Vector2, to: Vector2) -> void:
	var spin := angle_difference(to.x, from.x)
	for i in 2:
		if (_rolls[i] as Array).size() != 3:
			continue
		for n in 2:
			var list: PackedVector3Array = _rolls[i][n]
			for k in list.size():
				list[k] = list[k].rotated(Vector3.UP, spin)
			_rolls[i][n] = list


## `v` com o fim amortecido: a partir de `EASY` antes de cada limite a junta resiste.
static func _within(v: float, room: Vector2) -> float:
	var most := room.y if v > 0.0 else room.x
	var far := absf(v)
	if far <= most - EASY:
		return v
	return signf(v) * (most - EASY * exp((most - EASY - far) / EASY))


## Entre as voltas do mesmo ângulo, a mais perto de `near`.
static func _close(v: float, near: float) -> float:
	return v if is_nan(near) else near + wrapf(v - near, -180.0, 180.0)


## As duas pernas de `p` no que um corpo faz. `up` é para onde sobe a bacia; `u` a unidade do corpo. Devolve para onde apontam
## os dois joelhos. `cut` quando o corpo apareceu de novo na tela: nada do quadro anterior vale.
func legs(i: int, p: PackedVector3Array, up: Vector3, u: float, dt: float, tick: int, cut := false) -> PackedVector3Array:
	var out := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var mem := _legs[i]
	if cut or mem.tick != tick - 1:
		mem = Memory.new()
		_legs[i] = mem
	mem.tick = tick
	var pelvis := LooseBody._basis(up, p[HP] - p[HP + 1])
	for s in 2:
		out[s] = _leg(mem, p, s, pelvis, u, dt)
	return out


static func _leg(mem: Memory, p: PackedVector3Array, s: int, pelvis: Basis, u: float, dt: float) -> Vector3:
	var out := 1.0 if s == 0 else -1.0
	var hip := p[HP + s]
	var thigh := p[KN + s] - hip
	var shin := p[AN + s] - p[KN + s]
	var a := thigh.length()
	var b := shin.length()
	if a < 0.01 or b < 0.01:
		return pelvis.x
	var flex := rad_to_deg((thigh / a).angle_to(shin / b))
	if flex > 156.0:
		# O calcanhar na coxa: a dobra não tem mais para onde girar.
		return (thigh / a - shin / b).normalized()
	# O eixo em volta do qual o joelho gira sem o quadril e o pé saírem do lugar.
	var line := p[AN + s] - hip
	var span := line.length()
	var axis := line / maxf(span, 0.001)
	var rest := Limbs.ahead(pelvis, axis)
	var foot := p[TO + s] - p[AN + s]
	var size := foot.length()
	var aim := foot.slide(axis)
	# O pé só diz para onde está virado quando não está na linha da perna.
	var shown := smoothstep(0.34, 0.60, aim.length() / maxf(size, 0.001))
	var planted := p[TO + s].y < 0.07 * u and p[AN + s].y < 0.52 * u
	var bend := (p[KN + s] - hip).slide(axis)
	var sure := smoothstep(STRAIGHT.x, STRAIGHT.y, flex)
	var toes := NAN
	if shown > 0.0:
		toes = _close(rad_to_deg(rest.signed_angle_to(aim, axis)) * out, mem.knee[s] + REST if not is_nan(mem.knee[s]) else REST)
	var was: float = mem.knee[s]
	var now := was if not is_nan(was) else REST
	if sure > 0.0 and bend.length() > 0.0005:
		var seen := _close(rad_to_deg(rest.signed_angle_to(bend, axis)) * out, was if not is_nan(was) else 20.0)
		now = lerpf(now, seen, sure)
	if sure < 1.0 and shown > 0.0:
		now = lerpf(now, toes - REST, (1.0 - sure) * shown * (1.0 if is_nan(was) else 1.0 - exp(-dt * 14.0)))
	var want := now
	if shown > 0.0 and planted:
		# O pé está na lona: o joelho vai para cima dele, até onde o quadril deixa.
		want = lerpf(want, clampf(want, toes - FOOT.y, toes + FOOT.x), shown)
	want = _within(want, KNEE)
	if not is_nan(was):
		want = move_toward(was, want, KNEE_PACE * dt)
	mem.knee[s] = want
	var way := rest.rotated(axis, deg_to_rad(want * out))
	if absf(want - now) > 0.4 and sure > 0.0 or sure < 1.0 and bend.length() > 0.001:
		var high := bend.length()
		p[KN + s] = hip + axis * (p[KN + s] - hip).dot(axis) + way * high
	if shown > 0.0:
		_ankle(mem, p, s, way, u, dt, shown, planted)
	else:
		mem.foot[s] = NAN
	return way


## Os dois braços de `p` no que um ombro faz, depois de `legs` no mesmo quadro. `chest`: a base do peito (frente, alto, direita).
## A mão e o ombro ficam onde estão; o cotovelo gira em volta da linha entre eles. Devolve para onde aponta cada cotovelo.
func arms(i: int, p: PackedVector3Array, chest: Basis, dt: float) -> PackedVector3Array:
	var out := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var mem := _legs[i]
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		var sh := p[SH + s]
		var line := p[WR + s] - sh
		var a := p[EL + s] - sh
		var b := p[WR + s] - p[EL + s]
		if line.length() < 0.01 or a.length() < 0.01 or b.length() < 0.01:
			mem.elbow[s] = NAN
			continue
		var axis := line.normalized()
		var rest := Limbs.droop(chest, axis, side)
		var bend := a.slide(axis)
		var flex := rad_to_deg(a.angle_to(b))
		var sure := smoothstep(STRAIGHT.x, STRAIGHT.y, flex)
		var was: float = mem.elbow[s]
		var now := was if not is_nan(was) else 0.0
		if sure > 0.0 and bend.length() > 0.0005:
			now = lerpf(now, _close(rad_to_deg(rest.signed_angle_to(bend, axis)) * side, now), sure)
		var want := _within(now, ELBOW)
		if not is_nan(was):
			want = move_toward(was, want, ELBOW_PACE * dt)
		mem.elbow[s] = want
		var way := rest.rotated(axis, deg_to_rad(want * side))
		out[s] = way
		if absf(want - now) > 0.4 or sure < 1.0:
			p[EL + s] = sh + axis * a.dot(axis) + way * bend.length()
	return out


## A frente da malha dos dois ossos de um braço ou de uma perna que vão de `a` por `b` até `c`, com a dobra apontando para `way`:
## as duas ficam no plano da dobradiça, por mais que o membro dobre.
static func hinge(a: Vector3, b: Vector3, c: Vector3, way: Vector3) -> PackedVector3Array:
	var pin := (c - a).cross(way)
	if pin.length_squared() < 0.0000001:
		return PackedVector3Array([way, way])
	pin = pin.normalized()
	return PackedVector3Array([pin.cross(a.direction_to(b)), pin.cross(b.direction_to(c))])


## As frentes `fronts` dos dois ossos de um membro que saiu de `had` para `has` (raiz, meio e ponta de cada um): a malha guarda a
## volta que tinha em relação à dobra. Quase esticado o membro não tem dobra, e ela vai pela menor volta do osso.
static func carried(fronts: Array[Vector3], had: PackedVector3Array, has: PackedVector3Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var pin0 := (had[2] - had[0]).cross(had[1] - had[0])
	var pin1 := (has[2] - has[0]).cross(has[1] - has[0])
	var flex := minf((had[1] - had[0]).angle_to(had[2] - had[1]), (has[1] - has[0]).angle_to(has[2] - has[1]))
	var sure := smoothstep(deg_to_rad(STRAIGHT.x), deg_to_rad(STRAIGHT.y), flex)
	for n in 2:
		var a := had[n].direction_to(had[n + 1])
		var b := has[n].direction_to(has[n + 1])
		var front := fronts[n].slide(a)
		var size := front.length()
		if size < 0.0001:
			out.append(fronts[n])
			continue
		var plain := Limbs.swing(a, b, front / size).slide(b)
		plain = plain.normalized() if plain.length() > 0.01 else b.cross(Vector3.BACK).normalized()
		if sure > 0.0:
			var x := pin0.slide(a).normalized()
			var hinged := pin1.slide(b).normalized().rotated(b, x.signed_angle_to(front, a))
			plain = plain.rotated(b, plain.signed_angle_to(hinged, b) * sure)
		out.append(plain * size)
	return out


## O pé em relação ao joelho que aponta para `way`.
static func _ankle(mem: Memory, p: PackedVector3Array, s: int, way: Vector3, u: float, dt: float, shown: float, planted: bool) -> void:
	var out := 1.0 if s == 0 else -1.0
	var shin := p[KN + s].direction_to(p[AN + s])
	var foot := p[TO + s] - p[AN + s]
	var aim := foot.slide(shin)
	var front := way.slide(shin)
	if aim.length() < 0.30 * foot.length() or front.length() < 0.15:
		mem.foot[s] = NAN
		return
	var was: float = mem.foot[s]
	var now := _close(rad_to_deg(front.signed_angle_to(aim, shin)) * out, was if not is_nan(was) else REST)
	var want := lerpf(now, _within(now, FOOT), shown)
	if not is_nan(was):
		want = move_toward(was, want, FOOT_PACE * dt) if absf(want - was) > FOOT_PACE * dt else want
	mem.foot[s] = want
	var turn := deg_to_rad((want - now) * out)
	if absf(turn) < 0.006:
		return
	if not planted:
		p[TO + s] = p[AN + s] + foot.rotated(shin, turn)
		return
	# Na lona o pé gira na bola: a ponta fica, o calcanhar anda e o joelho acompanha.
	var toe := p[TO + s]
	var ankle := toe - foot.rotated(Vector3.UP, turn * signf(-shin.y) if absf(shin.y) > 0.3 else turn)
	var hip := p[HP + s]
	var thigh := hip.distance_to(p[KN + s])
	var calf := p[KN + s].distance_to(p[AN + s])
	var line := ankle - hip
	var span := line.length()
	if span > (thigh + calf) * 0.9995:
		# A perna não alcança o calcanhar no lugar novo: ele fica no fim dela.
		ankle = hip + line / span * (thigh + calf) * 0.9995
		line = ankle - hip
		span = line.length()
	var axis := line / maxf(span, 0.001)
	var along := (span * span + thigh * thigh - calf * calf) / (2.0 * maxf(span, 0.001))
	var high := sqrt(maxf(0.0, thigh * thigh - along * along))
	var side := way.slide(axis)
	p[KN + s] = hip + axis * along + (side.normalized() if side.length() > 0.01 else way) * high
	p[AN + s] = ankle
	p[TO + s] = ankle + ankle.direction_to(toe) * foot.length()


## A malha dos braços e das pernas não dá meia-volta em volta do osso. `limbs` são os oito ossos na ordem da figura: [de, até,
## frente, grossura]. Devolve a frente de cada um, ou nada quando nenhum passou da pressa de gente.
func rolls(i: int, limbs: Array, dt: float, tick: int, cut := false) -> PackedVector3Array:
	var lines := PackedVector3Array()
	var fronts := PackedVector3Array()
	var changed := false
	var was: Array = _rolls[i]
	var fresh := not cut and was.size() == 3 and int(was[2]) == tick - 1
	var most := deg_to_rad(ROLL_PACE) * dt
	for n in limbs.size():
		var limb: Array = limbs[n]
		var line := (limb[0] as Vector3).direction_to(limb[1])
		var front := (limb[2] as Vector3).slide(line)
		front = front.normalized() if front.length_squared() > 0.000001 else line.cross(Vector3.BACK).normalized()
		if fresh:
			var before: Vector3 = Limbs.swing(was[0][n], line, was[1][n]).slide(line)
			if before.length_squared() > 0.01 and (was[0][n] as Vector3).dot(line) > -0.5:
				before = before.normalized()
				var turn := before.signed_angle_to(front, line)
				# Com a junta bem dobrada o osso de cima e o de baixo mostram a dobradiça: aí a malha fica com ela.
				var mate: Array = limbs[n + 1 if n % 2 == 0 else n - 1]
				var flex := line.angle_to((mate[0] as Vector3).direction_to(mate[1]))
				var give := most * (1.0 + 5.0 * smoothstep(0.55, 1.20, flex))
				if absf(turn) > give:
					front = before.rotated(line, signf(turn) * give)
					changed = true
		lines.append(line)
		fronts.append(front)
	_rolls[i] = [lines, fronts, tick]
	return fronts if changed else PackedVector3Array()
