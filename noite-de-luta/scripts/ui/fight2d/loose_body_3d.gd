extends RefCounted
## Corpo que apaga, em volume. A queda da transmissão acontece num plano só; aqui ela dá a direção e o
## tempo, e o resto é de um corpo com peso: a cabeça atrasa e bate, os braços abrem, as pernas cedem
## uma de cada vez, o tronco gira para o lado do golpe e tudo para com atrito na lona.
## Pontos com massa ligados por ossos rígidos, com limites de pescoço, coluna, quadril, joelho e pé.
## Só mexe na malha mostrada. A gravação da luta guarda os pontos, e a reprise repete os mesmos.

enum {HIP, NECK, HEAD, SH, EL = 5, WR = 7, HP = 9, KN = 11, AN = 13, TO = 15, COUNT = 17}

const HZ := 120.0
const STEP := 1.0 / HZ
const GRAVITY := 45.6 ## U/s², com 1 U = 21,5 cm
const PASSES := 5
## Altura do ponto quando a parte encosta na lona, em U.
const RADIUS: Array[float] = [0.40, 0.36, 0.42, 0.27, 0.27, 0.17, 0.17, 0.15, 0.15, 0.40, 0.40, 0.23, 0.23, 0.14, 0.14, 0.07, 0.07]
## O quanto cada ponto cede numa correção (o inverso da massa).
const GIVE: Array[float] = [0.35, 0.40, 0.95, 0.45, 0.45, 1.0, 1.0, 1.25, 1.25, 0.40, 0.40, 0.8, 0.8, 1.1, 1.1, 1.5, 1.5]
## Músculo que sobra depois de apagar: a força com que o ponto segue a queda da transmissão (rad/s).
const LIMP: Array[float] = [9.0, 8.0, 4.4, 7.0, 7.0, 3.0, 3.0, 1.9, 1.9, 9.0, 9.0, 5.6, 5.6, 6.0, 6.0, 5.0, 5.0]
const REST: Array[float] = [5.0, 4.6, 2.0, 3.4, 3.4, 1.4, 1.4, 1.0, 1.0, 4.4, 4.4, 1.5, 1.5, 1.5, 1.5, 1.2, 1.2]
const BONES := [[NECK, HEAD], [SH, EL], [SH + 1, EL + 1], [EL, WR], [EL + 1, WR + 1], [HP, KN], [HP + 1, KN + 1], [KN, AN], [KN + 1, AN + 1], [AN, TO], [AN + 1, TO + 1]]

var points := PackedVector3Array()
## Giro da cabeça sobre o próprio pescoço, em radianos.
var roll := 0.0
var age := 0.0
var resting := false
var _was := PackedVector3Array()
var _goal := PackedVector3Array()
var _len := PackedFloat32Array()
var _spine := 1.0
var _chest: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _hips := 0.5
var _u := 1.0
var _clock := 0.0
var _left := 0.0
var _turn := 0.0
var _tone := 1.0
var _splay := Vector2.ZERO
var _roll_v := 0.0
var _roll_to := 0.0
var _down := -1.0
var _still := 0.0
var _wall := 60.0
var _post := -1
var _tilt := 0.0
var _drop_shoulder := -1


