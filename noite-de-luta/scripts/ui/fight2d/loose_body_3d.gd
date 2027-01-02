extends RefCounted
## Corpo que apaga, em volume. A queda da transmissão acontece num plano só; aqui ela dá a direção e o
## tempo, e o resto é de um corpo com peso: a cabeça atrasa e bate, os braços abrem, as pernas cedem
## uma de cada vez, o tronco gira para o lado do golpe e tudo para com atrito na lona.
## Pontos com massa ligados por ossos rígidos, com limites de pescoço, coluna, quadril, joelho e pé.
## Só mexe na malha mostrada. A gravação da luta guarda os pontos, e a reprise repete os mesmos.
##
## Quem apagou (`how.kind` >= 0) não segue pose nenhuma: o tônus some no contato e o corpo é só gravidade, articulação e
## atrito. Medidas de 153 nocautes em vídeo (Huang e outros, 2023): em 88% as duas pernas cedem de uma vez, sem passo, a
## bacia chega à lona perto de 0,45 s e a cabeça perto de 0,64 s. Dois em cada três que enrijecem ficam com um braço
## estendido no ar por 2 a 16 s (PMC11421656). O palco só dá o lado da queda e puxa de leve o corpo para onde ele a desenhou.

enum {HIP, NECK, HEAD, SH, EL = 5, WR = 7, HP = 9, KN = 11, AN = 13, TO = 15, COUNT = 17}

const Limbs := preload("res://scripts/ui/fight2d/limbs_3d.gd")
const HZ := 120.0
const STEP := 1.0 / HZ
const GRAVITY := 45.6 ## U/s², com 1 U = 21,5 cm
const PASSES := 5
const HIP_ROLL := 1.10 ## o quanto a coxa solta roda no quadril, em radianos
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
## Apagado: o jeito de cair (-1 segue o palco, 0 de costas, 1 de cara, 2 desaba, 3 duro).
var _kind := -1
var _face := Vector3.RIGHT
var _give := PackedFloat32Array(GIVE)
## Direção de cada osso no tronco (quatro dos braços, quatro das pernas) no contato, e a que o corpo duro procura.
var _set := PackedVector3Array()
var _stiff := PackedVector3Array()
## Braço da resposta de esgrima (-1 nenhum) e até quando ele fica no ar.
var _fence := -1
var _fence_s := 0.0
## O que muda de um nocaute para o outro dentro do mesmo jeito de cair: a perna que ainda segura um instante (-1 nenhuma) e por
## quanto tempo, quem senta antes de deitar, quem cai reto de cara e a postura dos braços de quem enrijece.
var _prop := -1
var _prop_s := 0.0
var _plank := false
var _sag := false ## quem enrijece e quebra no quadril, em vez de cair como uma tábua
var _arms := 0
## Instante em que o primeiro joelho tocou a lona, e para que lado o tronco ajoelhado tomba.
var _knelt := -1.0
var _tip := Vector3.ZERO
var _sway := 0.5 ## quanto o lado do golpe ainda manda depois de os joelhos baterem
## Energia do passo anterior (altura mais velocidade).
var _energy := INF
## O atrito de um ombro apoiado resiste ao rolamento. A bacia ainda
## pode descer em torno desse apoio quando as pernas chegam por último.
var _support_at := -1.0
var _low_core := INF
var _rest_side := Vector3.ZERO
var _rest_line := Vector3.ZERO
const CORE := [HIP, NECK, SH, SH + 1, HP, HP + 1]


static var _falls := {} ## nocaute já visto: a variação que ele teve
static var _latest := {} ## jeito de cair: a variação da última vez


## Três números de 0 a 1 que dizem como este nocaute varia dentro do jeito de cair `kind`. Cada um fica a pelo menos um quarto
## de volta do anterior, para dois nocautes seguidos nunca serem a mesma queda. O mesmo nocaute visto de novo repete os dele.
static func fresh(key: int, kind: int, luck: Array) -> Array:
	var id := Vector2i(key, kind)
	if _falls.has(id):
		return _falls[id]
	var out := luck.duplicate()
	if _latest.has(kind):
		for n in 3:
			var last: float = _latest[kind][n]
			var gap := fposmod(float(luck[n]) - last, 1.0)
			if minf(gap, 1.0 - gap) < 0.27:
				out[n] = fposmod(last + 0.27 + 0.46 * float(luck[n]), 1.0)
	_latest[kind] = out
	if _falls.size() > 64:
		_falls.clear()
	_falls[id] = out
	return out


## `shown` e `before`: os pontos na tela nos dois últimos quadros, com `gap` segundos entre eles.
## `spin` é o giro que o golpe deu, no sentido do giro da cabeça, e `awake` vale 1 para quem
## caiu mas não apagou. `luck` são dois números de 0 a 1 que só dependem da luta.
func start(shown: PackedVector3Array, before: PackedVector3Array, gap: float, goal: PackedVector3Array, unit: float, spin: float, lateral: float, awake: float, luck: Vector2, clock: float, wall: float, how := {}) -> void:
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
	if int(how.get("kind", -1)) >= 0 and awake <= 0.0:
		_go_out(shown, before, speed, how, spin, lateral, luck)


