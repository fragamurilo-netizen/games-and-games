extends RefCounted
## Duas tiras por perna. Cada tira prende o cós e tem dois pontos móveis,
## no meio do painel e na bainha. Coordenadas locais em unidades da luta.
## X é a distância para fora da coxa e Y o deslizamento em direção ao joelho.
## O quadro grava só o deslocamento resolvido, sem velocidades ou impulsos.
const KEYS := ["dart_nl", "dart_fl", "front_gap_nl", "front_gap_fl", "back_gap_nl", "back_gap_fl",
	"front_slip_nl", "front_slip_fl", "back_slip_nl", "back_slip_fl",
	"pocket_nl", "pocket_fl", "ripple_nl", "ripple_fl", "strap_rear", "band_pull"]
const PAIRS := 7

var _q := PackedVector2Array()
var _v := PackedVector2Array()
var _prev_turn := Vector2.ZERO
var _shoulder := 0.0
var _top := Vector2.ZERO
var _top_v := Vector2.ZERO
var _load := 0.0
var _mat := 0.0
var _touch := 0.0
var _draw_in := Vector2.ZERO
var _last_reach := Vector2.ZERO
var _attached := false
# Ar entre a coxa e os dois painéis. O tecido tem inércia própria mesmo
# quando as bordas já mudaram de direção. Um estado independente por perna.
var _pocket := Vector2.ZERO
var _flap := Vector2.ZERO
var _flap_rate := Vector2.ZERO


func _init() -> void:
	_q.resize(8)
	_v.resize(8)


func reset(p: Dictionary) -> void:
	_q.fill(Vector2.ZERO)
	_v.fill(Vector2.ZERO)
	_prev_turn = Vector2.ZERO
	_shoulder = float(p.get("fa_s", 0.0)) + float(p.get("torso", 0.0))
	_top = Vector2.ZERO
	_top_v = Vector2.ZERO
	_load = 0.0
	_mat = 0.0
	_touch = 0.0
	_draw_in = Vector2.ZERO
	_attached = false
	_pocket = Vector2.ZERO
	_flap = Vector2.ZERO
	_flap_rate = Vector2.ZERO


func impact(force: float, zone: String) -> void:
	if zone == "mat":
		_mat = maxf(_mat, absf(force))
	_load = clampf(_load + force * (0.12 if zone == "head" else (0.52 if zone == "body" else 1.0)), -2.4, 2.4)
	_top_v += Vector2(force * 0.72, absf(force) * -1.28) * (1.0 if zone == "body" else 0.22)


## Limite de extensão do segmento. O excesso de pano dobra por compressão.
## A coxa é uma restrição unilateral, não uma mola atravessando a pele.
static func _project(q: Vector2, root: Vector2, rest: float, stretch: float, gap: float, cap: float) -> Vector2:
	var delta := q - root + Vector2(0.0, rest)
	var limit := rest * stretch
	if delta.length_squared() > limit * limit:
		q = root + delta.normalized() * limit - Vector2(0.0, rest)
	q.x = clampf(q.x, -gap, cap)
	q.y = maxf(q.y, root.y - 0.24 * rest)
	return q


## Fenda, abas e coxa têm velocidades diferentes no mesmo giro. Calculamos
## o arrasto no referencial de cada tira e propagamos a tensão até a costura.
func _strip(i: int, dt: float, length: float, gap: float, mobility: float, stretch: float, speed: float,
		damping: float, drive: Vector2, air: Vector2, drag: float, pressure: float, grip: float, skew: float) -> void:
	var count := clampi(ceili(dt * 120.0), 1, 30)
	var h := dt / count
	var mid := _q[i]
	var end := _q[i + 1]
	var v := _v[i]
	var w := _v[i + 1]
	var impulse := Vector2(_load * (1.95 if i % 4 == 2 else -1.42), -absf(_load) * 0.62 - _mat * 1.68)
	impulse *= mobility * (1.0 if i < 4 else 0.66)
	v += impulse * 0.56
	w += impulse
	var spring := speed * speed
	var drag_mid := 1.0 / (1.0 + h * speed * (1.86 * damping + grip))
	var drag_end := 1.0 / (1.0 + h * speed * (1.62 * damping + 1.8 * grip))
	var rest := length * 0.45
	var cap := mobility * 0.118 * (1.0 - grip * 0.72)
	for step in count:
		var wind := air + w
		# O ar entra pela abertura da perna. A borda a favor do vento
		# se afasta, a outra se apoia na coxa. A prega repuxa o meio.
		var force := Vector2(pressure - drag * wind.x * absf(wind.x), -drag * wind.y * absf(wind.y) * 0.34)
		var pull := (end - mid * 1.47) * (spring * 0.48)
		v = (v + h * (0.48 * drive + 0.29 * force + pull - mid * spring * 1.58)) * drag_mid
		w = (w + h * (drive + force - pull - end * spring)) * drag_end
		var next := _project(mid + v * h, Vector2.ZERO, rest, stretch, gap * 0.47, cap * 0.68)
		var tip := _project(end + w * h, next, rest, stretch, gap, cap)
		# Ao fechar a perna ou tocar a lona, amortecer o deslizamento
		# tangencial. A velocidade corrigida não acumula energia no limite.
		tip.y = clampf(tip.y, -0.149 * mobility, 0.085 * mobility)
		tip.y = clampf(tip.y, skew - 0.107, skew + 0.107)
		v = (next - mid) / h
		w = (tip - end) / h
		mid = next
		end = tip
	_q[i] = mid
	_q[i + 1] = end
	_v[i] = v
	_v[i + 1] = w


