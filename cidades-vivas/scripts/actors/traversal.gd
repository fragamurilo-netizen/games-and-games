class_name Traversal
extends RefCounted
## Pular, transpor e escalar a pé (Espaço, ou ✕/A no controle quando não há nada para usar).
##   · com um obstáculo à frente até 1,25 m e fino (mureta, cerca, banco): apoia a mão e passa;
##   · até 2,15 m, ou largo (muro, laje baixa, capô parado): segura a beira e sobe;
##   · sem obstáculo: pula, levando o embalo da corrida.
## O obstáculo é lido da colisão de verdade no instante do comando: não há marcação no mapa.
## Também guarda o que deixa o passo macio: a folga do meio-fio e o peso da queda.

enum { NONE, AIR, VAULT, CLIMB }

const Bn = preload("res://scripts/actors/body/bones.gd")
const REACH := 0.95            ## a que distância o obstáculo já vale
const LOW := 0.38              ## abaixo disso o passo normal sobe sozinho
const VAULT_MAX := 1.25
const CLIMB_MAX := 2.15
const JUMP_SPEED := 4.9        ## ~0,6 m de altura
const COYOTE := 0.12           ## ainda pula logo depois de sair da beirada
const DROP_MAX := 2.6          ## não transpõe para um buraco mais fundo
const HURT_SPEED := 11.5       ## queda de ~3,4 m
const SOLID := 1 | 4           ## mundo e veículos

var state := NONE
var plan: Dictionary = {}
var step := 0.0                ## folga vertical do corpo depois de um degrau (m), some sozinha
var _t := 0.0
var _len := 1.0
var _from := Vector3.ZERO
var _speed := 0.0
var _off_floor := 0.0
var _air := 0.0                ## 0..1 pose de salto
var _land := 0.0               ## 0..1 joelhos amortecendo
var _fall := 0.0               ## maior velocidade de queda desde que saiu do chão
var _last := Vector3.INF
var _placed := true            ## acabou de ser posto ali (teleporte, porta): o chão ainda pode estar carregando


func busy() -> bool:
	return state == VAULT or state == CLIMB


func cancel() -> void:
	state = NONE
	step = 0.0
	_air = 0.0
	_land = 0.0
	_fall = 0.0
	_placed = true


## O comando de pular. Devolve o que fez ("transpor", "escalar", "pular" ou "").
func start(pl: CharacterBody3D, dir: Vector3) -> String:
	if busy():
		return ""
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.05 else pl.global_basis.z
	var found := scan(pl, dir)
	_speed = Vector2(pl.velocity.x, pl.velocity.z).length()
	if not found.is_empty():
		plan = found
		state = VAULT if found["tipo"] == "transpor" else CLIMB
		_t = 0.0
		_from = pl.global_position
		var h := float(found["altura"])
		_len = lerpf(0.66, 0.48, clampf(_speed / 4.0, 0.0, 1.0)) if state == VAULT else 0.42 + 0.36 * h
		pl.velocity = Vector3.ZERO
		return found["tipo"]
	if state == AIR or _off_floor > COYOTE:
		return ""
	pl.velocity.y = JUMP_SPEED
	state = AIR
	_off_floor = COYOTE + 1.0
	return "pular"