## `shown` e `before`: os pontos na tela nos dois últimos quadros, com `gap` segundos entre eles.
## `spin` é o giro que o golpe deu, no sentido do giro da cabeça, e `awake` vale 1 para quem
## caiu mas não apagou. `luck` são dois números de 0 a 1 que só dependem da luta.
func start(shown: PackedVector3Array, before: PackedVector3Array, gap: float, goal: PackedVector3Array, unit: float, spin: float, lateral: float, awake: float, luck: Vector2, clock: float, wall: float) -> void:
	points = shown.duplicate()
	_goal = goal.duplicate()
	_u = unit
	_clock = clock
	_wall = wall
	_tone = lerpf(1.0, 2.1, awake)
	_turn = clampf(spin, -0.75, 0.75) * lerpf(1.0, 0.25, awake)
	_splay = Vector2(lerpf(0.15, 1.15, luck.x), lerpf(0.15, 1.15, luck.y)) * (1.0 - awake)
	_roll_to = (0.75 if spin > 0.0 else -0.75) * lerpf(0.35, 1.0, luck.x) * (1.0 - awake)
	_len.resize(BONES.size())
	for n in BONES.size():
		_len[n] = goal[BONES[n][0]].distance_to(goal[BONES[n][1]])
	_spine = goal[HIP].distance_to(goal[NECK])
	var chest := _basis(goal[NECK] - goal[HIP], goal[SH] - goal[SH + 1])
	# A mão de trás acompanha o pé de trás, inclusive com a base
	# trocada. Somente um atleta ainda consciente tenta se apoiar.
	var trailing := 0 if (goal[AN]-goal[AN+1]).dot(chest.x)<0.0 else 1
	_post = trailing if awake>0.5 else -1
	_tilt = clampf(0.57*spin+0.51*lateral,-0.73,0.73)*(1.0-awake)
	for s in 2:
		_chest[s] = chest.transposed() * (goal[SH + s] - goal[NECK])
	# Os dois ombros são espelho um do outro: a torção da pose não fica presa no osso.
	var half := (_chest[0] + _chest[1] * Vector3(1, 1, -1)) * 0.5
	_chest = [half, half * Vector3(1, 1, -1)]
	_hips = goal[HP].distance_to(goal[HP + 1]) * 0.5
	_was = points.duplicate()
	var speed := clampf(STEP / maxf(gap, 0.001), 0.0, 1.0)
	for k in COUNT:
		var v := (shown[k] - before[k]) * speed
		_was[k] = points[k] - v.limit_length(16.0 * _u * STEP)
	# O golpe leva a cabeça primeiro; o tronco torce e o corpo sai da linha.
	var side := Vector3(0, 0, lateral)
	_was[HEAD] -= side * 5.2 * _u * STEP
	_was[NECK] -= side * 1.6 * _u * STEP
	for s in 2:
		var out := 1.0 if s == 0 else -1.0
		_was[SH + s] -= (chest.x * out * spin * 3.4 + side * 1.4) * _u * STEP
		# Sem músculo o braço sai da guarda para fora, um mais do que o outro.
		_was[WR + s] -= (chest.z * out * 3.0 * _splay[s] + Vector3.UP * 0.8) * _u * STEP * (1.0 - awake)


## Avança até `clock` seguindo `goal`, a pose da queda no plano da transmissão.
func follow(goal: PackedVector3Array, clock: float) -> void:
	var dt := clampf(clock - _clock, 0.0, 1.4)
	_clock = clock
	if dt <= 0.0:
		return
	var from := _goal.duplicate()
	_goal = goal.duplicate()
	if resting:
		return
	_left += dt
	var total := maxi(1, int(_left / STEP))
	var n := 0
	while _left >= STEP and not resting:
		_left -= STEP
		n += 1
		var f := clampf(float(n) / float(total), 0.0, 1.0)
		var slip := 1.0 / (float(total) * STEP)
		_tick(from, goal, f, slip)


