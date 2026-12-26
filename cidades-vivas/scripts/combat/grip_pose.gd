class_name GripPose
extends RefCounted
## Mãos na arma de fogo em 1ª e 3ª pessoa. A pose do corpo (HumanAnimator) foi feita para ser vista
## de longe; de perto a mão de apoio ficava solta no ar. Aqui, a cada quadro desenhado:
##   · 1ª pessoa: a arma vai para o lugar certo na frente dos olhos (na linha da mira ao mirar) e
##     os dois braços alcançam a empunhadura e o apoio;
##   · 3ª pessoa: a arma fica onde a pose a pôs e só a mão esquerda procura o apoio.
## O próximo quadro da física refaz a pose inteira, então nada aqui se acumula.

const Bn = preload("res://scripts/actors/body/bones.gd")
const PALM := 0.078            ## do punho ao meio da palma (m)

var _raise := 0.0              ## 0 = arma baixa, 1 = na linha dos olhos


func first_person(pl: Player, view: Transform3D, delta: float) -> void:
	var gun := pl.held
	var ready := pl.anim.aiming
	_raise = move_toward(_raise, 1.0 if ready and pl.aim else 0.0, delta * 6.0)
	var k := smoothstep(0.0, 1.0, _raise)
	var rest := Vector3(0.10, -0.17, -0.27) if gun.long_gun else Vector3(0.12, -0.17, -0.44)
	# de olho na alça de mira: o alto da arma fica logo abaixo do centro da tela
	var sight := Vector3(0.0, -0.125, -0.30) if gun.long_gun else Vector3(0.0, -0.088, -0.42)
	var at := view * rest.lerp(sight, k)
	var dir := pl._aim_target() - at
	if dir.length() < 1.2 or not ready:
		dir = -view.basis.z
	if not ready:
		dir = (dir.normalized() - view.basis.y * 0.10 + (-view.basis.x * 0.16 if gun.long_gun else Vector3.ZERO))
	# coice: sobe e recua um instante
	var kick := 0.0
	if pl.anim.action == "disparo":
		var u := clampf(pl.anim.action_t / maxf(pl.anim.action_len, 0.01), 0.0, 1.0)
		kick = (1.0 - u) * (1.0 - u) * clampf(pl.anim.recoil, 0.3, 2.5)
	at += view.basis.z * 0.022 * kick + view.basis.y * 0.008 * kick
	dir = dir.normalized() + view.basis.y * 0.05 * kick
	var g := _aimed(dir, view.basis.y, at)
	var wrist := _reach(pl.anim.sk, false, _right_hand(g))
	# olhando muito para cima ou para baixo o braço pode não chegar: a arma acompanha a mão
	g.origin += wrist - _right_hand(g).origin
	gun.global_transform = g
	if not _busy(pl.anim):
		_reach(pl.anim.sk, true, _left_hand(g, gun, pl.anim.sk))


func third_person(pl: Player) -> void:
	var gun := pl.held
	if _busy(pl.anim) or not (pl.anim.aiming or gun.long_gun):
		return
	_reach(pl.anim.sk, true, _left_hand(gun.global_transform, gun, pl.anim.sk))


## Recarregando ou manobrando o ferrolho, a mão esquerda segue o gesto.
static func _busy(an: HumanAnimator) -> bool:
	return an.action != "" and an.action != "disparo"


static func _aimed(dir: Vector3, up: Vector3, at: Vector3) -> Transform3D:
	var z := dir.normalized()
	if absf(z.dot(up)) > 0.98:
		up = Vector3.UP if absf(z.y) < 0.98 else Vector3.FORWARD
	var x := up.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x).normalized(), z), at)


## Osso da mão: dedos em -Y, polegar em +Z, palma para dentro.
static func _hand_at(b: Basis, palm: Vector3) -> Transform3D:
	return Transform3D(b, palm + b.y * PALM)


static func _right_hand(g: Transform3D) -> Transform3D:
	var b := Basis(g.basis.x, -g.basis.z, g.basis.y) * Basis(Vector3.RIGHT, deg_to_rad(18.0))
	return _hand_at(b, g * Vector3(-0.022, -0.012, 0.0))


static func _left_hand(g: Transform3D, gun: HeldWeapon, sk: Skeleton3D) -> Transform3D:
	var b := Basis(g.basis.x, -g.basis.z, g.basis.y)
	if gun.long_gun:
		# por baixo do guarda-mão, palma para cima
		b = b.rotated(g.basis.z.normalized(), deg_to_rad(-68.0))
		var fore := clampf(gun.barrel * 0.62, 0.2, 0.36)
		var shoulder := sk.global_transform * sk.get_bone_global_pose(Bn.BRACO_E).origin
		var arm := (sk.get_bone_rest(Bn.ANTEBRACO_E).origin.length() + sk.get_bone_rest(Bn.MAO_E).origin.length()) * 0.97
		var hand := _hand_at(b, g * Vector3(0.012, -0.012, fore))
		# braço curto para o guarda-mão: a mão desliza para trás até alcançar a arma
		while fore > 0.1 and hand.origin.distance_to(shoulder) > arm:
			fore -= 0.02
			hand = _hand_at(b, g * Vector3(0.012, -0.012, fore))
		return hand
	# em volta da mão direita, um pouco mais abaixo
	return _hand_at(b * Basis(Vector3.RIGHT, deg_to_rad(24.0)), g * Vector3(0.036, -0.026, 0.012))


## Dois ossos até o punho chegar em `goal`. Devolve onde o punho ficou.
static func _reach(sk: Skeleton3D, left: bool, goal: Transform3D) -> Vector3:
	var up_i: int = Bn.BRACO_E if left else Bn.BRACO_D
	var lo_i := up_i + 1
	var ha_i := up_i + 2
	var inv := sk.global_transform.affine_inverse()
	var to := inv * goal.origin
	var up := sk.get_bone_global_pose(up_i)
	var v1 := sk.get_bone_rest(lo_i).origin
	var v2 := sk.get_bone_rest(ha_i).origin
	var l1 := v1.length()
	var l2 := v2.length()
	var line := to - up.origin
	var d := clampf(line.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.995)
	line = line.normalized()
	# cotovelo para baixo e um pouco para fora
	var pole := Vector3(0.55 if left else -0.55, -1.0, -0.15)
	pole = (pole - line * pole.dot(line)).normalized()
	var c := (l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)
	var elbow := up.origin + line * l1 * c + pole * l1 * sqrt(maxf(1.0 - c * c, 0.0))
	var wrist := up.origin + line * d
	_point(sk, up_i, v1, elbow - up.origin)
	_point(sk, lo_i, v2, wrist - elbow)
	var hand := (inv.basis * goal.basis).orthonormalized()
	var parent := sk.get_bone_global_pose(lo_i).basis.orthonormalized()
	sk.set_bone_pose_rotation(ha_i, (parent.inverse() * hand).get_rotation_quaternion())
	return sk.global_transform * sk.get_bone_global_pose(ha_i).origin


## Gira o osso pelo menor arco até `axis` (no espaço do osso) apontar para `dir`.
static func _point(sk: Skeleton3D, i: int, axis: Vector3, dir: Vector3) -> void:
	var now := sk.get_bone_global_pose(i).basis.orthonormalized()
	var arc := Quaternion((now * axis).normalized(), dir.normalized())
	var parent := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.orthonormalized()
	sk.set_bone_pose_rotation(i, (parent.inverse() * Basis(arc) * now).get_rotation_quaternion())
