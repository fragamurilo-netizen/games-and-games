extends Node3D
## O que a câmera enxerga de verdade: raios contra paredes, forro, pérgola e móveis da casa, e contra as pessoas.
## Os sólidos saem das próprias malhas, um por quadro, numa camada que só a câmera usa.

const LAYER := 1 << 20
const QUEM := ["Paredes_", "Moveis_", "Pergola", "Forro", "Folhagem", "Pendentes", "Telhado"]
const CORPO := 0.24                  # raio de uma pessoa no caminho da lente

var avatars: Dictionary = {}
var _todo: Array = []
var _vista := {}
var _q := PhysicsRayQueryParameters3D.new()


func setup(house: Node3D) -> void:
	_q.collision_mask = LAYER
	_q.collide_with_areas = false
	_todo.clear()
	_vista = house.get("vista") if house.get("vista") is Dictionary else {}
	for n: Node in house.get_children():
		var mi := n as MeshInstance3D
		if mi != null and mi.mesh != null and QUEM.any(func(k: String) -> bool: return String(mi.name).begins_with(k)):
			_todo.append(mi)


func _process(_dt: float) -> void:
	if not _todo.is_empty():
		_solid(_todo.pop_back())


## Monta tudo agora (fotos e testes não esperam).
func finish() -> void:
	while not _todo.is_empty():
		_solid(_todo.pop_back())


func _solid(mi: MeshInstance3D) -> void:
	# a casa já traz a parede e o móvel simplificados (erro de até 5 cm): com a malha cheia cada cômodo travava o jogo por meio segundo
	var pronto: PackedVector3Array = _vista.get(String(mi.name), PackedVector3Array())
	var sh: ConcavePolygonShape3D = null
	if pronto.is_empty():
		sh = mi.mesh.create_trimesh_shape()
	else:
		sh = ConcavePolygonShape3D.new()
		sh.set_faces(pronto)
	if sh == null:
		return
	sh.backface_collision = true
	var b := StaticBody3D.new()
	b.collision_layer = LAYER
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	c.shape = sh
	b.add_child(c)
	add_child(b)
	b.global_transform = mi.global_transform


## Fração livre do caminho de `a` até `b` (1 = nada na frente).
func open_to(a: Vector3, b: Vector3) -> float:
	if a.distance_squared_to(b) < 0.0004:
		return 1.0
	_q.from = a
	_q.to = b
	var h := get_world_3d().direct_space_state.intersect_ray(_q)
	return 1.0 if h.is_empty() else a.distance_to(h["position"]) / a.distance_to(b)


## Alguém no caminho? `skip` são as pessoas do quadro.
func person_between(a: Vector3, b: Vector3, skip: Array) -> bool:
	var d := b - a
	var l2 := d.length_squared()
	for i: int in avatars:
		var n: Node3D = avatars[i]
		if i in skip or not is_instance_valid(n) or not n.visible:
			continue
		var hd: Vector3 = n.head_pos()
		var t := clampf((hd - a).dot(d) / maxf(l2, 0.0001), 0.0, 1.0)
		var p := a + d * t
		var side := Vector2(p.x - hd.x, p.z - hd.z).length()
		if side < CORPO and p.y < hd.y + 0.16 and p.y > hd.y - 1.5:
			return true
	return false


func sees(a: Vector3, b: Vector3, skip: Array) -> bool:
	return open_to(b, a) > 0.985 and not person_between(a, b, skip)


## Até onde a lente recua de `from` para `to` sem encostar em nada: raio central mais quatro na borda.
func reach(from: Vector3, to: Vector3, r := 0.17) -> Vector3:
	var d := to - from
	var l := d.length()
	if l < 0.02:
		return to
	var f := d / l
	var x := f.cross(Vector3.UP)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	var y := x.cross(f)
	var k := open_to(from, to + f * r)
	for o: Vector3 in [x * r, -x * r, y * r, -y * r]:
		k = minf(k, open_to(from + o * 0.35, to + o + f * r))
	return from + f * maxf(0.05, minf(l, k * (l + r) - r))


var _ball := SphereShape3D.new()
var _sq := PhysicsShapeQueryParameters3D.new()


## A lente cabe aqui? Nada da casa a menos de `r` e ninguém em cima dela.
func clear(p: Vector3, r := 0.16, skip: Array = []) -> bool:
	for i: int in avatars:
		var n: Node3D = avatars[i]
		if i in skip or not is_instance_valid(n) or not n.visible:
			continue
		var hd: Vector3 = n.head_pos()
		if Vector2(p.x - hd.x, p.z - hd.z).length() < r + 0.26 and p.y < hd.y + 0.35:
			return false
	_ball.radius = r
	_sq.shape = _ball
	_sq.collision_mask = LAYER
	_sq.transform = Transform3D(Basis(), p)
	return get_world_3d().direct_space_state.intersect_shape(_sq, 1).is_empty()
