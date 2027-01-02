extends RefCounted
## O acabamento de toda cena de gente gravada (4.63), depois que cada uma montou a pose de todo mundo e antes da câmera.
##
## 1. Contato: corpo não entra em corpo, rosto não entra em rosto, braço passa por fora do tronco do outro, ninguém
##    atravessa a grade nem pisa em quem caiu. Quem está sentado ou no chão fica; quem está de pé cede.
## 2. Inércia: quando a pose pedida troca de lugar de um quadro para o outro (a emenda de duas tomadas, a mão que passa
##    do ombro de um para o do outro), o corpo sai de onde estava com a velocidade que tinha e chega no ritmo de gente,
##    dando os passos no caminho. Gravação que já é contínua passa intacta.
##
## No corte de câmera a conta recomeça. O que está na mão de alguém é posto em `late`, com a pose final.
## Só ao vivo: nada aqui entra na reprise nem gasta sorteio da luta.
const P := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Actor := preload("res://scripts/ui/fight2d/tv_actor_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const FLAT := Vector3(1, 0, 1)
## Unidades do palco por metro.
const M := ArenaBowl.METER

## Cápsulas: [de, até, raio, quanto cede] em alturas de cabeça do corpo, e o trecho que vale quando não é o osso inteiro:
## o tronco afina antes do pescoço, e é por ali que passa o braço de quem abraça.
const UPPER := [[P.HIP, P.NECK, 0.50, 0.13, 0.0, 0.86], [P.SH, P.SH + 1, 0.27, 0.12], [P.HEAD, P.HEAD, 0.41, 0.02]]
const LEGS := [[P.HP, P.KN, 0.26, 0.13], [P.HP + 1, P.KN + 1, 0.26, 0.13], [P.KN, P.AN, 0.16, 0.08], [P.KN + 1, P.AN + 1, 0.16, 0.08]]
const ARMS := [[P.SH, P.EL, 0.17, 0.14], [P.SH + 1, P.EL + 1, 0.17, 0.14], [P.EL, P.WR, 0.13, 0.10], [P.EL + 1, P.WR + 1, 0.13, 0.10]]
const TRUNK := [[P.HIP, P.NECK, 0.50, 0.05, 0.0, 0.76], [P.NECK, P.HEAD, 0.22, 0.05], [P.HEAD, P.HEAD, 0.41, 0.02]]

## Quanto cada parte acelera (por segundo ao quadrado) e a que velocidade ela paga um atraso.
const HIP_GRIP := 32.0 * M
const HIP_TOP := 1.25 * M
const FOOT_GRIP := 170.0 * M
const FOOT_TOP := 2.6 * M
const TRUNK_GRIP := 90.0
const TRUNK_TOP := 2.0
const HEAD_GRIP := 130.0
const HEAD_TOP := 3.6
const ARM_GRIP := 170.0
const ARM_TOP := 4.6
const TIP_GRIP := 300.0
const TIP_TOP := 9.0
const TURN_GRIP := 60.0
const TURN_TOP := 3.0


## Um lugar que corre atrás do que a cena pede sem dar salto.
class Point extends RefCounted:
	var at := Vector3.ZERO
	var off := Vector3.ZERO
	var _vel := Vector3.ZERO
	var _want := Vector3.ZERO
	var _raw := Vector3.ZERO
	var _pace := Vector3.ZERO
	var _drift := Vector3.ZERO
	var _age := 0

	## Só acompanha: a pose veio de fora e vai ao ar como está.
	func see(goal: Vector3, dt: float) -> void:
		if _age > 0 and dt > 0.0:
			_raw = (goal - at) / dt
			_vel = _raw
			_pace = _raw
		at = goal
		_want = goal
		off = Vector3.ZERO
		_drift = Vector3.ZERO
		_age += 1

	func go(goal: Vector3, dt: float, grip: float, top: float) -> Vector3:
		if _age < 2 or dt <= 0.0:
			see(goal, dt)
			return at
		var most := grip * dt * dt
		var raw := (goal - _want) / dt
		# O alvo que deu um salto não diz velocidade: vale a de antes até dois quadros concordarem.
		if (raw - _raw).length() * dt < most * 3.0:
			_pace = raw
		_raw = raw
		_want = goal
		var half := clampf(0.51 * off.length() / top, 0.045, 0.6)
		var y := 1.386 / half
		var e := exp(-y * dt)
		var j := _drift + off * y
		off = (off + j * dt) * e
		_drift = (_drift - j * y * dt) * e
		var next := goal + off
		var hop := next - (at + _vel * dt)
		if hop.length() > most:
			next = at + _vel * dt + hop.limit_length(most)
			off = next - goal
			_drift = (next - at) / dt - _pace
		_vel = (next - at) / dt
		at = next
		_age += 1
		return at


## O mesmo para uma direção: osso, olhar, linha dos ombros. O atraso é um giro.
class Turn extends RefCounted:
	var at := Vector3.RIGHT
	var off := Vector3.ZERO
	var _vel := Vector3.ZERO
	var _want := Vector3.RIGHT
	var _raw := Vector3.ZERO
	var _pace := Vector3.ZERO
	var _drift := Vector3.ZERO
	var _age := 0

	static func arc(a: Vector3, b: Vector3) -> Vector3:
		var c := a.cross(b)
		var s := c.length()
		var d := a.dot(b)
		if s < 0.0001:
			if d > 0.0:
				return Vector3.ZERO
			c = a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT)
			s = c.length()
			return c / s * PI
		return c / s * atan2(s, d)

	static func spin(v: Vector3, w: Vector3) -> Vector3:
		var a := w.length()
		return v.rotated(w / a, a) if a > 0.00001 else v

	func see(goal: Vector3, dt: float) -> void:
		if _age > 0 and dt > 0.0:
			_raw = arc(at, goal) / dt
			_vel = _raw
			_pace = _raw
		at = goal
		_want = goal
		off = Vector3.ZERO
		_drift = Vector3.ZERO
		_age += 1

	func go(goal: Vector3, dt: float, grip: float, top: float) -> Vector3:
		if _age < 2 or dt <= 0.0:
			see(goal, dt)
			return at
		var most := grip * dt * dt
		var raw := arc(_want, goal) / dt
		if (raw - _raw).length() * dt < most * 3.0:
			_pace = raw
		_raw = raw
		_want = goal
		var half := clampf(0.51 * off.length() / top, 0.045, 0.6)
		var y := 1.386 / half
		var e := exp(-y * dt)
		var j := _drift + off * y
		off = (off + j * dt) * e
		_drift = (_drift - j * y * dt) * e
		var next := spin(goal, off)
		var pred := spin(at, _vel * dt)
		var hop := arc(pred, next)
		if hop.length() > most:
			next = spin(pred, hop.limit_length(most))
			off = arc(goal, next)
			_drift = arc(at, next) / dt - _pace
		_vel = arc(at, next) / dt
		at = next.normalized()
		_age += 1
		return at


