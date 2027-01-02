extends RefCounted
## Uma pessoa gravada (`tv_tape.gd`) no corpo de qualquer um da noite: atleta, técnico, árbitro, ring girl, repórter.
## A gravação diz as direções e onde pisam os pés; o tamanho dos ossos é o do corpo que veste a cena. O resultado são os
## mesmos pontos soltos da queda e da comemoração (`LooseBody`), que `FightView3D._lay` veste com a malha.
const P := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Tape := preload("res://scripts/ui/fight2d/tv_tape.gd")
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")
const M := preload("res://scripts/ui/fight2d/victory_motion.gd")
const Hat := preload("res://scripts/ui/fight2d/walk_hat_3d.gd")


## Lugar e direção na lona: `yaw` 0 olha para +X, positivo gira para a câmera (+Z).
static func spot(at: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -yaw), at)


static func yaw_of(dir: Vector3) -> float:
	return atan2(dir.z, dir.x)


## Os 17 pontos do corpo na pose `f`, com o chão em `where`. `hands`: [direita, esquerda], de 0 a 1, quanto o punho vai
## para o lugar gravado em vez de só seguir a direção do braço (mão no chão, no ombro do outro).
static func points(r: Rig2D, body: Human3D, f: PackedVector3Array, where: Transform3D, hands := Vector2.ZERO) -> PackedVector3Array:
	var p := PackedVector3Array()
	p.resize(P.COUNT)
	if f.size() != Tape.COUNT:
		return PackedVector3Array()
	var u := r.height_k
	var leg := Gait.legs(r, u)
	var sole := 0.12 * u
	var b := where.basis
	var put := func(v: Vector3, lift: float) -> Vector3: return where * (Vector3(v.x, v.y, v.z) * leg + Vector3(0, lift, 0))
	var pelvis := b * Capture.frame(f[Capture.HIP_F], f[Capture.HIP_U])
	var chest := b * Capture.frame(f[Capture.CHEST_F], f[Capture.CHEST_U])
	var spine := (b * f[Capture.NECK]).normalized()
	var hip: Vector3 = put.call(f[Capture.HIP], sole - 0.185 * leg)
	p[P.HIP] = hip
	p[P.NECK] = hip + spine * r.torso_length * u
	p[P.HEAD] = p[P.NECK] + (b * f[Capture.HEAD_U]).normalized() * (r.neck_length + Rig2D.R_HEAD) * u
	var off := body.shoulder_offset(0, u)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		p[P.HP + s] = hip + pelvis.z * body.hw * z
		var up := (b * f[Capture.R_UP if s == 0 else Capture.L_UP]).normalized()
		var fore := (b * f[Capture.R_FORE if s == 0 else Capture.L_FORE]).normalized()
		# Quem tem dorsal e peito largos carrega o braço mais afastado.
		up = (up + chest.z * z * (0.05 + 0.10 * clampf(r.chest_k - 0.9, 0.0, 0.5)) * (1.0 - absf(up.y) * 0.6 * float(up.y > 0.0))).normalized()
		# Braço erguido leva o ombro junto: a clavícula sobe e fecha para dentro.
		var high := smoothstep(0.05, 0.95, up.dot(chest.y))
		p[P.SH + s] = p[P.NECK] + chest * Vector3(off.x, off.y, absf(off.z) * z) + (chest.y * 0.26 - chest.z * z * 0.13) * high * u
		p[P.EL + s] = p[P.SH + s] + up * r.upper_arm * u
		p[P.WR + s] = p[P.EL + s] + fore * r.forearm * u
		var far: float = hands[s]
		if far > 0.0:
			var goal: Vector3 = put.call(f[Tape.R_HAND if s == 0 else Tape.L_HAND], sole - 0.185 * leg)
			reach(p, r, s, p[P.WR + s].lerp(goal, far), up)
		var ank: Vector3 = put.call(f[Capture.R_ANKLE if s == 0 else Capture.L_ANKLE], sole - 0.075 * leg)
		var thigh := (b * f[Capture.R_THIGH if s == 0 else Capture.L_THIGH]).normalized()
		var shin := (b * f[Capture.R_SHIN if s == 0 else Capture.L_SHIN]).normalized()
		step(p, r, s, ank, (thigh - shin) + thigh * 0.05)
		var toe := (b * f[Capture.R_FOOT if s == 0 else Capture.L_FOOT]).normalized()
		p[P.TO + s] = p[P.AN + s] + toe * 0.55 * u
		p[P.TO + s].y = maxf(p[P.TO + s].y, where.origin.y + 0.02 * u)
	return p


