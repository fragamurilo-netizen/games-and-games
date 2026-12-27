extends RefCounted
## Ângulos acumulados das três falanges em relação à palma, em graus.
## O polegar tem um plano próprio de oposição. O dedo mínimo começa a
## fechar antes dos demais e recolhe mais que o indicador em repouso.
const Bn := preload("res://scripts/athlete/bones.gd")
const REST := [Vector3.ZERO, Vector3(21, 45, 57), Vector3(25, 54, 69), Vector3(30, 62, 78), Vector3(36, 68, 84)]
const CLOSED := [Vector3.ZERO, Vector3(75, 154, 205), Vector3(78, 162, 212), Vector3(80, 160, 205), Vector3(82, 156, 193)]
const HANDLE := [Vector3.ZERO, Vector3(53, 121, 171), Vector3(57, 126, 174), Vector3(61, 130, 178), Vector3(66, 135, 182)]
const FAN := [0.0, 13.0, 0.3, -10.0, -21.0]
const CLOSE := [0.0, -11.0, -1.0, 5.0, 14.0]
const THUMB_RELAX := [Vector3(19, -17, 22), Vector3(14, -36, 11), Vector3(5, -29, 0)]
const THUMB_OPEN := [Vector3(11, -14, 29), Vector3(1, -31, 25), Vector3(-4, -25, 14)]
const THUMB_GRIP := [Vector3(30, -14, 8), Vector3(27, -29, -4), Vector3(5, -17, -24)]
const THUMB_FIST := [Vector3(27, -17, 13), Vector3(22, -33, -9), Vector3(-3, -16, -25)]


## Os eixos de repouso já vêm curvados no modelo. Apontar todos os dedos
## com o mesmo giro adicional faria as pontas entrarem umas nas outras.
static func directions(gp: Array, joints: Dictionary) -> PackedVector3Array:
	var axes := PackedVector3Array()
	for side: int in [1, -1]:
		for f in 5:
			var tip: Vector3 = joints["%s-finger-%d-4" % ["l" if side == 1 else "r", f + 1]]
			for k in 3:
				var b := Bn.finger(side, f, k)
				var end: Vector3 = tip if k == 2 else gp[b + 1]
				axes.append((end - (gp[b] as Vector3)).normalized())
	return axes


## forma: um dos formatos de Maos.FORMAS, com o peso fw; vivo: graus somados a cada dedo (dez valores, cinco por mão).
static func apply(sk: Skeleton3D, axes: PackedVector3Array, side: int, grip: float, spread: float, fist: float, point: float, forma := "", fw := 0.0, vivo := PackedFloat32Array()) -> void:
	if axes.size() != 30:
		return
	var sign_x := -1.0 if side == 0 else 1.0
	var fan := maxf(0.0, spread)
	var loose := maxf(0.0, -spread)
	var closed := clampf(grip, 0.0, 1.0)
	var reach := smoothstep(0.0, 0.94, closed)
	var fm: Array = Maos.FORMAS.get(forma, []) if fw > 0.001 else []
	for f in 5:
		var fold := clampf(closed + 0.24 * (f - 2) * closed * (1.0 - closed), 0.0, 1.0)
		var angles: Vector3 = REST[f] * (1.0 - 0.15 * loose)
		angles = angles.lerp(Vector3(1, 4, 6), fan).lerp(HANDLE[f], fold).lerp(CLOSED[f], fist)
		var yaw := lerpf(float(CLOSE[f]) * 0.32, float(FAN[f]), fan)
		yaw = lerpf(yaw, CLOSE[f], maxf(fold, fist))
		if f == 1:
			angles = angles.lerp(Vector3(1, 2, 5), point)
			yaw = lerpf(yaw, 0.0, point)
		var mais := vivo[side * 5 + f] * (1.0 - maxf(fist, maxf(point, fold))) if vivo.size() == 10 else 0.0
		if not fm.is_empty() and f > 0:
			var d: Vector4 = fm[f - 1]
			angles = angles.lerp(Vector3(d.x, d.y, d.z), fw)
			yaw = lerpf(yaw, d.w, fw)
		if f > 0 and mais != 0.0:
			# a ponta acompanha a raiz do dedo; esticar para no limite da junta
			angles += Vector3(0.45, 1.0, 1.35) * mais
			angles = angles.clamp(Vector3(-9, -6, -5), CLOSED[f])
		var parent := Quaternion.IDENTITY
		for k in 3:
			var aim: Vector3
			if f == 0:
				# Primeiro abre espaço para a passagem do indicador, depois
				# pousa sobre as falanges. Uma pega deixa espaço para o cabo.
				aim = THUMB_RELAX[k].lerp(THUMB_OPEN[k], fan).lerp(THUMB_GRIP[k], reach)
				aim = aim.lerp(THUMB_FIST[k], smoothstep(0.12, 1.0, fist))
				if not fm.is_empty():
					aim = aim.lerp(fm[4 + k], fw)
				aim.x = (aim.x + mais * 0.32) * sign_x
			else:
				var bend := deg_to_rad(angles[k])
				var sweep := deg_to_rad(yaw * lerpf(1.0, 0.18, k * maxf(fold, fist) * 0.5))
				aim = Vector3(sign_x * sin(bend), -cos(bend), tan(sweep))
			var b := Bn.finger(1 if side == 0 else -1, f, k)
			var q := Quaternion(axes[b - Bn.DEDOS_E], (parent.inverse() * aim).normalized())
			sk.set_bone_pose_rotation(b, q)
			parent = parent * q