## O rastro de uma pessoa de um quadro para o outro.
class Trail extends RefCounted:
	var tick := -9
	var hip := Point.new()
	var yaw := Turn.new()
	var feet: Array[Point] = [Point.new(), Point.new()]
	var spine := Turn.new()
	var nape := Turn.new()
	var wide := Turn.new()
	var bowl := Turn.new()
	var arms: Array[Turn] = [Turn.new(), Turn.new(), Turn.new(), Turn.new()]
	var poles: Array[Turn] = [Turn.new(), Turn.new()]
	var toes: Array[Turn] = [Turn.new(), Turn.new()]
	var eyes := Turn.new()
	var crown := Turn.new()
	var palms := Vector2(0.4, 0.4)
	var lift := Vector2.ZERO
	var steps := RefSteps.new()
	var walks := false
	var root := Vector3.ZERO
	var settled := false


class Man extends RefCounted:
	var fig: Dictionary
	var r: Rig2D
	var u := 1.0
	var p := PackedVector3Array()
	var eyes := Vector3.RIGHT
	var crown := Vector3.UP
	var palms := Vector2(0.4, 0.4)
	var look: RefCounted
	var floor_y := 0.0
	## 0 = não sai do lugar; 1 = cede tudo.
	var free := 0.0
	var posed := false
	var shift := Vector3.ZERO
	var moved := false