## Massa de cada ponto de quem apagou: tronco 50%, cabeça 8%, cada perna 16%, cada braço 5%.
const WEIGHT: Array[float] = [0.34, 0.42, 0.52, 0.48, 0.48, 1.35, 1.35, 2.0, 2.0, 0.40, 0.40, 0.50, 0.50, 0.95, 0.95, 2.6, 2.6]
## Osso, ponto de onde sai, ponto aonde vai e se é medido no peito (0) ou na bacia (1).
const LIMBS := [[SH, EL, 0], [SH + 1, EL + 1, 0], [EL, WR, 0], [EL + 1, WR + 1, 0], [HP, KN, 1], [HP + 1, KN + 1, 1], [KN, AN, 1], [KN + 1, AN + 1, 1]]


func _go_out(shown: PackedVector3Array, before: PackedVector3Array, speed: float, how: Dictionary, spin: float, lateral: float, luck: Vector2) -> void:
	_kind = int(how.kind)
	_face = Vector3(how.get("face", Vector3.RIGHT))
	_give = PackedFloat32Array(WEIGHT)
	# Quem levou o golpe já dobrado para a frente cai para a frente: empurrado para trás, o tronco ficaria de pé outra vez.
	var ahead := bool(how.get("ahead", _kind == 1)) or _kind == 3 and (points[NECK] - points[HIP]).normalized().dot(_face) > 0.60
	var force := clampf(float(how.get("force", 1.0)), 0.4, 1.8)
	var side := _face.cross(Vector3.UP)
	# O corpo entra na queda com a velocidade que tinha, sem o tranco de um quadro só.
	for k in COUNT:
		var v := (shown[k] - before[k]) * speed
		# Quem apagou não empurra mais o chão: o que subia para de subir.
		v.y = minf(v.y, (0.4 if k > NECK and k < HP else 0.0) * _u * STEP)
		_was[k] = points[k] - v.limit_length(7.0 * _u * STEP)
	var sole := minf(points[AN].y, points[AN + 1].y)
	var tall := maxf(0.5, points[NECK].y - sole)
	var go := Vector3.ZERO
	var hips := 0.0
	# A linha do golpe no mundo diz para que lado ele cai: o gancho e o chute levam o corpo para onde a mão e a canela iam.
	var way: Vector3 = how.get("way", Vector3.ZERO)
	way.y = 0.0
	var across := clampf(way.normalized().dot(side), -1.0, 1.0) if way.length() > 0.25 else clampf(lateral, -1.0, 1.0)
	if way.length() > 0.25:
		spin = float(how.get("yaw", 0.0))
	# Dois nocautes com o mesmo golpe não podem ser a mesma queda: quanto o corpo anda, quanto a bacia acompanha, qual perna
	# segura um instante a mais, quanto ele torce e como os braços ficam mudam de um para o outro.
	var dice: Array = how.get("dice", [0.5, 0.5, 0.5])
	var way_of := float(dice[0])
	var far := float(dice[1])
	var drop := float(dice[2])
	var sits := false
	match _kind:
		0:
			if way_of < 0.20:
				_prop = 0 if float(dice[1]) < 0.5 else 1
				_prop_s = lerpf(0.10, 0.19, drop)
			sits = way_of >= 0.20 and way_of < 0.50
			_plank = way_of > 0.82
		1:
			_plank = way_of < 0.30
			if way_of > 0.72:
				_prop = 0 if across < 0.0 else 1
				_prop_s = lerpf(0.08, 0.16, drop)
		2:
			if way_of < 0.34:
				_prop = 0 if float(dice[1]) < 0.5 else 1
				_prop_s = lerpf(0.10, 0.20, drop)
	_arms = 0 if float(dice[1]) < 0.45 else (1 if float(dice[1]) < 0.75 else 2)
	match _kind:
		1:
			# Ia para a frente quando levou: o tronco passa por cima dos joelhos antes de as pernas dobrarem.
			go = _face * (3.9 + 0.8 * force) * (1.0 - 0.30 * absf(across)) * lerpf(1.28, 0.45, far)
			hips = lerpf(0.10, 0.42, drop)
		2:
			go = (_face if ahead else -_face) * (1.3 + 0.5 * force) * lerpf(0.70, 1.30, far)
			hips = lerpf(0.16, 0.50, drop)
		3:
			# A árvore cai inteira, ou um joelho cede no caminho e ela gira em volta da outra perna, ou o quadril quebra e ele senta duro.
			go = ((_face if ahead else -_face) * (1.0 - lerpf(0.05, 1.45, far) * absf(across)) + side * across).normalized() * (6.4 + 2.2 * force) * lerpf(0.60, 1.12, drop)
			hips = 0.5
			if way_of < 0.34:
				_prop = 0 if float(dice[1]) < 0.5 else 1
				_prop_s = lerpf(0.07, 0.16, drop)
			elif way_of > 0.70:
				hips = 0.80
				_sag = true
		_:
			go = -_face * (3.0 + 1.5 * force) * (1.0 - 0.40 * absf(across)) * lerpf(0.84, 1.16, float(dice[1]))
			hips = lerpf(0.28, 0.52, drop)
			if sits:
				# As pernas somem e ele senta: a bacia vai primeiro, as costas e a cabeça depois.
				go *= 0.76
				hips = 0.95
	if _kind != 3:
		go += side * (across * (2.9 + 0.9 * force) * lerpf(0.55, 1.25, far) + (drop - 0.5) * lerpf(3.0, 0.4, absf(across)))
	for k in COUNT:
		if k >= AN:
			_was[k] = points[k]
			continue
		var share := clampf((points[k].y - sole) / tall, 0.0, 1.15)
		var w := share * hips * 2.0 if share < 0.5 else lerpf(hips, 1.0, share * 2.0 - 1.0)
		if _kind == 3:
			w = share
		_was[k] -= go * w * _u * STEP
		# O tranco do golpe e a queda são o mesmo impulso: fica o maior dos dois, não a soma.
		var line := go.normalized()
		var fast := ((points[k] - _was[k]) / (STEP * _u)).dot(line)
		_was[k] += line * clampf(fast - go.length() * w * 1.1, 0.0 if _kind != 1 else -9.0, 9.0) * _u * STEP
	# A cabeça gira antes do tronco, e o tronco torce atrás dela.
	for s in 2:
		var out := 1.0 if s == 0 else -1.0
		_was[SH + s] -= _face * out * spin * lerpf(1.6, 9.0, drop * lerpf(0.5, 1.0, absf(across))) * _u * STEP
	# Golpe reto não escolhe lado: de joelhos ele tomba para um ou para o outro.
	_tip = go.normalized().rotated(Vector3.UP, (way_of - 0.5) * 2.6 * (1.0 - 0.85 * absf(across)))
	_sway = lerpf(0.5, 1.6, smoothstep(0.35, 0.85, absf(across)))
	var chest := chest_of(points)
	var pelvis := pelvis_of(points)
	_set.resize(LIMBS.size())
	for n in LIMBS.size():
		var l: Array = LIMBS[n]
		_set[n] = (pelvis if l[2] == 1 else chest).transposed() * (points[l[1]] - points[l[0]]).normalized()
	_stiff = _set.duplicate()
	for s in 2:
		var out := 1.0 if s == 0 else -1.0
		# Duro: as pernas esticam quase até o fim e o corpo tomba inteiro.
		_stiff[4 + s] = Vector3(_set[4 + s].x * 0.45 + 0.06, -1.0, 0.14 * out).normalized()
		# Um joelho cede mais do que o outro enquanto ele tomba.
		var knee := 0.20 + 0.75 * (way_of if s == 0 else 1.0 - way_of) * drop
		_stiff[6 + s] = Vector3(_stiff[4 + s].x - knee, -1.0, 0.10 * out).normalized()
		_stiff[s] = Vector3(0.10, -0.85, 0.42 * out).normalized()
		_stiff[2 + s] = Vector3(0.78, 0.52, -0.10 * out).normalized()
	if _kind == 3 and _arms > 0:
		_fence_s = lerpf(1.2, 2.6, luck.y)
		for s in 2:
			var out := 1.0 if s == 0 else -1.0
			if _arms == 1:
				# Os dois braços fecham no peito.
				_stiff[s] = Vector3(0.42, -0.84, 0.34 * out).normalized()
				_stiff[2 + s] = Vector3(0.40, 0.88, -0.28 * out).normalized()
			else:
				# Ou esticam para baixo, duros ao lado do corpo.
				_stiff[s] = Vector3(0.06, -0.96, 0.28 * out).normalized()
				_stiff[2 + s] = Vector3(0.22, -0.96, 0.10 * out).normalized()
	elif _kind == 3 or luck.x < 0.30:
		_fence = 0 if (spin if absf(spin) > 0.08 else luck.y - 0.5) > 0.0 else 1
		_fence_s = lerpf(1.2, 2.6, luck.y) if _kind == 3 else lerpf(0.7, 1.5, luck.y)
		var out := 1.0 if _fence == 0 else -1.0
		_stiff[_fence] = Vector3(0.93, -0.12, 0.30 * out).normalized()
		_stiff[2 + _fence] = Vector3(0.95, 0.24, 0.02 * out).normalized()