## O que dá para passar nessa direção: {tipo, altura, beira, normal, fim} ou vazio.
static func scan(pl: CharacterBody3D, dir: Vector3) -> Dictionary:
	var space := pl.get_world_3d().direct_space_state
	var skip: Array[RID] = [pl.get_rid()]
	var feet := pl.global_position
	var face: Dictionary = {}
	var near := INF
	for y: float in [0.3, 0.6, 0.95, 1.3, 1.65, 2.0]:
		var hit := _ray(space, skip, feet + Vector3.UP * y, dir * REACH)
		if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.45:
			continue
		var d := feet.distance_to(Vector3(hit["position"].x, feet.y, hit["position"].z))
		if d < near - 0.02:
			near = d
			face = hit
	if face.is_empty():
		return {}
	var body: Object = face["collider"]
	if body is Vehicle and absf((body as Vehicle).speed) > 0.2:
		return {}
	var into := -(face["normal"] as Vector3)
	into.y = 0.0
	into = into.normalized()
	if into.dot(dir) < 0.5:
		return {}
	var edge: Vector3 = face["position"]
	# o alto do obstáculo, logo depois da face
	var over := edge + into * 0.12
	over.y = feet.y + CLIMB_MAX + 0.4
	var top := _ray(space, skip, over, Vector3.DOWN * (CLIMB_MAX + 0.4 - LOW))
	if top.is_empty() or (top["normal"] as Vector3).y < 0.65:
		return {}
	var h := float(top["position"].y) - feet.y
	if h < LOW or h > CLIMB_MAX:
		return {}
	edge.y = float(top["position"].y)
	# por cima tem de estar livre: uma parede fina também acharia o piso do outro lado
	if not _ray(space, skip, feet + Vector3.UP * (h + 0.22), into * (near + 0.45)).is_empty():
		return {}
	if not _ray(space, skip, feet + Vector3.UP * 0.9, Vector3.UP * maxf(h, 0.9)).is_empty():
		return {}
	var plan_ := {"altura": h, "beira": edge, "normal": -into}
	# fino: há chão do outro lado, a uma altura que se pula
	for wide: float in [0.3, 0.55, 0.85] if h <= VAULT_MAX else [0.3, 0.55]:
		var past := edge + into * (wide + 0.32)
		past.y = edge.y + 0.2
		var ground := _ray(space, skip, past, Vector3.DOWN * (h + DROP_MAX))
		if ground.is_empty():
			break
		if edge.y - float(ground["position"].y) < minf(0.3, h * 0.7) or (ground["normal"] as Vector3).y < 0.65:
			continue
		var end: Vector3 = ground["position"]
		if not _fits(pl, space, end):
			continue
		plan_["tipo"] = "transpor" if h <= VAULT_MAX else "escalar"
		if h > VAULT_MAX:
			end.y = edge.y   # sobe no muro e deixa o corpo cair do outro lado
		plan_["fim"] = end
		return plan_
	var stand := edge + into * 0.38
	if not _fits(pl, space, stand):
		return {}
	plan_["tipo"] = "escalar"
	plan_["fim"] = stand
	return plan_


static func _ray(space: PhysicsDirectSpaceState3D, skip: Array[RID], from: Vector3, by: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + by, SOLID)
	q.exclude = skip
	q.hit_from_inside = true
	return space.intersect_ray(q)


## Cabe uma pessoa em pé com os pés ali?
static func _fits(pl: CharacterBody3D, space: PhysicsDirectSpaceState3D, feet: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.26
	cap.height = 1.62
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (cap.height * 0.5 + 0.08))
	q.collision_mask = SOLID | Door.LAYER_DOOR
	q.exclude = [pl.get_rid()]
	return space.intersect_shape(q, 1).is_empty()


## Um passo do movimento em curso. A posição segue a curva; ao fim devolve o embalo.
func advance(pl: CharacterBody3D, delta: float) -> void:
	_t += delta / _len
	var u := clampf(_t, 0.0, 1.0)
	var end: Vector3 = plan["fim"]
	var into := -(plan["normal"] as Vector3)
	pl.rotation.y = lerp_angle(pl.rotation.y, atan2(into.x, into.z), 1.0 - exp(-16.0 * delta))
	var p := _from
	if state == VAULT:
		p = _from.lerp(end, lerpf(u, u * u * (3.0 - 2.0 * u), 0.5))
		# os pés passam logo acima da beira, no meio do caminho
		var peak := (plan["beira"] as Vector3).y - 0.02
		var up := smoothstep(0.0, 0.34, u)
		p.y = lerpf(_from.y, peak, up) if u < 0.5 else lerpf(peak, end.y, pow((u - 0.5) * 2.0, 1.7))
	else:
		p = _from.lerp(end, smoothstep(0.55, 1.0, u))
		p.y = lerpf(_from.y, end.y, smoothstep(0.12, 0.8, u))
	pl.global_position = p
	if _t >= 1.0:
		pl.global_position = end + Vector3.UP * 0.01
		pl.velocity = into * (minf(_speed, 4.4) if state == VAULT else 0.0)
		_land = 0.35 if state == VAULT else 0.0
		state = NONE
		_fall = 0.0