## O lugar da pose de quem não veio de cena nenhuma, só do palco.
class Stance extends RefCounted:
	var p := PackedVector3Array()
	var eyes := Vector3.RIGHT
	var crown := Vector3.UP
	var palms := Vector2(0.4, 0.4)
	var rests: Array[Dictionary] = []
	var touch := [Vector3.ZERO, Vector3.ZERO]


var v: FightView3D
## Quem a cena quer que não ceda (0) ou ceda tudo (1), por boneco. Negativo: fica exatamente como a cena pôs, mãos
## inclusive (a câmera está nos olhos dessa pessoa, ou a mão dela segue o dedo de quem joga). Vale até a próxima cena.
var hold := {}
var _posed := {}
var _trails := {}
var _cue := ""
var _late: Array[Callable] = []
var _tick := 0


func _init(view: FightView3D) -> void:
	v = view


## A cena entregou a pose de alguém: `p` já está no mundo.
func take(fig: Dictionary, look: RefCounted, p: PackedVector3Array, floor_y: float) -> void:
	_posed[fig.rig] = [fig, look, p, floor_y]


## Microfone, garrafa, papeleta: postos depois que as mãos chegaram ao lugar final.
func late(job: Callable) -> void:
	_late.append(job)


func _run_late() -> void:
	var jobs := _late
	_late = []
	for job in jobs:
		job.call()


func clear() -> void:
	_trails.clear()
	_posed.clear()
	hold.clear()
	_cue = ""


## Um quadro em que o palco manda: guarda onde cada um está, para a cena seguinte sair daí. Quem está em `eased` e de pé
## passa pelo mesmo acabamento das cenas: o árbitro que corre para separar e, depois disso, quem venceu.
func watch(dt: float, eased: Array = []) -> void:
	_tick += 1
	_posed.clear()
	var men := _people()
	for man in men:
		if man.r in eased and man.p[P.HIP].y > 2.6 * man.u:
			var hands: Array = (man.fig.body as Human3D)._hand
			man.posed = true
			man.palms = Vector2(float(hands[0][1]), float(hands[1][1]))
			man.look = Stance.new()
	_resolve(men, dt)


func _people() -> Array[Man]:
	var out: Array[Man] = []
	var list: Array = v._figs.duplicate()
	if not v._ref_fig.is_empty():
		list.append(v._ref_fig)
	list.append_array(v._cast.values())
	for fig: Dictionary in list:
		if not (fig.root as Node3D).visible or not fig.get("body") is Human3D:
			continue
		var m := Man.new()
		m.fig = fig
		m.r = fig.rig
		m.u = m.r.height_k
		if _posed.has(m.r):
			var e: Array = _posed[m.r]
			m.posed = true
			m.look = e[1]
			m.p = (e[2] as PackedVector3Array).duplicate()
			m.floor_y = e[3]
			m.eyes = (m.look.get("eyes") as Vector3).normalized()
			m.crown = m.look.get("crown")
			m.palms = m.look.get("palms")
			if float(hold.get(m.r, 1.0)) < 0.0:
				m.posed = false
		else:
			m.p = Steady.points(fig)
			if m.p.size() != P.COUNT:
				continue
			var head: Transform3D = (fig.root as Node3D).transform * (fig.body._world[Body3D.B_HEAD] as Transform3D)
			m.eyes = (head.basis.x as Vector3).normalized()
			m.crown = (head.basis.y as Vector3).normalized()
		if m.eyes.length() < 0.5 or m.crown.length() < 0.5:
			m.eyes = P.chest_of(m.p).x
			m.crown = P.chest_of(m.p).y
		out.append(m)
	return out


