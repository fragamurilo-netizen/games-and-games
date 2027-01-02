extends RefCounted
## Pernas da luta 3D em pé. Em vez de desenhar passos, procura na base gravada (treinos inteiros de
## boxe da Carnegie Mellon, ver tools/captura/passada.py) o instante em que a pessoa andava como o
## lutador precisa andar agora e tinha os pés onde os dele estão, e segue dali. O cérebro da luta
## continua dono do caminho, da distância e do contato: daqui saem o quadril em cima dos pés, o
## joelho, o calcanhar e a hora de cada passo. O pé que apoia fica preso na lona até despregar.
const PATH := "res://data/corpo3d/passada.bin"

## Colunas da base. Pé 0 é o de trás, pé 1 o da frente (o canhoto recebe o espelho).
enum { HIP = 0, HIP_F = 3, HIP_U = 6, CHEST_F = 9, CHEST_U = 12, HEAD_F = 15, HEAD_U = 18, NECK = 21, TOE = 48, HEEL = 51, THIGH = 54, SPEED = 66, PHASE = 68, FREE = 70 }
const LEG_STEP := 9
const CELL := 0.2
## Tempo de um passo dado por conta própria, quando o corpo já saiu de cima do pé.
const CATCH := 0.24
## Quanto o pé no ar pode se desviar do caminho gravado, em pernas por segundo.
const CORRECT := 1.3
## Quem foi gravado lutava boxe quase em linha, com um pé na frente do outro. A base de MMA é mais aberta para o
## lado: os pés gravados entram com esta largura a mais, e a busca compara já descontando.
const WIDE := 1.24
## Passo gravado mais curto que isto, em pernas, não tira o pé da lona.
const TAP := 0.27
## Largura da base, em pernas, abaixo da qual qualquer passo que abra para o lado sai.
const NARROW := 0.34

static var _raw := PackedByteArray()
static var _from := 0
static var _wide := 148
static var _scale := 1.0 / 8192.0
static var _info := {}
static var _cells := {}
static var _ends := PackedInt32Array()
## Por quadro: velocidade (2), velocidade adiante (2), pontas dos pés (4) e fases (2).
static var _marks := PackedFloat32Array()
const MARKS := 10

