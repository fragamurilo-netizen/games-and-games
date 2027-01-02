extends RefCounted
## Mecânica do corpo. Etapa de `Steady.settle`: recebe os 17 pontos que iriam para a tela e tira o que um corpo com
## peso, músculo e junta não faz.
##   - pé que patina: a bola do pé que está na lona fica presa no lugar em que pisou. Quando o corpo anda, o pé só vai
##     atrás com um passo, que sai da lona, avança e pousa (`Foot`);
##   - braço deslocado: o úmero gira e o ombro abre só até onde a junta deixa. A mão continua no alvo e quem sai do
##     lugar é o cotovelo, em volta da linha do ombro ao punho (`elbow`);
##   - corpo sem peso: o centro de massa volta para cima dos apoios quando ninguém está segurando o atleta (`balance`).
## Nada aqui sorteia nem consulta a luta: a mesma pose dá sempre a mesma correção, que vai na fita da reprise.
## Prova: tools/biomecanica_probe.gd.

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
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

## Até onde o úmero gira em volta dele mesmo a partir da dobra neutra (antebraço para a frente com o braço solto),
## em graus: para dentro e para fora.
const TURN_IN := 92.0
const TURN_OUT := 88.0
## Braço para trás das costas e cruzado na frente do peito: quanto da direção dele pode ir para cada lado.
const BEHIND := 0.80
const ACROSS := 0.74
const ABOVE := 0.84
## Até onde a cabeça vira em relação ao peito, em graus: a partir de `EASY` o pescoço resiste e não passa de `MOST`.
const NECK_EASY := 58.0
const NECK_MOST := 80.0

## Altura da ponta do pé, em U, abaixo da qual ele está na lona.
const GROUNDED := 0.075
## Quanto o corpo pode andar sobre o pé preso antes de o passo sair, em U (parado e no golpe ou na pegada).
const STRIDE := 0.30
const STRIDE_BUSY := 0.42
## Com o outro pé no ar o passo espera, até este limite.
const STRIDE_WAIT := 1.15
## No chute e na joelhada o outro pé não vai pousar: de longe, quem chuta salta com o pé de apoio para debaixo do corpo.
const STRIDE_KICK := 0.60
## Quanto o pé de apoio arrasta por segundo no golpe quando a perna não alcança mais onde ele está, em U.
const DRAG := 7.0
## Duração do passo curto e do longo, em segundos, e o comprimento do longo, em U.
const STEP_S := [0.15, 0.25]
const STEP_LONG := 2.6
## Altura do passo, em U: a parte fixa, quanto cresce com o comprimento e o máximo.
const RISE := [0.13, 0.11, 0.42]
## Quanto à frente do corpo o pé pousa, em segundos do andar dele, e o máximo em U.
const LEAD := 0.085
const LEAD_MAX := 0.75
## Segundos em que a sobra some quando o pé sai da lona pela pose do lance.
const FREE_FADE := 0.075


## Ligada por padrão. As provas que comparam o antes e o depois desligam.
static var on := OS.get_environment("CAGEPULSE_SEM_BIOMECANICA") == ""


## Massa de cada parte do corpo (de Leva, 1996), em fração do peso, com o ponto em que ela pesa.
static func mass_center(p: PackedVector3Array) -> Vector3:
	var c := (p[HIP] * 0.55 + p[NECK] * 0.45) * 0.435 + p[HEAD] * 0.069
	for s in 2:
		c += p[SH + s].lerp(p[EL + s], 0.577) * 0.027
		c += p[EL + s].lerp(p[WR + s], 0.457) * 0.016 + p[WR + s] * 0.006
		c += p[HP + s].lerp(p[KN + s], 0.410) * 0.142
		c += p[KN + s].lerp(p[AN + s], 0.446) * 0.043
		c += p[AN + s].lerp(p[TO + s], 0.40) * 0.014
	return c


## Quanto o braço passa do que a junta deixa, em radianos (0 = pose de gente). `inv`: a inversa da base do peito.
static func strain(inv: Basis, sh: Vector3, el: Vector3, wr: Vector3, side: float) -> float:
	var a := (inv * (el - sh)).normalized()
	var f := (inv * (wr - el)).normalized()
	a.z *= side
	f.z *= side
	var over := 0.0
	var flex := a.angle_to(f)
	if flex > 0.30 and a.y < 0.985:
		var axis := Vector3.DOWN.cross(a)
		var neutral := Vector3.RIGHT
		if axis.length_squared() > 0.000001:
			neutral = Vector3.RIGHT.rotated(axis.normalized(), Vector3.DOWN.angle_to(a))
		var turn := neutral.slide(a).signed_angle_to(f.slide(a), a)
		over = maxf(0.0, maxf(turn - deg_to_rad(TURN_IN), -turn - deg_to_rad(TURN_OUT)))
		# Quase esticado o giro do braço não aparece.
		over *= smoothstep(0.30, 0.60, flex)
	over += maxf(0.0, -a.x - (BEHIND if a.y < 0.2 else 0.42)) * 2.2
	over += maxf(0.0, -a.z - ACROSS) * 2.2
	# Braço a prumo por cima da cabeça: ninguém luta assim, e é onde o giro do úmero perde o sentido.
	over += maxf(0.0, a.y - ABOVE) * 2.0
	return over