## `cue`: o nome do plano no ar. Quando muda, a câmera cortou e ninguém precisa chegar de lugar nenhum, a não ser que o
## plano continue a imagem de antes (`joins`).
func settle(dt: float, cue: String, joins := false) -> void:
	_tick += 1
	if cue != _cue:
		_cue = cue
		if not joins:
			_trails.clear()
	_resolve(_people(), dt)


func _resolve(men: Array[Man], dt: float) -> void:
	for m in men:
		m.free = _gives(m)
	for turn in 3:
		for i in men.size():
			for j in range(i + 1, men.size()):
				_part(men[i], men[j])
	for m in men:
		if not m.posed:
			_see(m, dt)
			continue
		_fence(m)
		m.moved = _flow(m, dt) or m.moved
	for m in men:
		if not m.posed:
			continue
		var touch: Array = m.look.get("touch")
		for e: Dictionary in m.look.get("rests"):
			# A mão pousada acompanha a pele de quem ela toca, já no lugar final.
			for other in men:
				if other.r == e.who:
					touch[e.s] = Actor.press(m.p, m.r, e, other.p)
					m.moved = true
		if m.moved:
			Actor.wear(v, m.fig, m.p, m.eyes, m.crown, m.palms, touch)
			var own := m.p
			if m.floor_y != 0.0:
				own = own.duplicate()
				for k in P.COUNT:
					own[k].y -= m.floor_y
			m.look.set("p", own)
			m.look.set("eyes", m.eyes)
			m.look.set("crown", m.crown)
			m.look.set("palms", m.palms)
	_posed.clear()
	_run_late()


func _gives(m: Man) -> float:
	if not m.posed:
		return 0.0
	if hold.has(m.r):
		return hold[m.r]
	var high := m.p[P.HIP].y - m.floor_y
	if high < 1.4 * m.u:
		return 0.0
	if high < 2.6 * m.u:
		return 0.12
	if m.r == v.brain.rigs[0] or m.r == v.brain.rigs[1]:
		return 0.35
	return 0.7 if m.r == v.brain.ref else 1.0


# --- Contato --------------------------------------------------------------------------------

## Quanto dois trechos de corpo se atravessam: [direção de `a` para longe de `b`, profundidade, ponto em a, ponto em b].
static func _meet(a: Man, x: Array, b: Man, y: Array) -> Array:
	var q := Geometry3D.get_closest_points_between_segments(_end(a.p, x, 4, 0.0), _end(a.p, x, 5, 1.0), _end(b.p, y, 4, 0.0), _end(b.p, y, 5, 1.0))
	var away := q[0] - q[1]
	var deep: float = float(x[2]) * a.u + float(y[2]) * b.u - maxf(float(x[3]), float(y[3])) * minf(a.u, b.u) - away.length()
	return [away, deep, q[0], q[1]]


static func _end(p: PackedVector3Array, part: Array, slot: int, otherwise: float) -> Vector3:
	return p[part[0]].lerp(p[part[1]], float(part[slot]) if part.size() > slot else otherwise)


static func _slide(m: Man, by: Vector3) -> void:
	for k in P.COUNT:
		m.p[k] += by
	m.shift += by
	m.moved = true


func _part(a: Man, b: Man) -> void:
	if not a.posed and not b.posed:
		return
	var reach := a.p[P.HIP].distance_to(b.p[P.HIP])
	if reach > 5.4 * maxf(a.u, b.u):
		return
	var sum := a.free + b.free
	var wa := a.free / sum if sum > 0.0 else 0.0
	var wb := b.free / sum if sum > 0.0 else 0.0
	if sum > 0.0:
		for x: Array in UPPER:
			for y: Array in UPPER:
				var hit := _meet(a, x, b, y)
				var deep: float = hit[1]
				if deep <= 0.002:
					continue
				var faces: bool = x[0] == P.HEAD and y[0] == P.HEAD
				var away := _level(hit, a, b)
				# Afastar na horizontal o bastante para a distância inteira fechar, qualquer que seja a altura do toque.
				var gap: Vector3 = hit[0]
				var need := gap.length() + deep
				var flat := (gap * FLAT).length()
				var push := sqrt(maxf(0.0, need * need - gap.y * gap.y)) - flat
				if push <= 0.0:
					continue
				if faces:
					# Rosto com rosto: as cabeças desviam antes do corpo.
					var nod := minf(push * 0.5, 0.10 * minf(a.u, b.u))
					if a.posed:
						a.p[P.HEAD] += away * nod
						a.moved = true
					if b.posed:
						b.p[P.HEAD] -= away * nod
						b.moved = true
					push -= nod * (float(a.posed) + float(b.posed))
				if push > 0.0:
					_slide(a, away * push * wa)
					_slide(b, -away * push * wb)
	if reach < 4.6 * maxf(a.u, b.u):
		_legs(a, b)
		_arms(a, b)
		_arms(b, a)