## Quanto o músculo ainda segura o membro `n` agora, em rad/s. Zero é peso morto.
func _hold(n: int) -> float:
	var arm := n < 4
	if arm and _fence == n % 2:
		if _kind != 3:
			# Solto, o braço só enrijece depois de o corpo chegar à lona.
			return (11.0 * smoothstep(0.05, 0.35, age - _down) * (1.0 - smoothstep(_fence_s, _fence_s + 1.1, age)) if _down >= 0.0 else 0.0)
		return 17.0 * smoothstep(0.02, 0.22, age) * (1.0 - smoothstep(_fence_s, _fence_s + 1.1, age))
	if _kind == 3:
		if arm:
			return 13.0 * (1.0 - smoothstep(_fence_s * 0.7, _fence_s, age))
		var falling := 1.0 if _down < 0.0 else 1.0 - smoothstep(0.0, 0.30, age - _down)
		if _prop >= 0 and _prop != n % 2:
			# O joelho deste lado cede, e o corpo gira em volta da perna que ainda está dura.
			falling *= 1.0 - 0.94 * smoothstep(_prop_s, _prop_s + 0.07, age)
		if _sag and n < 6:
			falling *= 1.0 - 0.80 * smoothstep(0.05, 0.20, age)
		return 30.0 * falling * (1.0 - smoothstep(1.0, 1.4, age))
	if arm:
		return 15.0 * (1.0 - smoothstep(0.0, 0.14, age))
	if _kind == 1 and n < 6 and not _plank:
		# De cara a bacia ainda segue o tronco: os joelhos batem e o corpo passa por cima deles esticado.
		return 15.0 * (1.0 - smoothstep(0.0, 0.08, age - _knelt) if _knelt >= 0.0 else 1.0) * (1.0 - smoothstep(0.14, 0.26, age))
	if _plank:
		# Cai reto: o joelho não dobra e o peito chega primeiro.
		return 19.0 * (1.0 - smoothstep(0.30, 0.48, age))
	# A perna apaga em centésimos, uma um nada depois da outra. De cara ela ainda empurra o corpo por um instante.
	var late := 0.03 * (_splay[n % 2] - 0.15) + (0.13 if _kind == 1 else 0.0) + (_prop_s if _prop == n % 2 else 0.0)
	return 24.0 * (1.0 - smoothstep(late, late + 0.05, age))


