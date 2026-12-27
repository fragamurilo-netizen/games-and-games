extends RefCounted
## Olhar de gente. O olho salta primeiro e a cabeça vem atrás; enquanto ela gira, o olho desconta e continua
## no ponto. No rosto de alguém, passeia entre os dois olhos e a boca. Virada grande costuma vir com uma piscada,
## e a pálpebra desce junto quando a pessoa olha para baixo. Ângulos: x para o lado, y para baixo (rad).

const SALTO := 7.3                # rad/s do olho num salto
const FOLGA := Vector2(0.15, 0.13)  # até aqui o olho vai sozinho e a cabeça quase não ajuda

var fix := Vector2.ZERO           # ponto fixado, visto do corpo
var head := Vector2.ZERO          # giro entregue ao tronco, pescoço e cabeça
var eye := Vector2.ZERO           # olho no crânio (graus): x para o lado, y para cima
var near := 9.0                   # distância do que está sendo olhado
var lid := 0.0                    # quanto a pálpebra acompanha o olho (graus)
var blink := -1.0                 # tempo da piscada em curso
var _hv := Vector2.ZERO
var _late := 0.0                  # atraso da cabeça em relação ao olho
var _hgoal := Vector2.ZERO
var _micro := Vector2.ZERO
var _micro_in := 0.4
var _idle := Vector2.ZERO
var _idle_in := 0.0
var _blink_in := 1.5
var _blink_len := 0.24
var _blink_amp := 1.0
var _jump := false
var _rng := RandomNumberGenerator.new()
var share := 0.78                 # tem gente que vira a cabeça, tem gente que só vira o olho
var calm := 1.0


func setup(seed_v: int) -> void:
	_rng.seed = hash("olhar%d" % seed_v)
	share = _rng.randf_range(0.62, 0.92)
	calm = _rng.randf_range(0.8, 1.35)
	_blink_in = _rng.randf_range(0.2, 4.0)
	_idle_in = _rng.randf_range(0.0, 2.0)


## Nervoso pisca mais e varre o ambiente; seguro de si vira o rosto inteiro e sustenta o olhar.
func temper(nerve: float, conf: float) -> void:
	calm = clampf(calm * lerpf(1.35, 0.70, nerve), 0.6, 1.7)
	share = clampf(share + 0.22 * (conf - 0.5), 0.52, 0.95)


## `at`: alvo em ângulos do corpo; `w`: 0 = ninguém em especial; `face`: o alvo é um rosto.
func step(at: Vector2, w: float, dist: float, face: bool, dt: float, roam: float, energy: float, talking: bool, tense: float) -> void:
	var want := at
	near = dist
	if w < 0.25:
		_idle_in -= dt * roam
		if _idle_in <= 0.0:
			# sem alvo, o olhar pousa em coisas do ambiente; de vez em quando fica parado longe
			_idle_in = _rng.randf_range(0.7, 3.4) * calm + (2.5 if _rng.randf() < 0.15 else 0.0)
			var far := _rng.randf() < 0.22
			_idle = Vector2(_rng.randfn(0.0, 0.30 if far else 0.12), _rng.randf_range(-0.05, 0.22 if far else 0.12)) * clampf(roam, 0.4, 1.5)
		want = _idle
		near = 6.0
	var gap := want - fix
	if not _jump and gap.length() > 0.045:
		_jump = true
		if gap.length() > 0.30 and blink < 0.0 and _rng.randf() < 0.62:
			_start_blink(1.0)
		_late = maxf(_late, _rng.randf_range(0.05, 0.16) if gap.length() > 0.2 else 0.0)
	if _jump:
		fix = fix.move_toward(want, SALTO * dt)
		_jump = fix.distance_to(want) > 0.004
	else:
		fix = want
	# cabeça: leva o que passa da folga do olho, com massa (mola amortecida)
	_late -= dt
	if _late <= 0.0:
		var over := Vector2(maxf(0.0, absf(fix.x) - FOLGA.x * 0.5) * signf(fix.x), maxf(0.0, absf(fix.y) - FOLGA.y * 0.5) * signf(fix.y))
		_hgoal = over * share
		if absf(fix.x) > 0.62:
			_hgoal.x = fix.x - signf(fix.x) * 0.24        # atrás do limite do olho a cabeça tem de ir
	var f := lerpf(5.0, 8.5, clampf(energy, 0.0, 1.0)) * (1.0 + 0.35 * minf((_hgoal - head).length(), 1.0))
	var n := clampi(int(ceil(dt / 0.033)), 1, 6)
	for i in n:
		var h := dt / n
		_hv += ((_hgoal - head) * f * f - _hv * 2.0 * f * 0.95) * h
		head += _hv * h
	# olho a olho, boca, olho de novo: só de perto dá para notar
	_micro_in -= dt
	if _micro_in <= 0.0:
		_micro_in = _rng.randf_range(0.35, 1.3)
		if face and w > 0.25:
			var u := _rng.randf()
			var d := clampf(dist, 0.35, 4.0)
			_micro = Vector2(-1.8 if u < 0.38 else 1.8, 0.0) / d if u < 0.72 else Vector2(_rng.randf_range(-0.5, 0.5), -3.6) / d
		else:
			_micro = Vector2(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.6, 0.6))
	_blinks(dt, talking, tense)


func _start_blink(amp: float) -> void:
	blink = 0.0
	_blink_len = _rng.randf_range(0.20, 0.30)
	_blink_amp = amp


func _blinks(dt: float, talking: bool, tense: float) -> void:
	_blink_in -= dt
	if _blink_in <= 0.0 and blink < 0.0:
		_start_blink(1.0 if _rng.randf() < 0.85 else 0.6)
		# falando pisca mais; concentrado, menos; tenso, em rajadas
		_blink_in = _rng.randf_range(1.2, 4.2) if talking else _rng.randf_range(2.2, 7.0)
		_blink_in *= calm * (1.0 - 0.4 * clampf(tense, 0.0, 1.0))
		if _rng.randf() < 0.14:
			_blink_in = 0.32
	if blink >= 0.0:
		blink += dt
		if blink > _blink_len:
			blink = -1.0


## Fecha rápido e abre devagar (0 aberto, 1 fechado).
func shut() -> float:
	if blink < 0.0:
		return 0.0
	var k := blink / _blink_len
	return _blink_amp * (smoothstep(0.0, 0.34, k) if k < 0.4 else 1.0 - smoothstep(0.44, 1.0, k))


## Aponta o olho para `fix` descontando a cabeça como ela está de verdade neste quadro.
func aim(head_basis: Basis) -> void:
	var c := cos(fix.y)
	var d := head_basis.inverse() * Vector3(sin(fix.x) * c, -sin(fix.y), cos(fix.x) * c)
	var x := rad_to_deg(atan2(d.x, maxf(d.z, 0.02)))
	var y := rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
	eye = Vector2(clampf(x + _micro.x, -33.0, 33.0), clampf(y + _micro.y, -27.0, 21.0))
	lid = clampf(-eye.y * 0.52, -4.5, 13.0)


## Convergência: de perto os dois olhos se fecham para o mesmo ponto (graus).
func verge() -> float:
	return rad_to_deg(atan(0.031 / clampf(near, 0.28, 20.0)))
