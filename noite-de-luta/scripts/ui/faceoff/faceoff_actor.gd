extends RefCounted
## Um corpo em cena na encarada (4.21.0): o mesmo boneco da luta, descalço e de bermuda, andando,
## respirando e reagindo. Toda a pose sai do instante pedido, então a cena repete igual e pode ser
## avançada em qualquer passo. Unidade interna: a do boneco; o nó externo leva para metros.

const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
enum Arm { REST, FIST, POINT, PUSH, CROSS }

var node: Node3D
var body: Human3D
var locks: HumanLocks
var rig: Rig2D
## Metros por unidade do boneco.
var k := 0.24
var eye_y := 1.7
var phase := 0.0


static func athlete(w: GameWorld, f: Fighter, side: int, parent: Node3D) -> RefCounted:
	var a := new()
	a._set_up(Studio._studio_rig(w, f, side), parent, maxf(150.0, f.height_cm) * 0.01)
	# Na encarada de pesagem ninguém está de luva.
	if not a.rig.boxing and a.body.glove_mat != null:
		for piece in a.body.skel.get_children():
			if piece is MeshInstance3D and piece.material_override == a.body.glove_mat:
				piece.visible = false
	return a


static func staff(r: Rig2D, parent: Node3D, tall: float) -> RefCounted:
	var a := new()
	a._set_up(r, parent, tall)
	return a


func _set_up(r: Rig2D, parent: Node3D, tall: float) -> void:
	rig = r
	node = Node3D.new()
	parent.add_child(node)
	body = Human3D.make(r, node)
	locks = HumanLocks.make(r, node)
	phase = float(r.manner.phase)
	act({})
	var eye: Vector3 = body.at(Body3D.B_HEAD, body.rest_pos[Human3D.B_EYE])
	k = tall / (eye.y + 0.53)
	node.scale = Vector3.ONE * k
	eye_y = eye.y * k


## `q`: walk (0..1), step (fase do passo), stride (m), breath, lean, turn, look_yaw, look_pitch,
## arms [esq, dir] = [Arm, peso], sway, hop, mouth, frown, smile, blink, open.
func act(q: Dictionary) -> void:
	var b := body
	var r := rig
	var walk := float(q.get("walk", 0.0))
	var breath := float(q.get("breath", 0.0))
	var sway := float(q.get("sway", 0.0))
	var leg := r.thigh_length + r.shin_length
	var stride := float(q.get("stride", 0.0)) / k
	var pelvis := Basis(Vector3.UP, float(q.get("hip", 0.0))) * Basis(Vector3.RIGHT, -0.05 * sway)
	var hip := Vector3(0.0, INF, 0.16 * sway)
	var stance := 0.15 + 0.05 * cos(phase)
	var ankles: Array[Vector3] = []
	var toes: Array[Vector3] = []
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		var p := fposmod(float(q.get("step", 0.0)) + 0.5 * s, 1.0)
		# Apoio: o pé fica parado no chão enquanto o corpo passa por cima; depois sobe e adianta.
		var x := lerpf(stride, -stride, p / 0.6) if p < 0.6 else lerpf(-stride, stride, smoothstep(0.0, 1.0, (p - 0.6) / 0.4))
		var up := 0.0 if p < 0.6 else sin(PI * (p - 0.6) / 0.4)
		var toe := Vector3(1.0, 0.0, side * (0.20 + 0.05 * cos(phase + s))).normalized()
		var heel := Vector3(lerpf(-0.30 - 0.16 * side * cos(phase * 1.7), x - 0.30, walk), 0.42 * up * walk + float(q.get("hop", 0.0)), side * (b.hw + stance * (1.0 - 0.6 * walk)))
		var foot := Body3D.side_bone(s, Body3D.P_FOOT)
		var pitch := (0.30 * up if p > 0.6 else 0.0) * walk
		b.pose_limb(foot, heel, heel + (toe + Vector3.DOWN * pitch).normalized() * float(b.rest_len[foot]), Vector3.UP)
		var ankle := b.at(foot, b.joint_pos[("l-" if s == 0 else "r-") + "ankle"])
		var socket := pelvis.z * side * b.hw
		var off := Vector2(hip.x + socket.x - ankle.x, hip.z + socket.z - ankle.z)
		if up < 0.5 or walk < 0.1:
			hip.y = minf(hip.y, ankle.y - socket.y + sqrt(maxf(0.01, leg * leg - off.length_squared())) - 0.012 - 0.03 * walk)
		ankles.append(ankle)
		toes.append(toe)
	b.pose_block(Body3D.B_PELVIS, hip, pelvis)
	var swing := sin(TAU * float(q.get("step", 0.0))) * walk
	var chest := Basis(Vector3.UP, float(q.get("turn", 0.0)) + 0.10 * swing) * Basis(Vector3.RIGHT, 0.05 * sway) \
		* Basis(Vector3.BACK, 0.016 * breath - float(q.get("lean", 0.0)))
	var spine := Vector3(0.02 + sin(float(q.get("lean", 0.0))), 1.0, -0.05 * sway).normalized()
	var neck := hip + spine * r.torso_length * (1.0 + 0.004 * breath)
	b.pose_block(Body3D.B_CHEST, neck, chest)
	var gaze := Basis(Vector3.UP, float(q.get("look_yaw", 0.0))) * Basis(Vector3.BACK, float(q.get("look_pitch", 0.0)))
	var rest: Vector3 = b.rest_pos[Body3D.B_HEAD] - b.rest_pos[Body3D.B_CHEST]
	var head := neck + Human3D.Cervical.studio_offset(rest, r.neck_length, chest, gaze)
	b.pose_block(Body3D.B_HEAD, head, gaze)
	if locks != null:
		locks.pose(r, head, gaze.x, gaze.y, 1.0, neck, hip)
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		var origin := hip + pelvis.z * side * b.hw
		var limb := Motion.solve(origin, origin, ankles[s], toes[s], r.thigh_length, r.shin_length, 0.0, 1.0)
		b.pose_limb(Body3D.side_bone(s, Body3D.P_THIGH), origin, limb[0], toes[s])
		b.pose_limb(Body3D.side_bone(s, Body3D.P_SHIN), limb[0], limb[1], toes[s])
		_arm(q, s, side, neck, chest, swing * side, breath)
	b.settle(Vector3.INF, head + gaze.x * 30.0)
	b.mood(float(q.get("blink", 0.0)), float(q.get("mouth", 0.0)), float(q.get("grit", 0.0)), float(q.get("frown", 0.35)), float(q.get("slit", 0.15)), float(q.get("smile", 0.0)))