## O braço que a gravação jogou para trás das costas ou atravessado no peito, de volta ao que o ombro deixa. O braço inteiro
## gira no ombro, sem mudar a dobra do cotovelo.
static func _eased(v: float, most: float) -> float:
	var easy := most - 0.24
	return v if v <= easy else easy + 0.24 * (1.0 - exp(-(v - easy) / 0.24))


static func socket(inv: Basis, p: PackedVector3Array, s: int, keep: float) -> void:
	var sh := p[SH + s]
	var side := 1.0 if s == 0 else -1.0
	var was := inv * (p[EL + s] - sh)
	var length := was.length()
	if keep <= 0.0 or length < 0.001:
		return
	var a := was / length
	var back := lerpf(0.80, 0.42, smoothstep(-0.45, 0.24, a.y))
	# Chega ao limite freando, e não batendo nele.
	var to := a
	to.x = -_eased(-a.x, back)
	# O que sai de trás ou do lado vai para as outras direções, para o braço continuar do mesmo tamanho.
	var rest := Vector2(a.y, a.z)
	rest *= sqrt(maxf(0.0, 1.0 - to.x * to.x)) / maxf(0.001, rest.length())
	to = Vector3(to.x, rest.x, -side * _eased(-side * rest.y, 0.76))
	if to.is_equal_approx(a):
		return
	rest = Vector2(to.x, to.y)
	rest *= sqrt(maxf(0.0, 1.0 - to.z * to.z)) / maxf(0.001, rest.length())
	to = Vector3(rest.x, rest.y, to.z).normalized()
	var swing := Quaternion(a, to) if a.dot(to) > -0.99 else Quaternion.IDENTITY
	swing = Quaternion.IDENTITY.slerp(swing, minf(1.0, keep))
	var out := inv.transposed()
	for n: int in [EL + s, WR + s]:
		p[n] = sh + out * (swing * (inv * (p[n] - sh)))


## A mão que a junta não alcança (atrás das costas, do outro lado do corpo) vem para a frente do peito até alcançar.
static func hand(inv: Basis, sh: Vector3, wr: Vector3, pole: Vector3, a: float, b: float, side: float, before: Vector3, mat: float, u: float) -> Vector3:
	var front := inv.transposed().x
	var out := inv.transposed().z * side
	for n in 7:
		var to := wr + (front + out * 0.35 * (1.0 if side * (inv * (wr - sh)).z < 0.0 else -0.2)) * 0.22 * u * float(n)
		var line := (to - sh).normalized()
		var d := clampf(sh.distance_to(to), absf(a - b) + 0.002, (a + b) * 0.998)
		var along := (d * d + a * a - b * b) / (2.0 * d)
		var high := sqrt(maxf(0.0, a * a - along * along))
		var way := elbow(inv, sh, to, pole, a, b, side, before, mat)
		way = way.slide(line).normalized()
		if strain(inv, sh, sh + line * along + way * high, sh + line * d, side) < 0.06:
			return to
	return wr


