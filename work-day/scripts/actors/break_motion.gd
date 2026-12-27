extends RefCounted
## O relógio da pausa é o da tarefa. A mão é resolvida a partir do ponto de
## contato de cada objeto com a boca, depois da respiração e do olhar social.
const B = preload("res://scripts/actors/body/bones.gd")
const KINDS := ["coffee", "water", "beer", "snack", "smoke"]
const FILTER := 0.024
const PINCH := Vector3(0, 0, FILTER)
const RIMS := {
	"coffee": Vector3(0, 0.045, -0.039),
	"beer": Vector3(0, 0.061, -0.025),
	"water": Vector3(0, 0.098, -0.009),
}
const TILTS := {"coffee": 0.56, "beer": 0.95, "water": 1.26}
var kind := ""
var progress := 0.0
var object := Transform3D.IDENTITY
var wrist := Vector3.ZERO
var mouth := Vector3.ZERO
var contact := Vector3.ZERO
var lift := 0.0
var tilt := 0.0
var exhale := 0.0
var inhale := 0.0
var grip := 0.0
var jaw := 0.0
var consumed := 0.0
var _pinch_point := Vector3.ZERO


func _gate(phase: float, start: float, up: float, hold: float, finish: float) -> float:
	return smoothstep(start, up, phase) * (1.0 - smoothstep(hold, finish, phase))


func apply(a: HumanAnimator, r: Array, root: Vector3) -> void:
	var t := progress
	# A segunda aproximação começa em momentos diferentes. Não há emenda
	# brusca entre as duas, inclusive ao pausar ou recriar o corpo.
	var split := 0.50 + (a._var - 0.5) * 0.055
	var second := t > split
	var ph := (t - split) / (1.0 - split) if second else t / split
	var smoke := kind == "smoke"
	var eating := kind == "snack"
	lift = _gate(ph, 0.095, 0.36, 0.55 if not eating else 0.435, 0.81 if not eating else 0.68)
	tilt = _gate(ph, 0.325, 0.43, 0.505, 0.61) if not (smoke or eating) else 0.0
	inhale = _gate(ph, 0.36, 0.445, 0.51, 0.60) if smoke else 0.0
	exhale = _gate(ph, 0.635, 0.724, 0.84, 0.955) if smoke else 0.0
	var chew := _gate(ph, 0.479, 0.547, 0.822, 0.973) if eating else 0.0
	var bite := _gate(ph, 0.245, 0.352, 0.393, 0.468) if eating else 0.0
	var swallow := _gate(ph, 0.508, 0.585, 0.608, 0.694) if not (smoke or eating) else 0.0
	var eaten := smoothstep(0.418, 0.456, ph) if eating else smoothstep(0.378, 0.536, ph)
	consumed = (float(second) + eaten) * 0.5
	grip = 0.36 if smoke else (0.55 if eating else 0.69)
	jaw = 11.8 * bite + chew * (3.4 + 2.8 * sin(ph * TAU * 8.0)) + exhale * 4.4 + inhale * 1.1 + tilt * 3.7
	var down := 1.0 - lift
	var turn := (9.0 if second else -8.0) * exhale
	var lean := 3.0 * lift + 2.6 * bite - 1.95 * inhale + 1.8 * exhale
	r[B.COLUNA] *= a.qx(lean * 0.62)
	r[B.PEITO] *= a.qx(lean * 0.38 - 2.2 * inhale) * a.qy(-3.8 * lift + 0.35 * turn)
	r[B.PESCOCO] *= a.qx(-4.0 * tilt - 2.1 * swallow)
	r[B.CABECA] *= a.qx(4.0 * down + bite * 5.0 + chew * sin(ph * TAU * 8.0) - 9.0 * tilt - 5.0 * exhale) * a.qy(turn)
	a._eye_lead = Vector2(-3.8 * down + 0.6 * turn, -6.9 * down + 2.5 * tilt)
	mouth = a.meal._lips(a, r, root)
	var idle := Vector3(-0.138 + 0.021 * sin(t * TAU), a.H * 0.652 + 0.025 * sin(t * 13), 0.265)
	var hand := a.qy(26 + 40 * lift) * a.qx(-81 - 33 * lift)
	var offset := Vector3(0.041, -a.H * 0.051, 0.009)
	var arc := Vector3(-0.024, 0.024, 0.091) * 4.0 * lift * down
	var axis := Basis.IDENTITY
	var grip_point := Vector3.ZERO
	var lip := mouth + Vector3(0, -0.004, 0.007)
	if smoke:
		a._arm(r, 1, 3 + 3 * inhale, 7, 17 + 6 * lift, 0, 9)
		idle += Vector3(-0.065, 0.064, -0.006)
		var direction := Vector3(-0.48 + 0.25 * lift, -0.16 - 0.25 * down, 1).normalized()
		axis = Basis.looking_at(direction, Vector3.UP, true)
		hand = a.qy(54 + 48 * lift) * a.qx(-78 - 41 * lift)
		offset = _pinch(a)
		grip_point = PINCH
		contact = Vector3.ZERO
		lip = mouth + Vector3(-0.003, -0.002, 0.003)
	elif eating:
		axis = Basis(Vector3.RIGHT, -0.82 - 0.53 * lift)
		contact = Vector3(0, snack_height(), -0.006)
		lip = mouth + Vector3(0, -0.007, 0.004)
		offset.x = 0.035
	else:
		var angle := float(TILTS[kind]) * (1.0 if second else 0.82)
		axis = Basis(Vector3.RIGHT, -angle * tilt)
		contact = RIMS[kind]
		if kind == "coffee":
			grip_point.x = -0.056
			offset.x = 0.023
		elif kind == "water":
			offset.x = 0.037
	var center := idle.lerp(lip - axis * contact, lift) + arc
	object = Transform3D(axis, center)
	wrist = object * grip_point - hand * offset
	a._reach_handle(r, root, -1, wrist, 1.0, hand, lift)


func snack_height() -> float:
	return 0.073 - 0.081 * consumed


## Os dois primeiros dedos ficam quase estendidos. Usa a posição de repouso
## das duas falanges distais em cada corpo para encaixar o filtro entre elas.
func _pinch(a: HumanAnimator) -> Vector3:
	if _pinch_point != Vector3.ZERO:
		return _pinch_point
	if a.sk.get_bone_count() < B.TOTAL:
		return Vector3(0, -0.085 * a.H, 0.018)
	for finger in [1, 2]:
		for joint in 3:
			_pinch_point += a.sk.get_bone_rest(B.finger(-1, finger, joint)).origin * 0.5
	return _pinch_point