## Leva o tornozelo `s` a `goal` dobrando o joelho para o lado `pole`.
static func step(p: PackedVector3Array, r: Rig2D, s: int, goal: Vector3, pole: Vector3) -> void:
	var u := r.height_k
	M._chain(p, P.KN + s, P.AN + s, p[P.HP + s], goal, pole, r.thigh_length * u, r.shin_length * u)


## Leva o punho `s` a `goal`; `pole` diz para que lado o cotovelo dobra.
static func reach(p: PackedVector3Array, r: Rig2D, s: int, goal: Vector3, pole: Vector3) -> void:
	var u := r.height_k
	M._chain(p, P.EL + s, P.WR + s, p[P.SH + s], goal, pole, r.upper_arm * u, r.forearm * u)


## Veste a figura com os pontos: tronco, membros, cabeça com os olhos em `eyes`, mãos, cabelo, cinturão e sombra.
## `palms`: quanto cada mão está aberta (direita, esquerda). `touch`: a pele ou o chão em que cada mão encosta, a direção
## que sai dele com o tamanho de 0 a 1; a palma deita em cima e o punho dobra.
static func wear(v, fig: Dictionary, p: PackedVector3Array, eyes: Vector3, crown: Vector3, palms := Vector2(0.45, 0.45), touch := []) -> void:
	var body: Human3D = fig.body
	var r: Rig2D = fig.rig
	var u := r.height_k
	fig.root.transform = Transform3D.IDENTITY
	var shape := {"points": p, "palms": Vector3(palms.x, palms.y, 1.0)}
	if touch.size() == 2:
		shape["touch"] = touch
	v._lay(fig, r, shape, u)
	var chest := P.chest_of(p)
	var head := p[P.HEAD]
	var size: Vector3 = body._world[Body3D.B_HEAD].basis.get_scale()
	var ahead := eyes.normalized()
	var up := crown.slide(ahead).normalized()
	body.pose_block(Body3D.B_HEAD, head, Basis(ahead, up, ahead.cross(up)), size)
	var waist := p[P.HIP].lerp(p[P.NECK], 0.36)
	fig.settled = [waist, head + ahead * 24.0]
	body.settle(waist, fig.settled[1])
	body.bound()
	fig.frame_head = head
	fig.frame_hip = p[P.HIP]
	fig.frame_face = ahead
	fig.spots = [p, p, v._tick]
	fig.occluders = v._blockers(Transform3D.IDENTITY, p, u)
	if v._lens != null:
		fig.shutter_pose = p
	if fig.has("pool"):
		fig.pool.project_pose(p, u, Basis.IDENTITY, Vector3.ZERO)
		fig.shadow.modulate.a *= 0.17
	if fig.get("locks") != null:
		fig.locks.pose(r, head, ahead, up, u, p[P.NECK], waist)
	if fig.has("strap") and r.belt > 0.05:
		v._pose_belt(fig, p[P.HIP] + chest.y * 0.52 * u, chest.x, chest.y, u)
	if fig.get("hat") != null:
		Hat.pose(fig.hat, body)
	# O cabelo balança com a cabeça desta cena, e não com a pose do palco que ela cobre (`worn_at`).
	var step: float = v._film_dt if absf(v._t - float(fig.get("worn_at", -9.0))) < 0.12 else -1.0
	if float(fig.get("worn_at", -9.0)) == v._t:
		# Segunda vez no mesmo quadro (`tv_contact_3d.gd`): o cabelo já andou.
		step = 0.0
	fig.worn_at = v._t
	body.hair_move(ahead, up, r, step)
	if fig.get("medic") != null:
		# Óculos e credencial do médico seguem o corpo solto.
		fig.medic.pose(body, step)


## Cabeça da gravação no mundo: [para onde olha, alto da cabeça].
static func gaze(f: PackedVector3Array, where: Transform3D) -> Array[Vector3]:
	return [(where.basis * f[Capture.HEAD_F]).normalized(), (where.basis * f[Capture.HEAD_U]).normalized()]