## Para onde o cotovelo tem de apontar, visto da linha do ombro ao punho, para o braço ser de gente. `pole`: para onde a
## pose o punha. Devolve o mesmo `pole` quando ele já serve; senão, o mais perto dele que serve. `mat`: a altura abaixo da
## qual o cotovelo entraria na lona.
static func elbow(inv: Basis, sh: Vector3, wr: Vector3, pole: Vector3, a: float, b: float, side: float, before: Vector3, mat := -INF) -> Vector3:
	var line := wr - sh
	var far := line.length()
	if far < 0.01 or pole == Vector3.ZERO:
		return pole
	line /= far
	var d := clampf(far, absf(a - b) + 0.002, (a + b) * 0.998)
	var along := (d * d + a * a - b * b) / (2.0 * d)
	var high := sqrt(maxf(0.0, a * a - along * along))
	if high < 0.12 * a:
		return pole
	var mid := sh + line * along
	var tip := sh + line * d
	var way := pole.slide(line).normalized()
	if strain(inv, sh, mid + way * high, tip, side) <= 0.0 and mid.y + way.y * high >= mat:
		return pole
	var kept := before.slide(line).normalized() if before != Vector3.ZERO else Vector3.ZERO
	var best := INF
	var pick := 0.0
	for n in range(-9, 10):
		var angle := float(n) * PI / 9.0
		var trial := way.rotated(line, angle)
		var cost := strain(inv, sh, mid + trial * high, tip, side) * 6.0 + absf(angle) * 0.45
		if mat > -INF:
			cost += maxf(0.0, mat - mid.y - trial.y * high) / a * 9.0
		if kept != Vector3.ZERO:
			cost += kept.angle_to(trial) * 0.30
		if cost < best:
			best = cost
			pick = angle
	# Afina: a borda do que a junta deixa fica entre a volta escolhida e a anterior.
	var step := PI / 18.0
	for n in 4:
		for turn: float in [pick - step, pick + step]:
			var trial := way.rotated(line, turn)
			var cost := strain(inv, sh, mid + trial * high, tip, side) * 6.0 + absf(turn) * 0.45
			if mat > -INF:
				cost += maxf(0.0, mat - mid.y - trial.y * high) / a * 9.0
			if kept != Vector3.ZERO:
				cost += kept.angle_to(trial) * 0.30
			if cost < best:
				best = cost
				pick = turn
		step *= 0.5
	return way.rotated(line, pick)


## Quanto a cintura dobra antes de a bacia ir junto, em graus: até o primeiro número ela dobra solta, e o segundo ela não
## passa. Para a frente, para trás (lombar arqueada), para o lado e torcida; a última linha é a torção no meio do golpe.
const WAIST_FLEX := [7.0, 17.0]
const WAIST_ARCH := [6.0, 15.0]
const WAIST_SIDE := [4.0, 11.0]
const WAIST_TWIST := [14.0, 32.0]
const WAIST_STRIKE := [22.0, 46.0]


static func _soft(v: float, room: Array) -> float:
	var easy := deg_to_rad(float(room[0]))
	if absf(v) <= easy:
		return v
	var span := deg_to_rad(float(room[1])) - easy
	return signf(v) * (easy + span * (1.0 - exp(-(absf(v) - easy) / span)))


## A bacia acompanha o tronco. Quem se inclina dobra no quadril, e não na cintura: a bacia parada embaixo de um tronco
## deitado e virado parecia quebrada e deixava o quadril empinado. `low` e `chest` têm a frente em X, o alto em Y;
## `trunk` vai da bacia ao pescoço; `hit` é quanto do golpe está em curso, de 0 a 1.
static func hips(low: Basis, chest: Basis, trunk: Vector3, hit: float) -> Basis:
	var out := low
	var flex := atan2(trunk.dot(out.x), trunk.dot(out.y))
	out = Basis(out.z, -(flex - _soft(flex, WAIST_FLEX if flex > 0.0 else WAIST_ARCH))) * out
	var side := atan2(trunk.dot(out.z), trunk.dot(out.y))
	out = Basis(out.x, side - _soft(side, WAIST_SIDE)) * out
	var way := chest.x.slide(out.y)
	if way.length_squared() > 0.09:
		var twist := out.x.signed_angle_to(way.normalized(), out.y)
		var room := [lerpf(WAIST_TWIST[0], WAIST_STRIKE[0], hit), lerpf(WAIST_TWIST[1], WAIST_STRIKE[1], hit)]
		out = Basis(out.y, twist - _soft(twist, room)) * out
	return out.orthonormalized()


## A cintura de quem está no chão ou caindo. A gravação diz onde estão quadris e ombros, mas com o corpo enrolado as
## marcas somam na cintura uma volta que é do quadril e das escápulas: o que passa do que ela deixa se divide entre os dois.
const LOIN_FLEX := [6.0, 13.0]
const LOIN_SIDE := [1.5, 5.0]
const LOIN_TWIST := [4.0, 9.0]