## Quadro atual da base (com fração), o fim do trecho livre e quando procurar de novo.
var at := -1.0
var _stop := 0
var _wait := 0.0
var _take := ""
var _root := Vector3.INF
var _speed := Vector3.ZERO
## Pés na lona (x, altura, z) da ponta, se estão presos, a sobra da troca e o passo por conta própria.
var toes := [Vector3.ZERO, Vector3.ZERO]
var _held := [false, false]
var _off := [Vector3.ZERO, Vector3.ZERO]
var _since := [0.0, 0.0]
var _own := [-1.0, -1.0]
var _left := [Vector3.ZERO, Vector3.ZERO]
## Onde a gravação queria cada pé no último quadro e a diferença que a troca de trecho deixou.
var _want := [Vector3.ZERO, Vector3.ZERO]
var _slack := [Vector3.ZERO, Vector3.ZERO]
var _live := false
## Passo puxado entre golpes. A base é a de cada atleta, em comprimentos
## de perna. Cada pouso autoriza a transferência para o outro apoio.
var _stance := PackedVector3Array()
var _swing := -1
## Ninguém bate, apanha nem cai neste instante.
var roaming := false
var _gather := -1
var _phase := 0.0
var _beat := 0
var _duration := 0.0
var _landing := Vector3.ZERO
## Tempo desde o último pouso do passo puxado.
var _idle := 9.0
## Passo puxado na guarda. Quanto o pé pode ficar fora da base antes de sair (parado, depressa), em pernas;
## quanto dura o voo (devagar, depressa), em segundos: gente leva de 0,25 a 0,4 s num passo de luta;
## a pausa depois do pouso; o desvio que fura a pausa; e até onde o pé pousa à frente do corpo que anda.
const STEP_OPEN := [0.32, 0.35]
const STEP_TIME := [0.35, 0.21]
const STEP_REST := 0.33
## Andando de verdade a pausa encolhe até este tanto: o passo seguinte sai antes de o corpo passar da base.
const STEP_REST_FAST := 0.05
## Quanto tempo de caminho o pé pousa à frente (devagar, depressa): é ele que recebe o corpo que vem vindo.
const STEP_LEAD := [0.13, 0.18]
## A bacia não desce mais que isto andando, em pernas.
const LOWEST := 0.78
## Andando, o pé de apoio fica na lona até este tanto além do alcance, enquanto o outro não pousa.
const STRETCH := 1.15
const STEP_URGENT := 0.36
const STEP_AHEAD := 0.50
## Quanto a base pode abrir no meio de um deslocamento, em vezes a base do atleta.
const WIDEST := 1.28
## Quanto cada pé está no meio de um passo (0 na lona, 1 no alto): o calcanhar sai primeiro e a ponta vai atrás.
var lift := [0.0, 0.0]
## Desequilíbrio de quem levou uma pancada: com ele o passo sai com menos folga e mais depressa.
var urge := 0.0
## Altura do passo de quem se desloca na guarda, em pernas: a parte fixa, o quanto cresce com o comprimento do passo,
## o mínimo e o máximo. Com 2 cm o pé parecia escorregar na lona; quem luta tira o pé uns 4 a 7 cm.
const STEP_RISE := [0.024, 0.115, 0.032, 0.080]
## O pé que só recolhe a base sobe menos que o que abre o passo.
const STEP_GATHER := 0.72
## Para onde cada pé aponta, no mundo. O pé na lona não muda de rumo: na gravação ele gira uns 5 graus por apoio, e o rumo novo vem no
## passo. Quando a linha da luta vira demais, ele gira na bola do pé de uma vez.
var aim := [Vector3.ZERO, Vector3.ZERO]
var _aim_from := [Vector3.ZERO, Vector3.ZERO]
var _pivot := [false, false]
var _stray := [0.0, 0.0]
var _wry := [0.0, 0.0]
## Quanto a bacia vira com os pés neste quadro, em radianos para a direita gravada (`capture_layer.gd`).
var twist := 0.0
## Rumo de cada pé na base, em graus a partir da linha do rival: o de trás aberto, o da frente um pouco para dentro.
const TOE_OUT := [40.0, 22.0]
## Quanto cada passo foge dele, e a sobra em que o pé apoiado gira: onde começa, onde para e a pressa (graus por segundo). Antes
## disso o rumo errado já pede passo (`TOE_CALL`: a partir de quantos graus, e quantos graus valem uma perna fora do lugar).
const TOE_CALL := Vector2(16.0, 85.0)
const TOE_STRAY := 9.0
const PIVOT := Vector3(34.0, 9.0, 190.0)
## Da gravação: a bacia segue 0,41 do giro do pé de trás e 0,65 do da frente, e vira 6,6 graus para o lado do pé que passa. Aqui vai
## quatro quintos disso: o resto do giro já vem do trecho gravado que toca por baixo.
const FOLLOW := Vector3(0.33, 0.52, 5.3)
## O ponto da lona que o corpo acompanha é o da luta mais isto: a espera e a ida de cada passo (`capture_layer.gd`).
var ride := Vector3.ZERO
## Sobra do quadril, do tronco, dos calcanhares e das coxas quando a base troca de trecho.
var _rest := PackedVector3Array()
var _shown := PackedVector3Array()


static func ready() -> bool:
	if not _info.is_empty():
		return true
	if not FileAccess.file_exists(PATH):
		return false
	var data := FileAccess.get_file_as_bytes(PATH).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	if data.size() < 8 or data.slice(0, 4).get_string_from_ascii() != "NLP1":
		return false
	var size := data.decode_u32(4)
	var info: Dictionary = JSON.parse_string(data.slice(8, 8 + size).get_string_from_utf8())
	_from = 8 + size
	_from += (4 - _from % 4) % 4
	_wide = int(info.campos) * 2
	_scale = 1.0 / float(info.escala)
	_raw = data
	_index(info)
	_info = info
	return true


static func _num(frame: int, col: int) -> float:
	return _raw.decode_s16(_from + frame * _wide + col * 2) * _scale


static func _vec(frame: int, col: int) -> Vector3:
	var o := _from + frame * _wide + col * 2
	return Vector3(_raw.decode_s16(o), _raw.decode_s16(o + 2), _raw.decode_s16(o + 4)) * _scale