## Depois de mover o corpo a pé: conta o tempo no ar e o tranco do chão. Devolve a velocidade
## da batida em m/s quando acabou de pousar (0 nos outros quadros).
func after_move(pl: CharacterBody3D, delta: float) -> float:
	step = move_toward(step * exp(-13.0 * delta), 0.0, delta * 0.05)
	_land = move_toward(_land, 0.0, delta * 3.2)
	if _last.distance_squared_to(pl.global_position) > 4.0:
		_placed = true
	_last = pl.global_position
	if pl.is_on_floor() and pl.velocity.y <= 0.5:
		# quem foi posto no lugar cai até o chão chegar: essa queda não conta
		var hit := 0.0 if _placed else _fall
		_placed = false
		_fall = 0.0
		_off_floor = 0.0
		_air = move_toward(_air, 0.0, delta * 9.0)
		if state == AIR:
			state = NONE
		if hit > 3.0:
			_land = clampf(hit / 11.0, 0.25, 1.0)
			return hit
		return 0.0
	_off_floor += delta
	_fall = maxf(_fall, -pl.velocity.y)
	if state == AIR or _off_floor > 0.25:
		_air = move_toward(_air, 1.0, delta * 8.0)
	return 0.0


## Dano da queda: nada até uns 3,4 m, sério a partir de um andar e meio.
static func fall_damage(speed: float) -> float:
	return maxf(speed - HURT_SPEED, 0.0) * 13.0