func _tick(from: PackedVector3Array, goal: PackedVector3Array, f: float, slip: float) -> void:
	age += STEP
	var hold := smoothstep(0.0, 0.17, age)
	var settle := smoothstep(0.0, 0.7, age - _down) if _down >= 0.0 else 0.0
	var yaw := Basis(Vector3.UP, _turn * smoothstep(0.04, 0.85, age))
	var hub := from[HIP].lerp(goal[HIP], f)
	var chest := _basis(points[NECK] - points[HIP], points[SH] - points[SH + 1])
	var flat := 1.0 - smoothstep(0.35, 0.8, absf(chest.y.y))
	var roll_in := _tilt*smoothstep(0.048,0.341,age)*(1.0-settle)
	var step := smoothstep(0.053,0.311,age)*(1.0-smoothstep(0.395,0.663,age))
	var post := smoothstep(0.078,0.327,age)*(1.0-smoothstep(0.616,0.911,age)) if _post>=0 else 0.0
	for k in COUNT:
		var aim := from[k].lerp(goal[k], f)
		var pace := (goal[k] - from[k]) * slip
		aim = hub + yaw * (aim - hub)
		pace = yaw * pace
		if k == SH or k == SH+1:
			# Um ombro cai antes do outro. Ao assentar, a própria
			# lona interrompe o giro e deixa o braço deslizar.
			var sign_s := 1.0 if k==SH else -1.0
			aim.y -= roll_in*sign_s*_u*0.844
			aim += chest.x*sign_s*_u*_turn*step
		elif k==KN or k==KN+1:
			var sign_k := 1.0 if k==KN else -1.0
			aim += chest.z*sign_k*_u*step*(0.174+0.35*_splay[k-KN])
			aim.y -= sign_k*_tilt*step*_u*0.64
		elif k==HEAD:
			aim += chest.z*roll_in*_u*0.291
		if k >= EL and k < HP and flat > 0.0:
			# Deitado, o braço escorre para o lado do corpo e para a lona.
			var s := (k - EL) % 2
			var out := chest.z * (1.0 if s == 0 else -1.0)
			out = Vector3(out.x, 0.0, out.z)
			aim += out * _u * _splay[s] * (0.55 if k < WR else 1.15) * flat
			aim.y = lerpf(aim.y, RADIUS[k] * _u, flat * 0.8)
		var w: float = lerpf(27.0, lerpf(LIMP[k], REST[k], settle), hold) * lerpf(1.0, _tone, hold)
		if post>0.0 and k>=EL and k<HP:
			var s := (k-EL)%2
			var out := chest.z*(1.0 if s==0 else -1.0)
			var palm := points[HEAD]+(out*0.58+chest.x*0.49-chest.y*0.18)*_u
			if s==_post:
				# A bacia puxa a mão sob o ombro; o cotovelo ainda
				# tem curso para ceder quando a palma encontra o piso.
				palm = hub + (out*0.98-chest.x*0.93)*_u
				palm.y = RADIUS[WR]*_u
			if k<WR:
				palm = palm.lerp(points[SH+s],0.51)+(out*0.32-chest.y*0.39)*_u
			aim = aim.lerp(palm,post)
			pace *= 1.0-post
			w = lerpf(w,19.0,post)
		var v := (points[k] - _was[k]) / STEP
		var damp := 1.5 * w
		var pull := (aim - points[k]) * w * w + (pace - v) * damp
		pull += Vector3.DOWN * GRAVITY * _u * (1.0 - clampf(w / 24.0, 0.0, 0.85))
		v = (v + pull * STEP).limit_length(34.0 * _u)
		_was[k] = points[k]
		points[k] += v * STEP
	for n in PASSES:
		_bones()
		_trunk()
		_limits()
	_ground()
	_head_roll(settle)
	# Quando nada mais anda, o corpo dorme e a conta para.
	var fast := 0.0
	for k in COUNT:
		fast = maxf(fast, points[k].distance_squared_to(_was[k]))
	_still = _still + STEP if fast < pow(0.10 * _u * STEP, 2.0) else 0.0
	resting = age > 1.6 and _still > 0.25 or age > 5.0


static func _basis(up: Vector3, side: Vector3) -> Basis:
	var y := up.normalized()
	var z := (side - y * y.dot(side)).normalized()
	if z.length_squared() < 0.5:
		z = Vector3.BACK
	return Basis(y.cross(z), y, z)


func _bones() -> void:
	for n in BONES.size():
		var a: int = BONES[n][0]
		var b: int = BONES[n][1]
		var d := points[b] - points[a]
		var l := maxf(d.length(), 0.0001)
		var fix := d * ((l - _len[n]) / l / (GIVE[a] + GIVE[b]))
		points[a] += fix * GIVE[a]
		points[b] -= fix * GIVE[b]


## Coluna, caixa do peito e bacia: rígidas por dentro, com torção limitada entre as duas.
func _trunk() -> void:
	var d := points[NECK] - points[HIP]
	var l := maxf(d.length(), 0.0001)
	var fix := d * ((l - _spine) / l * 0.5)
	points[HIP] += fix
	points[NECK] -= fix
	var up := points[NECK] - points[HIP]
	var chest := _basis(up, points[SH] - points[SH + 1])
	var pelvis := _basis(up, points[HP] - points[HP + 1])
	var twist := atan2(pelvis.z.cross(chest.z).dot(chest.y), pelvis.z.dot(chest.z))
	var over := twist - clampf(twist, -0.52, 0.52)
	if over != 0.0:
		chest = Basis(chest.y, -over * 0.5) * chest
		pelvis = Basis(pelvis.y, over * 0.5) * pelvis
	var center := (points[NECK] * 2.0 + points[SH] + points[SH + 1]) * 0.25
	var middle := (_chest[0] + _chest[1]) * 0.25
	points[NECK] = center - chest * middle
	for s in 2:
		points[SH + s] = points[NECK] + chest * _chest[s]
	var base := (points[HIP] * 2.0 + points[HP] + points[HP + 1]) * 0.25
	points[HIP] = base
	points[HP] = base + pelvis.z * _hips
	points[HP + 1] = base - pelvis.z * _hips