## Separa os quadros em que se pode entrar por velocidade, para a busca olhar só os vizinhos.
static func _index(info: Dictionary) -> void:
	var total := int(info.base)
	_ends.resize(total)
	_marks.resize(total * MARKS)
	_cells = {}
	for span: Array in info.faixas:
		var first := int(span[0])
		var count := int(span[1])
		# Até onde dá para seguir sem um soco no meio.
		var stop := first + count - 1
		for f in range(first + count - 1, first - 1, -1):
			if _num(f, FREE) < 0.5:
				stop = f
			_ends[f] = stop
		for f in range(first, first + count):
			var ahead := mini(f + 9, first + count - 1)
			var v := [_num(f, SPEED), _num(f, SPEED + 1), _num(ahead, SPEED), _num(ahead, SPEED + 1),
				_num(f, TOE), _num(f, TOE + 2), _num(f, TOE + LEG_STEP), _num(f, TOE + LEG_STEP + 2), _num(f, PHASE), _num(f, PHASE + 1)]
			for n in MARKS:
				_marks[f * MARKS + n] = v[n]
			if _ends[f] - f < 14 or f - first < 2:
				continue
			# Ninguém entra num trecho de pés juntos: a base de luta tem mais de meia perna.
			var later := mini(f + 10, first + count - 1)
			var width := Vector2(float(v[6]) - float(v[4]), float(v[7]) - float(v[5])).length()
			width += Vector2(_num(later, TOE + LEG_STEP) - _num(later, TOE), _num(later, TOE + LEG_STEP + 2) - _num(later, TOE + 2)).length()
			if width < 1.15:
				continue
			var cell := Vector2i(roundi(float(v[0]) / CELL), roundi(float(v[1]) / CELL))
			var list: PackedInt32Array = _cells.get(cell, PackedInt32Array())
			list.append(f)
			_cells[cell] = list


func reset() -> void:
	at = -1.0
	_live = false
	_take = ""
	_root = Vector3.INF
	_speed = Vector3.ZERO
	_rest = PackedVector3Array()
	_shown = PackedVector3Array()
	_held = [false, false]
	_own = [-1.0, -1.0]
	lift = [0.0, 0.0]
	aim = [Vector3.ZERO, Vector3.ZERO]
	twist = 0.0
	ride = Vector3.ZERO


## Base que o passo recompõe, em pernas: o pé de trás leva um pouco menos que o da frente, que vai adiante do quadril.
## Muda aos poucos: quem cansa encurta a base no passo seguinte, não na hora.
func settle_base(length: float, width: float) -> void:
	_base = Vector2(length, width)
	if _stance.size() == 2:
		_stance = _based()


var _base := Vector2.ZERO


func _based() -> PackedVector3Array:
	return PackedVector3Array([Vector3(-0.46 * _base.x, 0.0, 0.5 * _base.y), Vector3(0.54 * _base.x, 0.0, -0.5 * _base.y)])


## Começa dos pés que o desenho tinha: nenhum pé muda de lugar na troca de dono. O que ainda está no
## ar, na volta de um chute, já desce para a base.
func adopt(rear: Vector3, front: Vector3, high: float) -> void:
	toes = [rear, front]
	_stance.clear()
	_swing = -1
	_gather = -1
	_off = [Vector3.ZERO, Vector3.ZERO]
	for i in 2:
		var up: bool = (toes[i] as Vector3).y > high
		_held[i] = not up
		_own[i] = 0.0 if up else -1.0
		_left[i] = toes[i]
		_want[i] = Vector3.INF
		_slack[i] = Vector3.ZERO
	_live = true
	_wait = 0.0


func live() -> bool:
	return _live


## A linha da luta girou no octógono: o que está na lona continua no mesmo ponto dela, e o corpo ganha a velocidade do giro.
func follow_mat(from: Vector2, to: Vector2) -> void:
	if not _live:
		return
	if _root.is_finite():
		_root = FightStage2D.on_mat(_root, from, to)
	_landing = FightStage2D.on_mat(_landing, from, to)
	for i in 2:
		toes[i] = FightStage2D.on_mat(toes[i], from, to)
		_left[i] = FightStage2D.on_mat(_left[i], from, to)
		aim[i] = (aim[i] as Vector3).rotated(Vector3.UP, from.x - to.x)
		_aim_from[i] = (_aim_from[i] as Vector3).rotated(Vector3.UP, from.x - to.x)
		if (_want[i] as Vector3).is_finite():
			_want[i] = FightStage2D.on_mat(_want[i], from, to)


static func _frame_of(name: String, pick: int) -> Dictionary:
	var list: Array = (_info.golpes as Dictionary).get(name, [])
	return {} if list.is_empty() else list[posmod(pick, list.size())]