## A direção de afastar na horizontal. Um em cima do outro, vale a linha dos quadris.
static func _level(hit: Array, a: Man, b: Man) -> Vector3:
	var away: Vector3 = (hit[0] as Vector3) * FLAT
	if away.length() < 0.12 * a.u:
		away = (a.p[P.HIP] - b.p[P.HIP]) * FLAT
	if away.length() < 0.05 * a.u:
		away = P.chest_of(b.p).z * FLAT
	return away.normalized() if away.length() > 0.001 else Vector3.RIGHT


## Coxa, canela e pé: quem está de pé abre o passo; quem está no chão fica.
func _legs(a: Man, b: Man) -> void:
	for x: Array in LEGS:
		for y: Array in LEGS:
			var hit := _meet(a, x, b, y)
			if float(hit[1]) <= 0.01:
				continue
			var away := _level(hit, a, b)
			var deep: float = minf(float(hit[1]), 0.34 * a.u)
			_open(a, x, away * deep * (0.5 if b.posed else 1.0))
			_open(b, y, -away * deep * (0.5 if a.posed else 1.0))
	# Pé em cima de quem está deitado: o pé sai, o braço fica.
	for both: Array in [[a, b], [b, a]]:
		var up: Man = both[0]
		var low: Man = both[1]
		if not up.posed or low.p[P.HIP].y - low.floor_y > 1.2 * low.u:
			continue
		var knees := up.p[P.HIP].y - up.floor_y
		if knees > 1.0 * up.u and knees < 2.8 * up.u:
			# De joelhos ao lado dele: o corpo inteiro chega para trás até a coxa sair do tronco e do braço.
			for x: Array in LEGS:
				for y: Array in [UPPER[0], UPPER[1]] + ARMS:
					var hit := _meet(up, x, low, y)
					if float(hit[1]) > 0.01:
						var back := ((up.p[P.HIP] - low.p[P.HIP].lerp(low.p[P.NECK], 0.6)) * FLAT).normalized()
						_slide(up, back * minf(float(hit[1]), 0.3 * up.u))
		for s in 2:
			var foot := [P.AN + s, P.TO + s, 0.16, 0.0]
			for y: Array in ARMS + UPPER:
				var hit := _meet(up, foot, low, y)
				if float(hit[1]) <= 0.01:
					continue
				var away := _level(hit, up, low) * minf(float(hit[1]), 0.5 * up.u)
				up.p[P.AN + s] += away
				up.p[P.TO + s] += away
				_knee(up, s)


static func _open(m: Man, part: Array, by: Vector3) -> void:
	if not m.posed or m.p[P.HIP].y - m.floor_y < 1.4 * m.u:
		return
	var s: int = part[1] - (P.KN if part[1] in [P.KN, P.KN + 1] else P.AN)
	if part[1] in [P.KN, P.KN + 1]:
		m.p[P.KN + s] += by
		m.p[P.AN + s] += by * 0.6
		m.p[P.TO + s] += by * 0.6
	else:
		m.p[P.AN + s] += by
		m.p[P.TO + s] += by
		m.p[P.KN + s] += by * 0.6
	_knee(m, s)