func _top_step(dt: float, p: Dictionary, rise: float, twist: float, fabric: Vector4, tension: Vector4) -> void:
	var arm := float(p.get("fa_s", 0.0)) + float(p.get("torso", 0.0))
	var speed := clampf(wrapf(arm - _shoulder, -180.0, 180.0) / dt, -510.0, 510.0)
	_shoulder = arm
	# A alça de trás é tensionada pelo outro ombro. O elástico inferior
	# acompanha as duas alças com atraso, inclusive na rotação do tronco.
	var rear := (0.000077 * speed + 0.000039 * twist + 0.00018 * rise) * sqrt(fabric.x)
	var count := clampi(ceili(dt * 120.0), 1, 30)
	var h := dt / count
	var resistance := 1.0 / (1.0 + h * (42.0 + 17.0 * fabric.z))
	# A fita continua sob tração quando o braço fica parado no alto.
	var near := float(p.get("strap", 0.0))
	rear += 0.017 * tension.w
	var pull := 0.014 * tension.z + 0.009 * tension.w
	for step in count:
		var desired := Vector2(rear, 0.32 * (_top.x + near) - 0.00018 * rise + pull)
		_top_v = (_top_v + (desired - _top) * Vector2(1590.0, 890.0) * h) * resistance
		_top = (_top + _top_v * h).clamp(Vector2(-0.06,-0.037), Vector2(0.06,0.037))
	p.strap_rear = _top.x
	p.band_pull = _top.y


## O ar entra pela boca da perna ao levantar o joelho. O volume decai
## conforme a abertura, a permeabilidade do tecido e a pressão de contato.
## A borda segue a diferença de velocidade das tiras e o golpe de ar
## ao fechar a fenda. A frequência cresce no tecido curto e rígido.
func _flutter(side: int, dt: float, wind: Vector2, freedom: float, seal: float, speed: float,
		fabric: Vector4, weave: Vector4, support: float, wet: float) -> void:
	var volume := _pocket[side]
	var exposed := freedom * (1.0 - support) * (1.0 - wet * 0.27)
	var inlet := maxf(0.0, wind.y) + 0.38 * absf(wind.x)
	var close := clampf(inlet * inlet * 0.0024 * weave.w * seal, 0.0, 0.116) * exposed
	var leak := 7.0 + 14.0 * (1.0 - seal) + 12.0 * maxf(0.0, 1.0 - weave.w) + support * 23.0
	var response := 27.0 if close > volume else leak
	_pocket[side] = lerpf(volume, close, 1.0 - exp(-dt * response))
	var release := (volume - _pocket[side]) / dt
	var front := _v[4 * side + 1]
	var back := _v[4 * side + 3]
	var pull := 0.021 * (front.x - back.x) - 0.017 * (front.y + back.y)
	var offset := clampf(pull + 0.048 * release, -0.097, 0.097) * exposed
	var rate := _flap_rate[side]
	var position := _flap[side]
	var frequency := clampf(speed * 1.58, 21.0, 43.0)
	var damping := 0.19 + 0.43 * fabric.z + support * 0.46 + wet * 0.18
	var n := clampi(ceili(dt * 150.0), 1, 36)
	var h := dt / n
	for k in n:
		rate += h * (frequency * frequency * (offset - position) - 2.0 * frequency * damping * rate)
		var next := clampf(position + rate * h, -0.113, 0.113)
		rate = (next - position) / h
		position = next
	_flap[side] = position
	_flap_rate[side] = rate