## Um quadro. `root`: o ponto da lona embaixo do atleta; `spin`: do eixo gravado para o palco;
## `legs`: coxa mais canela; `strike`: {name, pick, step} do golpe gravado em curso, ou vazio.
func step(root: Vector3, spin: Basis, legs: float, dt: float, tempo: float, strike: Dictionary) -> Dictionary:
	if not _root.is_finite() or _root.distance_to(root) > 0.55 * legs:
		_root = root
		_speed = Vector3.ZERO
	if dt > 0.0001:
		var raw := (root - _root) / (dt * legs)
		_speed = _speed.lerp(raw.limit_length(2.6), 1.0 - exp(-14.0 * dt))
	_root = root
	var own := spin.transposed() * _speed
	var pace := Vector2(own.x, own.z)
	var name := String(strike.get("name", ""))
	var punch := _frame_of(name, int(strike.get("pick", 0))) if name != "" else {}
	var jumped := false
	_wait -= dt
	if not punch.is_empty():
		var to := float(int(punch.at)) + clampf(float(punch.hit) + float(strike.step), 0.0, float(int(punch.n) - 1))
		jumped = _take != String(strike.key)
		_take = String(strike.key)
		at = to
	else:
		if at >= 0.0 and _take == "":
			var clip := Vector2(_num(int(at), SPEED), _num(int(at), SPEED + 1)).length()
			var rate := clampf(maxf(pace.length(), 0.12) / maxf(clip, 0.12), 0.80, 1.20) * lerpf(1.0, tempo, 0.5)
			at += dt * 30.0 * rate
		var urgent := at < 0.0 or _take != "" or at >= float(_stop) - 1.0
		if urgent or _wait <= 0.0:
			var found := _search(root, spin, legs, pace, urgent)
			_wait = 0.16
			if found >= 0:
				at = float(found)
				_stop = _ends[found]
				jumped = true
			elif at < 0.0:
				return {}
		_take = ""
	at = clampf(at, 0.0, float(_raw_count() - 1))
	var a := int(at)
	var b := mini(a + 1, _raw_count() - 1)
	var k := at - float(a)
	var body := PackedVector3Array()
	for col: int in [HIP, HIP_F, HIP_U, CHEST_F, CHEST_U, NECK, HEEL, HEEL + LEG_STEP, THIGH, THIGH + LEG_STEP]:
		body.append(_vec(a, col).lerp(_vec(b, col), k))
	if jumped and _shown.size() == body.size():
		_rest = PackedVector3Array()
		for n in body.size():
			_rest.append(_shown[n] - body[n])
	if not _rest.is_empty():
		var fade := exp(-dt / 0.09)
		var size := 0.0
		for n in body.size():
			_rest[n] *= fade
			size = maxf(size, _rest[n].length_squared())
			body[n] += _rest[n]
		if size < 0.00004:
			_rest = PackedVector3Array()
	_shown = body.duplicate()
	for i in 2:
		body[6 + i] = _heading(i, body[6 + i], spin, dt, not punch.is_empty())
	_turn_hips(spin, dt)
	# Para onde cada joelho aponta: a dobra gravada em relação à própria perna, somada à direção do pé e da bacia.
	# Assim ela vale mesmo com o pé fora do lugar da gravação e não vira quando a perna estica.
	var knees := []
	var right := body[1].cross(body[2])
	for i in 2:
		var ankle := _vec(a, TOE + i * LEG_STEP).lerp(_vec(b, TOE + i * LEG_STEP), k) + body[6 + i]
		var line := ankle - (body[0] + right * (0.13 if i == 0 else -0.13))
		var foot := (Vector3(-body[6 + i].x, 0.0, -body[6 + i].z) / 0.15).limit_length(1.0)
		knees.append(spin * (body[8 + i].slide(line.normalized()) + foot * 0.25 + body[1] * 0.35))
	var hip := body[0]
	if _stance.is_empty() and _base != Vector2.ZERO:
		_stance = _based()
	if _stance.is_empty():
		for i in 2:
			var rest := spin.transposed() * ((toes[i] as Vector3) - root) / legs
			var side := 1.0 if i == 0 else -1.0
			var reach := clampf(rest.x, -0.37, -0.22) if i == 0 else clampf(rest.x, 0.33, 0.47)
			_stance.append(Vector3(reach, 0.0, side * clampf(side * rest.z, 0.10, 0.155)))
	if punch.is_empty() and _own[0] < 0.0 and _own[1] < 0.0:
		hip += _shuffle(root, spin, legs, dt, tempo, own)
		# Se entrar um golpe, o ponto inicial é o apoio recém-assumido,
		# mesmo quando a última gravação de um soco ficou muitos passos atrás.
		for i in 2:
			_want[i] = toes[i]
			_held[i] = _swing != i and (toes[i] as Vector3).y < 0.001
		# Ao abrir a base o joelho cede antes que o limite anatômico
		# obrigue o ponto de apoio a escorregar para dentro.
		var center := root + spin * Vector3(hip.x, 0.0, hip.z) * legs
		var far := maxf(center.distance_to(toes[0]), center.distance_to(toes[1])) / legs
		var span := maxf(0.0, far - 0.15)
		hip.y = minf(hip.y, sqrt(maxf(LOWEST * LOWEST, 1.0 - span * span)))
	else:
		# O soco reassume a passada gravada a partir da posição atual.
		_swing = -1
		_gather = -1
		for i in 2:
			_foot(i, a, b, k, root, spin, legs, dt, jumped)
	_reach(root + spin * Vector3(hip.x, 0.0, hip.z) * legs, legs, hip.y)
	return {"hip": hip, "pelvis_f": body[1], "pelvis_u": body[2], "chest_f": body[3], "chest_u": body[4], "neck": body[5],
		"toes": [toes[0], toes[1]], "heels": [spin * body[6] * legs, spin * body[7] * legs], "knees": knees}