static func _knee(m: Man, s: int) -> void:
	var toe := m.p[P.TO + s] - m.p[P.AN + s]
	var bend := m.p[P.KN + s] - (m.p[P.HP + s] + m.p[P.AN + s]) * 0.5
	Actor.step(m.p, m.r, s, m.p[P.AN + s], bend + P.pelvis_of(m.p).x * 0.05)
	m.p[P.TO + s] = m.p[P.AN + s] + toe
	m.moved = true


## Os braços de `a` contornam o tronco, o pescoço e a cabeça de `b`.
func _arms(a: Man, b: Man) -> void:
	if not a.posed:
		return
	for s in 2:
		var bent := false
		for x: Array in [ARMS[s], ARMS[s + 2]]:
			for y: Array in TRUNK:
				var hit := _meet(a, x, b, y)
				var deep: float = hit[1]
				if deep <= 0.01:
					continue
				var away: Vector3 = hit[0]
				away = away.normalized() if away.length() > 0.03 else (a.p[P.SH + s] - b.p[P.HIP].lerp(b.p[P.NECK], 0.6)).normalized()
				var from := a.p[x[0]]
				var to := a.p[x[1]]
				var w := clampf((hit[2] as Vector3).distance_to(from) / maxf(0.01, from.distance_to(to)), 0.0, 1.0)
				if x[0] == P.SH + s:
					a.p[P.EL + s] += away * deep / maxf(w, 0.4)
				else:
					var k := maxf(0.5, w * w + (1.0 - w) * (1.0 - w))
					a.p[P.EL + s] += away * deep * (1.0 - w) / k
					a.p[P.WR + s] += away * deep * w / k
				bent = true
		if bent:
			var bend := a.p[P.EL + s] - (a.p[P.SH + s] + a.p[P.WR + s]) * 0.5
			Actor.reach(a.p, a.r, s, a.p[P.WR + s], bend)
			a.moved = true


## Ninguém de dentro atravessa a grade nem as cordas. Quem está do lado de fora ou montado nela fica como a cena pôs.
func _fence(m: Man) -> void:
	var st := v.brain
	if m.floor_y != 0.0 or m.p[P.HIP].y > 5.4 * m.u:
		return
	var sides := 4 if st.ring else (24 if st._circle else st.cage_sides)
	var wall := v._bowl.apothem
	var over := Vector3.ZERO
	for k in sides:
		var n := Vector3(sin(TAU * k / sides), 0, cos(TAU * k / sides))
		var hip := m.p[P.HIP].dot(n)
		if hip > wall + 0.2:
			return
		over -= n * maxf(0.0, maxf(hip + 0.55 * m.u, m.p[P.HEAD].dot(n) + 0.42 * m.u) - wall)
	if over.length() > 0.002 and m.free > 0.0:
		_slide(m, over)
	for s in 2:
		for k in sides:
			var n := Vector3(sin(TAU * k / sides), 0, cos(TAU * k / sides))
			var far := maxf(m.p[P.WR + s].dot(n) + 0.30 * m.u, m.p[P.EL + s].dot(n) + 0.12 * m.u) - wall
			if far > 0.01:
				var bend := m.p[P.EL + s] - (m.p[P.SH + s] + m.p[P.WR + s]) * 0.5
				Actor.reach(m.p, m.r, s, m.p[P.WR + s] - n * far, bend - n * far)
				m.moved = true


# --- Inércia --------------------------------------------------------------------------------

static func _heading(p: PackedVector3Array) -> Vector3:
	var x := P.chest_of(p).x * FLAT
	return x.normalized() if x.length() > 0.35 else Vector3.ZERO


static func _pole(p: PackedVector3Array, s: int) -> Vector3:
	var bend := p[P.KN + s] - (p[P.HP + s] + p[P.AN + s]) * 0.5
	return (bend + P.pelvis_of(p).x * 0.04).normalized()


func _trail(m: Man) -> Trail:
	if not _trails.has(m.r):
		_trails[m.r] = Trail.new()
	var t: Trail = _trails[m.r]
	if t.tick < _tick - 1:
		# Entrou em cena agora.
		t = Trail.new()
		_trails[m.r] = t
	t.tick = _tick
	return t