func _arm(q: Dictionary, s: int, side: float, neck: Vector3, chest: Basis, swing: float, breath: float) -> void:
	var r := rig
	var plan: Array = (q.get("arms", [[Arm.REST, 0.0], [Arm.REST, 0.0]]) as Array)[s]
	var w := smoothstep(0.0, 1.0, float(plan[1]))
	var span := r.upper_arm + r.forearm
	var shoulder := neck + chest * (body.shoulder_offset(s, 1.0) + Vector3.UP * (Studio.SHRUG + 0.018 * breath))
	# Solto ao lado do corpo, com o cotovelo um pouco dobrado e a mão à frente da coxa.
	var hang := shoulder + chest * Vector3(0.38 - 0.95 * swing, -span * 0.945 + 0.16 * absf(swing), side * (0.36 + 0.12 * r.belly))
	var pole := chest * Vector3(-1.0, -0.1, side * 0.55)
	var hand := chest * Vector3(0.55, 0.0, side)
	var open := 0.22
	var goal := hang
	var to_pole := pole
	var to_hand := hand
	match int(plan[0]):
		Arm.FIST:
			goal = neck + chest * Vector3(1.55, -0.10 + 0.03 * breath, side * 0.42)
			to_pole = chest * Vector3(-0.1, -1.0, side * 0.55)
			to_hand = chest * Vector3(0.90, -0.12, side * 0.71)
			open = 0.04
		Arm.POINT:
			goal = shoulder + chest * Vector3(span * 0.97, 0.10, -side * 0.45)
			to_pole = chest * Vector3(0.0, -1.0, side * 0.4)
			to_hand = chest * Vector3(0.1, 1.0, side * 0.3)
			open = 0.30
		Arm.PUSH:
			goal = shoulder + chest * Vector3(span * 0.90, -0.35, -side * 0.10)
			to_pole = chest * Vector3(0.0, -1.0, side * 0.6)
			to_hand = chest * Vector3(-0.2, 0.3, side)
			open = 0.85
		Arm.CROSS:
			goal = neck + chest * Vector3(0.98, -1.35 + (0.12 if s == 0 else -0.14), -side * 0.50)
			to_pole = chest * Vector3(0.05, -1.0, side * 1.1)
			to_hand = chest * Vector3(0.9, 0.3, side * 0.1)
			open = 0.10
	# O caminho sobe pela frente do corpo: em linha reta a mão atravessaria a barriga.
	var tip := hang.lerp(goal, w) + chest * Vector3(1.0, 0.0, side * 0.35) * 0.55 * sin(PI * w)
	var limb := Motion.solve(shoulder, shoulder, tip, pole.lerp(to_pole, w).normalized(), r.upper_arm, r.forearm, 0.26, 1.0)
	var elbow: Vector3 = limb[0]
	var wrist: Vector3 = limb[1]
	var bend := (shoulder + wrist) * 0.5 - elbow
	if bend.length_squared() < 0.0004:
		bend = chest.x
	body.pose_limb(Body3D.side_bone(s, Body3D.P_UARM), shoulder, elbow, bend)
	body.pose_limb(Body3D.side_bone(s, Body3D.P_FARM), elbow, wrist, bend)
	body.pose_hand(s, hand.lerp(to_hand, w).normalized(), 0.0 if r.boxing else lerpf(0.22, open, w), 0.03)