## O calcanhar do pé `i`, no eixo gravado: a altura é a da gravação e o rumo é o deste pé. No soco o pé gira com o golpe.
func _heading(i: int, heel: Vector3, spin: Basis, dt: float, punching: bool) -> Vector3:
	var flat := Vector3(heel.x, 0.0, heel.z)
	var recorded := (spin * -flat).normalized()
	if aim[i] == Vector3.ZERO:
		aim[i] = recorded
		_aim_from[i] = recorded
	if punching or float(_own[i]) >= 0.0:
		aim[i] = _bend(aim[i], recorded, 1.0 - exp(-dt * 16.0))
		_pivot[i] = true
	else:
		var out := deg_to_rad(float(TOE_OUT[i]) + float(_stray[i]))
		var goal := (spin * Vector3(cos(out), 0.0, sin(out))).normalized()
		_wry[i] = rad_to_deg((aim[i] as Vector3).angle_to(goal))
		if _swing == i:
			if _phase <= 0.0 or _pivot[i]:
				_aim_from[i] = aim[i]
			_pivot[i] = false
			aim[i] = _bend(_aim_from[i], goal, smoothstep(0.05, 0.9, _phase))
		else:
			var off := float(_wry[i])
			if off > PIVOT.x:
				_pivot[i] = true
			if _pivot[i]:
				aim[i] = _bend(aim[i], goal, minf(1.0, PIVOT.z * smoothstep(0.0, 22.0, off) * dt / maxf(off, 0.01)))
				_pivot[i] = off > PIVOT.y
	return spin.transposed() * -(aim[i] as Vector3) * flat.length() + Vector3.UP * heel.y


static func _bend(a: Vector3, b: Vector3, w: float) -> Vector3:
	var turn := a.signed_angle_to(b, Vector3.UP)
	return a.rotated(Vector3.UP, turn * w).normalized()


## A bacia nasce dos pés: vira com o rumo deles e, no passo, para o lado do pé que passa.
func _turn_hips(spin: Basis, dt: float) -> void:
	var inv := spin.transposed()
	var want := 0.0
	for i in 2:
		var d := inv * (aim[i] as Vector3)
		want += float(FOLLOW[i]) * wrapf(atan2(d.z, d.x) - deg_to_rad(float(TOE_OUT[i])), -PI, PI)
	if _swing >= 0:
		want += deg_to_rad(FOLLOW.z) * sin(PI * _phase) * (1.0 if _swing == 1 else -1.0)
	twist = lerpf(twist, clampf(want, -0.42, 0.42), 1.0 - exp(-dt * 7.0))


