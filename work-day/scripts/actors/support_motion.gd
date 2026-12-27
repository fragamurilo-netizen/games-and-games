extends RefCounted
## A carga passa de um pé para o outro sem arrastar a planta no piso.
## O relógio não muda de fase quando o humor altera o ritmo do corpo.
const B = preload("res://scripts/actors/body/bones.gd")
var balance := 0.0
var rest := 0.0
var side := 0.0
var _step_side := 1


func setup(variation: float) -> void:
	balance = fposmod(variation * 3.1, 2.0)
	rest = fposmod(variation * 6.3, 2.0)
	_step_side = 1 if variation > 0.5 else -1
	_update_side()


func advance(a: HumanAnimator, dt: float) -> void:
	var pace := 1.0 + 1.25 * a._e("inquieto") + 0.23 * a.stress
	balance = fposmod(balance + dt * pace / lerpf(13.4, 6.6, a._var), 2.0)
	rest = fposmod(rest + dt * (0.94 + 0.33 * a._var + 0.38 * a.stress) / 14.6, 2.0)
	_update_side()


func _update_side() -> void:
	side = 2.0 * (smoothstep(0.0, 0.22, balance) - smoothstep(1.0, 1.22, balance)) - 1.0


func standing(a: HumanAnimator, r: Array) -> void:
	var height := a.H
	var transfer := 1.0 - absf(side)
	var root := Vector3(side * 0.017 * height, -(0.0081 + transfer * 0.0016) * height, transfer * 0.005 * height)
	var dance := a.improv.dance
	var swing := sin(a.improv.rhythm)
	if dance > 0.0:
		root.x += 0.038 * height * swing * dance
		root.y -= 0.026 * height * absf(swing) * dance
		r[B.RAIZ] *= a.qy(-11.0 * swing * dance) * a.qz(4.0 * swing * dance)
	a._stand_off = root
	var fidget := 0.6 + 0.65 * a._e("inquieto") + 0.3 * a.stress
	var lift := fposmod(balance, 1.0)
	var adjust := smoothstep(0.29, 0.38, lift) * (1.0 - smoothstep(0.46, 0.60, lift))
	for s: int in [1, -1]:
		var toes := B.DEDOS_PE_E if s == 1 else B.DEDOS_PE_D
		var free := maxf(0.0, -s * side)
		var flex := free * (1.6 + 5.3 * adjust * fidget)
		var angle := a.qy(5.0 * s)
		var foot := angle * a.qx(flex)
		# O calcanhar sobe em arco em torno da base dos dedos.
		var ball := a.sk.get_bone_rest(toes).origin
		var anchor := Vector3(s * height * 0.066, float(a.j.get("ankle", 0.07)), height * 0.024 * s * _step_side)
		anchor += angle * ball - foot * ball
		if dance > 0.0:
			var step := pow(maxf(-s * swing, 0.0), 2.0) * dance
			anchor += Vector3(0.024 * s, 0.059, 0.067) * step * height
		plant(a,r,root,s,anchor,foot,flex)


func plant(a: HumanAnimator, r: Array, root: Vector3, s: int, anchor: Vector3, foot: Quaternion, flex: float) -> void:
	var hip := B.COXA_E if s == 1 else B.COXA_D
	var toes := B.DEDOS_PE_E if s == 1 else B.DEDOS_PE_D
	var pelvis: Quaternion = r[B.RAIZ]
	var origin := a._rest_root + root + pelvis * a.sk.get_bone_rest(hip).origin
	var thigh := a.sk.get_bone_rest(hip + 1).origin
	var shin := a.sk.get_bone_rest(hip + 2).origin
	var axis := origin.direction_to(anchor)
	var d := clampf(origin.distance_to(anchor), 0.08, thigh.length() + shin.length() - 0.0005)
	var along := (thigh.length_squared() - shin.length_squared() + d * d) / (2.0 * d)
	var pole := Vector3(0.13 * s, 0, 1).slide(axis).normalized()
	var knee := axis * along + pole * sqrt(maxf(0.0, thigh.length_squared() - along * along))
	var upper := Quaternion(thigh.normalized(), pelvis.inverse() * knee.normalized())
	var lower := Quaternion(shin.normalized(), (pelvis * upper).inverse() * (axis * d - knee).normalized())
	r[hip] = upper
	r[hip + 1] = lower
	r[hip + 2] = (pelvis * upper * lower).inverse() * foot
	r[toes] = a.qx(-flex)


func seated(a: HumanAnimator, r: Array, root: Vector3) -> Vector3:
	# Primeiro procura apoio no assento, depois solta os ombros. Pequeno
	# ajuste em cada lado, sem deslocar o teclado ou o centro da cadeira.
	var u := fposmod(rest, 1.0)
	var k := 1.0 if rest < 1.0 else -1.0
	var settle := smoothstep(0.04, 0.12, u) * (1.0 - smoothstep(0.35, 0.47, u))
	var resting := smoothstep(0.08, 0.17, u) * (1.0 - smoothstep(0.33, 0.46, u))
	var lift := sin(PI * settle)
	var tired := 1.0 - a.energy
	var adjust := settle * (0.76 + 0.48 * tired)
	root.x += k * 0.0075 * a.H * adjust
	root.y += 0.0035 * a.H * lift
	root.z -= 0.004 * a.H * resting
	r[B.RAIZ] *= a.qz(1.55 * k * adjust)
	r[B.COLUNA] *= a.qz(-3.1 * k * resting) * a.qx((1.1 + 2.6 * tired) * resting)
	r[B.PEITO] *= a.qy(-2.4 * k * resting)
	r[B.CABECA] *= a.qz(1.55 * k * resting) * a.qx(-1.6 * resting)
	r[B.OMBRO_E] *= a.qz(-1.5 * resting)
	r[B.OMBRO_D] *= a.qz(1.5 * resting)
	return root


func brace(a: HumanAnimator, r: Array, root: Vector3, phase: float, sitting: bool) -> void:
	# A mão livre acompanha a coxa na descida e dá apoio antes do impulso.
	# Na mesa, recolhe o braço por dentro da borda do tampo.
	var push := smoothstep(0.03, 0.30, phase) * (1.0 - smoothstep(0.51, 0.88, phase))
	var at_desk := a.pose in ["sentado_mesa", "digitar"] or a._from_pose in ["sentado_mesa", "digitar"]
	var leader := 1 if a.office_cup else _step_side
	for s: int in [1, -1]:
		if s < 0 and (a.office_cup or a.prop != ""):
			continue
		var amount := push * (0.85 if s == leader else 0.52)
		var point := a._rest_root + root + Vector3(0.091 * s, 0.048, 0.104) * a.H
		if at_desk:
			point.y = maxf(0.818, point.y)
		var hand := a.qy(-14.0 * s) * a.qz(84 * s) * a.qx(-74 if sitting else -63)
		a._reach_handle(r, root, s, point, amount, hand)
