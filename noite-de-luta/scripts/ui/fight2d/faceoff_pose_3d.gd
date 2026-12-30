extends RefCounted
## Encarada de pesagem. Os olhos miram o adversário no eixo +X, enquanto
## o peitoral abre para a lente. A variação vem da ficha, sem sorteio.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")


static func pose(b: Human3D, r: Rig2D, locks: HumanLocks, side: int, elevation := 0.) -> void:
	var lens := 1.0 if side == 0 else -1.0
	var style := float(r.manner.phase)
	var turn := 0.84 + 0.080 * sin(style) + 0.020 * lens
	var load := 0.12 * cos(2.4 * style) + 0.075 * lens
	var pelvis := Basis(Vector3.UP, -lens * (turn - 0.24))
	var hip := Vector3(load, (r.thigh_length + r.shin_length) * 0.957 + 0.25, -lens * load * 0.35)
	var chest := Basis(Vector3.UP, -lens * turn) * Basis(Vector3.RIGHT, -0.036 * lens) * Basis(Vector3.BACK, -0.04)
	var neck := hip + chest.y * r.torso_length
	var gaze := Basis(Vector3.UP, -lens * 0.065) * Basis(Vector3.BACK, -0.064 + 0.038 * cos(style) + elevation * .68)
	var rest: Vector3 = b.rest_pos[Body3D.B_HEAD] - b.rest_pos[Body3D.B_CHEST]
	var head := neck + Human3D.Cervical.studio_offset(rest,r.neck_length,chest,gaze)
	b.pose_block(Body3D.B_PELVIS, hip, pelvis)
	b.pose_block(Body3D.B_CHEST, neck, chest)
	b.pose_block(Body3D.B_HEAD, head, gaze)
	if locks != null:
		locks.pose(r, head, gaze.x, gaze.y, 1.0, neck, hip)
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		var near := side == s
		var origin := hip + pelvis.z * flank * b.hw
		var heel := Vector3(-0.64 if near else 0.54, 0.0, 0.60 * flank)
		var axis := Vector3(1.0, 0.0, flank * (0.64 if near else 0.12)).normalized()
		# Na malha, o osso do pé começa no piso. A canela termina
		# acima dele, no tornozelo próprio desse atleta.
		var foot := Body3D.side_bone(s, Body3D.P_FOOT)
		var shin := Body3D.side_bone(s, Body3D.P_SHIN)
		b.pose_limb(foot, heel, heel + axis * float(b.rest_len[foot]), Vector3.UP)
		var ankle := b.at(foot, b.rests[shin].origin + b.rests[shin].basis.y * float(b.rest_len[shin]))
		var leg := Motion.solve(origin, origin, ankle, axis, r.thigh_length, r.shin_length, 0.0, 1.0)
		b.pose_limb(Body3D.side_bone(s, Body3D.P_THIGH), origin, leg[0], axis)
		b.pose_limb(shin, leg[0], leg[1], axis)
		# Punho próximo junto à clavícula, o de fora mais alto e adiantado.
		# A mão continua alinhada ao antebraço em cada comprimento de braço.
		var shoulder := neck + chest * (b.shoulder_offset(s, 1.0) + Vector3.UP * 0.07)
		var height := 0.10 * sin(style + s * 1.3) + (0.11 * lens if near else -0.09 * lens)
		var guard := Vector3(0.72 + load, -0.155 + height, flank * 0.97) if near else Vector3(1.40 - load, 0.03 + height, flank * 0.20)
		if r.boxing:
			guard += Vector3(0.03, -0.08, flank * 0.08) if near else Vector3(0.10, -0.08, 0.0)
		var pole := Vector3(0.02, -1.0, flank * (0.29 if near else 0.09))
		var arm := Motion.solve(shoulder, shoulder, neck + guard, pole, r.upper_arm, r.forearm, 0.24, 1.0)
		var elbow: Vector3 = arm[0]
		var wrist: Vector3 = arm[1]
		var bend := (shoulder + wrist) * 0.5 - elbow
		b.pose_limb(Body3D.side_bone(s, Body3D.P_UARM), shoulder, elbow, bend)
		b.pose_limb(Body3D.side_bone(s, Body3D.P_FARM), elbow, wrist, bend)
		b.pose_hand(s, Vector3(0.53 if near else 0.98, 0.0, flank), 0.0, 0.035)
	b.settle(Vector3.INF, head + Vector3(cos(elevation), sin(elevation), 0.) * 6.0)
	b.mood(0.0, 0.0, 0.12, 0.37, 0.11, 0.0)