func step(dt: float, p: Dictionary, mount: PackedFloat32Array, move: Vector2, accel: Vector2, turns: Vector2,
		twist: float, seated: float, mobility: float, shape: Vector4, fabric: Vector4, weave: Vector4, top: bool, tension: Vector4, wet: float = 0.0) -> void:
	# Chegada do corpo no chão. Uma vez apoiado, a carga fica estática.
	var landing := maxf(0.0, seated - _touch)
	_touch = seated
	_mat = maxf(_mat, landing * (0.37 + 0.094 * maxf(0.0, -move.y)))
	var gap := shape.z * 0.36 * maxf(0.62, fabric.x)
	var mass := fabric.y * (0.73 + 0.29 * shape.x) * (1.0 + 0.23 * wet)
	var speed := clampf(19.5 * sqrt(weave.x / mass), 14.0, 31.0)
	var stretch := 1.024 + 0.039 * mobility / weave.x
	var freedom := mobility * (0.31 + 0.69 * smoothstep(0.018, 0.232, shape.z))
	for side in 2:
		# O viés desliza ao flexionar o joelho. Na volta, o atrito mantém
		# a bainha presa à coxa até que a tração supere a folga acumulada.
		var reach := tension[side]
		var release := clampf((reach - _last_reach[side]) / dt, -3.0, 3.0) if _attached else 0.0
		_last_reach[side] = reach
		var shortening := smoothstep(0.018, 0.47, 1.0 - reach)
		var friction := minf(1.0, fabric.w * (0.58 + 0.42 * seated + 0.42 * wet))
		var pull := shortening * (0.059 + 0.046 * shape.x)
		var delta := pull - _draw_in[side]
		var response := 29.0 if delta > 0.0 else 13.0 - 7.0 * friction
		_draw_in[side] += delta * (1.0 - exp(-dt * response))
		var a := deg_to_rad(mount[1+side])
		var radial := Vector2(sin(a), -cos(a))
		var cross := Vector2(-radial.y, radial.x)
		var omega := turns[side]
		var angular := clampf((omega - _prev_turn[side]) / dt, -75.0, 75.0)
		var wind := Vector2(move.dot(cross) + omega * shape.x, move.dot(radial))
		var turn := twist * (0.0019 if side == 0 else -0.0019)
		var load_x := -accel.dot(cross) - angular * shape.x - 22.0 * cross.y
		var load_y := -accel.dot(radial) + omega * omega * shape.x - 24.0 * maxf(0.0, radial.y)
		var vent := absf(float(p.get("vent_nl" if side == 0 else "vent_fl", 0.0)))
		var seal := clampf(1.0 - shape.w * 1.62 - vent * 1.21, 0.27, 1.0)
		var drag := 0.245 * weave.w * freedom / mass
		var pressure := seal * drag * (0.38 * wind.x * wind.x + maxf(0.0, wind.y) * 3.4)
		var first := side * 4
		var slip := 0.5 * (_q[first + 1].y + _q[first + 3].y)
		var contact := 0.0
		for edge in 2:
			var sign_edge := 1.0 if edge == 0 else -1.0
			var grip := seated * fabric.w * (1.0 - smoothstep(-0.21, 0.32, cross.y * sign_edge + radial.y))
			contact = maxf(contact, grip)
			var drive := Vector2(sign_edge * 0.49 * load_x, 0.43 * load_y + sign_edge * (omega * 1.66 + turn * 5.1))
			var wrap := _draw_in[side] * (1.0 + 0.31 * sign_edge)
			drive.y += 8.6 * release - speed * speed * wrap
			drive.x += speed * speed * (0.45 * wrap - 0.011 * maxf(0.0, release))
			drive *= freedom * (1.0 - grip)
			var airflow := Vector2(sign_edge * wind.x, wind.y + sign_edge * omega * 0.36)
			_strip(first + edge * 2, dt, shape.x, gap, freedom, stretch, speed, fabric.z + 0.14 * wet,
				drive, airflow, drag, pressure, grip, slip)
		_flutter(side, dt, wind, freedom, seal, speed, fabric, weave, contact, wet)
		# Prega tensionada entre as duas tiras. Só os deslocamentos
		# efetivamente necessários ao desenho seguem para o replay.
		p[KEYS[side]] = _q[first].x - _q[first + 2].x + 0.48 * (_q[first].y + _q[first + 2].y)
		p[KEYS[side+2]] = _q[first + 1].x
		p[KEYS[side+4]] = _q[first + 3].x
		p[KEYS[side+6]] = _q[first + 1].y
		p[KEYS[side+8]] = _q[first + 3].y
		p[KEYS[side+10]] = _pocket[side]
		p[KEYS[side+12]] = _flap[side]
	if top:
		_top_step(dt, p, accel.y, twist, fabric, tension)
	else:
		_top_v = Vector2.ZERO
	_attached = true
	_prev_turn = turns
	_load = 0.0
	_mat = 0.0