static func loin(low: Basis, chest: Basis) -> Array[Basis]:
	var pel := low
	var che := chest
	for turn in 2:
		var line := pel.y + che.y
		if line.length_squared() < 0.04:
			return [low, chest]
		line = line.normalized()
		var flex := atan2(line.dot(pel.x), line.dot(pel.y))
		var fix := flex - _soft(flex, LOIN_FLEX)
		var axis := pel.z
		pel = Basis(axis, -fix) * pel
		che = Basis(axis, fix) * che
		var side := atan2(line.dot(pel.z), line.dot(pel.y))
		fix = side - _soft(side, LOIN_SIDE)
		axis = pel.x
		pel = Basis(axis, fix) * pel
		che = Basis(axis, -fix) * che
		var a := pel.x.slide(line)
		var b := che.x.slide(line)
		if a.length_squared() > 0.04 and b.length_squared() > 0.04:
			var twist := a.normalized().signed_angle_to(b.normalized(), line)
			fix = (twist - _soft(twist, LOIN_TWIST)) * 0.5
			pel = Basis(line, fix) * pel
			che = Basis(line, -fix) * che
	return [pel.orthonormalized(), che.orthonormalized()]


## A cabeça que virou mais do que o pescoço deixa volta para o lado do peito. O golpe que gira o tronco leva o rosto
## junto em vez de o deixar olhando por cima do ombro. As duas bases têm a frente em X e o alto em Y.
static func nape(chest: Basis, skull: Basis) -> Basis:
	var ahead := chest.x.slide(skull.y)
	var turn := ahead.normalized().signed_angle_to(skull.x, skull.y) if ahead.length_squared() > 0.04 else 0.0
	var easy := deg_to_rad(NECK_EASY)
	var room := deg_to_rad(NECK_MOST - NECK_EASY)
	var out := skull
	if absf(turn) > easy:
		var most := easy + room * (1.0 - exp(-(absf(turn) - easy) / room))
		out = Basis(skull.y.normalized(), signf(turn) * (most - absf(turn))) * skull
	# Com a cabeça tombada a volta em torno dela não é a volta do pescoço: a mesma conta vale vista do peito.
	var way := out.x.slide(chest.y)
	if way.length_squared() > 0.04:
		turn = chest.x.signed_angle_to(way.normalized(), chest.y)
		if absf(turn) > easy:
			out = Basis(chest.y.normalized(), signf(turn) * (easy + room * (1.0 - exp(-(absf(turn) - easy) / room)) - absf(turn))) * out
	return out


## Um pé: preso na lona, no meio de um passo ou solto (chute, chão, queda).
class Foot extends RefCounted:
	enum {HELD, STEP, FREE}
	var mode := FREE
	## Onde a ponta do pé está na tela e a sobra dela em relação à pose do lance.
	var at := Vector3.ZERO
	var off := Vector3.ZERO
	var from := Vector3.ZERO
	var landing := Vector3.ZERO
	var t := 0.0
	var span := 0.2
	## O quanto o calcanhar sai da lona a mais neste quadro, de 0 a 1.
	var peel := 0.0
	var was := Vector3.ZERO
	## Quanto a base aberta demais traz este pé para perto da bacia (`steady_3d.gd`).
	var pull := Vector3.ZERO

	func start(raw: Vector3, down: bool) -> void:
		mode = HELD if down else FREE
		at = raw
		was = raw
		off = Vector3.ZERO
		pull = Vector3.ZERO
		peel = 0.0

	## A lona girou embaixo da dupla: o pé preso continua no mesmo ponto dela.
	func follow_mat(before: Vector2, after: Vector2) -> void:
		if mode == FREE:
			return
		at = FightStage2D.on_mat(at, before, after)
		from = FightStage2D.on_mat(from, before, after)
		was = FightStage2D.on_mat(was, before, after)
		if mode == STEP:
			landing = FightStage2D.on_mat(landing, before, after)

	## O que falta para o pé chegar aonde a pose o quer, no plano da lona.
	func owed(raw: Vector3) -> float:
		return Vector2(raw.x - at.x, raw.z - at.z).length()

	func lift() -> void:
		mode = STEP
		from = at
		t = 0.0

	## `ahead`: no salto do pé de apoio do chute o lance já sabe onde ele pousa, e mirar à frente do corpo o passava do lugar.
	func move(raw: Vector3, down: bool, dt: float, u: float, ahead := 1.0) -> Vector3:
		var pace := ((raw - was) / dt * Vector3(1, 0, 1)).limit_length(30.0 * u) * ahead
		was = raw
		if not down and mode != FREE:
			mode = FREE
			off = at - raw
			off.y = maxf(off.y, 0.0)
		if mode == FREE:
			off *= exp(-dt / FREE_FADE)
			peel = move_toward(peel, 0.0, dt * 9.0)
			if off.length() < 0.004 * u:
				off = Vector3.ZERO
			at = raw + off
			if down:
				mode = HELD
				at.y = raw.y
			return at
		if mode == STEP:
			if t == 0.0:
				landing = raw + (pace * LEAD).limit_length(LEAD_MAX * u)
				var gap := owed(landing)
				span = lerpf(float(STEP_S[0]), float(STEP_S[1]), clampf(gap / (STEP_LONG * u), 0.0, 1.0))
			# O destino ainda acompanha a passada no ar. Já perto da
			# lona, frear a ponta e aceitar o pouso evita o último tranco
			# quando o quadril muda de sentido ou engata outro golpe.
			var goal := raw + (pace * LEAD).limit_length(LEAD_MAX * u) * (1.0 - 0.5 * t)
			var free := 1.0 - smoothstep(0.62, 0.92, t)
			landing = landing.lerp(goal, free * (1.0 - exp(-dt / 0.038)))
			t = minf(1.0, t + dt / span)
			var long := Vector2(landing.x - from.x, landing.z - from.z).length() / u
			var w := t * t * t * (10.0 + t * (6.0 * t - 15.0))
			at = from.lerp(landing, w)
			at.y = raw.y + u * minf(float(RISE[0]) + float(RISE[1]) * long, float(RISE[2])) * pow(maxf(0.0, sin(PI * t)), 1.2)
			# O calcanhar sai primeiro e pousa por último.
			peel = sin(PI * clampf(t * 1.2, 0.0, 1.0)) * clampf(long * 0.8, 0.25, 1.0)
			if t >= 1.0:
				mode = HELD
				at.y = raw.y
				peel = 0.0
			return at
		at.y = raw.y
		peel = 0.0
		return at


