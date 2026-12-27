extends RefCounted
## Planos curtos ao vivo. As dimensões vêm da pose desta pessoa e do objeto
## preso à mão. O enquadramento reserva o rodapé para as tarjas da transmissão.

const Bn = preload("res://scripts/athlete/bones.gd")

var kind := ""
var subject: Athlete
var partner: Athlete
var _bone := -1
var _gear := PackedVector3Array()
var _axis := Vector3.ZERO
var _center := Vector3.ZERO
var _span := 0.0
var _distance := 0.0
var _start := 0.0
var _reply := false


## O BoneAttachment pode atualizar depois do passo da câmera. Guarda os
## cantos no espaço da mão para ler a posição certa já no primeiro quadro.
func _equipment(a: Athlete) -> bool:
	for child in a.sk.get_children():
		if not child is BoneAttachment3D:
			continue
		var attachment := child as BoneAttachment3D
		var bone := attachment.bone_idx
		if bone not in [Bn.MAO_E, Bn.MAO_D] or not attachment.is_visible_in_tree():
			continue
		for m: MeshInstance3D in attachment.find_children("*", "MeshInstance3D", true, false):
			if m.mesh == null or not m.is_visible_in_tree():
				continue
			var box := m.get_aabb()
			if box.size.length() < 0.02:
				continue
			var xf := attachment.global_transform.affine_inverse() * m.global_transform
			for i in 8:
				_gear.append(xf * box.get_endpoint(i))
		if not _gear.is_empty():
			_bone = bone
			return true
	return false


## Duas raias ou duas pessoas da mesma equipe. Evita figurantes e
## adversários em posições em que só se veria a nuca de um deles.
func _neighbor(s: Sport, a: Athlete) -> Athlete:
	var list := s.ath
	if s is Duel:
		var duel := s as Duel
		list = duel.home if duel.home.has(a) else duel.away
	elif str(s.ev["script"]) not in ["race_track", "race_pace", "race_run"]:
		return null
	var best: Athlete
	var near := 2.85
	for other in list:
		if not is_instance_valid(other) or other == a or not other.is_visible_in_tree() or other.mode == 4:
			continue
		var delta := other.global_position - a.global_position
		var d := delta.length()
		if d > 0.68 and d < near and absf(delta.y) < 0.30 and absf(a.global_basis.x.dot(delta)) > d * 0.55:
			if a.global_basis.z.dot(other.global_basis.z) > 0.35:
				near = d
				best = other
	return best


func _body(points: PackedVector3Array, a: Athlete) -> void:
	var head := (a.bone_pos(Bn.OLHO_E) + a.bone_pos(Bn.OLHO_D)) * 0.5
	points.append(head + Vector3.UP * a.height() * 0.112)
	var chest := a.bone_pos(Bn.PEITO)
	points.append(chest)
	for s in 2:
		points.append(a.bone_pos(Bn.BRACO_E if s == 0 else Bn.BRACO_D))
		var palm := a.palm(s)
		# O plano de reação abre junto com o braço. Uma mão em repouso
		# não precisa levar a lente até a coxa num close do rosto.
		var k := smoothstep(-0.66, -0.37, palm.y - head.y) if kind == "reacao" else 1.0
		points.append(chest.lerp(palm, k))
		points.append(chest.lerp(a.bone_pos(Bn.finger(1 if s == 0 else -1, 2, 2)), k))
		points.append(chest.lerp(a.bone_pos(Bn.ANTEBRACO_E if s == 0 else Bn.ANTEBRACO_D), k))


func _points() -> PackedVector3Array:
	var points := PackedVector3Array()
	if _bone >= 0:
		var hand := subject.bone_xf(_bone)
		for corner in _gear:
			points.append(hand * corner)
		points.append(hand.origin)
		points.append(subject.bone_pos(_bone - 1))
	if kind != "material":
		_body(points, subject)
		if partner != null:
			_body(points, partner)
	return points


func _middle(points: PackedVector3Array) -> Vector3:
	var bounds := AABB(points[0], Vector3.ZERO)
	for p in points:
		bounds = bounds.expand(p)
	return bounds.get_center()


