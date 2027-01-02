extends RefCounted
## O balanço de quem está vivo na guarda, tirado de boxeadores de verdade.
##
## Quem luta nunca para o tronco: em meio segundo parado na base a bacia vira uns 17 graus, o peito uns 21 e o tronco balança 6
## para os lados (medido nos treinos da Carnegie Mellon, `passada.bin`). Nenhuma ondulação inventada faz isso com tudo combinando.
## Aqui cada atleta ouve trechos gravados em que ninguém bate, um emendado no outro, e leva deles só o que foge da própria média:
## o lugar, a base e a guarda continuam sendo os dele (`stand_3d.gd`).
const Tape := preload("res://scripts/ui/fight2d/footwork_3d.gd")
const FPS := 30.0
## Segundos em que um trecho entra por cima do outro.
const FADE := 0.42
## Ossos do braço em pernas, para levar o punho gravado ao corpo dele.
const ARM := Vector2(0.318, 0.282)
## O que cada trecho traz por quadro: giros em radianos (positivo para a esquerda, inclinado para a direita ou para a frente),
## distâncias em pernas.
enum {HIP_YAW, HIP_ROLL, RIB_YAW, LEAN, SIDE, HEAD_YAW, HEAD_ROLL, HEAD_NOD, FORE, ACROSS, REAR, FRONT = 13, SIZE = 16}
## Até onde cada coisa pode fugir da média: o que passa disso era um mergulho ou uma esquiva, não a guarda.
const MOST: Array[float] = [0.42, 0.10, 0.48, 0.16, 0.20, 0.24, 0.16, 0.16, 0.06, 0.05, 0.12, 0.12, 0.12, 0.14, 0.14, 0.14]


class Cut extends RefCounted:
	var from := 0
	var count := 0
	## Passos por segundo neste trecho.
	var steps := 0.0
	var at := PackedFloat32Array()


class Voice extends RefCounted:
	var cut: Cut
	var time := 0.0


## O que o corpo leva neste quadro.
class Breath extends RefCounted:
	var at := PackedFloat32Array()

	func _init() -> void:
		at.resize(SIZE)

	func hand(n: int) -> Vector3:
		return Vector3(at[n], at[n + 1], at[n + 2])


static var _cuts: Array[Cut] = []
static var _tried := false
var _now: Array[Array] = [[], []]
var _past: Array[Array] = [[], []]
var _fade: Array[float] = [0.0, 0.0]
var _pick: Array[int] = [0, 0]
## Quanto o balanço já entrou: quem acaba de assumir o corpo começa do que está na tela.
var _grow: Array[float] = [0.0, 0.0]


static func ready() -> bool:
	if not _tried:
		_tried = true
		if Tape.ready():
			_cut()
	return not _cuts.is_empty()


static func _side(v: Vector3) -> float:
	return atan2(v.z, maxf(v.y, 0.05))


static func _yaw(v: Vector3) -> float:
	return atan2(-v.z, v.x)


## Separa os trechos sem soco e guarda o que foge da média de cada um.
static func _cut() -> void:
	var list: Array = Tape._info.faixas
	for span: Array in list:
		var f := int(span[0])
		var end := f + int(span[1])
		while f < end:
			if Tape._num(f, Tape.FREE) < 0.5:
				f += 1
				continue
			var to := f
			while to < end and Tape._num(to, Tape.FREE) > 0.5:
				to += 1
			if to - f >= 25:
				var cut := _read(f, to - f)
				if cut != null:
					_cuts.append(cut)
			f = to