func _limits() -> void:
	var up := points[NECK] - points[HIP]
	var chest := _basis(up, points[SH] - points[SH + 1])
	var pelvis := _basis(up, points[HP] - points[HP + 1])
	# Pescoço: dobra para a frente e para trás, menos para os lados.
	var stem := chest.transposed() * (points[HEAD] - points[NECK])
	var tilt := Vector2(stem.x / 0.82, stem.z / 0.60)
	var size := stem.length()
	var most := size * 0.92
	if tilt.length() > most or stem.y < size * 0.35:
		tilt = tilt.limit_length(most)
		var bent := Vector3(tilt.x * 0.82, 0, tilt.y * 0.60)
		bent.y = sqrt(maxf(size * size * 0.16, size * size - bent.length_squared()))
		points[HEAD] = points[NECK] + chest * (bent.normalized() * size)
	for s in 2:
		var out := 1.0 if s == 0 else -1.0
		# Braço: o cotovelo e a mão não entram no tronco, e o cotovelo não fecha até o fim.
		for k: int in [EL + s, WR + s]:
			var axis := chest.y * _spine
			var t := clampf((points[k] - points[HIP]).dot(axis) / axis.length_squared(), 0.0, 0.92)
			var spine := points[HIP] + axis * t
			var away := points[k] - spine
			var clear := (0.80 if k < WR else 0.62) * _u
			# Um braço livre pode cruzar a frente do peito, mas não
			# atravessar as costelas quando o corpo gira e a mão demora
			# a acompanhá-lo. Manter o cotovelo do próprio lado mesmo
			# quando apenas as pontas do segmento já saíram da cápsula.
			var hand_side := away.dot(chest.z)*out
			var in_front := smoothstep(0.37,0.85,away.dot(chest.x)/_u)
			var edge := lerpf(0.69,0.047,in_front) if k<WR else lerpf(0.54,-0.41,in_front)
			if hand_side < edge*_u:
				points[k] += chest.z*out*(edge*_u-hand_side)*0.71
				away = points[k]-spine
			if away.length() < clear:
				points[k] = spine + (away + chest.z * out * 0.08 * _u).normalized() * clear
		_keep_apart(SH + s, WR + s, (_len[1] + _len[3]) * 0.36)
		# Coxa: anda para a frente e para fora; para trás e para dentro, pouco.
		var hip := points[HP + s]
		var thigh := pelvis.transposed() * (points[KN + s] - hip)
		var size_t := maxf(thigh.length(), 0.0001)
		var dir := thigh / size_t
		var held := Vector3(maxf(dir.x, -0.40), dir.y, clampf(dir.z * out, -0.30, 0.72) * out)
		if dir.y > 0.45:
			held.y = 0.45
		if not held.is_equal_approx(dir):
			var goal := hip + pelvis * (held.normalized() * size_t)
			var push := goal - points[KN + s]
			points[KN + s] += push * 0.7
			points[AN + s] += push * 0.35
		# Joelho: só dobra para trás, com pouca folga de lado.
		var bone := (points[KN + s] - hip).normalized()
		var front := _front(pelvis, bone)
		var shin := points[AN + s] - points[KN + s]
		var ahead := shin.dot(front) - 0.03 * _u
		if ahead > 0.0:
			points[AN + s] -= front * ahead * 0.75
			points[KN + s] += front * ahead * 0.25
		var across := front.cross(bone)
		var slack := shin.dot(across)
		var loose := slack - clampf(slack, -0.30 * _u, 0.30 * _u)
		points[AN + s] -= across * loose * 0.7
		points[KN + s] += across * loose * 0.3
		_keep_apart(HP + s, AN + s, (_len[5] + _len[7]) * 0.40)
		# Tornozelo: a ponta do pé fica à frente da canela e não vira para trás.
		var line := (points[AN + s] - points[KN + s]).normalized()
		var foot := points[TO + s] - points[AN + s]
		var toe := foot.dot(front)
		if toe < 0.12 * _u:
			points[TO + s] += front * (0.12 * _u - toe)
		var lift := (points[TO + s] - points[AN + s]).dot(line) + 0.20 * _u
		if lift < 0.0:
			points[TO + s] -= line * lift
	_keep_apart(KN, KN + 1, 0.62 * _u)
	_keep_apart(AN, AN + 1, 0.42 * _u)
	_keep_apart(WR, WR + 1, 0.45 * _u)