func _tick_out(goal: PackedVector3Array) -> void:
	age += STEP
	var chest := chest_of(points)
	if _support_at < 0.0 and age > 0.10 and (minf(points[SH].y, points[SH + 1].y) < 0.42 * _u or points[NECK].y < 0.46 * _u):
		_support_at = age
		_rest_side = chest.z
		_rest_line = chest.y.slide(Vector3.UP)
		_low_core = (points[HIP].y + points[NECK].y) * 0.5
	var pelvis := pelvis_of(points)
	var v := PackedVector3Array()
	v.resize(COUNT)
	for k in COUNT:
		v[k] = (points[k] - _was[k]) / STEP
		v[k].y -= GRAVITY * _u * STEP
	var free := v.duplicate()
	for n in LIMBS.size():
		var w := _hold(n)
		var l: Array = LIMBS[n]
		var a: int = l[0]
		var b: int = l[1]
		var bone := points[b] - points[a]
		var rel := v[b] - v[a]
		var total := _give[a] + _give[b]
		var pull := Vector3.ZERO
		if w > 0.01:
			var dir := _set[n].lerp(_stiff[n], smoothstep(0.02, 0.26, age)) if _kind == 3 or n < 4 and _fence == n % 2 or _kind == 1 and n in [4, 5] else _set[n]
			var want := (pelvis if l[2] == 1 else chest) * (dir.normalized() * bone.length())
			pull = (want - bone) * (w * w * STEP) - rel * minf(0.9, 1.6 * w * STEP)
		# Tecido, tendão e pele freiam o balanço do membro solto, mais ainda deitado.
		pull -= rel * (1.6 if _down < 0.0 else 5.5) * STEP
		v[b] += pull * (_give[b] / total)
		v[a] -= pull * (_give[a] / total)
	# O pescoço só segura um resto: a cabeça atrasa, chicoteia e bate.
	var stem := points[HEAD] - points[NECK]
	var nape := (chest.y * stem.length() - stem) * (30.0 * STEP * (1.0 - _lax()) if _kind != 3 else 260.0 * STEP * float(_down < 0.0)) - (v[HEAD] - v[NECK]) * 2.4 * STEP
	v[HEAD] += nape * 0.7
	v[NECK] -= nape * 0.3
	if _kind != 3 and age > 0.1:
		# Ninguém segura o joelho: ele abre para fora em vez de fazer ponte com a bacia no ar.
		for s in 2:
			var bent := clampf((points[KN + s].y - points[AN + s].y) / (1.4 * _u), 0.0, 1.0)
			v[KN + s] += pelvis.z * (1.0 if s == 0 else -1.0) * bent * (9.0 + 9.0 * _splay[s]) * _u * STEP
	_no_spin(v, free)
	if _knelt < 0.0 and age > 0.05 and minf(points[KN].y, points[KN + 1].y) < RADIUS[KN] * _u * 1.3:
		_knelt = age
	if _knelt >= 0.0 and _down < 0.0 or _down >= 0.0 and _kind != 3 and chest.y.y > 0.40:
		# Ninguém apagado fica ajoelhado: sem músculo na coluna, o tronco passa da bacia e tomba.
		var lean := points[NECK] - points[HIP]
		lean.y = 0.0
		var way := (_tip * _sway * _u + lean).normalized()
		if age > 0.75:
			# Sentado sobre as pernas dobradas ele ainda ficaria em pé como um tripé: tomba para o lado que tem menos apoio.
			var base := (points[KN] + points[KN + 1] + points[AN] + points[AN + 1]) * 0.25
			var off_base := points[NECK] - base
			off_base.y = 0.0
			way = way.lerp(off_base.normalized(), smoothstep(0.75, 1.0, age)).normalized()
		# Só enquanto o tronco está em pé sobre os joelhos; inclinado, o peso faz o resto.
		var upright := 1.0 - smoothstep(0.25, 0.60, lean.length() / _spine) * (1.0 - smoothstep(0.65, 0.95, age))
		# Ajoelhado sem apoio de tronco, a linha de gravidade sai da
		# base dos joelhos. Acelerar a inclinação, sem empurrar o pé.
		if _kind == 2 and _knelt >= 0.0 and _down < 0.0:
			# Um joelho que já estava baixo ao receber o golpe trava
			# antes de a bacia ganhar velocidade. Se o corpo já vinha
			# caindo, a inércia da própria queda basta para o giro.
			var support := 1.0 - smoothstep(0.12, 0.32, _knelt)
			var folding := smoothstep(0.37, 0.55, age - _knelt)
			upright += support * folding * smoothstep(0.15, 0.60, chest.y.y)
		var topple := way * ((40.0 if _kind == 2 else 24.0) * upright * smoothstep(0.0, 0.12, age - (_knelt if _knelt >= 0.0 else _down)) * _u * STEP)
		var moved := 0.0
		for k: int in [NECK, HEAD, SH, SH + 1]:
			_energy += maxf(0.0, topple.dot(v[k] + topple * 0.5)) / _give[k]
			v[k] += topple
			moved += 1.0 / _give[k]
		# A bacia recua o tanto que o peito avança: dobra no lugar, e não mergulha puxando as pernas.
		var seat := 1.0 / _give[HIP] + 1.0 / _give[HP] + 1.0 / _give[HP + 1]
		for k: int in [HIP, HP, HP + 1]:
			v[k] -= topple * (0.7 * moved / seat)
	if _down >= 0.0:
		# Nem de bacia no ar: a perna mole dobrada debaixo dele escapa para um lado e o quadril assenta.
		var high := smoothstep(0.75, 1.5, points[HIP].y / _u) * smoothstep(0.0, 0.12, age - _down) * (1.0 - smoothstep(0.7, 1.3, age - _down))
		var flank := Vector3(pelvis.z.x, 0.0, pelvis.z.z).normalized() * (1.0 if _tip.dot(pelvis.z) >= 0.0 else -1.0)
		for k: int in [HIP, HP, HP + 1]:
			var slip := (flank * (30.0 if _support_at < 0.0 else 5.0) + Vector3.DOWN * 34.0) * high * _u * STEP
			_energy += maxf(0.0, slip.dot(v[k] + slip)) / _give[k]
			v[k] += slip
	if _down >= 0.0 and absf(chest.y.y) < 0.5:
		# Ninguém apagado se equilibra em cima de um ombro só: o tronco acaba de rolar para o lado em que já pende.
		var edge := smoothstep(0.30, 0.55, absf(chest.z.y)) * smoothstep(0.05, 0.2, age - _down) * (1.0 - smoothstep(0.7, 1.0, age - _down))
		if edge > 0.0:
			var top := SH if points[SH].y > points[SH + 1].y else SH + 1
			var over := (points[top] - points[2 * SH + 1 - top]).slide(chest.y).slide(Vector3.UP)
			var way := over.normalized() if over.length() > 0.05 * _u else (chest.x * (1.0 if _roll_to >= 0.0 else -1.0)).slide(Vector3.UP).normalized()
			var roll := way * (16.0 * edge * _u * STEP)
			_energy += maxf(0.0, roll.dot(v[top] + roll)) / _give[top]
			v[top] += roll
	if _down >= 0.0:
		# Carne na lona não desliza nem rola para sempre: passado o baque, o que resta do movimento morre em décimos.
		var calm := exp(-7.0 * smoothstep(0.35, 1.1, age - _down) * STEP)
		for k in COUNT:
			if points[k].y < (RADIUS[k] + 0.5) * _u:
				v[k] *= calm
	if age > 0.12 and _kind != 3 or _down >= 0.0:
		# Perna sem músculo não sobe sozinha: o tranco do tronco que bate a balança um pouco e o peso a traz de volta.
		var sag := 1.0 - exp(-(38.0 if _down >= 0.0 else 9.0) * STEP)
		var foot_drag := 5.0 if _down >= 0.0 or _knelt >= 0.0 else 0.0
		if _kind == 0 and _knelt < 0.0 and _down < 0.0:
			# Sem o apoio dos dois pés, os tendões freiam a chicotada
			# das pernas de quem caiu para trás.
			foot_drag = 7.0 * smoothstep(0.18, 0.55, minf(points[AN].y, points[AN + 1].y) / _u)
		for k: int in range(KN, COUNT):
			if v[k].y > 0.0:
				v[k].y -= v[k].y * sag
			if k >= AN:
				# No desabamento os pés que ainda raspam a lona perdem
				# velocidade antes de o primeiro joelho encostar.
				var drag_leg := foot_drag
				if _kind == 2 and _knelt < 0.0:
					drag_leg += 9.0 * (1.0 - smoothstep(0.13, 0.52, points[k].y / _u))
				v[k] -= Vector3(v[k].x, 0.0, v[k].z) * (1.0 - exp(-drag_leg * STEP))
	if _down >= 0.0 and _kind != 3:
		# De bruços a canela não fica em pé: ela estica para longe da bacia e desce até a lona.
		for s in 2:
			var tall := smoothstep(0.35, 1.0, points[AN + s].y / _u) * smoothstep(0.05, 0.25, age - _down) * (1.0 - smoothstep(0.9, 1.5, age - _down))
			var long := points[KN + s] - points[HP + s]
			long.y = 0.0
			if tall > 0.0 and points[AN + s].y > points[KN + s].y and long.length_squared() > 0.0001:
				var fold := (long.normalized() * 34.0 + Vector3.DOWN * 22.0) * tall * _u * STEP
				for k: int in [AN + s, TO + s]:
					_energy += maxf(0.0, fold.dot(v[k] + fold)) / _give[k]
					v[k] += fold
	if _support_at >= 0.0:
		# Absorve a velocidade lateral e o ressalto, sem frear a queda
		# vertical da parte que continua no ar. O passo é fixo a 120 Hz.
		var friction := exp(-18.0 * STEP)
		for k: int in CORE:
			v[k].x *= friction
			v[k].z *= friction
			if v[k].y > 0.0:
				v[k].y *= exp(-42.0 * STEP)
	# Puxão de leve para o lugar onde o palco desenhou a queda: o médico, o árbitro e quem bateu se guiam por ele.
	var off := (goal[HIP] + goal[NECK] - points[HIP] - points[NECK]) * 0.5
	var drag := Vector3(off.x, 0.0, off.z).limit_length(1.6 * _u) * (2.0 * smoothstep(0.1, 0.4, age) * (1.0 if _down < 0.0 else 1.0 - smoothstep(0.1, 0.5, age - _down)) * STEP)
	for k in [HIP, NECK, HEAD, SH, SH + 1, HP, HP + 1]:
		v[k] += drag
	for k in COUNT:
		_was[k] = points[k]
		points[k] += v[k].limit_length(30.0 * _u) * STEP
	for n in PASSES:
		_bones()
		var loose := points.duplicate()
		_trunk()
		_limits()
		if _down < 0.0:
			_no_spin(points, loose)
		_canvas(n == PASSES - 1)
	if _knelt < 0.0 and _down < 0.0 and age <= 0.14:
		# O pé que estava no nível da lona é erguido até a espessura dele. Esse ajuste não pode virar um pulo.
		for k: int in [HIP, HP, HP + 1, KN, KN + 1, AN, AN + 1, TO, TO + 1]:
			_was[k].y += maxf(0.0, points[k].y - _was[k].y) * 0.85
	if _support_at >= 0.0:
		var mid_y := (points[HIP].y + points[NECK].y) * 0.5
		_low_core = minf(_low_core, mid_y)
		# O peso do tronco comprime o tecido. Uma canela presa pode
		# afastar a bacia, mas não erguer o corpo todo de novo.
		var excess := maxf(0.0, mid_y - _low_core - 0.11 * _u)
		if excess > 0.0:
			for k: int in CORE:
				points[k].y = maxf(RADIUS[k] * _u, points[k].y - excess)
		# A própria projeção das juntas pode recriar impulso depois do contato.
		# Dissipar a parcela ascendente antes de o Verlet reaproveitá-la.
		for k: int in CORE:
			var rise := points[k].y - _was[k].y
			if rise > 0.0:
				_was[k].y += rise * 0.85
	elif _kind != 3 and (_knelt >= 0.0 or _down >= 0.0):
		# Ao cair de costas, o joelho pode dobrar sob o corpo. O impacto
		# dissipa a subida do tronco sem travar sua rotação sobre a bacia.
		var lift := (points[HIP].y - _was[HIP].y + points[NECK].y - _was[NECK].y) * 0.5
		if _kind == 0 and _down < 0.0 and lift > 0.0:
			for k: int in CORE:
				_was[k].y += lift * 0.80
		# O peito solto que bate na coxa ou chega ao fim da junta não volta: carne não é mola.
		for k: int in [NECK, HEAD, SH, SH + 1]:
			var rise := points[k].y - _was[k].y
			if rise > 0.0:
				_was[k].y += rise * 0.88
	if _kind != 3 and _knelt >= 0.0 and age - _knelt > 0.10 or _down >= 0.0 and age - _down > 0.08:
		for k: int in range(KN, COUNT):
			points[k].y = minf(points[k].y, _was[k].y + (5.0 if _down < 0.0 else 2.0) * _u * STEP)
	if _down >= 0.0 and age - _down > 0.5 and chest.y.y < 0.35:
		# Junta que estava travada e cede de uma vez não chicoteia a perna de quem já está deitado: o membro escorrega.
		var most := lerpf(lerpf(18.0, 3.0, smoothstep(0.5, 1.1, age - _down)), 0.5, smoothstep(1.2, 1.9, age - _down)) * _u * STEP
		var done := smoothstep(1.2, 1.9, age - _down)
		for k in COUNT:
			# Tronco e pernas param de vez; o braço ainda desce da postura de esgrima.
			points[k] = _was[k] + (points[k] - _was[k]).limit_length(most if k >= EL and k < HP else most * (1.0 - done))
	_spend()
	_head_roll(smoothstep(0.0, 0.5, age - _down) if _down >= 0.0 else 0.0)
	var fast := 0.0
	for k in COUNT:
		fast = maxf(fast, points[k].distance_squared_to(_was[k]))
	_still = _still + STEP if fast < pow(0.12 * _u * STEP, 2.0) else 0.0
	resting = age > 1.6 and _still > 0.25 and age > _fence_s + 1.4 or age > 9.0