## Por cima da pose do corpo (depois de anim.update): pernas, braços e as mãos na beira.
func pose(an: HumanAnimator) -> void:
	if state == NONE and _air <= 0.0 and _land <= 0.0:
		return
	var r: Array = []
	r.resize(Bn.MAIN)
	r.fill(Quaternion.IDENTITY)
	var root := Vector3.ZERO
	var k := 1.0
	var hip := float(an.j.get("hip", 0.9))
	var ankle := float(an.j.get("ankle", 0.07))
	if busy():
		var u := clampf(_t, 0.0, 1.0)
		k = minf(smoothstep(0.0, 0.18, u), 1.0 - smoothstep(0.86, 1.0, u) * 0.7)
		if state == VAULT:
			# as pernas passam recolhidas, de lado para a mão de apoio
			var tuck := sin(pow(u, 0.72) * PI)
			an._leg(r, 1, 26 + 82 * tuck, 20 + 92 * tuck, 8, 4)
			an._leg(r, -1, 14 + 86 * tuck, 24 + 92 * tuck, 8, 4 + 8 * tuck)
			an._arm(r, -1, 34, 34, 34)
			an._arm(r, 1, 30, 8, 12)
			r[Bn.COLUNA] = HumanAnimator.qx(34 * tuck) * HumanAnimator.qz(-10 * tuck)
			r[Bn.RAIZ] = HumanAnimator.qz(-24 * tuck)
			r[Bn.CABECA] = HumanAnimator.qx(-24 * tuck) * HumanAnimator.qz(22 * tuck)
			# joelhos no peito: o quadril passa baixo, ao alcance da mão apoiada
			root = Vector3(0, -hip * 0.46 * tuck, 0)
		else:
			# puxa com os braços, sobe um joelho por vez e levanta em cima
			var pull := smoothstep(0.1, 0.55, u)
			var stand := smoothstep(0.68, 1.0, u)
			var a := sin(clampf(u / 0.75, 0.0, 1.0) * TAU)
			an._leg(r, 1, lerpf(24 + 48 * maxf(a, 0.0), 12, stand), lerpf(50 + 50 * maxf(a, 0.0), 14, stand), -10)
			an._leg(r, -1, lerpf(24 + 62 * maxf(-a, 0.0), 12, stand), lerpf(50 + 58 * maxf(-a, 0.0), 14, stand), -10)
			an._arm(r, 1, 60, 8, 30)
			an._arm(r, -1, 60, 8, 30)
			r[Bn.COLUNA] = HumanAnimator.qx(26 * pull * (1.0 - stand))
			r[Bn.CABECA] = HumanAnimator.qx(-20 * (1.0 - stand))
			root = Vector3(0, -hip * 0.34 * smoothstep(0.35, 0.65, u) * (1.0 - stand), 0)
	elif _air > 0.0:
		k = smoothstep(0.0, 1.0, _air)
		var down := smoothstep(0.0, 6.0, _fall)
		an._leg(r, 1, lerpf(52, 22, down), lerpf(66, 30, down), 14)
		an._leg(r, -1, lerpf(-6, 8, down), lerpf(48, 24, down), 22)
		an._arm(r, 1, lerpf(10, 34, down), 24 + 22 * down, 38)
		an._arm(r, -1, lerpf(46, 30, down), 24 + 22 * down, 46)
		r[Bn.COLUNA] = HumanAnimator.qx(8)
	else:
		# joelhos absorvem o peso com as solas no chão
		k = smoothstep(0.0, 0.6, _land)
		root = Vector3(0, -hip * 0.24 * _land, -0.05 * _land)
		an._leg_ik(r, 1, root, Vector3(0, ankle, 0.05))
		an._leg_ik(r, -1, root, Vector3(0, ankle, -0.04))
		an._arm(r, 1, 20, 16, 38)
		an._arm(r, -1, 20, 16, 38)
		r[Bn.COLUNA] = HumanAnimator.qx(20 * _land)
		r[Bn.CABECA] = HumanAnimator.qx(-14 * _land)
	var sk := an.sk
	# armado ou carregando algo, os braços ficam com a pose da arma (menos ao se apoiar)
	var arms := busy() or an.hold == ""
	for i in Bn.MAIN:
		if i >= Bn.OMBRO_E and i <= Bn.MAO_D and not arms:
			continue
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(r[i], k))
	if root != Vector3.ZERO:
		sk.set_bone_pose_position(Bn.RAIZ, sk.get_bone_pose_position(Bn.RAIZ) + root * k)
	if busy():
		_hands(sk)


func _hands(sk: Skeleton3D) -> void:
	var u := clampf(_t, 0.0, 1.0)
	var into := -(plan["normal"] as Vector3)
	var left := Vector3.UP.cross(into)
	var edge: Vector3 = plan["beira"]
	for side: int in ([1] if state == VAULT else [1, -1]):
		var hold := smoothstep(0.03, 0.2, u) * (1.0 - smoothstep(0.56, 0.74, u) if state == VAULT else 1.0 - smoothstep(0.7, 0.88, u))
		if hold <= 0.001:
			continue
		# palma no alto da beira, dedos para dentro
		var y := -into
		var z := -left * side
		var b := Basis(y.cross(z), y, z).orthonormalized()
		var spread := 0.16 if state == VAULT else 0.21
		var at := edge + left * side * spread + into * (0.12 if state == VAULT else 0.0) + Vector3.UP * 0.035
		# o corpo chega torto na beira: a mão fica na linha do ombro
		var body := sk.global_position - edge
		at += left * body.dot(left)
		var bone := Bn.MAO_E if side == 1 else Bn.MAO_D
		var now := sk.global_transform * sk.get_bone_global_pose(bone)
		GripPose._reach(sk, side == 1, now.orthonormalized().interpolate_with(Transform3D(b, at), hold))