## Para onde o joelho aponta com a coxa nesta direção.
static func _front(pelvis: Basis, bone: Vector3) -> Vector3:
	var down := -pelvis.y
	var axis := down.cross(bone)
	var front := pelvis.x
	if axis.length_squared() > 0.000001:
		front = Basis(axis.normalized(), down.angle_to(bone)) * front
	return (front - bone * bone.dot(front)).normalized()


func _keep_apart(a: int, b: int, least: float) -> void:
	var d := points[b] - points[a]
	var l := maxf(d.length(), 0.0001)
	if l < least:
		var fix := d * ((least - l) / l / (GIVE[a] + GIVE[b]))
		points[a] -= fix * GIVE[a]
		points[b] += fix * GIVE[b]


## Lona e grade, com atrito e um quique curto.
func _ground() -> void:
	for k in COUNT:
		var floor_y := RADIUS[k] * _u
		if points[k].y < floor_y:
			var v := points[k] - _was[k]
			points[k].y = floor_y
			if k in [HIP, NECK, HEAD, SH, SH + 1] and _down < 0.0 and age > 0.1:
				_down = age
			if (k==SH or k==SH+1) and _drop_shoulder<0 and age>0.1:
				_drop_shoulder = k-SH
				# O contato do ombro interrompe a rotação do tórax.
				# A cabeça ainda segue o giro até o pescoço ceder.
				var strike := clampf(-v.y/(STEP*_u),0.0,12.0)
				_roll_v += (-1.0 if k==SH else 1.0)*strike*0.263*(1.0 if _post<0 else 0.18)
			var bounce := 0.22 if k == HEAD else 0.10
			var skin := 0.80 if k < AN else 0.62
			if _post>=0 and k==WR+_post:
				skin = 0.27
				bounce = 0.0
			v = Vector3(v.x * skin, minf(0.0, v.y) * -bounce, v.z * skin)
			_was[k] = points[k] - v
		var far := Vector2(points[k].x, points[k].z)
		if far.length() > _wall:
			for n in 8:
				var face := Vector2.from_angle(TAU * float(n) / 8.0)
				var over := far.dot(face) - _wall
				if over > 0.0:
					points[k] -= Vector3(face.x, 0, face.y) * over


func _head_roll(settle: float) -> void:
	var want := _roll_to * settle * (1.0 - smoothstep(0.35, 0.8, absf((points[NECK] - points[HIP]).normalized().y)))
	_roll_v += ((want - roll) * 60.0 - _roll_v * 11.0) * STEP
	roll += _roll_v * STEP


## Mesmo corpo, com a pose da transmissão voltando a mandar (quem se levanta do knockdown).
static func blend(goal: PackedVector3Array, body: PackedVector3Array, w: float) -> PackedVector3Array:
	var out := body.duplicate()
	if w >= 0.999:
		return out
	for k in COUNT:
		out[k] = goal[k].lerp(body[k], w)
	for n: Array in BONES:
		var l := goal[n[0]].distance_to(goal[n[1]])
		out[n[1]] = out[n[0]] + (out[n[1]] - out[n[0]]).normalized() * l
	return out


## Peito e bacia pelos pontos, no mesmo quadro de eixos da luta (frente, cima, lado).
static func chest_of(p: PackedVector3Array) -> Basis:
	return _basis(p[NECK] - p[HIP], p[SH] - p[SH + 1])


static func pelvis_of(p: PackedVector3Array) -> Basis:
	return _basis(p[NECK] - p[HIP], p[HP] - p[HP + 1])