## Abre com o pé do lado do deslocamento, depois recompõe a largura.
## A base gira com a linha de luta, mas o ponto de apoio fica no mundo.
func _shuffle(root: Vector3, spin: Basis, legs: float, dt: float, tempo: float, velocity: Vector3) -> Vector3:
	var inv := spin.transposed()
	if _swing < 0:
		var side := absf(velocity.z) > absf(velocity.x)
		var lead := velocity.z < 0.0 if side else velocity.x > 0.0
		var first := 1 if lead else 0
		var speed := velocity.length()
		# A mudança de peso cabe entre os apoios. Só abrir nova passada
		# quando a base não comporta a projeção do próximo deslocamento.
		# O corpo balança em cima dos pés antes de pedir passo, e mais ainda quando anda depressa: aí o passo é
		# mais largo, não mais frequente. Com 0,152 a 0,106 perna saíam de 3 a 4 passinhos por segundo na guarda,
		# com o pé um décimo de segundo no ar: de longe, pernas tremendo.
		var best := lerpf(float(STEP_OPEN[0]), float(STEP_OPEN[1]), smoothstep(0.2, 1.2, speed))
		# Depois de pousar, o pé assenta antes de outro sair. Só o passo urgente fura a pausa.
		_idle += dt
		if _idle < lerpf(STEP_REST, STEP_REST_FAST, smoothstep(0.50, 0.95, speed)):
			best = maxf(best, STEP_URGENT)
		best = lerpf(best, 0.115, urge)
		for i in 2:
			var toe: Vector3 = toes[i]
			toe.y = move_toward(toe.y, 0.0, legs * dt * 1.65)
			toes[i] = toe
			var delta := _stance[i] - inv * (toe - root) / legs
			var ahead := delta + velocity * 0.075
			var score := ahead.length()
			if i == _gather:
				score *= 1.45
			elif i == first and velocity.dot(delta) > 0.0:
				score *= 1.26
			elif _gather < 0 and i != first and speed > 0.10:
				# Da base parada sai primeiro o pé do lado para onde o corpo vai, mesmo que o outro esteja
				# um pouco fora do lugar.
				score *= 0.45
			score += maxf(0.0, absf(float(_wry[i])) - TOE_CALL.x) / TOE_CALL.y
			if score > best:
				_swing = i
				best = score
		if _swing >= 0 and _gather < 0 and speed <= 0.10:
			# O corpo já parou, mas os dois pés ficaram para trás do mesmo lado: a base abre com o pé daquele lado e o outro
			# recolhe. Sem isto o de trás cruzava na frente de quem tinha acabado de andar de lado.
			var off := [_stance[0] - inv * ((toes[0] as Vector3) - root) / legs, _stance[1] - inv * ((toes[1] as Vector3) - root) / legs]
			var drift: Vector3 = (off[0] + off[1]) * 0.5
			var near := 1 if (drift.z < 0.0 if absf(drift.z) > absf(drift.x) else drift.x > 0.0) else 0
			if (off[0] as Vector3).dot(off[1]) > 0.0 and (off[near] as Vector3).length() > 0.5 * (off[_swing] as Vector3).length():
				_swing = near
		if _swing < 0 or (toes[1 - _swing] as Vector3).y > 0.001:
			_swing = -1
			return Vector3.ZERO
		var closing := _swing == _gather
		_duration = lerpf(float(STEP_TIME[0]), float(STEP_TIME[1]), smoothstep(0.12, 1.35, speed)) / clampf(tempo, 0.92, 1.08)
		# Ninguém pisa em compasso: na gravação o passo curto e o longo se alternam sem ordem.
		_beat += 1
		_stray[_swing] = TOE_STRAY * sin(float(_beat) * 1.7 + 0.6)
		_duration *= (1.0 + 0.20 * sin(float(_beat) * 2.399)) * (1.0 - 0.30 * urge)
		_phase = 0.0
		_held[_swing] = false
		_left[_swing] = toes[_swing]
		_gather = -1 if closing else 1 - _swing
	var i := _swing
	var other := 1 - i
	var from: Vector3 = _left[i]
	var pivot: Vector3 = toes[other]
	# O último terço do voo já tem destino. O pé que recolhe nunca
	# ultrapassa o de apoio, mesmo quando há uma freada ou um pivô.
	if _phase < 0.64:
		var advance := (velocity * (_duration * (1.0 - _phase) + lerpf(float(STEP_LEAD[0]), float(STEP_LEAD[1]), smoothstep(0.35, 0.8, velocity.length())))).limit_length(STEP_AHEAD)
		var goal := root + spin * (_stance[i] + advance) * legs
		var width := inv * (goal - pivot) / legs
		var sign_x := 1.0 if i == 1 else -1.0
		width.x = sign_x * clampf(sign_x * width.x, 0.22, 0.91 if _base == Vector2.ZERO else _base.x * WIDEST)
		width.z = -sign_x * clampf(-sign_x * width.z, 0.18, 0.68)
		goal = pivot + spin * width * legs
		_landing = goal if _phase == 0.0 else _landing.move_toward(goal, legs * dt * 1.7)
	_phase = minf(1.0, _phase + dt / _duration)
	var arc := maxf(0.0, sin(PI * _phase))
	var rise := clampf(float(STEP_RISE[0]) + float(STEP_RISE[1]) * from.distance_to(_landing) / legs, float(STEP_RISE[2]), float(STEP_RISE[3]))
	# A freada fina do pé é aplicada uma só vez, na malha (Biomech.Foot).
	# A curva da captura continua levando a velocidade para a queda.
	var toe := from.lerp(_landing, smoothstep(0.0, 1.0, _phase))
	# O pé sai da lona de uma vez e pousa de uma vez: com a curva achatada nas pontas ele passava metade do passo rente a ela.
	toe.y += legs * rise * pow(arc, 1.3) * (STEP_GATHER if _gather < 0 else 1.0)
	toes[i] = toe
	lift[i] = sin(PI * clampf(_phase * 1.25, 0.0, 1.0))
	if _phase >= 1.0:
		_swing = -1
		_held[i] = true
		lift[i] = 0.0
		_idle = 0.0
	# O quadril baixa e fica sobre a perna carregada durante o voo.
	var load := (inv * (pivot - root) / legs).limit_length(0.42)
	load.y = -0.12
	# O joelho recebe o passo. A bacia cede mais em altura do que
	# de lado, sem levar o tronco de um extremo ao outro da base.
	return load * Vector3(.052, .078, .052) * (arc * arc)