## Peso morto só perde energia: o que a correção de uma junta der a mais sai da velocidade. Sem isto a batida do tronco
## jogava as pernas para o alto depois de ele já estar na lona.
func _spend() -> void:
	var high := 0.0
	var moving := 0.0
	for k in COUNT:
		var m := 1.0 / _give[k]
		high += m * GRAVITY * _u * points[k].y
		moving += 0.5 * m * points[k].distance_squared_to(_was[k]) / (STEP * STEP)
	var over := high + moving - _energy
	if over > 0.0 and moving > 0.0 and (_down >= 0.0 or _knelt >= 0.0 and _kind != 3):
		# Antes de o tronco bater na lona ela só freia: zerada, a conta segurava o corpo sentado no ar.
		var keep := sqrt(clampf(1.0 - over / moving, 0.0 if _down >= 0.0 else 0.87, 1.0))
		for k in COUNT:
			var go := points[k] - _was[k]
			_was[k] = points[k] - go * keep
			if go.y < 0.0 and points[k].y > (RADIUS[k] + (0.04 if k == HEAD else 0.25)) * _u:
				# O que ainda está no ar continua caindo: sem isto a perna parava pendurada enquanto o tronco assentava.
				_was[k].y = points[k].y - go.y
		moving *= keep * keep
	_energy = high + moving