static func _read(from: int, count: int) -> Cut:
	var c := Cut.new()
	c.from = from
	c.count = count
	c.at.resize(count * SIZE)
	var mean := PackedFloat64Array()
	mean.resize(SIZE)
	var turn := Vector2.ZERO
	var low := INF
	var high := -INF
	for k in count:
		var f := from + k
		var rib := Tape._vec(f, Tape.CHEST_F)
		var chest := Basis(rib.normalized(), Tape._vec(f, Tape.CHEST_U).normalized(), rib.cross(Tape._vec(f, Tape.CHEST_U)).normalized())
		var neck := Tape._vec(f, Tape.NECK)
		var hip := Tape._vec(f, Tape.HIP)
		low = minf(low, hip.y)
		high = maxf(high, hip.y)
		var mid := (Tape._vec(f, Tape.TOE) + Tape._vec(f, Tape.TOE + Tape.LEG_STEP)) * 0.5
		var row: Array[float] = [_yaw(Tape._vec(f, Tape.HIP_F)), _side(Tape._vec(f, Tape.HIP_U)), _yaw(rib), atan2(neck.x, neck.y), _side(neck),
			_yaw(Tape._vec(f, Tape.HEAD_F)), _side(Tape._vec(f, Tape.HEAD_U)), atan2(Tape._vec(f, Tape.HEAD_U).x, maxf(Tape._vec(f, Tape.HEAD_U).y, 0.05)),
			hip.x - mid.x, hip.z - mid.z]
		for s in 2:
			var arm := 24 + 12 * s
			var wrist := chest * Vector3(0.0, 0.0, 0.21 if s == 0 else -0.21) + Tape._vec(f, arm + 3) * ARM.x + Tape._vec(f, arm + 6) * ARM.y
			row.append_array([wrist.x, wrist.y, wrist.z * (1.0 if s == 0 else -1.0)])
		# O giro não pode somar voltas: cada quadro continua o de antes.
		for n: int in [HIP_YAW, RIB_YAW, HEAD_YAW]:
			if k > 0:
				var was := c.at[(k - 1) * SIZE + n]
				row[n] = was + angle_difference(was, row[n])
		for n in SIZE:
			c.at[k * SIZE + n] = row[n]
			mean[n] += row[n] / count
		if k > 0:
			for s in 2:
				if Tape._num(f, Tape.PHASE + s) > 0.0 and Tape._num(f - 1, Tape.PHASE + s) == 0.0:
					c.steps += FPS / count
	# Mergulho, cócoras ou volta inteira não é guarda.
	if high - low > 0.19:
		return null
	var wide := 0.0
	for k in count:
		for n in SIZE:
			var off := c.at[k * SIZE + n] - mean[n]
			if n == SIDE or n == LEAN:
				wide = maxf(wide, absf(off))
			# Passa macio para o limite, sem parar de uma vez.
			c.at[k * SIZE + n] = MOST[n] * tanh(off / MOST[n])
	return c if wide < 0.46 else null


func clear() -> void:
	_now = [[], []]
	_past = [[], []]
	_fade = [0.0, 0.0]
	_grow = [0.0, 0.0]


## Recomeça do zero: o corpo vem de outro dono.
func calm(i: int) -> void:
	_grow[i] = 0.0


## O balanço do atleta `i` neste quadro. `brisk` é o quanto ele anda (0 parado, 1 trocando de pé sem parar), `tempo` a pressa do
## relógio dele, `salt` o que é só dele. `mirror` troca os lados para quem luta com a direita na frente.
func breathe(i: int, dt: float, brisk: float, tempo: float, salt: float, mirror: bool) -> Breath:
	var out := Breath.new()
	if not ready():
		return out
	_grow[i] = minf(1.0, _grow[i] + dt / 0.55)
	if _now[i].is_empty():
		_now[i] = [_choose(i, brisk, salt)]
		(_now[i][0] as Voice).time = fposmod(salt * 0.37, 0.4)
	var main: Voice = _now[i][0]
	main.time += dt * tempo
	if not _past[i].is_empty():
		(_past[i][0] as Voice).time += dt * tempo
		_fade[i] -= dt
		if _fade[i] <= 0.0:
			_past[i] = []
	elif main.time > main.cut.count / FPS - FADE:
		_past[i] = [main]
		main = _choose(i, brisk, salt)
		_now[i] = [main]
		_fade[i] = FADE
	_add(out, main, 1.0)
	if not _past[i].is_empty():
		var w := smoothstep(0.0, 1.0, clampf(_fade[i] / FADE, 0.0, 1.0))
		for n in SIZE:
			out.at[n] *= 1.0 - w
		_add(out, _past[i][0], w)
	var k := smoothstep(0.0, 1.0, _grow[i])
	for n in SIZE:
		out.at[n] *= k
	if mirror:
		for n: int in [HIP_YAW, HIP_ROLL, RIB_YAW, SIDE, HEAD_YAW, HEAD_ROLL, ACROSS]:
			out.at[n] = -out.at[n]
	return out


func _choose(i: int, brisk: float, salt: float) -> Voice:
	var v := Voice.new()
	var best := INF
	_pick[i] += 1
	for n in _cuts.size():
		var c := _cuts[n]
		if not _now[i].is_empty() and (_now[i][0] as Voice).cut == c:
			continue
		# O que anda como ele anda agora, e a sorte entre os parecidos.
		var cost := absf(c.steps / 3.6 - brisk) + 0.75 * absf(sin(n * 12.9898 + _pick[i] * 78.233 + salt * 3.17))
		if cost < best:
			best = cost
			v.cut = c
	return v


static func _add(out: Breath, v: Voice, w: float) -> void:
	var t := clampf(v.time * FPS, 0.0, v.cut.count - 1.001)
	var a := int(t)
	var k := t - a
	for n in SIZE:
		out.at[n] += lerpf(v.cut.at[a * SIZE + n], v.cut.at[(a + 1) * SIZE + n], k) * w