## Segundos até o pé i pousar na gravação.
static func _flight(from: int, i: int) -> float:
	var last := _raw_count() - 1
	for n in 18:
		if from + n >= last or _num(from + n, PHASE + i) <= 0.0:
			return float(n) / 30.0
	return 0.6


static func _raw_count() -> int:
	return (_raw.size() - _from) / _wide


## O pé i neste quadro. Preso, não sai do lugar; no ar, segue o caminho gravado e a diferença até onde
## ele estava some até o pouso.
func _foot(i: int, a: int, b: int, k: float, root: Vector3, spin: Basis, legs: float, dt: float, jumped: bool) -> void:
	var col := TOE + i * LEG_STEP
	var rel := _vec(a, col).lerp(_vec(b, col), k)
	var ideal := root + spin * Vector3(rel.x, 0.0, rel.z * WIDE) * legs
	ideal.y = maxf(0.0, rel.y) * legs
	# Quando a base muda de trecho, o alvo do passo em curso cede aos poucos.
	if jumped and (_want[i] as Vector3).is_finite():
		_slack[i] = (_want[i] as Vector3) - ideal
	_slack[i] = (_slack[i] as Vector3) * exp(-dt / 0.10)
	_want[i] = ideal + (_slack[i] as Vector3)
	var pa := _num(a, PHASE + i)
	var pb := _num(b, PHASE + i)
	var phase := pa if pb <= 0.0 or pa <= 0.0 else lerpf(pa, pb, k)
	var now: Vector3 = toes[i]
	if float(_own[i]) < 0.0:
		# No passo gravado o calcanhar já vem da gravação.
		lift[i] = move_toward(float(lift[i]), 0.0, dt * 8.0)
	if float(_own[i]) >= 0.0:
		# Passo por conta própria: sai de onde estava e pousa onde o corpo vai estar.
		var t := minf(1.0, float(_own[i]) + dt / CATCH)
		var from: Vector3 = _left[i]
		var goal: Vector3 = (_want[i] as Vector3) + _speed * legs * (CATCH * (1.0 - t) + 0.06)
		var w := t * t * (3.0 - 2.0 * t)
		var far := Vector2(goal.x - from.x, goal.z - from.z).length() / legs
		now = from.lerp(goal, w)
		# A altura deste passo já era de passo de verdade (2 a 7 cm): só a curva mudou, para sair e pousar de uma vez.
		now.y = lerpf(from.y, 0.0, w) + pow(sin(PI * t), 1.3) * clampf(0.028 + 0.075 * far, 0.03, 0.085) * legs
		_own[i] = t if t < 1.0 else -1.0
		lift[i] = sin(PI * clampf(t * 1.25, 0.0, 1.0))
		if t >= 1.0:
			now.y = 0.0
			_held[i] = true
			lift[i] = 0.0
		toes[i] = now
		return
	# Trecho que começa com o pé já no fim do passo: quem está na lona fica, ou dá o próprio passo.
	var late: bool = _held[i] and phase > 0.5
	if phase <= 0.0 or late:
		if not _held[i]:
			_held[i] = true
		# Assenta sem estalo.
		now.y = lerpf(now.y, 0.0 if late else ideal.y, 1.0 - exp(-24.0 * dt))
		var lost := Vector2(ideal.x - now.x, ideal.z - now.z).length() / legs
		var other := float(_own[1 - i]) >= 0.0 or not bool(_held[1 - i])
		if lost > (0.42 if other else 0.24):
			_own[i] = 0.0
			_left[i] = now
			_held[i] = false
		toes[i] = now
		return
	if _held[i] and not jumped and _tap(i, a, root, spin, legs, now):
		# Passinho de quem quica no lugar: o pé fica onde está.
		now.y = lerpf(now.y, 0.0, 1.0 - exp(-24.0 * dt))
		toes[i] = now
		return
	if _held[i] and not _held[1 - i] and now.y < 0.01 * legs and (now - ideal).length() > 0.06 * legs:
		# O outro ainda está no ar. Este espera na lona: com os dois fora dela o corpo flutuava um quarto de segundo.
		if Vector2(ideal.x - now.x, ideal.z - now.z).length() < 0.42 * legs or float(_own[1 - i]) >= 0.0:
			return
	if _held[i] or jumped or phase < float(_since[i]):
		_held[i] = false
		_off[i] = now - ideal
		_since[i] = phase
		# Falta pouco voo para muita distância: em vez de chicotear até o pouso gravado, dá o próprio passo.
		if Vector2(now.x - ideal.x, now.z - ideal.z).length() / legs > 0.06 + CORRECT * _flight(a, i):
			_own[i] = 0.0
			_left[i] = now
			toes[i] = now
			return
	var gone := smoothstep(0.0, 1.0, clampf((phase - float(_since[i])) / maxf(0.12, 0.94 - float(_since[i])), 0.0, 1.0))
	toes[i] = ideal + (_off[i] as Vector3) * (1.0 - gone)