## Músculo e articulação são forças de dentro: não empurram nem giram o corpo inteiro. `now` volta com a soma de `before`.
func _no_spin(now: PackedVector3Array, before: PackedVector3Array) -> void:
	var mass := 0.0
	var mid := Vector3.ZERO
	var push := Vector3.ZERO
	for k in COUNT:
		var m := 1.0 / _give[k]
		mass += m
		mid += points[k] * m
		push += (now[k] - before[k]) * m
	mid /= mass
	push /= mass
	var turn := Vector3.ZERO
	var xx := 0.0
	var yy := 0.0
	var zz := 0.0
	var xy := 0.0
	var xz := 0.0
	var yz := 0.0
	for k in COUNT:
		var m := 1.0 / _give[k]
		var r := points[k] - mid
		turn += r.cross(now[k] - before[k] - push) * m
		xx += m * (r.y * r.y + r.z * r.z)
		yy += m * (r.x * r.x + r.z * r.z)
		zz += m * (r.x * r.x + r.y * r.y)
		xy -= m * r.x * r.y
		xz -= m * r.x * r.z
		yz -= m * r.y * r.z
	var inertia := Basis(Vector3(xx, xy, xz), Vector3(xy, yy, yz), Vector3(xz, yz, zz))
	if absf(inertia.determinant()) < 0.001:
		return
	var w := inertia.inverse() * turn
	for k in COUNT:
		now[k] -= push + w.cross(points[k] - mid)