## Definido uma vez no corte. Tenta o outro lado se houver um árbitro,
## uma cadeira ou um poste na frente. Se ambos falham, mantém o plano atual.
func begin(dir: Diretor, a: Athlete, intro: bool, close: bool, time: float) -> bool:
	if Hud.calm or not is_instance_valid(a) or not a.is_visible_in_tree() or a.mode == 4:
		return false
	var sport := dir.sport
	var event := str(sport.ev.get("script", ""))
	if event not in ["race_track", "race_pace", "race_run", "racket", "basket", "team", "volley", "field_jump", "field_throw", "lifting", "routine", "fight", "grapple"]:
		return false
	if sport.ev.get("kit") in ["polo", "natacao"]:
		return false
	var facing := Vector3(a.global_basis.z.x, 0, a.global_basis.z.z).normalized()
	if facing.length_squared() < 0.9 or a.bone_pos(Bn.CABECA).y - a.bone_pos(Bn.RAIZ).y < 0.36:
		return false
	subject = a
	_start = time
	_reply = false
	var gear: bool = (a.held[0] or a.held[1]) and _equipment(a)
	if intro and gear:
		kind = "material"
		facing = facing.rotated(Vector3.UP, 0.70 if _bone == Bn.MAO_E else -0.70)
		_distance = 2.12
	elif not close:
		partner = _neighbor(sport, a)
		if partner == null:
			return false
		kind = "dupla"
		var side := (partner.global_position - a.global_position).cross(Vector3.UP).normalized()
		facing = side if side.dot(facing) > 0.0 else -side
		if facing.dot(partner.global_basis.z) < 0.22:
			return false
		_distance = 3.55
	else:
		kind = "reacao"
		facing = facing.rotated(Vector3.UP, -0.36)
		_distance = 2.88
	_center = _middle(_points())
	var people: Array[Vector3] = []
	for k: Skeleton3D in dir._corpos():
		if k != a.sk and (partner == null or k != partner.sk):
			people.append(k.global_transform * k.get_bone_pose_position(0))
	var safe := Diretor._livre(people, dir._moveis(), _center, 0.0, [1.0, 0.82], func(yaw: float, k: float) -> Vector3:
		return _center + facing.rotated(Vector3.UP, yaw) * _distance * k)
	if safe.z > 0.50 or absf(safe.x) > 0.65:
		return false
	_axis = facing.rotated(Vector3.UP, safe.x)
	_distance *= safe.y
	if partner != null:
		a.glance_at(partner, 0.72 if intro else 1.16)
		# Um sorriso correspondido nas apresentações, conforme o jeito dos dois.
		var adults := int(a.info.get("spec", {}).get("idade", 0)) >= 18 and int(partner.info.get("spec", {}).get("idade", 0)) >= 18
		var outgoing := str(a.info.get("traco", "")) in ["showman", "brincalhao", "emotivo"]
		var pair := int(a.info.get("semente", 0)) + int(partner.info.get("semente", 0))
		_reply = intro and adults and outgoing and pair % 3 == 1
		if _reply:
			a.feel("feliz", 0.56, 0.79)
		else:
			partner.glance_at(a, 0.53 if intro else 1.35)
		if not intro and partner.can_react() and not partner.reacting() and not partner.held.has(true):
			partner.emote_seq([["aplauso", 1.8]])
	return true


## Um corte pulado não deixa os olhos presos a um vizinho na largada.
func stop() -> void:
	if not is_instance_valid(partner) or not is_instance_valid(subject):
		return
	if subject._glance == partner:
		subject.glance_at(null, 0.0)
	if partner._glance == subject:
		partner.glance_at(null, 0.0)


func show(cam: TvCam, time: float, duration: float, dt: float) -> bool:
	if Hud.calm or not is_instance_valid(subject) or not subject.is_visible_in_tree():
		return false
	if kind == "dupla" and (not is_instance_valid(partner) or not partner.is_visible_in_tree()):
		return false
	var points := _points()
	var u := smoothstep(0.0, duration, time - _start)
	var gain := 1.0 - exp(-dt * 7.0)
	var framing := _middle(points)
	if kind == "dupla":
		if _reply and time - _start > 0.24:
			_reply = false
			partner.feel("feliz", 0.47, 0.82)
			partner.glance_at(subject, 0.68)
		# Transfere a atenção para quem respondeu sem tirar o colega de quadro.
		var offset := partner.global_position - subject.global_position
		framing += offset.limit_length(1.6) * lerpf(-0.06, 0.06, smoothstep(0.12, 0.73, u))
	_center = _center.lerp(framing, gain)
	var pos := _center + _axis * _distance * (1.0 - 0.048 * u)
	var right := Vector3.UP.cross(_axis)
	var aspect := maxf(0.5, cam.get_viewport().get_visible_rect().size.aspect())
	var minimum := 0.68 if kind == "material" else (1.42 if kind == "dupla" else 0.93)
	var span := minimum * (1.08 - 0.08 * u)
	# Perspectiva real. Uma mão à frente do peito precisa de mais espaço
	# que a mesma mão junto ao corpo. Abre de imediato, fecha devagar.
	for p in points:
		var d := p - _center
		var zoom := pos.distance_to(_center) / maxf(0.35, _axis.dot(pos - p))
		span = maxf(span, (absf(d.y) + 0.085) * zoom / 0.285)
		span = maxf(span, (absf(d.dot(right)) + 0.14) * zoom / (aspect * 0.42))
	_span = maxf(span, lerpf(_span, span, gain))
	var target := _center - Vector3.UP * (_span * 0.105)
	cam.foco = pos.distance_to(_center)
	cam.abertura = 1.12
	cam.mao = 0.30
	cam.place(pos, target, rad_to_deg(2.0 * atan2(_span * 0.5, cam.foco)), dt)
	return true