func _see(m: Man, dt: float) -> void:
	var t := _trail(m)
	var p := m.p
	t.hip.see(p[P.HIP], dt)
	var face := _heading(p)
	t.yaw.see(face if face != Vector3.ZERO else t.yaw.at, dt)
	t.spine.see((p[P.NECK] - p[P.HIP]).normalized(), dt)
	t.nape.see((p[P.HEAD] - p[P.NECK]).normalized(), dt)
	t.wide.see((p[P.SH] - p[P.SH + 1]).normalized(), dt)
	t.bowl.see((p[P.HP] - p[P.HP + 1]).normalized(), dt)
	t.eyes.see(m.eyes, dt)
	t.crown.see(m.crown, dt)
	for s in 2:
		t.feet[s].see(p[P.AN + s], dt)
		t.toes[s].see((p[P.TO + s] - p[P.AN + s]).normalized(), dt)
		t.poles[s].see(_pole(p, s), dt)
		t.arms[s].see((p[P.EL + s] - p[P.SH + s]).normalized(), dt)
		t.arms[s + 2].see((p[P.WR + s] - p[P.EL + s]).normalized(), dt)
	t.palms = m.palms
	t.lift = Vector2.ZERO
	t.walks = false
	t.root = Vector3.ZERO


## Leva a pose pedida por cima do rastro. Devolve se algo ainda está a caminho.
func _flow(m: Man, dt: float) -> bool:
	var t := _trail(m)
	var goal := m.p
	var u := m.u
	if t.hip._age < 2:
		_see(m, dt)
		t.root = m.shift
		return false
	var p := goal.duplicate()
	var hip := t.hip.go(goal[P.HIP], dt, HIP_GRIP, HIP_TOP)
	var late_by := t.hip.off.length()
	var face := _heading(goal)
	var spin := Basis.IDENTITY
	var twist := 0.0
	if face != Vector3.ZERO:
		var now := t.yaw.go(face, dt, TURN_GRIP, TURN_TOP)
		twist = atan2(face.cross(now).y, face.dot(now))
		if absf(twist) < 0.003:
			twist = 0.0
		spin = Basis(Vector3.UP, twist)
	p[P.HIP] = hip
	var spine := t.spine.go(spin * (goal[P.NECK] - goal[P.HIP]).normalized(), dt, TRUNK_GRIP, TRUNK_TOP)
	p[P.NECK] = hip + spine * goal[P.HIP].distance_to(goal[P.NECK])
	var nape := t.nape.go(spin * (goal[P.HEAD] - goal[P.NECK]).normalized(), dt, HEAD_GRIP, HEAD_TOP)
	p[P.HEAD] = p[P.NECK] + nape * goal[P.NECK].distance_to(goal[P.HEAD])
	var wide := t.wide.go(spin * (goal[P.SH] - goal[P.SH + 1]).normalized(), dt, TRUNK_GRIP, TRUNK_TOP * 1.6)
	var bowl := t.bowl.go(spin * (goal[P.HP] - goal[P.HP + 1]).normalized(), dt, TRUNK_GRIP, TRUNK_TOP * 1.6)
	var chest := P._basis(spine, wide) * P.chest_of(goal).transposed()
	var pelvis := P._basis(spine, bowl) * P.pelvis_of(goal).transposed()
	for s in 2:
		p[P.SH + s] = p[P.NECK] + chest * (goal[P.SH + s] - goal[P.NECK])
		p[P.HP + s] = hip + pelvis * (goal[P.HP + s] - goal[P.HIP])
		p[P.EL + s] = p[P.SH + s] + t.arms[s].go(spin * (goal[P.EL + s] - goal[P.SH + s]).normalized(), dt, ARM_GRIP, ARM_TOP) * goal[P.SH + s].distance_to(goal[P.EL + s])
		p[P.WR + s] = p[P.EL + s] + t.arms[s + 2].go(spin * (goal[P.WR + s] - goal[P.EL + s]).normalized(), dt, ARM_GRIP, ARM_TOP) * goal[P.EL + s].distance_to(goal[P.WR + s])
	var busy := late_by > 0.004 * u or twist != 0.0
	busy = _walk(t, m, p, goal, spin, twist, late_by, dt) or busy
	for turn: Turn in [t.spine, t.nape, t.wide, t.bowl, t.arms[0], t.arms[1], t.arms[2], t.arms[3]]:
		busy = busy or turn.off.length() > 0.006
	m.eyes = t.eyes.go(spin * m.eyes, dt, HEAD_GRIP, HEAD_TOP)
	m.crown = t.crown.go(spin * m.crown.normalized(), dt, HEAD_GRIP, HEAD_TOP)
	busy = busy or t.eyes.off.length() > 0.01 or t.crown.off.length() > 0.01
	var hands := Vector2(move_toward(t.palms.x, m.palms.x, dt * 5.0), move_toward(t.palms.y, m.palms.y, dt * 5.0))
	busy = busy or hands.distance_to(m.palms) > 0.01
	t.palms = hands
	m.palms = hands
	if busy:
		m.p = p
	return busy