## Atrito de Coulomb na lona: o que escorrega é o que o peso não segura.
func _canvas(last: bool) -> void:
	for k in COUNT:
		var floor_y := RADIUS[k] * _u
		if points[k].y < floor_y:
			var deep := floor_y - points[k].y
			var fall := (_was[k].y - points[k].y) / (STEP * _u)
			points[k].y = floor_y
			var slide := Vector3(points[k].x - _was[k].x, 0.0, points[k].z - _was[k].z)
			var mu := 1.5 if k >= AN else (0.9 if k < EL or k >= HP else 0.6)
			if _kind >= 0 and _down < 0.0 and k >= KN:
				# Pernas dobradas que fizeram calço embaixo dele escorregam, e o corpo termina de cair.
				mu *= 1.0 - 0.9 * smoothstep(0.55, 0.85, age)
			points[k] -= slide.limit_length(mu * deep)
			if last:
				if k in [HIP, NECK, HEAD, SH, SH + 1, HP, HP + 1] and _down < 0.0 and age > 0.1:
					_down = age
				if (k == SH or k == SH + 1) and _drop_shoulder < 0 and age > 0.1:
					_drop_shoulder = k - SH
					_roll_v += (-1.0 if k == SH else 1.0) * clampf(fall, 0.0, 12.0) * 0.263
				# A cabeça quica uma vez na lona; o resto assenta.
				var bounce := (0.24 if k == HEAD else 0.06) * maxf(0.0, _was[k].y - floor_y)
				_was[k].y = floor_y - bounce
		var far := Vector2(points[k].x, points[k].z)
		if far.length() > _wall:
			for n in 8:
				var face := Vector2.from_angle(TAU * float(n) / 8.0)
				var over := far.dot(face) - _wall
				if over > 0.0:
					points[k] -= Vector3(face.x, 0, face.y) * over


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
		if _kind >= 0:
			_tick_out(goal)
		else:
			_tick(from, goal, f, slip)


## Uma pancada em quem já está na lona: o ponto `n` sai com esta velocidade (U/s), e o resto do corpo responde pelos ossos.
func knock(n: int, push: Vector3) -> void:
	if points.size() != COUNT:
		return
	resting = false
	_still = 0.0
	_was[n] -= push * STEP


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
		var fix := d * ((l - _len[n]) / l / (_give[a] + _give[b]))
		points[a] += fix * _give[a]
		points[b] -= fix * _give[b]


## Coluna, caixa do peito e bacia: rígidas por dentro, com torção limitada entre as duas.
func _trunk() -> void:
	var d := points[NECK] - points[HIP]
	var l := maxf(d.length(), 0.0001)
	var fix := d * ((l - _spine) / l * 0.5)
	points[HIP] += fix
	points[NECK] -= fix
	var up := points[NECK] - points[HIP]
	if _support_at >= 0.0 and _rest_line.length_squared() > 0.16:
		# Com o ombro apoiado, uma perna presa não arrasta o tronco em
		# círculo. Limitar só a guinada deixa a bacia terminar de baixar.
		var line := up.slide(Vector3.UP)
		if line.length_squared() > 0.01:
			var yaw := _rest_line.signed_angle_to(line, Vector3.UP)
			var slip := clampf(yaw, -0.36, 0.36) - yaw
			if absf(slip) > 0.0001:
				var pivot := points[NECK].lerp(points[HIP], 0.32)
				var rotation := Basis(Vector3.UP, slip)
				for k: int in CORE:
					points[k] = pivot + rotation * (points[k] - pivot)
				up = points[NECK] - points[HIP]
	var chest := _basis(up, points[SH] - points[SH + 1])
	var pelvis := _basis(up, points[HP] - points[HP + 1])
	var twist := atan2(pelvis.z.cross(chest.z).dot(chest.y), pelvis.z.dot(chest.z))
	var over := twist - clampf(twist, -0.52, 0.52)
	if over != 0.0:
		chest = Basis(chest.y, -over * 0.5) * chest
		pelvis = Basis(pelvis.y, over * 0.5) * pelvis
	if _support_at >= 0.0:
		# A coluna pode baixar até a lona. Só limitamos a rotação em
		# torno dela, transportando o eixo dos ombros até a nova inclinação.
		var normal := _rest_side.slide(chest.y)
		if normal.length_squared() > 0.1:
			var turn := normal.signed_angle_to(chest.z, chest.y)
			var slip := turn - clampf(turn, -0.30, 0.30)
			if absf(slip) > 0.0001:
				var correct := Basis(chest.y, -slip)
				chest = correct * chest
				pelvis = correct * pelvis
	var center := (points[NECK] * 2.0 + points[SH] + points[SH + 1]) * 0.25
	var middle := (_chest[0] + _chest[1]) * 0.25
	points[NECK] = center - chest * middle
	for s in 2:
		points[SH + s] = points[NECK] + chest * _chest[s]
	var base := (points[HIP] * 2.0 + points[HP] + points[HP + 1]) * 0.25
	points[HIP] = base
	points[HP] = base + pelvis.z * _hips
	points[HP + 1] = base - pelvis.z * _hips