## Os dois pés deste quadro. `raw`: a ponta de cada pé na pose do lance; `down`: se está na lona; `tight`: a distância
## do quadril ao tornozelo passa do comprimento da perna com o pé onde está; `busy`: golpe, pegada ou queda em curso;
## `firm`: o golpe está chegando ao alvo; `kick`: um dos pés está no alto batendo.
static func feet(pins: Array, raw: Array[Vector3], down: Array[bool], tight: Array[bool], busy: bool, firm: bool, dt: float, u: float, kick := false) -> Array[Vector3]:
	var limit := (STRIDE_BUSY if busy else STRIDE) * u
	# Só um pé sai por vez: o que está mais fora do lugar.
	var first := 0 if (pins[0] as Foot).owed(raw[0]) >= (pins[1] as Foot).owed(raw[1]) else 1
	for n in 2:
		var s := first if n == 0 else 1 - first
		var foot: Foot = pins[s]
		var other: Foot = pins[1 - s]
		if foot.mode != Foot.HELD or not down[s]:
			continue
		var owed := foot.owed(raw[s])
		var alone := other.mode == Foot.HELD
		if firm:
			# Na hora do impacto o pé de apoio não sai da lona: se a perna não alcança, a bola do pé arrasta o que falta.
			if tight[s] and owed > 0.02 * u:
				foot.at += Vector3(raw[s].x - foot.at.x, 0.0, raw[s].z - foot.at.z).limit_length(DRAG * u * dt)
			continue
		if owed > (limit if alone else (STRIDE_KICK if kick else STRIDE_WAIT) * u) or (tight[s] and owed > 0.10 * u):
			foot.lift()
	var out: Array[Vector3] = []
	for s in 2:
		var foot: Foot = pins[s]
		# O passo que o golpe pega no meio pousa mais cedo.
		# O pé que bate larga antes do contato o que ainda devia ao lugar de onde saiu: senão ele chega curto.
		var hurry := 2.4 if firm and (foot.mode == Foot.STEP or kick and foot.mode == Foot.FREE and not down[s]) else 1.0
		out.append(foot.move(raw[s], down[s], dt * hurry, u, 0.0 if kick else 1.0))
	return out


## Quanto a bacia tem de andar para o peso cair entre os dois pés, no plano da lona. `room`: até onde do meio da base
## (0) à ponta de um dos pés (1) o peso pode ir; `aside`: quanto pode sair da linha entre eles, em U.
static func balance(center: Vector3, a: Vector3, b: Vector3, room: float, aside: float) -> Vector3:
	var flat := Vector3(center.x, 0.0, center.z)
	var one := Vector3(a.x, 0.0, a.z)
	var line := Vector3(b.x, 0.0, b.z) - one
	var length := line.length()
	if length < 0.05:
		return Vector3.ZERO
	line /= length
	var k := (flat - one).dot(line) / length
	var want := clampf(k, 0.5 - 0.5 * room, 0.5 + 0.5 * room)
	var fix := line * (want - k) * length
	var off := (flat - one).slide(line)
	off.y = 0.0
	if off.length() > aside:
		fix -= off.normalized() * (off.length() - aside)
	return fix