## De uma cena para outra sem trocar o tamanho dos ossos: o corpo gira em volta do próprio eixo, a bacia anda e cada
## osso vai até a direção nova. Sem o giro à parte, uma meia-volta passava os braços por dentro do peito.
static func blend(a: PackedVector3Array, b: PackedVector3Array, w: float) -> PackedVector3Array:
	if w <= 0.0 or b.size() != P.COUNT:
		return a
	if w >= 1.0 or a.size() != P.COUNT:
		return b
	var turn := 0.0
	var fa := P.chest_of(a).x.slide(Vector3.UP)
	var fb := P.chest_of(b).x.slide(Vector3.UP)
	if fa.length() > 0.3 and fb.length() > 0.3:
		turn = angle_difference(yaw_of(fa), yaw_of(fb))
	var go := Basis(Vector3.UP, -turn * w)
	var come := Basis(Vector3.UP, turn * (1.0 - w))
	var out := a.duplicate()
	out[P.HIP] = a[P.HIP].lerp(b[P.HIP], w)
	for e: Array in [[P.HIP, P.NECK], [P.NECK, P.HEAD], [P.NECK, P.SH], [P.NECK, P.SH + 1], [P.HIP, P.HP], [P.HIP, P.HP + 1],
			[P.SH, P.EL], [P.SH + 1, P.EL + 1], [P.EL, P.WR], [P.EL + 1, P.WR + 1], [P.HP, P.KN], [P.HP + 1, P.KN + 1],
			[P.KN, P.AN], [P.KN + 1, P.AN + 1], [P.AN, P.TO], [P.AN + 1, P.TO + 1]]:
		var from := go * (a[e[1]] - a[e[0]])
		var to := come * (b[e[1]] - b[e[0]])
		var mid := from.lerp(to, w)
		out[e[1]] = out[e[0]] + (mid.normalized() if mid.length() > 0.02 else to.normalized()) * lerpf(from.length(), to.length(), w)
	# A sola não entra na lona no meio da troca.
	var low := minf(minf(out[P.AN].y, out[P.AN + 1].y) - lerpf(minf(a[P.AN].y, a[P.AN + 1].y), minf(b[P.AN].y, b[P.AN + 1].y), w), 0.0)
	if low < 0.0:
		for i in P.COUNT:
			out[i].y -= low
	return out


## Onde está a pele, em alturas de cabeça: [de, até, para a frente, para trás, para o lado].
const SKIN := {"tronco": [P.HIP, P.NECK, 0.60, 0.46, 0.60], "nuca": [P.NECK, P.HEAD, 0.24, 0.27, 0.25],
	"ombro_d": [P.SH, P.EL, 0.21, 0.21, 0.21], "ombro_e": [P.SH + 1, P.EL + 1, 0.21, 0.21, 0.21]}


## A conta da mão pousada. Devolve para onde sai a pele, com o tamanho da força.
static func press(p: PackedVector3Array, r: Rig2D, e: Dictionary, q: PackedVector3Array) -> Vector3:
	var other: Rig2D = e.who
	var s: int = e.s
	var at: Array = SKIN[e.part]
	var c := P.chest_of(q)
	var u := other.height_k
	var fat := other.chest_k if e.part == "tronco" else 1.0
	var way: Vector3 = e.way
	var n := Vector2(way.x, way.z).normalized() if Vector2(way.x, way.z).length() > 0.01 else Vector2(1.0, 0.0)
	var deep: float = at[2] if n.x > 0.0 else at[3]
	var radius := fat * u / sqrt(pow(n.x / deep, 2.0) + pow(n.y / float(at[4]), 2.0))
	var out := (c * way).normalized()
	var skin := q[at[0]].lerp(q[at[1]], float(e.k)) + out * radius
	# O punho para um palmo antes, para a palma cair no lugar.
	var along := (skin - p[P.SH + s]).slide(out)
	along = along.normalized() if along.length() > 0.05 else Vector3.ZERO
	var mine := r.height_k
	var wrist := skin + out * (0.13 + float(e.lift)) * mine - along * 0.30 * mine
	var w: float = e.w
	reach(p, r, s, p[P.WR + s].lerp(wrist, w), e.pole)
	return out * w * clampf(1.0 - float(e.lift) * 1.2, 0.3, 1.0)