## Quanto o pescoço do apagado já soltou depois de o tronco encostar na lona.
func _lax() -> float:
	return smoothstep(0.03, 0.35, age - _down) if _down >= 0.0 and _kind in [0, 1, 2] else 0.0


func _limits() -> void:
	var up := points[NECK] - points[HIP]
	var chest := _basis(up, points[SH] - points[SH + 1])
	var pelvis := _basis(up, points[HP] - points[HP + 1])
	# Pescoço: dobra para a frente e para trás, menos para os lados.
	var stem := chest.transposed() * (points[HEAD] - points[NECK])
	# Já na lona de lado, o pescoço mole deixa a cabeça pousar em vez de ficar suspensa sobre o ombro.
	var bend := Vector2(0.82, lerpf(0.60, 0.86, _lax()))
	var tilt := Vector2(stem.x / bend.x, stem.z / bend.y)
	var size := stem.length()
	var most := size * 0.92
	if tilt.length() > most or stem.y < size * 0.35:
		tilt = tilt.limit_length(most)
		var bent := Vector3(tilt.x * bend.x, 0, tilt.y * bend.y)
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
		if _kind >= 0:
			# A coxa mole roda no quadril: sem isto a canela de quem caiu de bruços com a perna aberta ficava em pé no ar.
			var calf := shin.slide(bone)
			if calf.length() > 0.12 * _u:
				front = front.rotated(bone, clampf(front.signed_angle_to(-calf.normalized(), bone), -HIP_ROLL, HIP_ROLL))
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
		var fix := d * ((least - l) / l / (_give[a] + _give[b]))
		points[a] -= fix * _give[a]
		points[b] += fix * _give[b]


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


## Mesmo corpo, com a pose da transmissão voltando a mandar (quem se levanta do knockdown). A mistura é junta a junta
## (`limbs_3d.gd`): o tronco gira, o braço dá a volta por fora do ombro e a dobra continua do lado em que gente dobra.
static func blend(goal: PackedVector3Array, body: PackedVector3Array, w: float) -> PackedVector3Array:
	var out := body.duplicate()
	if w >= 0.999:
		return out
	var was := [chest_of(goal), pelvis_of(goal)]
	var now := [chest_of(body), pelvis_of(body)]
	var chest := Basis((was[0] as Basis).get_rotation_quaternion().slerp((now[0] as Basis).get_rotation_quaternion(), w))
	var pelvis := Basis((was[1] as Basis).get_rotation_quaternion().slerp((now[1] as Basis).get_rotation_quaternion(), w))
	out[HIP] = goal[HIP].lerp(body[HIP], w)
	out[NECK] = out[HIP] + chest.y * lerpf(goal[HIP].distance_to(goal[NECK]), body[HIP].distance_to(body[NECK]), w)
	var nod := ((was[0] as Basis).transposed() * (goal[HEAD] - goal[NECK])).lerp((now[0] as Basis).transposed() * (body[HEAD] - body[NECK]), w)
	out[HEAD] = out[NECK] + (chest * nod).normalized() * goal[NECK].distance_to(goal[HEAD])
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		out[SH + s] = out[NECK] + chest * ((was[0] as Basis).transposed() * (goal[SH + s] - goal[NECK])).lerp((now[0] as Basis).transposed() * (body[SH + s] - body[NECK]), w)
		out[HP + s] = out[HIP] + pelvis * ((was[1] as Basis).transposed() * (goal[HP + s] - goal[HIP])).lerp((now[1] as Basis).transposed() * (body[HP + s] - body[HIP]), w)
		var arm := Limbs.mix(Limbs.arm_of(was[0], goal[SH + s], goal[EL + s], goal[WR + s], side),
			Limbs.arm_of(now[0], body[SH + s], body[EL + s], body[WR + s], side), w)
		var put := Limbs.arm_at(chest, out[SH + s], arm, goal[SH + s].distance_to(goal[EL + s]), goal[EL + s].distance_to(goal[WR + s]), side)
		out[EL + s] = put[0]
		out[WR + s] = put[1]
		put = Limbs.leg(was[1], PackedVector3Array([goal[HP + s], goal[KN + s], goal[AN + s]]), now[1], PackedVector3Array([body[HP + s], body[KN + s], body[AN + s]]),
			pelvis, out[HP + s], w, goal[HP + s].distance_to(goal[KN + s]), goal[KN + s].distance_to(goal[AN + s]))
		out[KN + s] = put[0]
		out[AN + s] = put[1]
		var a := goal[AN + s].direction_to(goal[TO + s])
		var b := body[AN + s].direction_to(body[TO + s])
		out[TO + s] = put[1] + (a.slerp(b, w) if a.dot(b) > -0.99 else a.lerp(b, w)).normalized() * goal[AN + s].distance_to(goal[TO + s])
	return out


## Peito e bacia pelos pontos, no mesmo quadro de eixos da luta (frente, cima, lado).
static func chest_of(p: PackedVector3Array) -> Basis:
	return _basis(p[NECK] - p[HIP], p[SH] - p[SH + 1])


static func pelvis_of(p: PackedVector3Array) -> Basis:
	return _basis(p[NECK] - p[HIP], p[HP] - p[HP + 1])