## Os pés. A caminho de um lugar novo ele dá passos (`RefSteps`); ajuste pequeno é um pé que levanta e pousa.
func _walk(t: Trail, m: Man, p: PackedVector3Array, goal: PackedVector3Array, spin: Basis, twist: float, late_by: float, dt: float) -> bool:
	var u := m.u
	var busy := false
	var hip := p[P.HIP]
	var upright := goal[P.HIP].y - m.floor_y > 2.7 * u and absf(goal[P.AN].y - goal[P.AN + 1].y) < 0.7 * u
	if not t.walks and upright and (late_by > 0.55 * u or absf(twist) > 0.5):
		t.walks = true
		t.steps = RefSteps.new()
		for n in 2:
			var s := 1 - n
			t.steps.spot[n] = Vector3(t.feet[s].at.x, 0.0, t.feet[s].at.z)
			t.steps.yaw[n] = -Actor.yaw_of(t.toes[s].at)
		t.steps._body = hip * FLAT
		t.steps._face = -Actor.yaw_of(t.yaw.at)
		t.steps.pelvis = t.steps._face
		t.steps._set = true
	elif t.walks and (not upright or late_by < 0.16 * u and absf(twist) < 0.14):
		t.walks = false
	if t.walks:
		t.steps.walk(hip * FLAT, -Actor.yaw_of(t.yaw.at), u, dt)
		busy = true
	for s in 2:
		var aim := hip + spin * (goal[P.AN + s] - goal[P.HIP]) if twist != 0.0 else goal[P.AN + s]
		var tip := (spin * (goal[P.TO + s] - goal[P.AN + s])).normalized()
		if t.walks:
			var foot := t.steps.foot(1 - s, u)
			aim = (foot[0] as Vector3) + Vector3.UP * m.floor_y
			tip = ((foot[1] as Vector3) - (foot[0] as Vector3)).normalized()
		var ankle := t.feet[s].go(aim, dt, FOOT_GRIP, FOOT_TOP)
		var slip := (t.feet[s].off * FLAT).length()
		var high := clampf(slip * 0.55, 0.0, 0.26 * u) if slip > 0.05 * u else 0.0
		t.lift[s] = move_toward(t.lift[s], high, dt * 1.6 * M)
		ankle.y = maxf(ankle.y + t.lift[s], m.floor_y + 0.10 * u)
		busy = busy or slip > 0.006 * u or t.lift[s] > 0.004
		var toe := t.toes[s].go(tip, dt, TIP_GRIP, TIP_TOP)
		var pole := t.poles[s].go(spin * _pole(goal, s), dt, TIP_GRIP, TIP_TOP)
		Actor.step(p, m.r, s, ankle, pole)
		p[P.TO + s] = p[P.AN + s] + toe * goal[P.AN + s].distance_to(goal[P.TO + s])
		p[P.TO + s].y = maxf(p[P.TO + s].y, m.floor_y + 0.02 * u)
	return busy