## O passo gravado que começa agora pousa quase onde o pé já está? Quem foi gravado quicava sem sair do lugar;
## quem luta só tira o pé da lona para ir a algum lugar.
func _tap(i: int, from: int, root: Vector3, spin: Basis, legs: float, now: Vector3) -> bool:
	var last := _raw_count() - 1
	var land := from
	for n in 20:
		land = mini(from + n, last)
		if land >= last or _num(land, PHASE + i) <= 0.0:
			break
	var flight := float(land - from) / 30.0
	var rel := _vec(land, TOE + i * LEG_STEP)
	var there := root + _speed * legs * flight + spin * Vector3(rel.x, 0.0, rel.z * WIDE) * legs
	# Base fechada demais para o lado: o passo que abre vale, por menor que seja.
	var side := spin.z.normalized()
	var other: Vector3 = toes[1 - i]
	var open_now := absf((now - other).dot(side))
	if open_now < NARROW * legs and absf((there - other).dot(side)) > open_now + 0.05 * legs:
		return false
	return Vector2(there.x - now.x, there.z - now.z).length() < TAP * legs


## A perna não estica além do osso: se o quadril foi longe demais, o pé sai da lona e vai atrás dele.
func _reach(hip: Vector3, legs: float, height: float) -> void:
	var span := sqrt(maxf(0.04, 1.0 - height * height)) * legs + 0.16 * legs
	for i in 2:
		var p: Vector3 = toes[i]
		var gap := Vector2(p.x - hip.x, p.z - hip.z)
		var far := gap.length()
		if far > span:
			# O pé de apoio aguenta um pouco mais enquanto o outro não pousa: dois pés no ar é pulo.
			if _held[i] and not _held[1 - i] and far < span * STRETCH:
				continue
			if _held[i]:
				_held[i] = false
				_own[i] = 0.0
				_left[i] = p
			gap *= span / far
			toes[i] = Vector3(hip.x + gap.x, p.y, hip.z + gap.y)


## O instante gravado mais parecido com o que o corpo está fazendo.
func _search(root: Vector3, spin: Basis, legs: float, pace: Vector2, urgent: bool) -> int:
	var want := Vector2(clampf(pace.x, -0.95, 0.95), clampf(pace.y, -0.55, 0.55))
	var back := spin.transposed()
	var q := PackedFloat32Array([want.x, want.y, want.x, want.y])
	for i in 2:
		var p: Vector3 = back * ((toes[i] as Vector3) - root) / legs
		q.append(p.x)
		q.append(p.z / WIDE)
	var up := [not bool(_held[0]), not bool(_held[1])]
	var best := INF
	var pick := -1
	var now := int(at) if _take == "" and at >= 0.0 else -1
	if now >= 0 and not urgent:
		best = _cost(now, q, up) * 0.72 - 0.015
	var cell := Vector2i(roundi(want.x / CELL), roundi(want.y / CELL))
	var seen := 0
	for ring in 4:
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring or not _cells.has(cell + Vector2i(x, y)):
					continue
				var list: PackedInt32Array = _cells[cell + Vector2i(x, y)]
				seen += list.size()
				for f in list:
					if now >= 0 and absi(f - now) < 8:
						continue
					# A velocidade já elimina a maioria: a soma só cresce, então quem passou do melhor não volta.
					var o := f * MARKS
					var d0 := _marks[o] - q[0]
					var d1 := _marks[o + 1] - q[1]
					if d0 * d0 * 1.1 + d1 * d1 * 1.1 >= best:
						continue
					var c := _cost(f, q, up)
					if c < best:
						best = c
						pick = f
		if ring >= 1 and seen > 120:
			break
	return pick


static func _cost(f: int, q: PackedFloat32Array, up: Array) -> float:
	var o := f * MARKS
	var c := 0.0
	for n in 4:
		var d := _marks[o + n] - q[n]
		c += d * d * (1.1 if n < 2 else 0.7)
	for n in range(4, 8):
		var d := _marks[o + n] - q[n]
		c += d * d * 5.0
	for i in 2:
		if (_marks[o + 8 + i] > 0.0) != bool(up[i]):
			c += 0.05
		if _marks[o + 8 + i] > 0.5 and not bool(up[i]):
			c += 0.12
	return c
